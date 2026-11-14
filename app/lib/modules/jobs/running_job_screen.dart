import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/contact.dart';
import '../../core/ui/arka_ui.dart';
import '../people/people_repository.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'money_entry.dart';
import 'running_job.dart';

/// Add a running job (testing note 49), for the CEO (Settings): a customer already in progress on
/// switch-over day. Pick the open lead, the stage the job has reached (the steps before it are marked
/// "Done before Arka" in one go), what the Won asks, and the money already received as receipts with
/// their dates. One call (job_import); the new job opens.
class RunningJobScreen extends ConsumerStatefulWidget {
  const RunningJobScreen({super.key});

  @override
  ConsumerState<RunningJobScreen> createState() => _RunningJobScreenState();
}

class _RunningJobScreenState extends ConsumerState<RunningJobScreen> {
  final _search = TextEditingController();
  final _price = TextEditingController();
  final _bank = TextEditingController();
  final _token = TextEditingController();
  final _note = TextEditingController();
  String _query = '';
  OpenLead? _lead;
  String? _stage;
  String _payWay = 'own_funds';
  String _tokenMode = 'upi';
  String _segment = 'residential';
  String _variant = 'standard';
  final List<RunningReceipt> _receipts = [];
  bool _saving = false;
  String? _problem;

  @override
  void dispose() {
    for (final t in [_search, _price, _bank, _token, _note]) {
      t.dispose();
    }
    super.dispose();
  }

  RunningWon get _won => RunningWon(
        price: typedAmount(_price),
        payWay: _payWay,
        token: typedAmount(_token),
        tokenMode: _tokenMode,
        bankAmount: typedAmount(_bank),
        segment: _segment,
        variant: _variant,
      );

  void _pickLead(OpenLead l) => setState(() {
        _lead = l;
        if (l.payWay == 'own_funds' || l.payWay == 'bank_loan') _payWay = l.payWay!;
      });

  Future<void> _save(DateTime now) async {
    final won = _won;
    final wrong = runningJobProblem(leadId: _lead?.id, stage: _stage, won: won, receipts: _receipts, today: Ist.dayOf(now));
    if (wrong != null) return setState(() => _problem = wrong);
    if (_saving) return;
    setState(() {
      _saving = true;
      _problem = null;
    });
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    try {
      final id = await ref.read(jobsRepositoryProvider).importJob(
            _lead!.id,
            _stage!,
            won.toParams(),
            receipts: [for (final r in _receipts) r.toParams()],
            note: _note.text,
          );
      container.invalidate(jobListProvider);
      container.invalidate(openLeadsProvider);
      messenger.showSnackBar(SnackBar(content: Text('${_lead!.name}: the job is added at ${ref.read(jobStageNamesProvider).valueOrNull?.stage(_stage!) ?? 'its stage'}.')));
      router.go(id == null ? '/jobs' : '/jobs/$id');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _problem = JobsRepository.explain(e, const {'not_allowed': 'Adding a running job is for the CEO (Settings).'});
      });
    }
  }

  Future<void> _addReceipt(DateTime now) async {
    final r = await showArkaSheet<RunningReceipt>(context, builder: (_) => _ReceiptSheet(now: now, loan: _payWay == 'bank_loan'));
    if (r != null && mounted) setState(() => _receipts.add(r));
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final rights = ref.watch(myRightsProvider).valueOrNull;
    final names = ref.watch(jobStageNamesProvider).valueOrNull ?? StageNames.fallback;
    final wide = ArkaFrame.isWide(context);
    final pad = wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16);
    Widget frame(List<Widget> children) => wide
        ? WinNarrow(title: 'Add a running job', crumb: const WinCrumb(first: 'Jobs', firstPath: '/jobs', name: 'Add a running job'), children: children)
        : ArkaPage(
            navBar: ArkaNavBar(back: 'Jobs', title: 'Add a running job', onBack: () => context.canPop() ? context.pop() : context.go('/jobs')),
            children: [const ArkaGap(6), ...children],
          );
    if (rights != null && !rights.contains('settings.edit')) {
      return frame(const [ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.lock, color: ArkaTileColor.softGray), title: 'For the CEO', subtitle: 'Adding a job that is already running needs Settings')])]);
    }
    final leads = ref.watch(openLeadsProvider);
    final q = _query;
    final digits = q.replaceAll(RegExp(r'\D'), '');
    final matches = [
      for (final l in leads.valueOrNull ?? const <OpenLead>[])
        if (q.isEmpty || l.name.toLowerCase().contains(q) || (l.area ?? '').toLowerCase().contains(q) || (digits.length >= 4 && l.phones.any((p) => p.contains(digits)))) l,
    ].take(6).toList();
    final loan = _payWay == 'bank_loan';
    return frame([
      const ArkaNote(
        icon: ArkaIcons.info,
        kind: ArkaNoteKind.blue,
        text: 'For a customer already in progress on switch-over day: the job starts at the stage it has reached, the steps before it are marked "Done before Arka", and the money already received goes in as receipts with their dates.',
        margin: EdgeInsets.fromLTRB(16, 4, 16, 0),
      ),
      const ArkaLabel('The customer'),
      if (_lead != null)
        ArkaGroup(children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.person, color: ArkaTileColor.soft),
            title: _lead!.name,
            subtitle: [if (_lead!.phones.isNotEmpty) spacedPhone(_lead!.phones.first), if (_lead!.area != null) _lead!.area!, if (_lead!.discom != null) discomShort(_lead!.discom)].join(' · '),
            trailing: ArkaButton('Change', kind: ArkaButtonKind.tint, small: true, onPressed: () => setState(() => _lead = null)),
          ),
        ])
      else ...[
        ArkaSearchField(hint: 'Name, phone or area of the open lead', controller: _search, onChanged: (v) => setState(() => _query = v.trim().toLowerCase()), margin: pad),
        const ArkaGap(10),
        ArkaGroup(children: [
          if (leads.isLoading) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.leads, color: ArkaTileColor.soft), title: 'Looking at the open leads', dense: true),
          if (leads.hasError) ArkaCell(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'The leads could not load', subtitle: JobsRepository.explain(leads.error!)),
          if (!leads.isLoading && !leads.hasError && matches.isEmpty) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.search, color: ArkaTileColor.soft), title: 'No open lead matches', dense: true),
          for (final l in matches)
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.person, color: ArkaTileColor.soft),
              title: l.name,
              subtitle: [if (l.phones.isNotEmpty) spacedPhone(l.phones.first), if (l.area != null) l.area!, if (l.discom != null) discomShort(l.discom)].join(' · '),
              chevron: true,
              dense: true,
              onTap: () => _pickLead(l),
            ),
        ]),
        const ArkaCaption('Not in the list? Add the customer as a lead first, then come back here.'),
        Padding(
          padding: pad,
          child: Align(alignment: Alignment.centerLeft, child: ArkaButton('Add a lead', icon: ArkaIcons.add, kind: ArkaButtonKind.plain, onPressed: () => context.push('/leads/new'))),
        ),
      ],
      ArkaLabel('The stage it has reached', trailing: Text(_stage == null ? '' : 'Before it: Done before Arka', style: ArkaType.label)),
      ChoiceGroup<String>(
        choices: [for (final st in names.jobStages) (st.key, '${st.position} ${st.label}', st.key == _stage && st.position > 1 ? '${st.position - 1 == 1 ? 'Stage 1 is' : 'Stages 1 to ${st.position - 1} are'} marked Done before Arka' : null)],
        value: _stage,
        onPick: (v) => setState(() => _stage = v),
      ),
      const ArkaLabel('What the Won asks'),
      ArkaChips(padding: pad, children: [
        ArkaChip('Own funds', state: !loan ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _payWay = 'own_funds')),
        ArkaChip('Bank loan', state: loan ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _payWay = 'bank_loan')),
      ]),
      const ArkaGap(),
      ArkaForm(margin: pad, children: [
        _amountField('Price', _price),
        if (loan) _amountField('The bank\'s amount', _bank),
        _amountField(loan ? 'Booking amount paid (optional)' : 'Booking amount paid', _token),
      ]),
      const ArkaLabel('The booking amount was paid by'),
      ArkaChips(padding: pad, children: [
        for (final m in const ['cash', 'upi', 'bank_transfer', 'cheque'])
          ArkaChip(wordFor(modeWords, m), state: _tokenMode == m ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _tokenMode = m)),
      ]),
      const ArkaLabel('The job'),
      ArkaChips(padding: pad, children: [
        ArkaChip('Home', state: _segment == 'residential' ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _segment = 'residential')),
        ArkaChip('Commercial', state: _segment == 'commercial' ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _segment = 'commercial')),
        ArkaChip('With the subsidy', state: _variant == 'standard' ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _variant = 'standard')),
        ArkaChip('Gives up the subsidy', state: _variant == 'give_it_up' ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _variant = 'give_it_up')),
      ]),
      ArkaLabel('Money already received', trailing: Text(_receipts.isEmpty ? '' : '${_receipts.length} · ${inr(_receipts.fold<double>(0.0, (s, r) => s + r.amount))}', style: ArkaType.label)),
      ArkaGroup(children: [
        for (final (i, r) in _receipts.indexed)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.rupee, color: ArkaTileColor.yellow),
            title: '${wordFor(receiptKindWords, r.kind)} · ${inr(r.amount)}',
            subtitle: [modeIn(r.kind == 'loan_disbursement' ? 'bank_transfer' : r.mode), 'received ${dayWords(r.receivedOn, now: now)}', if (r.reference != null && r.reference!.isNotEmpty) r.reference!].join(' · '),
            trailing: ArkaIconButton(icon: ArkaIcons.close, label: 'Remove', size: 18, onPressed: () => setState(() => _receipts.removeAt(i))),
            dense: true,
          ),
        ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.add, color: ArkaTileColor.soft),
          title: 'Add a receipt',
          titleStyle: ArkaType.titleSmall.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600),
          subtitle: 'An advance, margin money, a milestone payment or a loan disbursement, with its date',
          dense: true,
          onTap: () => _addReceipt(now),
        ),
      ]),
      const ArkaLabel('Note'),
      ArkaForm(margin: pad, children: [textField('Anything to remember (optional)', _note, hint: 'Started on paper in September')]),
      ProblemNote(_problem, margin: EdgeInsets.fromLTRB(wide ? 0 : 16, 12, wide ? 0 : 16, 0)),
      Padding(
        padding: EdgeInsets.fromLTRB(wide ? 0 : 16, 16, wide ? 0 : 16, 0),
        child: ArkaButton(_saving ? 'Saving' : 'Add the running job', icon: ArkaIcons.add, block: true, onPressed: _saving ? null : () => _save(now)),
      ),
      const ArkaGap(24),
    ]);
  }
}

/// An amount in rupees, grouped the Indian way as it is typed.
ArkaField _amountField(String label, TextEditingController controller) => ArkaField(
      label: label,
      child: Row(children: [
        Padding(padding: const EdgeInsets.only(right: 2), child: Text('₹', style: ArkaType.fieldValue)),
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: const [IndianGrouping()],
            style: ArkaType.fieldValue.copyWith(fontFeatures: ArkaType.tabular),
            cursorColor: ArkaColors.tint,
            decoration: InputDecoration(isCollapsed: true, isDense: true, border: InputBorder.none, filled: false, contentPadding: EdgeInsets.zero, hintText: '0', hintStyle: ArkaType.fieldPlaceholder),
          ),
        ),
      ]),
    );

/// One amount already received: its type, the amount, how, the day and the reference.
class _ReceiptSheet extends StatefulWidget {
  const _ReceiptSheet({required this.now, required this.loan});

  final DateTime now;
  final bool loan;

  @override
  State<_ReceiptSheet> createState() => _ReceiptSheetState();
}

class _ReceiptSheetState extends State<_ReceiptSheet> {
  late String _kind = widget.loan ? 'margin' : 'advance';
  String _mode = 'upi';
  late DateTime _on = Ist.dayOf(widget.now);
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  void _save() {
    final r = RunningReceipt(kind: _kind, amount: typedAmount(_amount) ?? 0, mode: _mode, receivedOn: _on, reference: _reference.text);
    final wrong = r.problem(Ist.dayOf(widget.now));
    if (wrong != null) return setState(() => _problem = wrong);
    Navigator.of(context).pop(r);
  }

  @override
  Widget build(BuildContext context) {
    final kinds = [for (final k in runningReceiptKinds) if (k != 'loan_disbursement' || widget.loan) k];
    final bank = _kind == 'loan_disbursement';
    return ArkaSheet(
      title: 'A receipt already received',
      subtitle: 'It goes on the job with its own date',
      children: [
        const ArkaLabel('What it was for'),
        ArkaChips(children: [
          for (final k in kinds) ArkaChip(wordFor(receiptKindWords, k), state: _kind == k ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _kind = k)),
        ]),
        const ArkaGap(),
        ArkaForm(children: [_amountField('Amount', _amount)]),
        if (!bank) ...[
          const ArkaLabel('Paid by'),
          ArkaChips(children: [
            for (final m in const ['cash', 'upi', 'bank_transfer', 'cheque', 'demand_draft'])
              ArkaChip(wordFor(modeWords, m), state: _mode == m ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _mode = m)),
          ]),
        ],
        const ArkaGap(),
        ArkaGroup(children: [
          PickCell(
            label: 'Received on',
            value: dayWords(_on, now: widget.now),
            onTap: () async {
              final d = await pickOfficeDate(context, initial: _on, last: Ist.dayOf(widget.now), now: widget.now);
              if (d != null && mounted) setState(() => _on = d);
            },
          ),
        ]),
        const ArkaGap(),
        ArkaForm(children: [textField(bank || _mode == 'upi' || _mode == 'bank_transfer' ? 'Reference (UTR)' : (_mode == 'cash' ? 'Reference (optional)' : 'Cheque or draft number'), _reference)]),
        ProblemNote(_problem),
        sheetButtons(context, save: 'Add the receipt', onSave: _save, saving: false, icon: ArkaIcons.add),
      ],
    );
  }
}
