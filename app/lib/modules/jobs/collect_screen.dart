import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/location.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import 'job_access.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';

/// Collect a payment (Module 4): what actually came in, how (cash with its receipt photo, a cheque with
/// its number, bank, date and photo, UPI or a bank transfer with the reference), a new date for any
/// balance, and the customer's account after it. Less than agreed stays due on the step; more moves on
/// to the next payment by itself. The place is saved with it on the phone.
class CollectScreen extends ConsumerWidget {
  const CollectScreen({super.key, required this.jobId, required this.stepId});

  final String jobId;
  final String stepId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(jobDetailProvider(jobId));
    return Scaffold(
      appBar: AppBar(title: const Text('Collect a payment')),
      body: detail.when(
        loading: () => const LoadingList('Opening the payment'),
        error: (e, _) => ListView(children: [
          Note(icon: Icons.wifi_off_rounded, text: 'The payment did not load. ${JobsRepository.explain(e)}', gold: true),
        ]),
        data: (d) {
          PaymentStep? step;
          for (final p in d?.payments ?? const <PaymentStep>[]) {
            if (p.id == stepId) step = p;
          }
          if (d == null || step == null) {
            return ListView(children: const [
              Note(icon: Icons.info_outline, text: 'This payment is not on your list. Only those who see the job\'s money collect it.'),
            ]);
          }
          return _CollectForm(key: ValueKey(step.id), c: JobContext.watch(ref, d), step: step);
        },
      ),
    );
  }
}

class _CollectForm extends StatefulWidget {
  const _CollectForm({super.key, required this.c, required this.step});

  final JobContext c;
  final PaymentStep step;

  @override
  State<_CollectForm> createState() => _CollectFormState();
}

class _CollectFormState extends State<_CollectForm> {
  late final TextEditingController _amount = TextEditingController(text: plainNumber(widget.step.balance));
  late String _mode = widget.step.fromBank ? 'bank_transfer' : 'cash';
  late final String _receiptName = fileFor(widget.c.job.jobNo, 'Receipt ${widget.step.label}');
  late final TextEditingController _receipt = TextEditingController(text: _receiptName);
  final _chequeNo = TextEditingController();
  final _chequeBank = TextEditingController();
  late final TextEditingController _chequePhoto = TextEditingController(text: _chequeName);
  DateTime? _chequeDate = Ist.today();
  final _reference = TextEditingController();
  final _note = TextEditingController();
  DateTime? _nextAt;
  bool _busy = false;
  String? _problem;

  String get _chequeName => fileFor(widget.c.job.jobNo, 'Cheque ${_chequeNo.text.trim()}');

  bool get _onPhone => !kIsWeb && Platform.isAndroid;

  @override
  void dispose() {
    for (final t in [_amount, _receipt, _chequeNo, _chequeBank, _chequePhoto, _reference, _note]) {
      t.dispose();
    }
    super.dispose();
  }

  double? get _typed {
    final v = double.tryParse(_amount.text.replaceAll(',', '').replaceAll('₹', '').trim());
    return v == null || v <= 0 ? null : v;
  }

  /// What is wrong before saving, in plain words; null when it can be saved.
  String? _check() {
    if (_typed == null) return 'Type the amount received.';
    switch (_mode) {
      case 'cash':
        if (_receipt.text.trim().isEmpty) return 'Cash needs the receipt photo.';
      case 'cheque':
        if (_chequeNo.text.trim().isEmpty || _chequeBank.text.trim().isEmpty || _chequeDate == null || _chequePhoto.text.trim().isEmpty) {
          return 'A cheque needs its number, the bank, the date on it and a photo.';
        }
      default:
        if (_reference.text.trim().isEmpty) return 'Type the reference number.';
    }
    final next = _nextAt;
    if (next != null && !next.isAfter(DateTime.now().toUtc())) return 'The date for the balance has passed. Pick a later one.';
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Save ${inr(amount)} ${modeIn(_mode)}?'),
        content: Text('From ${c.job.customerName}, for ${step.label.toLowerCase()}. '
            '${_mode == 'cheque' ? 'The cheque stays with you until someone takes it from you in the app.' : 'Shravan verifies it against the bank.'}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not yet')),
          FilledButton(style: compactFilled, onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final details = <String, dynamic>{
      if (_mode == 'cash') 'receipt_path': _receipt.text,
      if (_mode == 'cheque') ...{
        'cheque_no': _chequeNo.text,
        'cheque_bank': _chequeBank.text,
        'cheque_date': Ist.dateParam(_chequeDate!),
        'cheque_photo_path': _chequePhoto.text,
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
      final receipt = await c.repo.collect(step.id, amount, _mode, details, nextAt: amount < step.balance ? _nextAt : null);
      reloadJob(container, c.job.id);
      messenger.showSnackBar(SnackBar(
        content: Text('Saved${receipt == null ? '' : ', receipt $receipt'}: ${inr(amount)} ${modeIn(_mode)}.'),
      ));
      if (!mounted) return;
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/jobs/${c.job.id}');
      }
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
    final d = c.detail;
    final step = widget.step;
    final balance = step.balance;
    final typed = _typed ?? 0;
    final short = balance - typed;
    final modes = step.fromBank ? const ['bank_transfer'] : const ['cash', 'cheque', 'upi', 'bank_transfer'];
    const modeHelp = {
      'cash': 'Receipt photo; the app numbers the receipt',
      'cheque': 'Cheque number, bank, date and a photo',
      'upi': 'The UPI reference; usually the token only',
      'bank_transfer': 'The reference number, the UTR for a bank payment',
    };
    return LayoutBuilder(builder: (context, box) {
      final side = sideFor(box.maxWidth, 640);
      return ListView(padding: EdgeInsets.fromLTRB(side, 0, side, 32), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.job.customerName, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
            Text('${step.label} · job ${c.job.jobNo} · agreed ${inr(balance)}', style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
          ]),
        ),
        const SizedBox(height: 12),
        Group(children: [
          Cell(
            icon: Icons.event_outlined,
            title: step.collectAt == null ? 'No date set' : momentWords(step.collectAt),
            subtitle: step.collectAt == null
                ? 'Collect now, or set a date and time'
                : '${c.name(step.collectorId)} collects${step.promisedReason == null ? '' : ' · promised: ${step.promisedReason}'}',
            trailing: c.canSchedule(step) && !step.fromBank
                ? TextButton(
                    onPressed: () => openJobDialog(context, c.job.id, ScheduleDialog(c: c, step: step), done: 'Date saved.'),
                    child: Text(step.collectAt == null ? 'Set' : 'Change'),
                  )
                : null,
          ),
        ]),
        SectionLabel(step.fromBank ? 'How much did the bank pay?' : 'How much did they give?'),
        JobCard(children: [
          Row(children: [
            const Expanded(child: Text('Received today', style: TextStyle(fontSize: 13, color: ArkaColors.ink2))),
            Text('Agreed ${inr(balance)}', style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
          ]),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: ArkaColors.ink),
            decoration: const InputDecoration(prefixText: '₹ ', fillColor: ArkaColors.card, contentPadding: EdgeInsets.symmetric(vertical: 8)),
          ),
          if (typed > 0 && short > 0) ...[
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: ArkaColors.goldSoft, borderRadius: BorderRadius.circular(12)),
              child: Text(
                '${inr(short)} short. It stays due on this step, with a new date below if you have one. Had they given more, '
                'the extra would move to the next payment by itself.',
                style: const TextStyle(fontSize: 13, height: 1.4, color: ArkaColors.goldInk),
              ),
            ),
            PickRow(
              icon: Icons.event_outlined,
              label: 'Balance ${inr(short)}',
              value: _nextAt == null ? 'Pick the date and time for the balance (optional)' : momentWords(_nextAt),
              onTap: () async {
                final m = await pickOfficeMoment(context, initial: _nextAt);
                if (m != null && mounted) setState(() => _nextAt = m);
              },
            ),
          ],
          if (typed > balance && balance > 0)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: ArkaColors.mint, borderRadius: BorderRadius.circular(12)),
              child: Text(
                '${inr(typed - balance)} more than agreed. The extra moves to the next payment by itself.',
                style: const TextStyle(fontSize: 13, height: 1.4, color: ArkaColors.tintDark),
              ),
            ),
        ]),
        SectionLabel(step.fromBank ? 'How did the bank pay?' : 'How did they pay?'),
        Group(children: [
          for (final m in modes)
            RadioListTile<String>(
              value: m,
              groupValue: _mode,
              onChanged: (v) => setState(() => _mode = v ?? _mode),
              title: Text(wordFor(modeWords, m)),
              subtitle: Text(modeHelp[m] ?? ''),
            ),
        ]),
        SectionLabel(wordFor(modeWords, _mode)),
        JobCard(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
          if (_mode == 'cash') FileField(controller: _receipt, label: 'Receipt photo', suggestion: _receiptName),
          if (_mode == 'cheque') ...[
            Field(controller: _chequeNo, label: 'Cheque number', keyboard: TextInputType.number),
            Field(controller: _chequeBank, label: 'Bank and branch on the cheque'),
            PickRow(
              icon: Icons.event_outlined,
              label: 'Date on it',
              value: _chequeDate == null ? 'Pick the date' : dayWords(_chequeDate, relative: false),
              onTap: () async {
                final picked = await pickOfficeDate(context, initial: _chequeDate, first: Ist.today().subtract(const Duration(days: 90)));
                if (picked != null && mounted) setState(() => _chequeDate = picked);
              },
            ),
            FileField(controller: _chequePhoto, label: 'Photo of the cheque', suggestion: _chequeName),
          ],
          if (_mode == 'upi') Field(controller: _reference, label: 'UPI reference'),
          if (_mode == 'bank_transfer') Field(controller: _reference, label: step.fromBank ? 'UTR' : 'Reference number'),
          Field(controller: _note, label: 'Note (optional)'),
        ]),
        ..._account(d, step, typed),
        if (_mode == 'cheque') ...[
          const SectionLabel('Where the cheque goes next'),
          Group(children: [
            Cell(
              icon: Icons.looks_one,
              title: 'With you',
              subtitle: _onPhone ? 'Saved now, with the place from this phone' : 'Saved now',
            ),
            const Cell(icon: Icons.looks_two, title: 'At the office', subtitle: 'The office taps Received when you hand it over; the time is saved'),
            const Cell(icon: Icons.looks_3, title: 'Deposited', subtitle: 'Whoever deposits it: the bank, the date and a photo of the slip'),
            const Cell(icon: Icons.looks_4, title: 'Cleared, or bounced', subtitle: 'Shravan ticks it after checking the bank. A bounce comes back to you as a task'),
          ]),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Text(
              'You only save step 1. Each later step is one tap by the person who takes the cheque, so it is never with "someone".',
              style: TextStyle(fontSize: 12, height: 1.4, color: ArkaColors.ink3),
            ),
          ),
        ],
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Text(_problem!, style: const TextStyle(color: ArkaColors.late, fontWeight: FontWeight.w500)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: FilledButton.icon(
            onPressed: _busy || !c.canCollect(step) ? null : _save,
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check),
            label: Text(_busy ? 'Saving' : 'Save ${inr(typed)} ${modeIn(_mode)}'),
          ),
        ),
        if (!c.canCollect(step))
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Text('This payment is not yours to collect, or it is already paid.', style: TextStyle(fontSize: 13, color: ArkaColors.ink2)),
          ),
      ]);
    });
  }

  /// The customer's account after this payment, worked out the way the database counts it.
  List<Widget> _account(JobDetail d, PaymentStep step, double typed) {
    if (step.fromBank) {
      final banked = d.bankSteps.fold(0.0, (sum, p) => sum + p.amountPaid);
      return [
        const SectionLabel('The bank\'s money after this'),
        Group(children: [
          KeyValue('From the bank in all', inr(d.bankTotal)),
          KeyValue('Paid so far', inr(banked + typed), strong: true),
          KeyValue('Still to come', inr((d.bankTotal - banked - typed).clamp(0, double.infinity))),
        ]),
      ];
    }
    final steps = d.customerSteps;
    final paidBefore = d.customerPaid;
    final total = d.customerTotal;
    final after = paidInOrder([for (final p in steps) p.amountDue], paidBefore + typed);
    final lines = <Widget>[];
    var first = true;
    for (var i = 0; i < steps.length; i++) {
      final left = steps[i].amountDue - after[i];
      if (left <= 0) continue;
      final when = steps[i].id == step.id && _nextAt != null ? ', ${momentWords(_nextAt)}' : '';
      lines.add(KeyValue('${first ? 'Next' : 'Then'}: ${steps[i].label.toLowerCase()}$when', inr(left)));
      first = false;
    }
    return [
      SectionLabel(d.job.isLoan ? 'Their share after this' : 'Their account after this'),
      Group(children: [
        KeyValue(d.job.isLoan ? 'The customer\'s share' : 'Price', inr(total)),
        if (paidBefore > 0) KeyValue('Paid before', inr(paidBefore)),
        KeyValue('Today, ${wordFor(modeWords, _mode).toLowerCase()}', inr(typed)),
        KeyValue('Paid so far', inr(paidBefore + typed), strong: true),
        KeyValue('Still to pay', inr((total - paidBefore - typed).clamp(0, double.infinity))),
        ...lines,
      ]),
    ];
  }
}
