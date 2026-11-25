import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/ui/arka_ui.dart';
import 'lead_location_ui.dart' show LeadLocationLine;
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// Build 16 (D2, docs/leads-visits-quotes.md, section 12): the first call form. At a lead's first Connected
/// call the outcome sheet shows the lead's qualification in four blocks, answered by taps: the need, the
/// home, the money (with the loan pre-check for a bank loan) and the decision. Each answer is saved as she
/// types (`lead_first_call` with no ending), so a dropped call loses nothing; the sheet's Save ends the
/// call with the answers and its ending.

/// The answers as they stand on the sheet: what the lead came with, then her taps.
class FirstCallAnswers extends ChangeNotifier {
  FirstCallAnswers(LeadRow lead)
      : _values = {
          if (lead.monthlyBill != null) 'monthly_bill': lead.monthlyBill,
          if (lead.sizeWantedKw != null) 'size_wanted_kw': lead.sizeWantedKw,
          'system_type': lead.systemType ?? 'on_grid',
          if (lead.phase != null) 'phase': lead.phase,
          if (lead.structure != null) 'structure': lead.structure,
          if (lead.ownHouse != null) 'own_house': lead.ownHouse,
          if (lead.payWay != 'not_asked') 'pay_way': lead.payWay,
          if (lead.registry != null) 'registry': lead.registry,
          if (lead.billSameName != null) 'bill_same_name': lead.billSameName,
          if (lead.applicantOverAge != null) 'applicant_over_age': lead.applicantOverAge,
          if (lead.itr != null) 'itr': lead.itr,
          if (lead.decidesWhen != null) 'decides_when': lead.decidesWhen,
          if ((lead.decider ?? '').trim().isNotEmpty) 'decider': lead.decider!.trim(),
        },
        _hasUnits = lead.monthlyUnits != null,
        _hasDay = lead.decidesBy != null,
        precheck = lead.precheck;

  final Map<String, Object?> _values;
  final bool _hasUnits;
  final bool _hasDay;

  /// Arka's pre-check result, as the database last worked it out.
  LoanPrecheck? precheck;

  Object? operator [](String key) => _values[key];
  Map<String, Object?> get values => Map.unmodifiable(_values);

  void set(String key, Object? value) {
    _values[key] = value;
    notifyListeners();
  }

  /// The musts still open (the keys lead_first_call names): the bill, own house, how they pay, when they
  /// decide. A house that is not their own needs nothing else.
  List<String> get missing {
    if (_values['own_house'] == false) return const [];
    return [
      if (_values['monthly_bill'] == null && !_hasUnits) 'monthly_bill',
      if (_values['own_house'] == null) 'own_house',
      if (_values['pay_way'] == null) 'pay_way',
      if (_values['decides_when'] == null && !_hasDay) 'decides_by',
    ];
  }
}

/// About the size from the bill: ₹1,000 a month is about 1 kW, to the nearest half kW (1 kW makes about
/// 120 units a month).
double? sizeFromBill(num? bill) {
  if (bill == null || bill <= 0) return null;
  final kw = (bill / 1000 * 2).round() / 2;
  return kw < 1 ? 1 : kw;
}

/// "Loan looks fine" and its notes, as one line.
String precheckWords(LoanPrecheck p) {
  final head = LeadWords.of(LeadWords.precheckVerdicts, p.verdict);
  return p.notes.isEmpty ? head : '$head: ${p.notes.join('; ')}';
}

/// The four blocks. [save] sends one changed answer (the repository in the app); a failed save keeps the
/// answer on the sheet and says so quietly. [wide] lays the blocks out in two columns (a tablet).
class FirstCallForm extends StatefulWidget {
  const FirstCallForm({super.key, required this.lead, required this.answers, required this.save, this.maxAge = 55, this.wide = false, this.showLocation = true});

  final LeadRow lead;
  final FirstCallAnswers answers;
  final Future<FirstCallSaved> Function(Map<String, Object?> changed) save;
  final int maxAge;
  final bool wide;

  /// The Location line in the Home block (off in tests that render the form without the app's providers).
  final bool showLocation;

  @override
  State<FirstCallForm> createState() => _FirstCallFormState();
}

class _FirstCallFormState extends State<FirstCallForm> {
  late final TextEditingController _bill;
  Timer? _billWait;
  bool _structureOpen = false;
  String? _saveProblem;

  FirstCallAnswers get _a => widget.answers;

  @override
  void initState() {
    super.initState();
    final b = _a['monthly_bill'];
    _bill = TextEditingController(text: b is num ? plainNumber(b) : '');
    _structureOpen = _a['structure'] != null;
    _a.addListener(_changed);
  }

  @override
  void dispose() {
    _a.removeListener(_changed);
    _billWait?.cancel();
    _bill.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _send(Map<String, Object?> changed) async {
    try {
      final saved = await widget.save(changed);
      _a.precheck = saved.precheck;
      if (mounted) setState(() => _saveProblem = null);
    } catch (e) {
      if (mounted) setState(() => _saveProblem = 'Not saved yet: ${LeadsRepository.explain(e)}');
    }
  }

  void _pick(String key, Object? value) {
    final now = _a[key] == value ? null : value;
    _a.set(key, now);
    final changed = <String, Object?>{key: now};
    // three phase is offered only from 5 kW
    if (key == 'size_wanted_kw' && now is num && now < 5 && _a['phase'] == 'three') {
      _a.set('phase', null);
      changed['phase'] = null;
    }
    // the ITR is asked only with no registry
    if (key == 'registry' && now != 'none' && _a['itr'] != null) {
      _a.set('itr', null);
      changed['itr'] = null;
    }
    _send(changed);
  }

  void _billTyped(String text) {
    final n = num.tryParse(text.replaceAll(RegExp(r'[^0-9.]'), ''));
    _a.set('monthly_bill', n);
    _billWait?.cancel();
    _billWait = Timer(const Duration(milliseconds: 600), () => _send({'monthly_bill': n}));
  }

  Widget _chips(String key, Map<Object, String> options, {Set<Object> off = const {}}) => ArkaChips(children: [
        for (final e in options.entries)
          off.contains(e.key)
              ? ArkaChip(e.value)
              : ArkaChip(e.value, state: _a[key] == e.key ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => _pick(key, e.key)),
      ]);

  Widget _label(String text, {bool must = false, String? hint}) =>
      ArkaLabel(text, trailing: must || hint != null ? Text(hint ?? 'must', style: ArkaType.tiny.copyWith(color: ArkaColors.ink3)) : null);

  List<Widget> _need() {
    final kw = sizeFromBill(_a['monthly_bill'] as num?);
    final size = _a['size_wanted_kw'] as num?;
    return [
      _label('Monthly bill', must: true),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Expanded(child: ArkaInput(hint: '₹ a month', controller: _bill, keyboardType: TextInputType.number, onChanged: _billTyped)),
          if (kw != null) ...[
            const SizedBox(width: 10),
            pickChip('About ${plainNumber(kw)} kW', on: size == kw, onTap: () => _pick('size_wanted_kw', kw)),
          ],
        ]),
      ),
      _label('Size wanted'),
      _chips('size_wanted_kw', {for (final k in const [2, 3, 4, 5, 6, 8, 10]) k.toDouble(): '$k kW'}),
      _label('System type'),
      _chips('system_type', LeadWords.systemTypes),
      _label('Phase', hint: 'three phase from 5 kW'),
      _chips('phase', const {'single': 'Single phase', 'three': 'Three phase'}, off: size != null && size < 5 ? const {'three'} : const {}),
      if (!_structureOpen)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Align(alignment: Alignment.centerLeft, child: ArkaButton('They mentioned the structure', kind: ArkaButtonKind.plain, small: true, onPressed: () => setState(() => _structureOpen = true))),
        )
      else ...[
        _label('Structure, as they mentioned'),
        _chips('structure', LeadWords.structures),
      ],
    ];
  }

  List<Widget> _home() => [
        _label('Own house, with the right to the roof', must: true),
        _chips('own_house', const {true: 'Yes', false: 'No'}),
        if (_a['own_house'] == false)
          const ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: 'Not their own house: the lead is Not a fit. End the call as Disqualified, with the reason.'),
        // the site's location, pasted from what the customer sent (solution, section 16)
        if (widget.showLocation && _a['own_house'] != false) ...[
          _label('Location of the house', hint: 'paste or ask'),
          LeadLocationLine(lead: widget.lead),
        ],
      ];

  List<Widget> _money() {
    final loan = _a['pay_way'] == 'bank_loan';
    final p = _a.precheck;
    return [
      _label('How they will pay', must: true),
      _chips('pay_way', LeadWords.firstCallPayWays),
      if (loan) ...[
        _label('Property papers (registry)'),
        _chips('registry', LeadWords.registries),
        _label('Electricity bill'),
        _chips('bill_same_name', const {true: 'Same name', false: 'Another name'}),
        _label('Applicant\'s age'),
        _chips('applicant_over_age', {false: 'Under ${widget.maxAge}', true: '${widget.maxAge} or more'}),
        if (_a['registry'] == 'none') ...[
          _label('Files ITR'),
          _chips('itr', const {true: 'Yes', false: 'No'}),
        ],
        if (p != null)
          ArkaNote(
            icon: p.verdict == 'no' ? ArkaIcons.warning : ArkaIcons.check,
            // the result's mark beside its words (solution, section 14)
            picture: switch (p.verdict) { 'fine' => 'done', 'no' => 'no', _ => 'note' },
            kind: switch (p.verdict) { 'fine' => ArkaNoteKind.mint, 'no' => ArkaNoteKind.red, _ => ArkaNoteKind.gold },
            text: precheckWords(p),
          ),
      ],
    ];
  }

  List<Widget> _decision() => [
        _label('When they will decide', must: true),
        _chips('decides_when', LeadWords.decidesWhen),
        _label('Who decides'),
        _chips('decider', const {'Self': 'Self', 'With family': 'With family'}),
      ];

  @override
  Widget build(BuildContext context) {
    final lead = widget.lead;
    final came = [
      'From: ${LeadWords.of(LeadWords.sources, lead.source)}',
      if (lead.area != null) lead.area!,
      if (lead.monthlyBill != null) 'bill ${rupees(lead.monthlyBill)}',
    ].join(' · ');
    final head = Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: ArkaEyebrow('First call · ${lead.firstName}')),
          Text(_saveProblem == null ? 'Saved as you type' : 'Not saved', style: ArkaType.tiny.copyWith(color: _saveProblem == null ? ArkaColors.ink3 : ArkaColors.late)),
        ]),
        const SizedBox(height: 4),
        Text(came, style: ArkaType.sub),
        if (_saveProblem != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_saveProblem!, style: ArkaType.tiny.copyWith(color: ArkaColors.late))),
      ]),
    );
    if (widget.wide) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head,
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [..._need(), ..._home(), ..._decision()])),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _money())),
        ]),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, ..._need(), ..._home(), ..._money(), ..._decision()]);
  }
}
