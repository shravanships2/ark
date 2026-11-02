import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/location.dart';
import '../../core/ui/arka_ui.dart';
import 'job_access.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'money_entry.dart';
import 'money_ledger.dart';
import 'money_sheets.dart';

/// Record a receipt (note 13): any amount received, with what it is for first (Booking amount,
/// Advance, Margin money, Loan disbursement, Milestone payment, Variation), who paid, the due it is for
/// (else the oldest open dues take it), how much, how it was paid (cash with its receipt photo, a
/// cheque or draft with its number, bank, date and photo, UPI or a bank transfer with the reference;
/// the bank pays by transfer only), where it goes, and slide to save. receipt_record does it.
class ReceiptScreen extends ConsumerWidget {
  const ReceiptScreen({super.key, required this.jobId, this.stepId, this.kind});

  final String jobId;

  /// The due to start on, and the type, when opened from one.
  final String? stepId;
  final String? kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final detail = ref.watch(jobDetailProvider(jobId));
    final wide = ArkaFrame.isWide(context);
    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/jobs/$jobId/money');
      }
    }

    Widget shell(List<Widget> children) => wide
        ? WinNarrow(title: 'Record a receipt', crumb: const WinCrumb(first: 'Jobs', firstPath: '/jobs', name: 'Record a receipt'), children: children)
        : ArkaPage(navBar: ArkaNavBar(back: 'Money', title: 'Record a receipt', onBack: back), children: [const ArkaGap(8), ...children]);

    return detail.when(
      loading: () => shell(const [LoadingCell('Opening the money', icon: ArkaIcons.rupee)]),
      error: (e, _) => shell([ErrorCell(title: 'The money could not load', error: e)]),
      data: (d) {
        final c = d == null ? null : JobContext.watch(ref, d, now);
        if (d == null || c == null || !c.seesMoney || !c.canRecordReceipt) {
          return shell(const [
            ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Not yours to record', subtitle: 'Receipts are recorded by those who collect the job\'s money')]),
          ]);
        }
        final form = _ReceiptForm(key: ValueKey(d.job.id), c: c, stepId: stepId, kind: kind, onBack: back, wide: wide);
        return wide ? shell([form]) : form;
      },
    );
  }
}

/// The help line under each type.
const _kindHelp = {
  'booking': 'The amount taken at booking',
  'advance': 'Money ahead of a due: it clears the oldest dues in order',
  'margin': 'The customer\'s share above the loan',
  'loan_disbursement': 'The bank\'s payment of the loan, by transfer',
  'milestone': 'A due of the plan: at booking, before dispatch, after installation',
  'variation': 'Extra work the customer agreed to',
};

const _modeHelp = {
  'cash': 'Receipt photo; the app numbers the receipt',
  'cheque': 'Cheque number, bank, date and a photo',
  'demand_draft': 'Draft number, bank, date and a photo',
  'upi': 'The UPI reference',
  'bank_transfer': 'The reference number (UTR)',
};

class _ReceiptForm extends StatefulWidget {
  const _ReceiptForm({super.key, required this.c, required this.onBack, required this.wide, this.stepId, this.kind});

  final JobContext c;
  final String? stepId;
  final String? kind;
  final VoidCallback onBack;
  final bool wide;

  @override
  State<_ReceiptForm> createState() => _ReceiptFormState();
}

class _ReceiptFormState extends State<_ReceiptForm> {
  late String _kind;
  String _payer = 'customer';
  String? _due;
  String _mode = 'cash';
  final _amount = TextEditingController();
  final _payerName = TextEditingController();
  final _chequeNo = TextEditingController();
  final _chequeBank = TextEditingController();
  late DateTime? _chequeDate = Ist.dayOf(widget.c.now);
  final _reference = TextEditingController();
  final _note = TextEditingController();
  final _receipt = MoneyPhoto();
  final _cheque = MoneyPhoto();
  bool _busy = false;
  String? _problem;

  JobContext get c => widget.c;
  List<PaymentStep> get _dues => [...c.detail.payments]..sort((a, b) => a.position.compareTo(b.position));
  bool get _onPhone => !kIsWeb && Platform.isAndroid;

  @override
  void initState() {
    super.initState();
    PaymentStep? start;
    for (final p in _dues) {
      if (p.id == widget.stepId) start = p;
    }
    _kind = widget.kind ?? (start == null ? (_kinds.contains('milestone') ? 'milestone' : _kinds.first) : kindForDue(start));
    if (!_kinds.contains(_kind)) _kind = _kinds.first;
    _pickKind(_kind, due: start?.id);
  }

  @override
  void dispose() {
    for (final t in [_amount, _payerName, _chequeNo, _chequeBank, _reference, _note]) {
      t.dispose();
    }
    super.dispose();
  }

  /// The types on this job: margin money and the loan only on loan jobs (the bank's money for those who
  /// record it), a variation only when one is planned.
  List<String> get _kinds => [
        for (final k in receiptKinds)
          if ((k != 'margin' || c.job.isLoan) &&
              (k != 'loan_disbursement' || (c.job.isLoan && c.canRecordBank)) &&
              (k != 'variation' || c.detail.payments.any((p) => p.kind == 'variation')))
            k,
      ];

  /// The due a type goes to first, when it has one.
  String? _dueFor(String kind) {
    PaymentStep? first(bool Function(PaymentStep p) test) {
      for (final p in _dues) {
        if (!p.paidInFull && test(p)) return p;
      }
      return null;
    }

    return switch (kind) {
      'booking' => first((p) => p.kind == 'token' || p.kind == 'booking')?.id,
      'margin' => first((p) => p.kind == 'balance')?.id,
      'loan_disbursement' => first((p) => p.fromBank)?.id,
      'variation' => first((p) => p.kind == 'variation')?.id,
      'milestone' => (first((p) => !p.fromBank && p.isDue) ?? first((p) => !p.fromBank))?.id,
      _ => null,
    };
  }

  PaymentStep? _step(String? id) {
    for (final p in _dues) {
      if (p.id == id) return p;
    }
    return null;
  }

  void _pickKind(String kind, {String? due}) {
    _kind = kind;
    if (kind == 'loan_disbursement') {
      _payer = 'bank';
    } else if (_payer == 'bank') {
      _payer = 'customer';
    }
    if (_payer == 'bank') _mode = 'bank_transfer';
    _due = due ?? _dueFor(kind);
    final step = _step(_due);
    _amount.text = step == null || step.balance <= 0 ? '' : groupedDigits(plainNumber(step.balance.floorToDouble()));
  }

  double? get _typed => typedAmount(_amount);

  String? _check() {
    if (_typed == null) return 'Type the amount received.';
    if (_payer == 'other' && _payerName.text.trim().isEmpty) return 'Type who paid.';
    switch (_mode) {
      case 'cash':
        return _receipt.problem('receipt photo');
      case 'cheque':
      case 'demand_draft':
        final what = _mode == 'cheque' ? 'cheque' : 'draft';
        if (_chequeNo.text.trim().isEmpty || _chequeBank.text.trim().isEmpty || _chequeDate == null) return 'A $what needs its number, the bank and the date on it.';
        return _cheque.problem('photo of the $what');
      default:
        if (_reference.text.trim().isEmpty) return 'Type the reference number.';
    }
    return null;
  }

  /// The receipt as it will be, for the lines that say where it goes.
  Collection _preview(double amount) => Collection(
        id: '_new',
        receiptNo: 0,
        jobId: c.job.id,
        stepId: _due ?? '',
        payer: _payer,
        amount: amount,
        mode: _mode,
        state: _mode == 'cheque' || _mode == 'demand_draft' ? 'with_executive' : 'collected',
        stateAt: c.now,
        collectedBy: c.meId ?? '',
        collectedAt: c.now,
        kind: _kind,
      );

  Future<void> _save() async {
    if (_busy) return;
    final wrong = _check();
    if (wrong != null) {
      setState(() => _problem = wrong);
      return;
    }
    final amount = _typed!;
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _problem = null;
    });
    final cheque = _mode == 'cheque' || _mode == 'demand_draft';
    final details = <String, dynamic>{
      if (_mode == 'cash') 'receipt_path': _receipt.path,
      if (cheque) ...{
        'cheque_no': _chequeNo.text,
        'cheque_bank': _chequeBank.text,
        'cheque_date': Ist.dateParam(_chequeDate!),
        'cheque_photo_path': _cheque.path,
      },
      if (_mode == 'upi' || _mode == 'bank_transfer') 'reference': _reference.text,
      if (_payer == 'other') 'payer_name': _payerName.text,
      'note': _note.text,
    };
    if (_onPhone) {
      try {
        final here = await currentPosition().timeout(const Duration(seconds: 12));
        details['lat'] = here.latitude;
        details['lng'] = here.longitude;
      } catch (_) {
        // saved without the place: location off, refused or slow
      }
    }
    try {
      final made = await c.repo.recordReceipt(c.job.id, amount, _mode, _kind, payer: _payer, details: details, stepId: _due);
      reloadJob(container, c.job.id);
      messenger.showSnackBar(SnackBar(
        content: Text('Saved${made == null ? '' : ', receipt ${made.receiptNo}'}: ${inr(amount)} ${modeIn(_mode)}.'),
        action: made == null ? null : SnackBarAction(label: 'Receipt PDF', onPressed: () => shareReceiptPdfOn(messenger, container, c, made, also: [made])),
      ));
      if (!mounted) return;
      widget.onBack();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = JobsRepository.explain(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final j = c.job;
    final first = firstName(j.customerName);
    final dues = _dues;
    final typed = _typed ?? 0;
    final step = _step(_due);
    final bank = _payer == 'bank';
    final sideDues = [for (final p in dues) if (p.fromBank == bank && !p.paidInFull) p];
    final modes = bank ? const ['bank_transfer'] : const ['cash', 'cheque', 'demand_draft', 'upi', 'bank_transfer'];
    final cheque = _mode == 'cheque' || _mode == 'demand_draft';
    final money = c.detail.money;
    final headLine = [
      'job ${j.jobNoText}',
      if (money != null && money.dueNow > 0) 'due now ${inr(money.dueNow)}' else if (money != null) 'nothing due now',
    ].join(' · ');
    final ledger = Ledger.of(dues, [...c.detail.collections, if (typed > 0) _preview(typed)]);
    final goes = typed > 0 ? allocationWords(ledger.of(_preview(typed)), dues) : '';
    final slide = SlideToSave(label: 'Slide to save · ${inr(typed)} ${modeIn(_mode)}', onSlide: _save, enabled: _check() == null, busy: _busy);

    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(j.customerName, style: JobType.nameWin),
          Text(headLine, style: ArkaType.sub),
        ]),
      ),
      const ArkaLabel('What is it for?'),
      ChoiceGroup<String>(
        choices: [for (final k in _kinds) (k, wordFor(receiptKindWords, k), _kindHelp[k])],
        value: _kind,
        onPick: (v) => setState(() => _pickKind(v)),
      ),
      if (_kind != 'loan_disbursement') ...[
        const ArkaLabel('Who paid?'),
        ArkaChips(children: [
          ArkaChip(first, state: _payer == 'customer' ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _payer = 'customer')),
          ArkaChip('Someone else', state: _payer == 'other' ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _payer = 'other')),
        ]),
        if (_payer == 'other') ...[const ArkaGap(), ArkaForm(children: [textField('Who paid', _payerName, hint: 'His son, Rahul Bansal', onChanged: (_) => setState(() {}))])],
      ],
      ArkaLabel(bank ? 'Which disbursement?' : 'For which due?'),
      ArkaChips(children: [
        for (final p in sideDues)
          ArkaChip('${dueLabel(p, bankDues: dues.where((x) => x.fromBank).length)} ${inr(p.balance)}',
              state: _due == p.id ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _due = p.id)),
        if (!bank) ArkaChip('Oldest dues first', state: _due == null ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _due = null)),
      ]),
      ArkaLabel(bank ? 'How much did ${c.bank ?? 'the bank'} pay?' : 'How much came in?'),
      ArkaCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Received today', style: ArkaType.sub)),
            if (step != null) Text('${dueLabel(step, bankDues: dues.where((x) => x.fromBank).length)} ${inr(step.balance)} left', style: ArkaType.sub),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [IndianGrouping()],
              onChanged: (_) => setState(() {}),
              style: JobType.amount,
              cursorColor: ArkaColors.tint,
              decoration: InputDecoration(
                isCollapsed: true,
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.zero,
                prefixText: '₹',
                prefixStyle: JobType.amount,
                hintText: '0',
                hintStyle: JobType.amount.copyWith(color: ArkaColors.placeholder),
              ),
            ),
          ),
          if (goes.isNotEmpty) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.mint, text: goes, margin: const EdgeInsets.only(top: 10)),
        ]),
      ),
      ArkaLabel(bank ? 'How did the bank pay?' : 'How was it paid?'),
      ChoiceGroup<String>(choices: [for (final m in modes) (m, wordFor(modeWords, m), _modeHelp[m])], value: _mode, onPick: (v) => setState(() => _mode = v)),
      ArkaLabel(wordFor(modeWords, _mode)),
      ArkaGroup(inset: ArkaInset.none, children: [
        if (_mode == 'cash') MoneyPhotoCell(what: 'Receipt photo', jobId: j.id, file: 'receipt', photo: _receipt, onChanged: () => setState(() {}), onProblem: (w) => setState(() => _problem = w)),
        if (cheque) ...[
          InputCell(label: 'Number', controller: _chequeNo, hint: '004512', keyboardType: TextInputType.number, onChanged: (_) => setState(() {})),
          InputCell(label: 'Bank', controller: _chequeBank, hint: 'SBI, Dayal Bagh', onChanged: (_) => setState(() {})),
          PickCell(
            label: 'Date on it',
            value: _chequeDate == null ? 'Pick' : fullDate(_chequeDate),
            placeholder: _chequeDate == null,
            onTap: () async {
              final picked = await pickOfficeDate(context, initial: _chequeDate, first: Ist.dayOf(c.now).subtract(const Duration(days: 90)), now: c.now);
              if (picked != null && mounted) setState(() => _chequeDate = picked);
            },
          ),
          MoneyPhotoCell(
            what: _mode == 'cheque' ? 'Photo of the cheque' : 'Photo of the draft',
            jobId: j.id,
            file: _mode == 'cheque' ? 'cheque' : 'draft',
            photo: _cheque,
            onChanged: () => setState(() {}),
            onProblem: (w) => setState(() => _problem = w),
          ),
        ],
        if (_mode == 'upi') InputCell(label: 'UPI reference', controller: _reference, hint: 'From the app', onChanged: (_) => setState(() {})),
        if (_mode == 'bank_transfer') InputCell(label: bank ? 'UTR' : 'Reference', controller: _reference, hint: 'The bank\'s reference', onChanged: (_) => setState(() {})),
        InputCell(label: 'Note', controller: _note, hint: 'Optional'),
      ]),
      if (cheque) const ArkaCaption('It counts once it clears. You save it with you; the office taps Received, then Deposited, then Cleared or Bounced.'),
      ProblemNote(_problem),
      if (widget.wide) Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), child: slide),
      const ArkaGap(20),
    ];

    if (widget.wide) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    return FooterPage(
      navBar: ArkaNavBar(back: 'Money', title: 'Record a receipt', onBack: widget.onBack),
      footer: JobFooter(child: slide),
      children: [const ArkaGap(8), ...children],
    );
  }
}

/// The receipt type of a due: what a payment for it is.
String kindForDue(PaymentStep p) => switch (p.kind) {
      'token' || 'booking' => 'booking',
      'balance' => 'margin',
      'bank_first' || 'bank_last' => 'loan_disbursement',
      'variation' => 'variation',
      _ => 'milestone',
    };
