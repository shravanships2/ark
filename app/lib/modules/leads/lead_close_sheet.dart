import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import 'lead_actions.dart';
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// Build 16 (D3, docs/leads-visits-quotes.md, section 13): Close the lead. The person picks what happened
/// (a group, then its reason); the sheet asks only the facts that reason needs and says how the lead will
/// close (Lost, Nurture until a day, Disqualified). The reasons come from Settings, Sales.

/// The facts as the sheet holds them, checked before Save: Nurture needs its day, Other its words and how it
/// closes. Returns the problem in words, or null.
String? closeProblem(CloseReason? r, Map<String, Object?> facts, {required DateTime today}) {
  if (r == null) return 'Pick what happened, then the reason.';
  final closes = r.closes == 'pick' ? facts['closes'] as String? : r.closes;
  if (r.asks.contains('words') && ((facts['words'] as String?) ?? '').trim().isEmpty) return 'Type what happened.';
  if (closes == null) return 'Pick how it closes: Lost, Nurture or Disqualified.';
  if (closes == 'nurture') {
    final until = facts['until'] as DateTime?;
    if (until == null || !until.isAfter(today)) return 'Pick the day to call back, after today.';
  }
  return null;
}

/// The facts lead_close takes: only what the reason asks, blanks left out, the day as a plain day.
Map<String, dynamic> closePayload(CloseReason r, Map<String, Object?> facts) => {
      for (final k in [...r.asks, if (r.closes == 'pick') 'closes'])
        if (facts[k] != null && !(facts[k] is String && (facts[k] as String).trim().isEmpty))
          k: facts[k] is DateTime ? OfficeTime.dayKey(facts[k] as DateTime) : (facts[k] is String ? (facts[k] as String).trim() : facts[k]),
    };

class CloseLeadSheet extends ConsumerStatefulWidget {
  const CloseLeadSheet({super.key, required this.page, this.group});

  final LeadPage page;

  /// The group to open on (Timing for Nurture).
  final String? group;

  @override
  ConsumerState<CloseLeadSheet> createState() => _CloseLeadSheetState();
}

class _CloseLeadSheetState extends ConsumerState<CloseLeadSheet> {
  String? _group;
  String? _reason;
  final Map<String, Object?> _facts = {};
  final Map<String, TextEditingController> _typed = {};
  final _note = TextEditingController();
  bool _otherInstaller = false;
  bool _busy = false;
  String? _error;

  LeadRow get _lead => widget.page.lead;

  @override
  void initState() {
    super.initState();
    _group = widget.group;
    // the loan pre-check said the loan will not work: Papers missing for a loan comes filled
    if (widget.group == null && _lead.precheck?.verdict == 'no') {
      _group = 'finance';
      _reason = 'loan_papers_missing';
      _facts['paper'] = 'both';
    }
  }

  @override
  void dispose() {
    _note.dispose();
    for (final c in _typed.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _text(String key) => _typed.putIfAbsent(key, TextEditingController.new);

  List<CloseReason> get _reasons {
    final all = ref.read(crmSettingsProvider).valueOrNull?.closeReasons ?? defaultCloseReasons;
    return [for (final r in all) if (!r.retired) r];
  }

  CloseReason? get _picked => [for (final r in _reasons) if (r.key == _reason) r].firstOrNull;

  Future<void> _save() async {
    if (_busy) return;
    final r = _picked;
    final today = OfficeTime.todayOf(ref.read(clockProvider)());
    for (final e in _typed.entries) {
      final t = e.value.text.trim();
      _facts[e.key] = (e.key == 'budget' || e.key == 'price') ? (t.isEmpty ? null : num.tryParse(t.replaceAll(RegExp(r'[^0-9.]'), ''))) : t;
    }
    final problem = closeProblem(r, _facts, today: today);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final note = _note.text.trim();
      await repo.close(_lead.id, r!.key, facts: closePayload(r, _facts), note: note.isEmpty ? null : note);
      refreshAfterAction(container, _lead.id);
      final closes = r.closes == 'pick' ? _facts['closes'] as String : r.closes;
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text('Closed as ${LeadWords.of(LeadWords.closesAs, closes)}.')));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _chips(String key, Map<String, String> options) => ArkaChips(children: [
        for (final e in options.entries) pickChip(e.value, on: _facts[key] == e.key, onTap: () => setState(() => _facts[key] = _facts[key] == e.key ? null : e.key)),
      ]);

  Widget _field(String key, String hint, {bool number = false}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ArkaInput(hint: hint, controller: _text(key), keyboardType: number ? TextInputType.number : TextInputType.text),
      );

  List<Widget> _factWidgets(CloseReason r, DateTime now) {
    final installers = ref.watch(closeInstallersProvider).valueOrNull ?? const <String>[];
    final ours = [for (final q in widget.page.quotes) if (q.price != null) q.price! - q.discount].firstOrNull;
    final out = <Widget>[];
    for (final k in r.asks) {
      switch (k) {
        case 'budget':
          out.addAll([const ArkaLabel('Their budget, if said'), _field('budget', '₹', number: true)]);
        case 'installer':
          out.addAll([
            const ArkaLabel('Which installer'),
            ArkaChips(children: [
              for (final n in installers.take(6)) pickChip(n, on: !_otherInstaller && _facts['installer'] == n, onTap: () => setState(() {
                    _otherInstaller = false;
                    _facts['installer'] = _facts['installer'] == n ? null : n;
                    _typed.remove('installer')?.dispose();
                  })),
              pickChip(installers.isEmpty ? 'Type the name' : 'Another', on: _otherInstaller, onTap: () => setState(() {
                    _otherInstaller = true;
                    _facts['installer'] = null;
                  })),
            ]),
            if (_otherInstaller || installers.isEmpty) ...[const ArkaGap(10), _field('installer', 'The installer\'s name')],
          ]);
        case 'price':
          out.addAll([ArkaLabel('Their price', trailing: ours == null ? null : Text('ours ${rupees(ours)}', style: ArkaType.tiny.copyWith(color: ArkaColors.ink3))), _field('price', '₹', number: true)]);
        case 'why_bought':
          out.addAll([const ArkaLabel('Why them'), _chips('why_bought', LeadWords.whyBought)]);
        case 'until':
          final until = _facts['until'] as DateTime?;
          final today = OfficeTime.todayOf(now);
          out.addAll([
            const ArkaLabel('Until when'),
            ArkaChips(children: [
              for (final (label, days) in const [('In 15 days', 15), ('In a month', 30), ('In 3 months', 90)])
                pickChip(label, on: until != null && OfficeTime.daysBetween(today, until) == days, onTap: () => setState(() => _facts['until'] = today.add(Duration(days: days)))),
              pickChip(until == null ? 'Pick a day' : OfficeTime.date(until, now: now), on: false, onTap: () async {
                final d = await pickDate(context, now: now, initial: until, first: today.add(const Duration(days: 1)));
                if (d != null && mounted) setState(() => _facts['until'] = d);
              }),
            ]),
          ]);
        case 'bank':
          out.addAll([const ArkaLabel('The bank'), _field('bank', 'SBI, Bank of Baroda')]);
        case 'paper':
          out.addAll([const ArkaLabel('Which paper'), _chips('paper', LeadWords.papersMissing)]);
        case 'which':
          out.addAll([const ArkaLabel('Which problem'), _field('which', 'Dues on the connection, the name')]);
        case 'what':
          out.addAll([const ArkaLabel('What they want'), _field('what', 'A battery only, a solar water heater')]);
        case 'words':
          out.addAll([const ArkaLabel('What happened'), _field('words', 'In your words')]);
      }
    }
    if (r.closes == 'pick') out.addAll([const ArkaLabel('Close as'), _chips('closes', LeadWords.closesAs)]);
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    ref.watch(crmSettingsProvider);
    final reasons = _reasons;
    final groups = [for (final g in LeadWords.closeGroups.keys) if (reasons.any((r) => r.group == g)) g];
    final r = _picked;
    final closes = r == null ? null : (r.closes == 'pick' ? _facts['closes'] as String? : r.closes);
    final stage = _lead.stageLabel ?? LeadWords.of(LeadWords.stages, _lead.stage);
    final until = _facts['until'] as DateTime?;
    final closesLine = switch (closes) {
      'nurture' => until == null ? 'This puts the lead in Nurture until the day you pick.' : 'This puts the lead in Nurture until ${OfficeTime.date(until, now: now)}.',
      'disqualified' => 'This closes the lead as Disqualified.',
      'lost' => 'This closes the lead as Lost.',
      _ => null,
    };
    return LeadSheetBody(children: [
      LeadSheetTitle(title: 'Close the lead', line: [_lead.name, stage, if (_lead.ownerName != null) 'with ${_lead.ownerName}'].join(' · ')),
      const ArkaLabel('What happened?'),
      ArkaChips(children: [
        for (final g in groups)
          pickChip(LeadWords.of(LeadWords.closeGroups, g), on: _group == g, onTap: () => setState(() {
                _group = g;
                if (_picked?.group != g) _reason = null;
              })),
      ]),
      if (_group != null) ...[
        ArkaLabel('Reason, ${LeadWords.of(LeadWords.closeGroups, _group)}'),
        ArkaGroup(children: [
          for (final x in reasons)
            if (x.group == _group)
              ArkaCell(
                leading: ArkaCheck(state: _reason == x.key ? ArkaCheckState.done : ArkaCheckState.open),
                title: x.label,
                titleStyle: ArkaType.titleSmall,
                subtitle: x.closes == 'pick' ? null : LeadWords.of(LeadWords.closesAs, x.closes),
                dense: true,
                onTap: () => setState(() => _reason = x.key),
              ),
        ]),
      ],
      if (r != null) ..._factWidgets(r, now),
      if (r != null) ...[
        const ArkaLabel('Note'),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaTextArea(hint: 'Anything else, in your words', controller: _note, lines: 2)),
      ],
      if (closesLine != null)
        ArkaNote(icon: ArkaIcons.archive, text: closesLine, strong: null, kind: ArkaNoteKind.plain),
      if (closesLine != null) const Padding(padding: EdgeInsets.fromLTRB(16, 6, 16, 0), child: ArkaCaption('The reason is counted in the reports.')),
      if (_error != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: _error!),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: ArkaButton(
          _busy ? 'Closing' : (closes == null ? 'Close the lead' : 'Close as ${LeadWords.of(LeadWords.closesAs, closes)}'),
          onPressed: _busy ? null : _save,
        ),
      ),
    ]);
  }
}
