import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// Collect a payment (Module 4), as the Collect board draws it: when, how much came in (less stays
/// due on the step with a new date; more moves on by itself), how it was paid (cash with its receipt
/// photo, a cheque with its number, bank, date and photo, UPI or a bank transfer with the
/// reference), the customer's account after it, where a cheque goes next, and slide to save.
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
        final form = _CollectForm(key: ValueKey(step.id), c: JobContext.watch(ref, d, now), step: step, onBack: back, wide: wide);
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
  late final TextEditingController _amount = TextEditingController(text: _grouped(plainNumber(widget.step.balance)));
  late String _mode = widget.step.fromBank ? 'bank_transfer' : 'cash';
  String? _receipt;
  final _chequeNo = TextEditingController();
  final _chequeBank = TextEditingController();
  String? _chequePhoto;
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

  double? get _typed {
    final v = double.tryParse(_amount.text.replaceAll(',', '').replaceAll('₹', '').trim());
    return v == null || v <= 0 ? null : v;
  }

  /// What is wrong before saving, in plain words; null when it can be saved.
  String? _check() {
    if (_typed == null) return 'Type the amount received.';
    switch (_mode) {
      case 'cash':
        if (_receipt == null) return 'Cash needs the receipt photo.';
      case 'cheque':
        if (_chequeNo.text.trim().isEmpty || _chequeBank.text.trim().isEmpty || _chequeDate == null || _chequePhoto == null) {
          return 'A cheque needs its number, the bank, the date on it and a photo.';
        }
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
      if (_mode == 'cash') 'receipt_path': _receipt,
      if (_mode == 'cheque') ...{
        'cheque_no': _chequeNo.text,
        'cheque_bank': _chequeBank.text,
        'cheque_date': Ist.dateParam(_chequeDate!),
        'cheque_photo_path': _chequePhoto,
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
      messenger.showSnackBar(SnackBar(content: Text('Saved${receipt == null ? '' : ', receipt $receipt'}: ${inr(amount)} ${modeIn(_mode)}.')));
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

  Future<void> _pickFile(String what, String suggested, ValueChanged<String> onPick) async {
    final name = await showArkaSheet<String>(context, builder: (sheet) => _FileSheet(what: what, suggested: suggested));
    if (name != null && mounted) setState(() => onPick(name));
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
      '${step.label}${percent == null ? '' : ', $percent%'}',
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
    final modes = step.fromBank ? const ['bank_transfer'] : const ['cash', 'cheque', 'upi', 'bank_transfer'];
    const modeHelp = {
      'cash': 'Receipt photo; the app numbers the receipt',
      'cheque': 'Cheque number, bank, date and a photo',
      'upi': 'The UPI reference; usually the token only',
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
              inputFormatters: [const _IndianGrouping()],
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
        if (_mode == 'cash')
          _photoCell('Receipt photo', _receipt, () => _pickFile('Receipt photo', fileFor(j.jobNo, 'Receipt ${step.label}'), (v) => _receipt = v)),
        if (_mode == 'cheque') ...[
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
          _photoCell('Photo of the cheque', _chequePhoto, () => _pickFile('Photo of the cheque', fileFor(j.jobNo, 'Cheque ${_chequeNo.text.trim()}'), (v) => _chequePhoto = v)),
        ],
        if (_mode == 'upi') InputCell(label: 'UPI reference', controller: _reference, hint: 'From the app', onChanged: (_) => setState(() {})),
        if (_mode == 'bank_transfer') InputCell(label: step.fromBank ? 'UTR' : 'Reference', controller: _reference, hint: 'The bank\'s reference', onChanged: (_) => setState(() {})),
        InputCell(label: 'Note', controller: _note, hint: 'Optional'),
      ]),
      ..._account(c, step, typed),
      if (_mode == 'cheque') ...[
        const ArkaLabel('Where the cheque goes next'),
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

  Widget _photoCell(String what, String? path, VoidCallback onPick) {
    return ArkaCell(
      leading: ArkaTile(icon: ArkaIcons.gallery, color: path == null ? ArkaTileColor.gray : ArkaTileColor.green),
      title: what,
      titleStyle: ArkaType.titleSmall,
      subtitle: path == null ? 'Needed before you can save' : 'Added ${clockWords(widget.c.now)} · ${path.split('/').last}',
      trailing: ArkaButton(path == null ? 'Add' : 'Retake', kind: ArkaButtonKind.tint, small: true, onPressed: onPick),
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
      for (final col in d.collections.reversed)
        if (col.payer == 'customer' && col.state != 'bounced')
          AccountRow(label: '${_stepLabel(d, col.stepId)}, ${momentShort(col.collectedAt, now: now)}, ${wordFor(modeWords, col.mode)}', amount: inr(col.amount)),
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
      if (p.id == stepId) return p.label;
    }
    return 'Paid';
  }
}

/// "50000" as "50,000", with Indian grouping, while the amount is typed.
String _grouped(String digits) {
  var clean = digits.replaceAll(RegExp(r'[^0-9]'), '');
  if (clean.isEmpty) return '';
  if (clean.length > 12) clean = clean.substring(0, 12);
  return inr(int.parse(clean)).substring(1);
}

/// Keeps the typed amount grouped the Indian way (1,20,000) as it is typed; whole rupees only.
class _IndianGrouping extends TextInputFormatter {
  const _IndianGrouping();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = _grouped(newValue.text);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

/// Types the file's name for a photo, until the in-app camera and the Drive upload arrive.
class _FileSheet extends StatefulWidget {
  const _FileSheet({required this.what, required this.suggested});

  final String what;
  final String suggested;

  @override
  State<_FileSheet> createState() => _FileSheetState();
}

class _FileSheetState extends State<_FileSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.suggested);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: widget.what,
      subtitle: 'The in-app camera comes with the Drive upload',
      children: [
        const ArkaGap(14),
        ArkaForm(children: [fileField('File name in the job\'s Drive folder', _name)]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: ArkaActions(children: [
            ArkaButton('Use this name', block: true, onPressed: () => Navigator.of(context).pop(_name.text.trim().isEmpty ? null : _name.text.trim())),
            ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ],
    );
  }
}
