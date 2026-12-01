import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_photo.dart';
import '../people/people_repository.dart';
import 'office_hours.dart';
import 'settings_models.dart';
import 'settings_repository.dart';
import 'settings_words.dart';

/// Saves [patch] into the setting [key] and reads the settings again. Throws what settings_update throws.
Future<void> saveSetting(WidgetRef ref, ProviderContainer container, String key, Map<String, dynamic> patch) async {
  await ref.read(settingsRepositoryProvider).update(key, patch);
  refreshSettings(container);
}

/// Opens a settings sheet; says so when it closes after a change.
Future<void> openSettingsSheet(BuildContext context, WidgetBuilder builder) async {
  final messenger = ScaffoldMessenger.of(context);
  final saved = await showArkaSheet<bool>(context, builder: builder);
  if (saved == true) messenger.showSnackBar(const SnackBar(content: Text('Saved. Every phone follows it from now on.')));
}

/// The buttons at the foot of a settings sheet: Save and Cancel, or Close for someone who only reads.
class SheetButtons extends StatelessWidget {
  const SheetButtons({super.key, required this.canEdit, required this.busy, required this.onSave, this.saveLabel = 'Save'});

  final bool canEdit;
  final bool busy;
  final VoidCallback onSave;
  final String saveLabel;

  @override
  Widget build(BuildContext context) {
    return ArkaActions(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), children: [
      if (canEdit) ArkaButton(busy ? 'Saving' : saveLabel, block: true, onPressed: busy ? null : onSave),
      ArkaButton(canEdit ? 'Cancel' : 'Close', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
    ]);
  }
}

/// "Save" in the tint on the right of a nav bar, gray while there is nothing to save.
class NavSaveWord extends StatelessWidget {
  const NavSaveWord({super.key, this.label = 'Save', required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Text(label, style: ArkaType.navBack.copyWith(fontWeight: FontWeight.w600, color: onTap == null ? ArkaColors.ink3 : ArkaColors.tint)),
        ),
      ),
    );
  }
}

/// A red line on a sheet saying what is wrong.
class SheetProblem extends StatelessWidget {
  const SheetProblem(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: Text(text, style: ArkaType.subRed));
}

/// One setting: each of its parts with its choices as chips (one number, a set of days or hours, or a clock
/// time), saved together with settings_update into [settingKey] (`crm` for the sales settings, `attendance`
/// for the office hours). [initial] sets what it starts from (a screenshot).
class SettingSheet extends ConsumerStatefulWidget {
  const SettingSheet({super.key, required this.item, required this.canEdit, this.initial, this.settingKey = 'crm'});

  final SettingItem item;
  final bool canEdit;
  final SettingValues? initial;
  final String settingKey;

  @override
  ConsumerState<SettingSheet> createState() => _SettingSheetState();
}

class _SettingSheetState extends ConsumerState<SettingSheet> {
  final Map<int, Object> _edits = {};
  bool _busy = false;
  String? _error;

  Object _value(int i, SettingValues s) {
    final edited = _edits[i];
    if (edited != null) return edited;
    final part = widget.item.parts[i];
    return switch (part.kind) {
      SettingPartKind.one => s.number(part.path),
      SettingPartKind.many => s.numbers(part.path),
      SettingPartKind.clock => s.clock(part.path),
    };
  }

  List<Object> _choices(SettingPart part, Object current, SettingValues s) {
    // a limit in office time offers hours and whole working days of today's office hours
    final out = <Object>[...(part.unit == 'office_minutes' ? officeMinuteChoices(s.officeDayMinutes) : part.choices)];
    if (current is int && !out.contains(current)) out.add(current);
    if (current is String && current.isNotEmpty && !out.contains(current)) out.add(current);
    if (current is List<int>) {
      for (final n in current) {
        if (!out.contains(n)) out.add(n);
      }
    }
    // weekdays read Monday first, as a week does (0 is Sunday)
    int order(Object x) => x is int ? (part.unit == 'weekdays' ? (x + 6) % 7 : x) : 0;
    out.sort((a, b) => a is int && b is int ? order(a).compareTo(order(b)) : a.toString().compareTo(b.toString()));
    return out;
  }

  void _pick(int i, SettingValues s, Object choice) {
    final part = widget.item.parts[i];
    setState(() {
      _error = null;
      if (part.kind == SettingPartKind.many) {
        final now = [...(_value(i, s) as List<int>)];
        final n = choice as int;
        if (now.contains(n)) {
          now.remove(n);
        } else {
          now.add(n);
        }
        now.sort();
        _edits[i] = now;
      } else {
        _edits[i] = choice;
      }
    });
  }

  Future<void> _save(SettingValues s) async {
    final navigator = Navigator.of(context);
    if (_edits.isEmpty) {
      navigator.pop();
      return;
    }
    for (final e in _edits.entries) {
      final v = e.value;
      if (v is List && v.isEmpty) {
        setState(() => _error = 'Pick at least one for ${widget.item.parts[e.key].label.toLowerCase()}.');
        return;
      }
    }
    final edits = <List<String>, Object?>{for (final e in _edits.entries) widget.item.parts[e.key].path: e.value};
    final problem = widget.item.check?.call(s, edits);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    try {
      await saveSetting(ref, container, widget.settingKey, s.patch(edits));
      navigator.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = SettingsRepository.explain(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final SettingValues? s = widget.initial ??
        (widget.settingKey == 'attendance' ? ref.watch(attendanceSettingsProvider).valueOrNull : ref.watch(salesSettingsProvider).valueOrNull);
    final item = widget.item;
    if (s == null) {
      return ArkaSheet(title: item.title, children: const [
        Padding(padding: EdgeInsets.symmetric(vertical: 30), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint))),
      ]);
    }
    String words(SettingPart part, Object choice) {
      if (part.kind == SettingPartKind.clock) return clockWords(choice as String);
      final n = choice as int;
      if (part.kind == SettingPartKind.many) return hoursChipWords(n, part.unit) ?? '$n';
      if (part.unit == 'office_minutes') return officeMinutesWords(n, dayMinutes: s.officeDayMinutes);
      return hoursChipWords(n, part.unit) ?? unitWords(n, part.unit);
    }

    bool on(Object current, Object choice) => current is List<int> ? current.contains(choice) : current == choice;
    return ArkaSheet(
      title: item.title,
      subtitle: item.help,
      children: [
        for (var i = 0; i < item.parts.length; i++) ...[
          ArkaLabel(item.parts[i].kind == SettingPartKind.many && item.parts[i].unit.isNotEmpty && item.parts[i].unit != 'weekdays'
              ? '${item.parts[i].label} (${item.parts[i].unit})'
              : item.parts[i].label),
          ArkaChips(children: [
            for (final c in _choices(item.parts[i], _value(i, s), s))
              ArkaChip(
                words(item.parts[i], c),
                state: on(_value(i, s), c) ? ArkaChipState.on : ArkaChipState.plain,
                onTap: widget.canEdit && !_busy ? () => _pick(i, s, c) : null,
              ),
          ]),
        ],
        if (item.parts.any((p) => p.kind == SettingPartKind.many)) ArkaCaption(item.caption ?? 'Hours and days: tap one to add it or take it off. They run in order.'),
        if (_error != null) SheetProblem(_error!),
        SheetButtons(canEdit: widget.canEdit, busy: _busy, onSave: () => _save(s)),
      ],
    );
  }
}

/// Who takes new leads that someone without New leads adds: one of the people who take new leads, or
/// whoever has the fewest open ones (null).
class TelecallerSheet extends ConsumerStatefulWidget {
  const TelecallerSheet({super.key, required this.canEdit, this.initial});

  final bool canEdit;
  final SalesSettings? initial;

  @override
  ConsumerState<TelecallerSheet> createState() => _TelecallerSheetState();
}

class _TelecallerSheetState extends ConsumerState<TelecallerSheet> {
  bool _picked = false;
  String? _to;
  bool _busy = false;
  String? _error;

  Future<void> _save(SalesSettings s) async {
    final navigator = Navigator.of(context);
    if (!_picked || _to == s.defaultTelecaller) {
      navigator.pop();
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    try {
      await saveSetting(ref, container, 'crm', s.patch({const ['default_telecaller']: _to}));
      navigator.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = SettingsRepository.explain(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.initial ?? ref.watch(salesSettingsProvider).valueOrNull ?? SalesSettings(const {});
    final takers = newLeadTakers(ref.watch(peopleProvider).valueOrNull ?? const [], ref.watch(rolesProvider).valueOrNull ?? const []);
    final current = _picked ? _to : s.defaultTelecaller;
    void pick(String? id) => setState(() {
          _picked = true;
          _to = id;
          _error = null;
        });
    const tick = Icon(ArkaIcons.check, color: ArkaColors.tint, size: 20);
    return ArkaSheet(
      title: 'Default telecaller',
      subtitle: 'New leads added by someone who does not take new leads go to this person first.',
      children: [
        const ArkaGap(14),
        ArkaGroup(inset: ArkaInset.avatar, children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.team, color: ArkaTileColor.softGray),
            title: 'Whoever has the fewest',
            subtitle: 'The one with the fewest new leads open',
            trailing: current == null ? tick : null,
            onTap: widget.canEdit ? () => pick(null) : null,
          ),
          for (final p in takers)
            ArkaCell(
              leading: PersonAvatar(staffId: p.id, name: p.name),
              title: p.name,
              subtitle: p.roles.join(', '),
              trailing: current == p.id ? tick : null,
              onTap: widget.canEdit ? () => pick(p.id) : null,
            ),
        ]),
        if (takers.isEmpty) const ArkaCaption('Nobody takes new leads yet. Tick New leads on a role, such as the Telecaller.'),
        if (_error != null) SheetProblem(_error!),
        SheetButtons(canEdit: widget.canEdit, busy: _busy, onSave: () => _save(s)),
      ],
    );
  }
}

/// Build 20 (R89, note 151): the letters before a lead's running number (AG1042). New leads take them; a lead
/// is always found by its number alone, so a change of letters loses nothing.
class LeadCodeSheet extends ConsumerStatefulWidget {
  const LeadCodeSheet({super.key, required this.canEdit, this.initial});

  final bool canEdit;
  final SalesSettings? initial;

  @override
  ConsumerState<LeadCodeSheet> createState() => _LeadCodeSheetState();
}

class _LeadCodeSheetState extends ConsumerState<LeadCodeSheet> {
  final _text = TextEditingController();
  bool _ready = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// The letters as saved: A to Z only, at most 3.
  static String letters(String typed) {
    final t = typed.toUpperCase().replaceAll(RegExp('[^A-Z]'), '');
    return t.length > 3 ? t.substring(0, 3) : t;
  }

  Future<void> _save(SalesSettings s) async {
    final navigator = Navigator.of(context);
    final v = letters(_text.text);
    if (v == s.leadCodeLetters) {
      navigator.pop();
      return;
    }
    if (v.isEmpty) {
      setState(() => _error = 'One to three letters.');
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    try {
      await saveSetting(ref, container, 'crm', s.patch({const ['lead_code_letters']: v}));
      navigator.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = SettingsRepository.explain(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.initial ?? ref.watch(salesSettingsProvider).valueOrNull ?? SalesSettings(const {});
    if (!_ready) {
      _ready = true;
      _text.text = s.leadCodeLetters;
    }
    final v = letters(_text.text);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: 'Lead code',
        subtitle: 'Letters, then a running number: ${v.isEmpty ? 'AG' : v}1042.',
        children: [
          const ArkaGap(14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ArkaInput(
              hint: 'AG',
              controller: _text,
              enabled: widget.canEdit,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() => _error = null),
            ),
          ),
          const ArkaCaption('New leads only. A lead is found by its number alone.'),
          if (_error != null) SheetProblem(_error!),
          SheetButtons(canEdit: widget.canEdit, busy: _busy, onSave: () => _save(s)),
        ],
      ),
    );
  }
}

/// The people in the team who take new leads (a role of theirs ticks New leads).
List<Person> newLeadTakers(List<Person> people, List<Role> roles) {
  final ids = {for (final r in roles) if (r.rights.contains('leads.new')) r.id};
  return [for (final p in teamOf(people)) if (p.roleIds.any(ids.contains)) p];
}

/// One WhatsApp message: its words with the fields to fill in, and the message as a customer would get it,
/// filled in with an example. Saved with settings_update into `crm.whatsapp`.
class TemplateSheet extends ConsumerStatefulWidget {
  const TemplateSheet({super.key, required this.templateKey, required this.canEdit, this.initial});

  final String templateKey;
  final bool canEdit;
  final SalesSettings? initial;

  @override
  ConsumerState<TemplateSheet> createState() => _TemplateSheetState();
}

class _TemplateSheetState extends ConsumerState<TemplateSheet> {
  final _text = TextEditingController();
  bool _ready = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  (String, String, String) get _meta =>
      whatsappTemplates.firstWhere((t) => t.$1 == widget.templateKey, orElse: () => (widget.templateKey, widget.templateKey, ''));

  void _insert(String key) {
    final field = '{$key}';
    final value = _text.value;
    final sel = value.selection;
    final start = sel.isValid ? sel.start : value.text.length;
    final end = sel.isValid ? sel.end : value.text.length;
    final before = value.text.substring(0, start);
    final space = before.isEmpty || before.endsWith(' ') || before.endsWith('\n') ? '' : ' ';
    final text = value.text.replaceRange(start, end, '$space$field');
    _text.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: start + space.length + field.length));
    setState(() => _error = null);
  }

  Future<void> _save(SalesSettings s) async {
    final navigator = Navigator.of(context);
    final text = _text.text.trim();
    if (text == s.template(widget.templateKey).trim()) {
      navigator.pop();
      return;
    }
    if (text.isEmpty) {
      setState(() => _error = 'Write the message first.');
      return;
    }
    if (text.length > maxTemplateLength) {
      setState(() => _error = 'Keep it to $maxTemplateLength letters.');
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    try {
      await saveSetting(ref, container, 'crm', s.patch({['whatsapp', widget.templateKey]: text}));
      navigator.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = SettingsRepository.explain(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.initial ?? ref.watch(salesSettingsProvider).valueOrNull;
    final (_, title, whenWords) = _meta;
    if (s == null) {
      return ArkaSheet(title: title, children: const [
        Padding(padding: EdgeInsets.symmetric(vertical: 30), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint))),
      ]);
    }
    if (!_ready) {
      _ready = true;
      _text.text = s.template(widget.templateKey);
    }
    final me = ref.watch(meProvider).valueOrNull?.name;
    final company = ref.watch(companyProvider).valueOrNull?.name;
    final example = templateExample(
      staff: me == null || me.isEmpty ? 'Aryan' : me.split(' ').first,
      company: company == null || company.trim().isEmpty ? 'ST Green Energy' : company.trim(),
    );
    final text = _text.text;
    final unknown = unknownPlaceholders(text);
    final over = text.length > maxTemplateLength;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: title,
        subtitle: whenWords,
        children: [
          const ArkaGap(14),
          ArkaTextArea(
            hint: 'Hello {name}, this is {staff} from {company}.',
            controller: _text,
            lines: 5,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            onChanged: widget.canEdit ? (_) => setState(() => _error = null) : null,
          ),
          ArkaCaption('${text.length} of $maxTemplateLength letters'),
          if (over) const SheetProblem('Too long for WhatsApp here: shorten it.'),
          if (widget.canEdit) ...[
            const ArkaLabel('Fill in'),
            ArkaChips(children: [
              for (final (key, words) in templateFields) ArkaChip(words, icon: ArkaIcons.add, onTap: () => _insert(key)),
            ]),
          ],
          ArkaLabel('What ${example['name']} gets'),
          ArkaCard(
            color: ArkaColors.mint,
            child: Text(text.trim().isEmpty ? 'Nothing yet.' : templatePreview(text, example), style: ArkaType.body.copyWith(color: ArkaColors.onMint)),
          ),
          if (unknown.isNotEmpty)
            ArkaNote(
              icon: ArkaIcons.warning,
              kind: ArkaNoteKind.gold,
              text: 'Arka cannot fill in ${namesList([for (final u in unknown) '{$u}'])}: it would reach the customer as typed.',
            ),
          const ArkaCaption('Nothing is sent from here. WhatsApp opens with the message filled in, and the person taps Send.'),
          if (_error != null) SheetProblem(_error!),
          SheetButtons(canEdit: widget.canEdit, busy: _busy, onSave: () => _save(s)),
        ],
      ),
    );
  }
}
