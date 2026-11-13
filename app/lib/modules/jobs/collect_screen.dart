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
import 'receipt_screen.dart';

/// Collect a payment (Module 4), as the Collect board draws it: when, how much came in (less stays
/// due on the step with a new date; more moves on by itself), how it was paid (cash with its receipt
/// photo, a cheque or draft with its number, bank, date and photo, UPI or a bank transfer with the
/// reference), the customer's account after it, where a cheque goes next, and slide to save. It is a
/// receipt for this due (receipt_record), with the photo uploaded to job-files under money/.
class CollectScreen extends ConsumerWidget {
  const CollectScreen({super.key, required this.jobId, required this.stepId});

  final String jobId;
  final String stepId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final detail = ref.watch(jobDetailProvider(jobId));
    final wide = ArkaFrame.isWide(context);
    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/jobs/$jobId');
      }
    }

    Widget shell(List<Widget> children) => wide
        ? WinNarrow(title: 'Collect a payment', crumb: const WinCrumb(first: 'Jobs', firstPath: '/jobs', name: 'Collect a payment'), children: children)
        : ArkaPage(navBar: ArkaNavBar(back: 'Job', title: 'Collect a payment', onBack: back), children: [const ArkaGap(8), ...children]);

    return detail.when(
      loading: () => shell(const [LoadingCell('Opening the payment', icon: ArkaIcons.rupee)]),
      error: (e, _) => shell([ErrorCell(title: 'The payment could not load', error: e)]),
      data: (d) {
        PaymentStep? step;
        for (final p in d?.payments ?? const <PaymentStep>[]) {
          if (p.id == stepId) step = p;
        }
        if (d == null || step == null) {
          return shell(const [
            ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Not on your list', subtitle: 'Only those who see the job\'s money collect a payment')]),
          ]);
        }
        final c = JobContext.watch(ref, d, now);
        if (c.readOnly) {
          return shell([
            ArkaGroup(children: [
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.lock, color: ArkaTileColor.softGray),
                title: 'Read only',
                subtitle: '${step.label}: ${inr(step.amountDue)}. Money is recorded by those who collect it; the Money page shows every receipt.',
              ),
            ]),
          ]);
        }
        final form = _CollectForm(key: ValueKey(step.id), c: c, step: step, onBack: back, wide: wide);
        return wide ? shell([form]) : form;
      },
    );
  }
}

class _CollectForm extends StatefulWidget {
  const _CollectForm({super.key, required this.c, required this.step, required this.onBack, required this.wide});

  final JobContext c;
  final PaymentStep step;
  final VoidCallback onBack;
  final bool wide;

  @override
  State<_CollectForm> createState() => _CollectFormState();
}

class _CollectFormState extends State<_CollectForm> {
  late final TextEditingController _amount = TextEditingController(text: groupedDigits(plainNumber(widget.step.balance)));
  late String _mode = widget.step.fromBank ? 'bank_transfer' : 'cash';
  final _receipt = MoneyPhoto();
  final _chequeNo = TextEditingController();
  final _chequeBank = TextEditingController();
  final _chequePhoto = MoneyPhoto();
  late DateTime? _chequeDate = Ist.dayOf(widget.c.now);
  final _reference = TextEditingController();
  final _note = TextEditingController();
  DateTime? _nextAt;
  bool _busy = false;
  String? _problem;

  bool get _onPhone => !kIsWeb && Platform.isAndroid;

  @override
  void dispose() {
    for (final t in [_amount, _chequeNo, _chequeBank, _reference, _note]) {
      t.dispose();
    }
    super.dispose();
  }

  double? get _typed => typedAmount(_amount);

  bool get _cheque => _mode == 'cheque' || _mode == 'demand_draft';

  /// What is wrong before saving, in plain words; null when it can be saved.
  String? _check() {
    if (_typed == null) return 'Type the amount received.';
    switch (_mode) {
      case 'cash':
        final receiptPhoto = _receipt.problem('receipt photo');
        if (receiptPhoto != null) return receiptPhoto;
      case 'cheque':
      case 'demand_draft':
        final what = _mode == 'cheque' ? 'cheque' : 'draft';
        if (_chequeNo.text.trim().isEmpty || _chequeBank.text.trim().isEmpty || _chequeDate == null) {
          return 'A $what needs its number, the bank, the date on it and a photo.';
        }
        final chequePhoto = _chequePhoto.problem('photo of the $what');
        if (chequePhoto != null) return chequePhoto;
      default:
        if (_reference.text.trim().isEmpty) return 'Type the reference number.';
    }
    final next = _nextAt;
    if (next != null && !next.isAfter(widget.c.now)) return 'The date for the balance has passed. Pick a later one.';
    return null;
  }

  Future<void> _save() async {
    if (_busy) return;
    final wrong = _check();
    if (wrong != null) {
      setState(() => _problem = wrong);
      return;
    }
    final amount = _typed!;
    final c = widget.c;
    final step = widget.step;
    // Taken before any wait: the screen may change while the phone works.
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _problem = null;
    });
    final details = <String, dynamic>{
      if (_mode == 'cash') 'receipt_path': _receipt.path,
      if (_cheque) ...{
        'cheque_no': _chequeNo.text,
        'cheque_bank': _chequeBank.text,
        'cheque_date': Ist.dateParam(_chequeDate!),
        'cheque_photo_path': _chequePhoto.path,
      },
      if (_mode == 'upi' || _mode == 'bank_transfer') 'reference': _reference.text,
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
      final made = await c.repo.recordReceipt(c.job.id, amount, _mode, kindForDue(step), payer: step.fromBank ? 'bank' : 'customer', details: details, stepId: step.id);
      // the balance left keeps its new date (payment_schedule), as payment_collect's p_next_at did
      String? dateWords;
      final next = _nextAt;
      if (amount < step.balance && next != null) {
        try {
          await c.repo.schedulePayment(step.id, next);
        } catch (e) {
          dateWords = ' The date for the balance did not save: ${JobsRepository.explain(e)}';
        }
      }
      reloadJob(container, c.job.id);
      messenger.showSnackBar(SnackBar(
        content: Text('Saved${made == null ? '' : ', receipt ${made.receiptNo}'}: ${inr(amount)} ${modeIn(_mode)}.${dateWords ?? ''}'),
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
    final c = widget.c;
    final step = widget.step;
    final now = c.now;
    final j = c.job;
    final first = firstName(j.customerName);
    final balance = step.balance;
    final typed = _typed ?? 0;
    final short = balance - typed;
    final price = j.price ?? (c.detail.customerTotal + c.detail.bankTotal);
    final percent = price > 0 ? (step.amountDue / price * 100).round() : null;
    final collectAt = step.collectAt;
    final today = collectAt != null && Ist.daysBetween(Ist.dayOf(collectAt), Ist.dayOf(now)) == 0;
    final headLine = [
      '${dueLabel(step, bankDues: c.detail.bankSteps.length)}${percent == null ? '' : ', $percent%'}',
      'job ${j.jobNoText}',
      '${today ? 'agreed for today' : 'agreed'} ${inr(balance)}',
    ].join(' · ');
    final whenTitle = collectAt == null ? 'No date set' : momentWords(collectAt, now: now);
    final whenLine = collectAt == null
        ? 'Collect now, or set a date and time'
        : [
            dayWords(Ist.of(collectAt), relative: false, now: now),
            '${c.meId == step.collectorId ? 'you collect' : '${c.name(step.collectorId)} collects'}, set from the job',
            if (step.promisedReason != null) 'promised: ${step.promisedReason}',
          ].join(' · ');
    final modes = step.fromBank ? const ['bank_transfer'] : const ['cash', 'cheque', 'demand_draft', 'upi', 'bank_transfer'];
    const modeHelp = {
      'cash': 'Receipt photo; the app numbers the receipt',
      'cheque': 'Cheque number, bank, date and a photo',
      'demand_draft': 'Draft number, bank, date and a photo',
      'upi': 'The UPI reference; usually the booking amount only',
      'bank_transfer': 'The reference number',
    };
    final can = c.canCollect(step);
    final slide = SlideToSave(
      label: 'Slide to save · ${inr(typed)} ${modeIn(_mode)}',
      onSlide: _save,
      enabled: can && _check() == null,
      busy: _busy,
    );

    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(j.customerName, style: JobType.nameWin),
          Text(headLine, style: ArkaType.sub),
        ]),
      ),
      ArkaGroup(children: [
        ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.visits, color: ArkaTileColor.soft),
          title: whenTitle,
          subtitle: whenLine,
          trailing: c.canSchedule(step) && !step.fromBank
              ? ArkaButton(collectAt == null ? 'Set' : 'Change', kind: ArkaButtonKind.plain, onPressed: () => openJobSheet(context, j.id, (_) => ScheduleSheet(c: c, step: step), done: 'Date saved.'))
              : null,
        ),
      ]),
      ArkaLabel(step.fromBank ? 'How much did the bank pay?' : 'How much did $first give?'),
      ArkaCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Received today', style: ArkaType.sub)),
            Text('Agreed ${inr(balance)}', style: ArkaType.sub),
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
          if (typed > 0 && short > 0) ...[
            ArkaNote(
              icon: ArkaIcons.info,
              kind: ArkaNoteKind.gold,
              strong: '${inr(short)} short.',
              text: 'It stays due on this step with a new date below. Had $first given more, the extra would move to the next step by itself.',
              margin: const EdgeInsets.only(top: 10),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: DateField(
                text: 'Balance ${inr(short)} · ${_nextAt == null ? 'no date yet' : momentWords(_nextAt, now: now)}',
                action: _nextAt == null ? 'Set a date' : 'Change',
                onTap: () async {
                  final m = await pickOfficeMoment(context, initial: _nextAt, now: now);
                  if (m != null && mounted) setState(() => _nextAt = m);
                },
              ),
            ),
          ],
          if (typed > balance && balance > 0)
            ArkaNote(
              icon: ArkaIcons.info,
              kind: ArkaNoteKind.mint,
              strong: '${inr(typed - balance)} more than agreed.',
              text: 'The extra moves to the next payment by itself.',
              margin: const EdgeInsets.only(top: 10),
            ),
        ]),
      ),
      ArkaLabel(step.fromBank ? 'How did the bank pay?' : 'How did $first pay?'),
      ChoiceGroup<String>(
        choices: [for (final m in modes) (m, wordFor(modeWords, m), modeHelp[m])],
        value: _mode,
        onPick: (v) => setState(() => _mode = v),
      ),
      ArkaLabel(wordFor(modeWords, _mode)),
      ArkaGroup(inset: ArkaInset.none, children: [
        if (_mode == 'cash') MoneyPhotoCell(what: 'Receipt photo', jobId: j.id, file: 'receipt', photo: _receipt, onChanged: () => setState(() {}), onProblem: (w) => setState(() => _problem = w)),
        if (_cheque) ...[
          InputCell(label: 'Number', controller: _chequeNo, hint: '004512', keyboardType: TextInputType.number, onChanged: (_) => setState(() {})),
          InputCell(label: 'Bank', controller: _chequeBank, hint: 'SBI, Dayal Bagh', onChanged: (_) => setState(() {})),
          PickCell(
            label: 'Date on it',
            value: _chequeDate == null ? 'Pick' : fullDate(_chequeDate),
            placeholder: _chequeDate == null,
            onTap: () async {
              final picked = await pickOfficeDate(context, initial: _chequeDate, first: Ist.dayOf(now).subtract(const Duration(days: 90)), now: now);
              if (picked != null && mounted) setState(() => _chequeDate = picked);
            },
          ),
          MoneyPhotoCell(
            what: _mode == 'cheque' ? 'Photo of the cheque' : 'Photo of the draft',
            jobId: j.id,
            file: _mode == 'cheque' ? 'cheque' : 'draft',
            photo: _chequePhoto,
            onChanged: () => setState(() {}),
            onProblem: (w) => setState(() => _problem = w),
          ),
        ],
        if (_mode == 'upi') InputCell(label: 'UPI reference', controller: _reference, hint: 'From the app', onChanged: (_) => setState(() {})),
        if (_mode == 'bank_transfer') InputCell(label: step.fromBank ? 'UTR' : 'Reference', controller: _reference, hint: 'The bank\'s reference', onChanged: (_) => setState(() {})),
        InputCell(label: 'Note', controller: _note, hint: 'Optional'),
      ]),
      ..._account(c, step, typed),
      if (_cheque) ...[
        ArkaLabel('Where the ${_mode == 'cheque' ? 'cheque' : 'draft'} goes next'),
        ArkaGroup(children: [
          StepCell(check: ArkaCheckState.done, title: 'With you', line: _onPhone ? 'Saved now, with the place from this phone' : 'Saved now', minHeight: 52),
          const ArkaCell(leading: NumberCircle(2), title: 'At the office', subtitle: 'Akansha or Shravan taps Received when you hand it over; time saved', minHeight: 52),
          const ArkaCell(leading: NumberCircle(3), title: 'Deposited', subtitle: 'Whoever deposits it: bank, date and a photo of the slip', minHeight: 52),
          const ArkaCell(leading: NumberCircle(4), title: 'Cleared, or bounced', subtitle: 'Shravan ticks it after checking the bank. A bounce comes back to you as a task', minHeight: 52),
        ]),
        ArkaCaption('You only save step 1. Each later step is one tap by the person who takes the cheque, so it is never with "someone". '
            '${possessive(j.customerName)} page shows paid, still to pay and the next date the same minute.'),
      ],
      if (!can) const ArkaCaption('This payment is not yours to collect, or it is already paid.'),
      ProblemNote(_problem),
      if (widget.wide) Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), child: slide),
      const ArkaGap(20),
    ];

    if (widget.wide) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    return FooterPage(
      navBar: ArkaNavBar(back: 'Job', title: 'Collect a payment', onBack: widget.onBack),
      footer: JobFooter(child: slide),
      children: [const ArkaGap(8), ...children],
    );
  }

  /// The customer's account after this payment, worked out the way the database counts it.
  List<Widget> _account(JobContext c, PaymentStep step, double typed) {
    final d = c.detail;
    final now = c.now;
    final first = firstName(c.job.customerName);
    if (step.fromBank) {
      final banked = d.bankSteps.fold(0.0, (sum, p) => sum + p.amountPaid);
      return [
        const ArkaLabel('The bank\'s money after this'),
        ArkaGroup(inset: ArkaInset.none, children: [
          AccountRow(label: 'From the bank in all', amount: inr(d.bankTotal)),
          AccountRow(label: 'Paid so far', amount: inr(banked + typed), strong: true),
          AccountRow(label: 'Still to come', amount: inr((d.bankTotal - banked - typed).clamp(0, double.infinity))),
        ]),
      ];
    }
    final steps = d.customerSteps;
    final paidBefore = d.customerPaid;
    final total = d.customerTotal;
    final after = paidInOrder([for (final p in steps) p.amountDue], paidBefore + typed);
    final rows = <Widget>[
      AccountRow(label: c.job.isLoan ? '${possessive(c.job.customerName)} share' : 'Price', amount: inr(total)),
      for (final col in standingCustomerMoney(d.collections).reversed)
        if (!col.isRefund)
          AccountRow(
            label: '${col.hasStep ? _stepLabel(d, col.stepId) : receiptKindLabel(col, d.payments)}, ${momentShort(col.collectedAt, now: now)}, ${wordFor(modeWords, col.mode)}',
            amount: inr(col.amount),
          ),
      AccountRow(label: 'Today, ${wordFor(modeWords, _mode).toLowerCase()}', amount: inr(typed)),
      AccountRow(label: 'Paid so far', amount: inr(paidBefore + typed), strong: true),
      AccountRow(label: 'Still to pay', amount: inr((total - paidBefore - typed).clamp(0, double.infinity)), strong: true),
    ];
    var isNext = true;
    for (var i = 0; i < steps.length; i++) {
      final left = steps[i].amountDue - after[i];
      if (left <= 0) continue;
      final when = steps[i].id == step.id && _nextAt != null ? ', ${momentDay(_nextAt, now: now)}' : '';
      rows.add(AccountRow(label: '${isNext ? 'Next' : 'Then'}: ${steps[i].label.toLowerCase()}$when', amount: inr(left), color: isNext ? ArkaColors.cust : null));
      isNext = false;
    }
    return [
      ArkaLabel('${possessive(first)} account after this'),
      ArkaGroup(inset: ArkaInset.none, children: rows),
    ];
  }

  static String _stepLabel(JobDetail d, String stepId) {
    for (final p in d.payments) {
      if (p.id == stepId) return dueLabel(p, bankDues: d.bankSteps.length);
    }
    return 'Paid';
  }
}
