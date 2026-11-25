import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/ui/arka_ui.dart';
import '../my_day/my_day_time.dart';
import 'update_check.dart';
import 'update_prompt.dart';
import 'update_service.dart';

/// The words of one-tap updates (note 48): the strip at the top of the app, the sheet that installs, and the
/// Updates page.

bool get _windows => !kIsWeb && Platform.isWindows;

/// "Build 16".
String buildWords(int? n) => n == null ? 'the new build' : 'Build $n';

/// The strip's two lines for an update state, or null when it shows nothing.
({String strong, String line, bool problem})? bannerWords(UpdateState s, {required int? installed, required bool dismissed}) {
  final last = s.lastResult;
  if (last != null) {
    return last.ok
        ? (strong: 'Arka is now ${buildWords(last.build)}.', line: 'The update is in place.', problem: false)
        : (strong: 'The update was not put in place.', line: 'Arka is still ${buildWords(installed)}. Tap to see what to do.', problem: true);
  }
  final next = buildWords(s.latest);
  final have = installed == null ? '' : ' You have Build $installed.';
  switch (s.step) {
    case UpdateStep.ready:
      if (dismissed) return null;
      return (strong: 'New build, tap to update.', line: '$next is out.$have', problem: false);
    case UpdateStep.downloading:
      final pct = s.progress == null ? '' : ', ${(s.progress! * 100).round()}%';
      return (strong: 'Downloading $next$pct.', line: 'Keep Arka open; it installs when the download is done.', problem: false);
    case UpdateStep.installing:
      return _windows
          ? (strong: 'Unpacking $next.', line: 'Arka closes and opens again by itself.', problem: false)
          : (strong: 'Installing $next.', line: 'Tap Install or Update when Android asks.', problem: false);
    case UpdateStep.restarting:
      return (strong: 'Arka is restarting as $next.', line: 'It opens again by itself in a few seconds.', problem: false);
    case UpdateStep.failed:
      return (strong: 'The update did not install.', line: 'Tap to see why and what to do.', problem: true);
    case UpdateStep.idle:
    case UpdateStep.upToDate:
      return null;
  }
}

/// The strip at the top of the app while a new build is offered or installing: one tap opens the sheet.
/// The shell puts it above the page, on the phone under the status bar.
class UpdateBanner extends ConsumerWidget {
  const UpdateBanner({super.key, this.controller});

  /// For screenshots; the app's own otherwise.
  final UpdateController? controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final UpdateController c = controller ?? ref.watch(updateControllerProvider);
    return ValueListenableBuilder<bool>(
      valueListenable: c.dismissed,
      builder: (context, dismissed, _) => ValueListenableBuilder<UpdateState>(
        valueListenable: c.state,
        builder: (context, s, _) {
          final w = bannerWords(s, installed: c.installed, dismissed: dismissed);
          if (w == null) return const SizedBox.shrink();
          final bg = w.problem ? ArkaColors.lateBg : ArkaColors.mint;
          final fg = w.problem ? ArkaColors.onLateBg : ArkaColors.onMint;
          final icon = w.problem ? ArkaIcons.problem : (s.lastResult?.ok == true ? ArkaIcons.badgeCheck : LucideIcons.downloadCloud);
          void tap() {
            if (s.lastResult?.ok == true) {
              c.forgetLastResult();
              return;
            }
            showUpdateSheet(context, controller: c);
          }

          return Material(
            color: bg,
            child: InkWell(
              onTap: tap,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Icon(icon, size: 18, color: fg),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '${w.strong} ', style: ArkaType.note.copyWith(color: fg, fontWeight: FontWeight.w600)),
                            TextSpan(text: w.line),
                          ]),
                          style: ArkaType.note.copyWith(color: fg),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(s.lastResult?.ok == true ? ArkaIcons.close : ArkaIcons.chevron, size: 18, color: fg),
                    ]),
                    if (s.step == UpdateStep.downloading && s.progress != null)
                      Padding(padding: const EdgeInsets.only(top: 8), child: ArkaProgress(value: s.progress!)),
                  ]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

Future<void> _openDownloadPage() async {
  try {
    await launchUrl(Uri.parse(latestReleasePage), mode: LaunchMode.externalApplication);
  } catch (_) {
    // nothing opens links on this device: the page's address is in the sheet
  }
}

/// The sheet that installs: what is out, the progress, and a failure in plain words with what to do.
Future<void> showUpdateSheet(BuildContext context, {required UpdateController controller}) {
  return showArkaSheet<void>(context, builder: (sheet) => UpdateSheet(controller: controller, onClose: () => Navigator.pop(sheet)));
}

class UpdateSheet extends StatelessWidget {
  const UpdateSheet({super.key, required this.controller, this.onClose});

  final UpdateController controller;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UpdateState>(
      valueListenable: controller.state,
      builder: (context, s, _) {
        final r = s.release;
        final next = buildWords(s.latest ?? s.lastResult?.build);
        final from = [
          if (controller.installed != null) 'You have Build ${controller.installed}',
          if (r?.publishedAt != null) 'out ${OfficeTime.date(r!.publishedAt!)}',
          if (r?.commit != null) 'commit ${r!.commit}',
        ].join(' · ');
        return ArkaSheet(
          title: s.step == UpdateStep.failed || s.lastResult?.ok == false ? 'The update did not install' : '$next is ready',
          subtitle: from.isEmpty ? null : from,
          children: [
            const ArkaGap(14),
            ...UpdateBody.parts(s, controller: controller, onClose: onClose),
          ],
        );
      },
    );
  }
}

/// The body of the sheet and the Updates page: one cell for where the update stands, a note for a failure,
/// and the buttons.
class UpdateBody {
  UpdateBody._();

  static List<Widget> parts(UpdateState s, {required UpdateController controller, VoidCallback? onClose, bool page = false}) {
    final next = buildWords(s.latest ?? s.lastResult?.build);
    final failedHere = s.lastResult?.ok == false;
    final how = _windows
        ? 'Arka downloads it, closes, puts it in its folder and opens again. Your work is all on the server.'
        : 'Arka downloads it, then Android asks: tap Install or Update. Your work is all on the server.';
    final cell = switch (s.step) {
      UpdateStep.downloading => ArkaCell(
          leading: const ArkaTile(icon: LucideIcons.downloadCloud, color: ArkaTileColor.green),
          title: s.progress == null ? 'Downloading $next' : 'Downloading $next, ${(s.progress! * 100).round()}%',
          subtitleWidget: Padding(padding: const EdgeInsets.only(top: 6), child: ArkaProgress(value: s.progress ?? 0)),
        ),
      UpdateStep.installing => ArkaCell(
          leading: const ArkaTile(icon: LucideIcons.packageCheck, color: ArkaTileColor.green),
          title: _windows ? 'Unpacking $next' : 'Installing $next',
          subtitle: _windows ? 'Arka closes and opens again by itself.' : 'Tap Install or Update when Android asks. Arka closes and opens as $next.',
        ),
      UpdateStep.restarting => ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.refresh, color: ArkaTileColor.green),
          title: 'Restarting as $next',
          subtitle: 'A small window puts it in place; Arka opens again by itself.',
        ),
      UpdateStep.upToDate => ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.badgeCheck, color: ArkaTileColor.soft),
          title: 'This is the latest build',
          subtitle: controller.installed == null ? null : 'Build ${controller.installed}',
        ),
      UpdateStep.idle => ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.softGray),
          title: controller.numbered ? 'Not looked yet' : 'This build has no number',
          subtitle: controller.numbered ? 'Arka looks when it opens.' : 'A build made by hand or for a check is not compared with the latest.',
        ),
      _ => ArkaCell(leading: const ArkaTile(icon: LucideIcons.downloadCloud, color: ArkaTileColor.green), title: 'New build, tap to update', subtitle: how),
    };
    final problem = s.step == UpdateStep.failed ? s.problem : (failedHere ? 'Windows did not let the update replace the files in the Arka folder. Open the download page, unzip arka-windows.zip and replace the Arka folder by hand this once.' : null);
    final busy = s.step == UpdateStep.downloading || s.step == UpdateStep.installing || s.step == UpdateStep.restarting;
    final canInstall = s.release != null && (s.step == UpdateStep.ready || (s.step == UpdateStep.failed && !s.signing));
    return [
      ArkaGroup(children: [cell]),
      if (problem != null) ArkaNote(icon: ArkaIcons.problem, kind: ArkaNoteKind.red, text: problem),
      if (s.signing)
        const ArkaNote(
          icon: ArkaIcons.info,
          kind: ArkaNoteKind.gold,
          strong: 'Once:',
          text: 'hold the Arka icon, App info, Uninstall. Then open the download page, install arka-android.apk and sign in. '
              'Builds after this one update with one tap again.',
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: ArkaActions(children: [
          if (canInstall)
            ArkaButton(
              s.step == UpdateStep.failed ? 'Try again' : 'Update now',
              icon: LucideIcons.downloadCloud,
              block: true,
              onPressed: () => controller.install(),
            ),
          if (s.step == UpdateStep.failed && !s.signing && !_windows)
            ArkaButton("Use Android's installer screen", kind: ArkaButtonKind.gray, block: true, onPressed: () => controller.install(installerScreen: true)),
          if (s.step == UpdateStep.failed || failedHere)
            ArkaButton('Open the download page', icon: ArkaIcons.chevron, kind: ArkaButtonKind.tint, block: true, onPressed: _openDownloadPage),
          if (page && !busy && controller.numbered) ArkaButton('Look again now', icon: ArkaIcons.refresh, kind: ArkaButtonKind.tint, block: true, onPressed: () => controller.check(force: true)),
          if (!page && onClose != null)
            ArkaButton(
              busy ? 'Hide' : (canInstall ? 'Not now' : 'Close'),
              kind: ArkaButtonKind.white,
              block: true,
              onPressed: () {
                if (canInstall && s.step == UpdateStep.ready) controller.dismiss();
                if (failedHere) controller.forgetLastResult();
                onClose();
              },
            ),
        ]),
      ),
    ];
  }
}

/// /updates: this build, the latest, and the same buttons as the sheet. For More to link to.
class UpdatesScreen extends ConsumerWidget {
  const UpdatesScreen({super.key, this.controller});

  /// For screenshots; the app's own otherwise.
  final UpdateController? controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final UpdateController c = controller ?? ref.watch(updateControllerProvider);
    return ValueListenableBuilder<UpdateState>(
      valueListenable: c.state,
      builder: (context, s, _) {
        final r = s.release;
        final rows = <(String, String)>[
          ('This app', c.installed == null ? 'No number' : 'Build ${c.installed}'),
          ('Latest test build', r?.build == null ? (s.checkedAt == null ? 'Not looked yet' : 'No number in its notes') : 'Build ${r!.build}'),
          if (r?.publishedAt != null) ('Out', OfficeTime.dateTime(r!.publishedAt!)),
          if (s.checkedAt != null) ('Looked', OfficeTime.clock(s.checkedAt!)),
        ];
        final parts = UpdateBody.parts(s, controller: c, page: true);
        // Build 16 (G2): what is new in the latest build, from its release notes
        final news = whatsNewIn(r?.notes, max: 10);
        final newsCard = news.isEmpty
            ? null
            : ArkaCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ArkaEyebrow('What is new in Build ${r?.build ?? ''}'),
                  const SizedBox(height: 8),
                  for (final l in news)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Padding(padding: EdgeInsets.only(top: 6), child: ArkaDot(color: ArkaColors.tint)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(l, style: ArkaType.body)),
                      ]),
                    ),
                ]),
              );
        if (ArkaFrame.isWide(context)) {
          return ArkaWinPage(children: [
            const ArkaTop(title: 'Updates', sub: 'One tap puts the newest test build on this PC'),
            ArkaWinColumns(flex: const [3, 2], children: [
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ArkaWinCard(children: [
                  ArkaRows(children: [for (final (k, v) in rows) ArkaRow(title: k, trailing: Text(v, style: ArkaType.winBody), minHeight: 44)]),
                ]),
                if (newsCard != null) ...[const SizedBox(height: 16), newsCard],
              ]),
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: parts),
            ]),
          ]);
        }
        return ArkaPage(
          navBar: ArkaNavBar(title: 'Updates', back: 'More', onBack: () => context.canPop() ? context.pop() : context.go('/more')),
          children: [
            const ArkaGap(8),
            ArkaGroup(children: [for (final (k, v) in rows) ArkaCell(title: k, value: v, dense: true)]),
            const ArkaGap(),
            ...parts,
            if (newsCard != null) ...[const ArkaGap(), newsCard],
            const ArkaCaption('Arka looks for a new build each time it opens. The builds come from the repository\'s "Latest test build".'),
          ],
        );
      },
    );
  }
}
