import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../my_day/my_day_time.dart';
import '../people/people_actions.dart';
import '../people/people_repository.dart';
import 'office_hours.dart';
import 'settings_repository.dart';
import 'settings_sheets.dart';
import 'settings_words.dart';

/// Office hours and holidays (Build 15): the office day every rule counts in, the grace, how much a late
/// check-in counts, the weekly days off, the late-day notices, and the holidays. Everyone sees them;
/// `settings.edit` changes them: the hours one sheet at a time (settings_update into `attendance`), the
/// holidays added and taken off here. [base] is the Roles and Settings page this one opens from.
class HoursScreen extends ConsumerWidget {
  const HoursScreen({super.key, this.base = '/settings'});

  final String base;

  Future<void> _refresh(BuildContext context) async {
    final container = ProviderScope.containerOf(context, listen: false);
    refreshSettings(container);
    container.invalidate(holidaysProvider);
    try {
      await Future.wait([container.read(attendanceSettingsProvider.future), container.read(holidaysProvider.future)]);
    } catch (_) {
      // the page shows the error itself
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canEdit = (ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).contains('settings.edit');
    final async = ref.watch(attendanceSettingsProvider);
    final s = async.valueOrNull;
    final holidaysAsync = ref.watch(holidaysProvider);
    final holidays = holidaysAsync.valueOrNull;
    final today = OfficeTime.dayOf(ref.watch(clockProvider)());
    final wide = ArkaFrame.isWide(context);
    const title = 'Office hours and holidays';
    const onlyNote = 'Only someone with Settings changes these. You can see them.';

    if (s == null) {
      final body = async.hasError
          ? ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: SettingsRepository.explain(async.error!), margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0))
          : const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)));
      return wide
          ? ArkaWinPage(children: [ArkaCrumb(first: 'Roles and Settings', firstPath: base, name: title), body])
          : ArkaPage(navBar: const ArkaNavBar(title: 'Office hours', back: 'Settings'), children: [body]);
    }

    void open(SettingItem item) => openSettingsSheet(context, (_) => SettingSheet(item: item, canEdit: canEdit, settingKey: 'attendance'));
    void add() => openHolidaySheet(context, existing: holidays ?? const [], daysOff: s.daysOff);
    void remove(Holiday h) => removeHolidayFor(context, ref, h, today);

    final ahead = holidays == null ? const <Holiday>[] : upcomingHolidays(holidays, today);
    final past = holidays == null ? const <Holiday>[] : pastHolidays(holidays, today);
    final pastLine = past.isEmpty ? null : '${past.length == 1 ? '1 holiday has' : '${past.length} holidays have'} passed this year: ${namesList([for (final h in past.reversed) h.name])}.';
    const hoursCaption = 'Every phone follows these at once: on time and late, early leave, the follow-up times and the limits counted in office time.';
    const holidaysCaption = 'On a holiday nothing counts late or early, nobody is counted absent, and no follow-up falls on it.';
    final holidayError = holidaysAsync.hasError && holidays == null ? SettingsRepository.explain(holidaysAsync.error!) : null;

    (IconData, ArkaTileColor, String, String) holidayLook(Holiday h) => (
          ArkaIcons.visits,
          holidayWhen(h.day, today) == 'Today' ? ArkaTileColor.yellow : ArkaTileColor.softGold,
          h.name,
          '${holidayWords(h.day, today)} · ${holidayWhen(h.day, today)}',
        );

    if (wide) {
      return ArkaWinPage(onRefresh: () => _refresh(context), children: [
        ArkaCrumb(first: 'Roles and Settings', firstPath: base, name: title),
        ArkaTop(
          title: title,
          sub: '${officeHoursWords(s)} · ${daysOffWords(s.daysOff)} off',
          actions: [if (canEdit) ArkaButton('Add a holiday', icon: ArkaIcons.add, kind: ArkaButtonKind.tint, small: true, onPressed: add)],
        ),
        if (!canEdit) const ArkaNote(icon: ArkaIcons.lock, text: onlyNote, margin: EdgeInsets.zero),
        ArkaWinColumns(children: [
          ArkaWinCard(title: 'The office day', children: [
            ArkaRows(children: [
              for (final item in hoursItems)
                ArkaRow(title: item.title, subtitle: item.summary(s), trailing: const ArkaChevron(), onTap: () => open(item), minHeight: 52, padding: const EdgeInsets.symmetric(vertical: 9)),
            ]),
            const SizedBox(height: 8),
            Text(hoursCaption, style: ArkaType.tiny),
          ]),
          ArkaWinCard(
            title: 'Holidays',
            trailing: Text(ahead.isEmpty ? 'None ahead' : '${ahead.length} ahead', style: ArkaType.small),
            children: [
              ArkaRows(children: [
                if (holidayError != null) ArkaRow(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'The holidays did not load', subtitle: holidayError),
                if (holidays != null && ahead.isEmpty)
                  const ArkaRow(leading: ArkaTile(icon: ArkaIcons.visits, color: ArkaTileColor.softGray), title: 'No holidays ahead', subtitle: 'Add Diwali, Holi and the other days the office is closed.'),
                for (final h in ahead)
                  Builder(builder: (context) {
                    final (icon, color, name, line) = holidayLook(h);
                    return ArkaRow(
                      leading: ArkaTile(icon: icon, color: color),
                      title: name,
                      subtitle: line,
                      trailing: canEdit ? ArkaButton('Take off', kind: ArkaButtonKind.gray, small: true, onPressed: () => remove(h)) : null,
                      minHeight: 52,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    );
                  }),
              ]),
              if (pastLine != null) ...[const SizedBox(height: 8), Text(pastLine, style: ArkaType.tiny)],
              const SizedBox(height: 8),
              Text(holidaysCaption, style: ArkaType.tiny),
            ],
          ),
        ]),
      ]);
    }

    return ArkaPage(
      navBar: const ArkaNavBar(title: 'Office hours', back: 'Settings'),
      onRefresh: () => _refresh(context),
      children: [
        if (!canEdit) const ArkaNote(icon: ArkaIcons.lock, text: onlyNote),
        ArkaLabel('The office day', first: canEdit),
        ArkaGroup(inset: ArkaInset.none, children: [
          for (final item in hoursItems) ArkaCell(title: item.title, subtitle: item.summary(s), chevron: true, onTap: () => open(item)),
        ]),
        const ArkaCaption(hoursCaption),
        ArkaLabel('Holidays', action: canEdit ? 'Add' : null, onAction: canEdit ? add : null),
        ArkaGroup(children: [
          if (holidayError != null) ArkaCell(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'The holidays did not load', subtitle: holidayError),
          if (holidays == null && holidayError == null) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.visits, color: ArkaTileColor.softGray), title: 'Looking at the holidays'),
          if (holidays != null && ahead.isEmpty)
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.visits, color: ArkaTileColor.softGray),
              title: 'No holidays ahead',
              subtitle: 'Add Diwali, Holi and the other days the office is closed.',
              onTap: canEdit ? add : null,
            ),
          for (final h in ahead)
            Builder(builder: (context) {
              final (icon, color, name, line) = holidayLook(h);
              return ArkaCell(
                leading: ArkaTile(icon: icon, color: color),
                title: name,
                subtitle: line,
                trailing: canEdit ? const Icon(ArkaIcons.close, size: 18, color: ArkaColors.ink3) : null,
                onTap: canEdit ? () => remove(h) : null,
              );
            }),
        ]),
        if (pastLine != null) ArkaCaption(pastLine),
        const ArkaCaption(holidaysCaption),
      ],
    );
  }
}

/// Takes a holiday off the list, after a yes.
Future<void> removeHolidayFor(BuildContext context, WidgetRef ref, Holiday h, DateTime today) async {
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final repo = ref.read(settingsRepositoryProvider);
  final go = await confirmSheet(
    context,
    title: 'Take ${h.name} off the holidays?',
    line: '${holidayWords(h.day, today)} becomes a working day: check-ins count late again and follow-ups can fall on it.',
    yes: 'Take it off',
  );
  if (!go) return;
  try {
    await repo.removeHoliday(h.day);
    container.invalidate(holidaysProvider);
    messenger.showSnackBar(SnackBar(content: Text('${h.name} taken off. ${holidayWords(h.day, today)} is a working day.')));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(SettingsRepository.explain(e))));
  }
}

/// Opens the sheet that adds a holiday; says so when it is added.
Future<void> openHolidaySheet(BuildContext context, {required List<Holiday> existing, List<int> daysOff = const [0]}) async {
  final messenger = ScaffoldMessenger.of(context);
  final added = await showArkaSheet<Holiday>(context, builder: (_) => HolidaySheet(existing: existing, daysOff: daysOff));
  if (added != null) messenger.showSnackBar(SnackBar(content: Text('${added.name} added. Nothing counts late on that day.')));
}

/// The names the sheet offers at a tap, with the date of those that fall on the same day every year.
const List<(String, int?, int?)> holidayNames = [
  ('Republic Day', 1, 26),
  ('Holi', null, null),
  ('Independence Day', 8, 15),
  ('Raksha Bandhan', null, null),
  ('Janmashtami', null, null),
  ('Gandhi Jayanti', 10, 2),
  ('Dussehra', null, null),
  ('Diwali', null, null),
  ('Govardhan Puja', null, null),
  ('Bhai Dooj', null, null),
  ('Eid', null, null),
  ('Christmas', 12, 25),
];

/// The next time [month]/[day] comes, from [today].
DateTime nextDate(int month, int day, DateTime today) {
  final t = DateTime.utc(today.year, today.month, today.day);
  final d = DateTime.utc(t.year, month, day);
  return d.isBefore(t) ? DateTime.utc(t.year + 1, month, day) : d;
}

/// Adds a holiday: the day (the phone's date picker), its name (typed, or one tap on a common one), saved on
/// the list. Pops with the holiday added. [day] and [name] are what it starts from (a screenshot).
class HolidaySheet extends ConsumerStatefulWidget {
  const HolidaySheet({super.key, required this.existing, this.daysOff = const [0], this.day, this.name = ''});

  final List<Holiday> existing;
  final List<int> daysOff;
  final DateTime? day;
  final String name;

  @override
  ConsumerState<HolidaySheet> createState() => _HolidaySheetState();
}

class _HolidaySheetState extends ConsumerState<HolidaySheet> {
  late DateTime? _day = widget.day;
  late final _name = TextEditingController(text: widget.name);
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  DateTime get _today => OfficeTime.dayOf(ref.read(clockProvider)());

  Future<void> _pickDay() async {
    final today = _today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _day ?? today,
      firstDate: DateTime.utc(today.year - 1, 1, 1),
      lastDate: DateTime.utc(today.year + 2, 12, 31),
      helpText: 'The holiday',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _day = DateTime.utc(picked.year, picked.month, picked.day);
      _problem = null;
    });
  }

  void _pickName((String, int?, int?) n) {
    setState(() {
      _name.text = n.$1;
      if (n.$2 != null && n.$3 != null) _day = nextDate(n.$2!, n.$3!, _today);
      _problem = null;
    });
  }

  Future<void> _save() async {
    final day = _day;
    final name = _name.text.trim();
    final problem = holidayProblem(day, name, widget.existing);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    final navigator = Navigator.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await ref.read(settingsRepositoryProvider).addHoliday(day!, name);
      container.invalidate(holidaysProvider);
      navigator.pop(Holiday(day: day, name: name));
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = SettingsRepository.explain(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = OfficeTime.dayOf(ref.watch(clockProvider)());
    final day = _day;
    final note = holidayNote(day, widget.daysOff);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: 'Add a holiday',
        subtitle: 'The office is closed: nothing counts late or early, and no follow-up falls on it.',
        children: [
          const ArkaGap(14),
          ArkaForm(children: [
            ArkaField(
              label: 'Day',
              value: day == null ? null : '${holidayWords(day, today)} · ${holidayWhen(day, today)}',
              placeholder: 'Pick the day',
              trailing: const Icon(ArkaIcons.visits, size: 18, color: ArkaColors.tint),
              onTap: _busy ? null : _pickDay,
            ),
            ArkaField(
              label: 'Name',
              child: ArkaFieldText(controller: _name, hint: 'Diwali', textCapitalization: TextCapitalization.words, onChanged: (_) => setState(() => _problem = null)),
            ),
          ]),
          if (note != null) ArkaCaption(note),
          const ArkaLabel('Or tap one'),
          ArkaChips(children: [
            for (final n in holidayNames)
              ArkaChip(n.$1, state: _name.text.trim() == n.$1 ? ArkaChipState.selected : ArkaChipState.plain, onTap: _busy ? null : () => _pickName(n)),
          ]),
          const ArkaCaption('Republic Day, Independence Day, Gandhi Jayanti and Christmas fill in their date. The others move every year: pick the day.'),
          if (_problem != null) SheetProblem(_problem!),
          ArkaActions(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), children: [
            ArkaButton(_busy ? 'Adding' : 'Add the holiday', block: true, onPressed: _busy ? null : _save),
            ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
          ]),
        ],
      ),
    );
  }
}
