import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import '../people/people_repository.dart';
import 'settings_models.dart';
import 'settings_repository.dart';
import 'settings_sheets.dart';
import 'settings_words.dart';

/// Sales settings: the numbers the follow-ups run on (the talk line, redial, tries a day, quiet hours, each
/// cadence's days, the response times, quote validity), the default telecaller and the WhatsApp messages.
/// Everyone with Roles and Settings sees them; `settings.edit` changes them, one sheet at a time, saved with
/// settings_update. [base] is the Roles and Settings page this one opens from.
class SalesSettingsScreen extends ConsumerWidget {
  const SalesSettingsScreen({super.key, this.base = '/settings'});

  final String base;

  Future<void> _refresh(BuildContext context) async {
    final container = ProviderScope.containerOf(context, listen: false);
    refreshSettings(container);
    try {
      await container.read(salesSettingsProvider.future);
    } catch (_) {
      // the page shows the error itself
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canEdit = (ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).contains('settings.edit');
    final async = ref.watch(salesSettingsProvider);
    final s = async.valueOrNull;
    final people = ref.watch(peopleProvider).valueOrNull ?? const <Person>[];
    final wide = ArkaFrame.isWide(context);
    const onlyNote = 'Only someone with Settings changes these. You can see them.';

    if (s == null) {
      final body = async.hasError
          ? ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: SettingsRepository.explain(async.error!), margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0))
          : const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)));
      return wide
          ? ArkaWinPage(children: [ArkaCrumb(first: 'Roles and Settings', firstPath: base, name: 'Sales settings'), body])
          : ArkaPage(navBar: const ArkaNavBar(title: 'Sales settings', back: 'Settings'), children: [body]);
    }

    void open(SettingItem item) => openSettingsSheet(context, (_) => SettingSheet(item: item, canEdit: canEdit));
    void openTelecaller() => openSettingsSheet(context, (_) => TelecallerSheet(canEdit: canEdit));
    void openLeadCode() => openSettingsSheet(context, (_) => LeadCodeSheet(canEdit: canEdit));
    void openTemplate(String key) => openSettingsSheet(context, (_) => TemplateSheet(templateKey: key, canEdit: canEdit));

    String telecallerWords() {
      final id = s.defaultTelecaller;
      if (id == null) return 'Fewest new leads';
      for (final p in people) {
        if (p.id == id) return p.name;
      }
      return 'Someone not in the team';
    }

    const telecallerTitle = 'Default telecaller';
    const telecallerLine = 'New leads that someone without New leads adds go here first';
    const codeTitle = 'Lead code';
    final codeLine = '${s.leadCodeLetters} and a running number';
    const messagesCaption = 'The fields in braces, such as {name}, fill in when a message opens. Nothing is sent until the person taps Send in WhatsApp.';

    if (wide) {
      Widget groupCard(SettingGroup g) => ArkaWinCard(title: g.title, children: [
            ArkaRows(children: [
              for (final item in g.items)
                ArkaRow(title: item.title, subtitle: item.summary(s), trailing: const ArkaChevron(), onTap: () => open(item), minHeight: 52, padding: const EdgeInsets.symmetric(vertical: 9)),
            ]),
            if (g.caption != null) ...[const SizedBox(height: 8), Text(g.caption!, style: ArkaType.tiny)],
          ]);
      final left = [for (final g in salesGroups) if (g.title == 'Calls' || g.title == 'Follow-ups') g];
      final right = [for (final g in salesGroups) if (g.title != 'Calls' && g.title != 'Follow-ups') g];
      return ArkaWinPage(onRefresh: () => _refresh(context), children: [
        ArkaCrumb(first: 'Roles and Settings', firstPath: base, name: 'Sales settings'),
        const ArkaTop(title: 'Sales settings', sub: 'The numbers the follow-ups run on, the default telecaller and the WhatsApp messages, for every phone'),
        if (!canEdit) const ArkaNote(icon: ArkaIcons.lock, text: onlyNote, margin: EdgeInsets.zero),
        ArkaWinColumns(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < left.length; i++) ...[if (i > 0) const SizedBox(height: 16), groupCard(left[i])],
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final g in right) ...[groupCard(g), const SizedBox(height: 16)],
            ArkaWinCard(title: 'New leads', children: [
              ArkaRows(children: [
                ArkaRow(
                  title: telecallerTitle,
                  subtitle: telecallerLine,
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [Text(telecallerWords(), style: ArkaType.small), const SizedBox(width: 6), const ArkaChevron()]),
                  onTap: openTelecaller,
                ),
                ArkaRow(
                  title: codeTitle,
                  subtitle: codeLine,
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [Text('${s.leadCodeLetters}1042', style: ArkaType.small), const SizedBox(width: 6), const ArkaChevron()]),
                  onTap: openLeadCode,
                ),
              ]),
            ]),
            const SizedBox(height: 16),
            ArkaWinCard(title: 'WhatsApp messages', children: [
              ArkaRows(children: [
                for (final (key, title, line) in whatsappTemplates)
                  ArkaRow(
                    leading: const ArkaTile(icon: ArkaIcons.whatsapp, color: ArkaTileColor.teal),
                    title: title,
                    subtitle: s.template(key).trim().isEmpty ? 'Not written yet' : line,
                    trailing: const ArkaChevron(),
                    onTap: () => openTemplate(key),
                    minHeight: 52,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
              ]),
              const SizedBox(height: 8),
              Text(messagesCaption, style: ArkaType.tiny),
            ]),
          ]),
        ]),
      ]);
    }

    return ArkaPage(
      navBar: const ArkaNavBar(title: 'Sales settings', back: 'Settings'),
      onRefresh: () => _refresh(context),
      children: [
        if (!canEdit) const ArkaNote(icon: ArkaIcons.lock, text: onlyNote),
        for (var i = 0; i < salesGroups.length; i++) ...[
          ArkaLabel(salesGroups[i].title, first: i == 0 && canEdit),
          ArkaGroup(inset: ArkaInset.none, children: [
            for (final item in salesGroups[i].items) ArkaCell(title: item.title, subtitle: item.summary(s), chevron: true, onTap: () => open(item)),
          ]),
          if (salesGroups[i].caption != null) ArkaCaption(salesGroups[i].caption!),
        ],
        const ArkaLabel('New leads'),
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(title: telecallerTitle, subtitle: telecallerLine, value: telecallerWords(), chevron: true, onTap: openTelecaller),
          ArkaCell(title: codeTitle, subtitle: codeLine, value: '${s.leadCodeLetters}1042', chevron: true, onTap: openLeadCode),
        ]),
        const ArkaLabel('WhatsApp messages'),
        ArkaGroup(children: [
          for (final (key, title, line) in whatsappTemplates)
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.whatsapp, color: ArkaTileColor.teal),
              title: title,
              subtitle: s.template(key).trim().isEmpty ? 'Not written yet' : line,
              subtitleStyle: s.template(key).trim().isEmpty ? ArkaType.subOrange : null,
              chevron: true,
              onTap: () => openTemplate(key),
            ),
        ]),
        const ArkaCaption(messagesCaption),
      ],
    );
  }
}
