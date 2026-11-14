import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../my_day/my_day_time.dart';
import '../people/people_repository.dart';
import 'drive.dart';
import 'settings_repository.dart';

/// Google Drive (sprint 3a): whether the connection is set up, and a test upload of a small text file to the
/// Drive folder, with its link to open. The secrets stay on the server (GitHub); Arka never sees them.
/// Everyone with Roles and Settings sees the status; `settings.edit` runs the test. Photos and documents move
/// to Drive only after the test passes. [base] is the Roles and Settings page; [last] a test already run (a
/// screenshot).
class DriveScreen extends ConsumerStatefulWidget {
  const DriveScreen({super.key, this.base = '/settings', this.last});

  final String base;
  final DriveTest? last;

  @override
  ConsumerState<DriveScreen> createState() => _DriveScreenState();
}

class _DriveScreenState extends ConsumerState<DriveScreen> {
  late DriveTest? _last = widget.last;
  bool _testing = false;
  String? _problem;

  Future<void> _check() async {
    final container = ProviderScope.containerOf(context, listen: false);
    container.invalidate(driveStatusProvider);
    try {
      await container.read(driveStatusProvider.future);
    } catch (_) {
      // the page shows the error itself
    }
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _problem = null;
    });
    try {
      final result = await ref.read(settingsRepositoryProvider).driveTest();
      if (mounted) setState(() => _last = result);
    } catch (e) {
      if (mounted) setState(() => _problem = SettingsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _open(String link) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: link));
      messenger.showSnackBar(const SnackBar(content: Text('The browser did not open here. The link is copied.')));
    }
  }

  Future<void> _copy(String link) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: link));
    messenger.showSnackBar(const SnackBar(content: Text('Link copied.')));
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = (ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).contains('settings.edit');
    final async = ref.watch(driveStatusProvider);
    final status = async.valueOrNull;
    final now = ref.watch(clockProvider)();
    final wide = ArkaFrame.isWide(context);
    const intro = 'Photos and documents move to Drive once this test passes. Until then they stay in Arka\'s own storage.';
    const secretsCaption = 'The connection uses the login of developerstgreen@gmail.com and one Drive folder. Its secrets are kept on the '
        'server, set in GitHub as docs/ACCOUNTS.md says; Arka never holds them.';

    final String statusTitle;
    final String statusLine;
    final ArkaTileColor statusColor;
    final IconData statusIcon;
    if (status != null) {
      statusTitle = status.ready ? 'Set up' : 'Not set up yet';
      statusLine = status.line;
      statusColor = status.ready ? ArkaTileColor.green : ArkaTileColor.softGold;
      statusIcon = status.ready ? ArkaIcons.badgeCheck : ArkaIcons.warning;
    } else if (async.hasError) {
      statusTitle = 'Could not ask the server';
      statusLine = SettingsRepository.explain(async.error!);
      statusColor = ArkaTileColor.softGray;
      statusIcon = ArkaIcons.offline;
    } else {
      statusTitle = 'Asking the server';
      statusLine = 'Whether the secrets are set';
      statusColor = ArkaTileColor.softGray;
      statusIcon = ArkaIcons.clock;
    }
    final ready = status?.ready ?? false;
    final onTest = canEdit && ready && !_testing ? _test : null;
    final testLabel = _testing ? 'Uploading' : 'Test the upload';
    final last = _last;
    final testWords = last == null
        ? (canEdit ? (ready ? 'A small text file goes to the Drive folder. Open it to see it arrived.' : 'The test runs once the connection is set up.') : 'Only someone with Settings runs the test.')
        : null;

    Widget lastRows({required bool cells}) {
      final t = last!;
      final title = t.name == null ? 'Uploaded the test file' : 'Uploaded ${t.name}';
      final line = '${OfficeTime.whenCapital(t.at, now)}${t.hasLink ? '' : ' · the server gave no link'}';
      final actions = [
        if (t.hasLink) ArkaButton('Open in Drive', kind: ArkaButtonKind.tint, small: true, onPressed: () => _open(t.link!)),
        if (t.hasLink) ArkaButton('Copy the link', kind: ArkaButtonKind.gray, small: true, onPressed: () => _copy(t.link!)),
      ];
      if (cells) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          ArkaGroup(children: [ArkaCell(leading: const ArkaTile(icon: ArkaIcons.check, color: ArkaTileColor.green), title: title, subtitle: line)]),
          if (actions.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: Wrap(spacing: 10, runSpacing: 10, children: actions)),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        ArkaRows(children: [ArkaRow(leading: const ArkaTile(icon: ArkaIcons.check, color: ArkaTileColor.green), title: title, subtitle: line)]),
        if (actions.isNotEmpty) ...[const SizedBox(height: 10), Wrap(spacing: 10, runSpacing: 10, children: actions)],
      ]);
    }

    if (wide) {
      return ArkaWinPage(onRefresh: _check, children: [
        ArkaCrumb(first: 'Roles and Settings', firstPath: widget.base, name: 'Google Drive'),
        ArkaTop(title: 'Google Drive', sub: 'The connection for photos and documents, and its test upload', actions: [
          ArkaButton('Check again', icon: ArkaIcons.refresh, kind: ArkaButtonKind.gray, small: true, onPressed: _check),
          if (canEdit) ArkaButton(testLabel, small: true, onPressed: onTest),
        ]),
        const ArkaNote(icon: ArkaIcons.info, text: intro, margin: EdgeInsets.zero),
        if (_problem != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.red, text: _problem!, margin: EdgeInsets.zero),
        ArkaWinColumns(children: [
          ArkaWinCard(title: 'Connection', children: [
            ArkaRows(children: [ArkaRow(leading: ArkaTile(icon: statusIcon, color: statusColor), title: statusTitle, subtitle: statusLine)]),
            const SizedBox(height: 8),
            Text(secretsCaption, style: ArkaType.tiny),
          ]),
          ArkaWinCard(title: 'The test upload', children: [
            if (last != null) lastRows(cells: false) else ArkaRows(children: [ArkaRow(leading: const ArkaTile(icon: ArkaIcons.send, color: ArkaTileColor.softGray), title: 'Not run yet', subtitle: testWords)]),
          ]),
        ]),
      ]);
    }

    return ArkaPage(
      navBar: const ArkaNavBar(title: 'Google Drive', back: 'Settings'),
      onRefresh: _check,
      children: [
        const ArkaNote(icon: ArkaIcons.info, text: intro),
        const ArkaLabel('Connection'),
        ArkaGroup(children: [
          ArkaCell(
            leading: ArkaTile(icon: statusIcon, color: statusColor),
            title: statusTitle,
            subtitle: statusLine,
            trailing: ArkaButton('Check', kind: ArkaButtonKind.tint, small: true, onPressed: _check),
          ),
        ]),
        const ArkaCaption(secretsCaption),
        const ArkaLabel('The test upload'),
        if (last != null)
          lastRows(cells: true)
        else
          ArkaGroup(children: [ArkaCell(leading: const ArkaTile(icon: ArkaIcons.send, color: ArkaTileColor.softGray), title: 'Not run yet', subtitle: testWords)]),
        if (_problem != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.red, text: _problem!),
        if (canEdit)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: ArkaButton(last == null ? testLabel : (_testing ? testLabel : 'Test again'), icon: ArkaIcons.send, block: true, onPressed: onTest),
          ),
      ],
    );
  }
}
