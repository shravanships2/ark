import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import 'job_access.dart';
import 'job_sections.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'jobs_words.dart';
import 'money_ledger.dart';

/// The owner's cancel page, as the CancelJob board draws it: who flagged it and why, the reason to
/// keep or change, the money and the refund decision, what happens when the job is cancelled, and
/// the two buttons. The job is never deleted; it closes with the reason.
class CancelScreen extends ConsumerWidget {
  const CancelScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final detail = ref.watch(jobDetailProvider(id));
    final wide = ArkaFrame.isWide(context);
    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/jobs/$id');
      }
    }

    Widget shell(List<Widget> children, {String? name}) => wide
        ? WinNarrow(title: 'Cancel', sub: name, crumb: WinCrumb(first: 'Jobs', firstPath: '/jobs', name: name ?? 'Job'), children: children)
        : ArkaPage(navBar: ArkaNavBar(back: 'Job', title: 'Cancel', onBack: back), children: [const ArkaGap(8), ...children]);

    return detail.when(
      loading: () => shell(const [LoadingCell('Opening the job')]),
      error: (e, _) => shell([ErrorCell(title: 'The job could not load', error: e)]),
      data: (d) {
        if (d == null) return shell(const [ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Not on your list')])]);
        final c = JobContext.watch(ref, d, now);
        return _CancelBody(key: ValueKey(d.job.id), c: c, wide: wide, onBack: back);
      },
    );
  }
}

class _CancelBody extends StatefulWidget {
  const _CancelBody({super.key, required this.c, required this.wide, required this.onBack});

  final JobContext c;
  final bool wide;
  final VoidCallback onBack;

  @override
  State<_CancelBody> createState() => _CancelBodyState();
}

class _CancelBodyState extends State<_CancelBody> {
  static const _typeIt = 'Type it in';
  late String? _reason = widget.c.detail.askedCancel?.reason;
  final _typed = TextEditingController();
  String _refund = 'all';
  final _amount = TextEditingController();
  final _how = TextEditingController();
  DateTime? _by;
  final _note = TextEditingController();
  bool _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    final asked = widget.c.detail.askedCancel?.reason;
    if (asked != null && !cancelReasons.contains(asked)) {
      _reason = _typeIt;
      _typed.text = asked;
    }
    _by = Ist.dayOf(widget.c.now).add(const Duration(days: 3));
  }

  @override
  void dispose() {
    for (final t in [_typed, _amount, _how, _note]) {
      t.dispose();
    }
    super.dispose();
  }

  /// What the customer paid, for the refund: every receipt on the customer's side that did not bounce
  /// and was not reversed, less any credit already paid back.
  double get _paid => customerNet(widget.c.detail.collections);

  String? get _reasonWords => _reason == _typeIt ? (_typed.text.trim().isEmpty ? null : _typed.text.trim()) : _reason;

  Future<void> _decide(bool cancel) async {
    if (_busy) return;
    final c = widget.c;
    double amount = 0;
    if (cancel) {
      if (_refund == 'all') {
        amount = _paid;
      } else if (_refund == 'other') {
        final typed = double.tryParse(_amount.text.trim().replaceAll(',', ''));
        if (typed == null || typed < 0) {
          setState(() => _problem = 'Type the refund in rupees, for example 3750.');
          return;
        }
        amount = typed;
      }
      if (amount > _paid) {
        setState(() => _problem = 'The refund is more than the customer paid (${inr(_paid)}).');
        return;
      }
      if (amount > 0 && _how.text.trim().isEmpty) {
        setState(() => _problem = 'Say how the refund goes back, for example UPI to the customer\'s number.');
        return;
      }
    }
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _problem = null;
    });
    final reason = _reasonWords;
    final note = [
      if (reason != null && reason != c.detail.askedCancel?.reason) 'Reason: $reason.',
      if (cancel && amount > 0 && _by != null) 'Refund by ${dayWords(_by, now: c.now)}.',
      if (_note.text.trim().isNotEmpty) _note.text.trim(),
    ].join(' ');
    try {
      await c.repo.decideCancel(c.job.id, cancel: cancel, refundAmount: cancel ? amount : null, refundHow: cancel && amount > 0 ? _how.text : null, note: note);
      reloadJob(container, c.job.id);
      messenger.showSnackBar(SnackBar(content: Text(cancel ? 'Cancelled. ${amount > 0 ? 'The refund of ${inr(amount)} shows on Money until it is marked paid.' : 'No refund to pay.'}' : 'The job goes on.')));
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
    final j = c.job;
    final asked = c.detail.askedCancel;
    final paid = _paid;
    final now = c.now;
    final first = firstName(j.customerName);
    final flaggedBy = asked == null ? null : c.name(asked.askedBy);
    final askedNote = asked?.note;
    final line = '${j.jobNoText} · ${j.systemWords} · ${discomShort(j.discom)} · ${j.isLoan ? 'bank loan' : 'own funds'} · booked ${momentShort(j.bookedAt, now: now)} by ${c.name(j.bookedBy)}';
    final canDecide = c.canDecideCancel;

    final reasons = [...cancelReasons, _typeIt];
    final refunds = <(String, String)>[
      ('all', 'Refund all of it, ${inr(paid)}'),
      ('none', paid > 0 ? 'Keep the booking amount' : 'Nothing to refund'),
      ('other', 'Another amount'),
    ];
    final happens = _happens(c);

    final noteWidget = ArkaNote(
      icon: ArkaIcons.warning,
      kind: ArkaNoteKind.red,
      strong: flaggedBy == null ? 'Nobody has flagged this job.' : '$flaggedBy flagged Customer wants to cancel',
      text: asked == null
          ? 'Cancelling it here is your decision as the owner; the reason stays on the job.'
          : '${dayLower(Ist.of(asked.askedAt), now)} at ${clockWords(asked.askedAt)}. Only the owner can cancel a booked job and decide the refund; staff can only flag it.',
      margin: widget.wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
    );

    if (widget.wide) {
      return ArkaWinPage(children: [
        WinCrumb(first: 'Jobs', firstPath: '/jobs', name: j.customerName),
        ArkaWinCard(children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(j.customerName, style: JobType.nameWin),
                Text(line, style: ArkaType.small),
              ]),
            ),
            const SizedBox(width: 16),
            if (j.cancelAsked) const ArkaTag('Cancel asked', status: ArkaStatus.late),
          ]),
          const SizedBox(height: 16),
          ArkaStepperWide(steps: [
            for (final st in c.names.jobStages)
              ArkaStep(icon: stageIcon(st.position, size: 20), state: stageState(c, st.position, health: JobHealth.onTrack), label: '${st.position} ${st.label}'),
          ]),
        ]),
        noteWidget,
        ArkaWinColumns(children: [
          ArkaWinCard(
            title: 'Why',
            trailing: Text(flaggedBy == null ? 'Pick the reason' : 'Picked by $flaggedBy; change it if you like', style: ArkaType.small),
            children: [
              ArkaRows(children: [for (final r in reasons) _winChoice(r, r == _reason, () => setState(() => _reason = r))]),
              if (_reason == _typeIt) Padding(padding: const EdgeInsets.only(top: 10), child: ArkaForm(margin: EdgeInsets.zero, children: [textField('The reason', _typed, onChanged: (_) => setState(() {}))])),
              if (askedNote != null)
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                  decoration: BoxDecoration(color: ArkaColors.bg, borderRadius: BorderRadius.circular(10)),
                  child: Text('"$askedNote" ${flaggedBy ?? ''}', style: ArkaType.caption.copyWith(color: ArkaColors.ink)),
                ),
            ],
          ),
          ArkaWinCard(
            title: 'Money',
            trailing: Text('Price ${inr(j.price ?? (c.detail.customerTotal + c.detail.bankTotal))}', style: ArkaType.small),
            children: [
              ArkaRows(children: [
                for (final col in standingCustomerMoney(c.detail.collections).reversed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(children: [
                      Expanded(child: Text(_paidLine(c, col, first, now), style: JobType.win14)),
                      Text(ledgerAmount(col), style: JobType.win14Bold.copyWith(fontFeatures: ArkaType.tabular)),
                    ]),
                  ),
                if (paid == 0) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text('Nothing paid by $first yet', style: JobType.win14)),
              ]),
              Padding(padding: const EdgeInsets.fromLTRB(0, 14, 0, 2), child: Text('Your refund decision', style: ArkaType.winCardTitle)),
              ArkaRows(children: [for (final r in refunds) _winChoice(r.$2, r.$1 == _refund, () => setState(() => _refund = r.$1))]),
              if (_refund == 'other') Padding(padding: const EdgeInsets.only(top: 10), child: ArkaForm(margin: EdgeInsets.zero, children: [textField('Refund in rupees', _amount, keyboard: TextInputType.number)])),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(children: [
                  Expanded(child: _InlineInput(label: 'How', controller: _how, hint: 'UPI to $possessiveHis number')),
                  const SizedBox(width: 10),
                  Expanded(child: _InlineDate(label: 'By', value: _by == null ? '' : dayWords(_by, now: now), onTap: _pickBy)),
                ]),
              ),
              Padding(padding: const EdgeInsets.only(top: 8), child: Text('A refund still to pay shows on Money until it is marked paid, with the date and how it went.', style: ArkaType.tiny)),
            ],
          ),
        ]),
        ArkaWinCard(
          title: 'What happens when you cancel',
          trailing: Text('The job is never deleted; it closes with the reason', style: ArkaType.small),
          children: [
            LayoutBuilder(builder: (context, box) {
              final two = box.maxWidth >= 700;
              final cells = [for (final h in happens) _WinHappens(h)];
              if (!two) return ArkaRows(children: cells);
              final left = [for (var i = 0; i < cells.length; i += 2) cells[i]];
              final right = [for (var i = 1; i < cells.length; i += 2) cells[i]];
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: ArkaRows(children: left)),
                const SizedBox(width: 24),
                Expanded(child: ArkaRows(children: right)),
              ]);
            }),
          ],
        ),
        ProblemNote(_problem, margin: EdgeInsets.zero),
        if (!c.readOnly)
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            ArkaButton('Keep the job', kind: ArkaButtonKind.gray, small: true, onPressed: canDecide && !_busy ? () => _decide(false) : null),
            const SizedBox(width: 12),
            RedButton(_busy ? 'Saving' : 'Cancel the job and save the refund', onPressed: canDecide && !_busy ? () => _decide(true) : null),
          ]),
        if (!canDecide) Text(c.readOnly ? 'Read only: the owner decides a cancel.' : (j.cancelAsked ? 'Only the owner decides a cancel.' : 'Nobody has asked to cancel this job; flag it from the job page first.'), style: ArkaType.tiny),
      ]);
    }

    return ArkaPage(
      navBar: ArkaNavBar(back: 'Job', title: 'Cancel', onBack: widget.onBack),
      children: [
        JobHeader(name: j.customerName, lines: [line], photo: false, bottom: 8),
        if (j.cancelAsked) const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 12), child: Align(alignment: Alignment.centerLeft, child: ArkaTag('Cancel asked', status: ArkaStatus.late))),
        noteWidget,
        ArkaLabel('Why', trailing: flaggedBy == null ? null : Text('Picked by $flaggedBy', style: ArkaType.label)),
        ChoiceGroup<String>(choices: [for (final r in reasons) (r, r, null)], value: _reason, onPick: (v) => setState(() => _reason = v)),
        if (_reason == _typeIt) ...[const ArkaGap(), ArkaForm(children: [textField('The reason', _typed, onChanged: (_) => setState(() {}))])],
        if (askedNote != null) ArkaNote(icon: ArkaIcons.note, text: '"$askedNote" ${flaggedBy ?? ''}'),
        ArkaLabel('Money', trailing: Text('Price ${inr(j.price ?? (c.detail.customerTotal + c.detail.bankTotal))}', style: ArkaType.label)),
        ArkaGroup(inset: ArkaInset.none, children: [
          for (final col in standingCustomerMoney(c.detail.collections).reversed) MoneyCell(label: _paidLine(c, col, first, now), amount: ledgerAmount(col)),
          if (paid == 0) MoneyCell(label: 'Nothing paid by $first yet', amount: inr(0)),
        ]),
        const ArkaLabel('Your refund decision'),
        ChoiceGroup<String>(choices: [for (final r in refunds) (r.$1, r.$2, null)], value: _refund, onPick: (v) => setState(() => _refund = v)),
        const ArkaGap(),
        ArkaForm(children: [
          if (_refund == 'other') textField('Refund in rupees', _amount, keyboard: TextInputType.number),
          textField('How', _how, hint: 'UPI to $possessiveHis number'),
          ArkaField(label: 'By', value: _by == null ? null : dayWords(_by, now: now), placeholder: 'Pick a date', onTap: _pickBy),
        ]),
        const ArkaCaption('A refund still to pay shows on Money until it is marked paid, with the date and how it went.'),
        ArkaLabel('What happens when you cancel', trailing: Text('Never deleted', style: ArkaType.label)),
        ArkaGroup(children: [for (final h in happens) ArkaCell(leading: ArkaTile(icon: h.icon, color: h.color), title: h.title, subtitle: h.line)]),
        ProblemNote(_problem),
        if (!c.readOnly)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: ArkaActions(children: [
              RedButton(_busy ? 'Saving' : 'Cancel the job and save the refund', small: false, block: true, onPressed: canDecide && !_busy ? () => _decide(true) : null),
              ArkaButton('Keep the job', kind: ArkaButtonKind.gray, block: true, onPressed: canDecide && !_busy ? () => _decide(false) : null),
            ]),
          ),
        if (!canDecide) ArkaCaption(c.readOnly ? 'Read only: the owner decides a cancel.' : (j.cancelAsked ? 'Only the owner decides a cancel.' : 'Nobody has asked to cancel this job; flag it from the job page first.'), center: true),
        const ArkaGap(20),
      ],
    );
  }

  String get possessiveHis => possessive(widget.c.job.customerName);

  Future<void> _pickBy() async {
    final d = await pickOfficeDate(context, initial: _by, first: Ist.dayOf(widget.c.now), now: widget.c.now);
    if (d != null && mounted) setState(() => _by = d);
  }

  static String _stepLabel(JobContext c, String stepId) {
    for (final p in c.detail.payments) {
      if (p.id == stepId) return paymentLabel(c, p);
    }
    return 'Payment';
  }

  /// "Paid by Anil: booking amount, Cash, 28 Oct"; "Paid back to Anil: UPI, 2 Nov" for a refund.
  static String _paidLine(JobContext c, Collection col, String first, DateTime now) {
    final how = '${wordFor(modeWords, col.mode)}, ${momentShort(col.collectedAt, now: now)}';
    if (col.isRefund) return 'Paid back to $first: $how';
    final what = col.hasStep ? _stepLabel(c, col.stepId) : receiptKindLabel(col, c.detail.payments);
    final by = col.payer == 'other' && (col.payerName ?? '').isNotEmpty ? col.payerName! : first;
    return 'Paid by $by: ${what.toLowerCase()}, $how';
  }

  Widget _winChoice(String words, bool on, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          ArkaCheck(state: on ? ArkaCheckState.done : ArkaCheckState.open, onTap: onTap),
          const SizedBox(width: 10),
          Expanded(child: Text(words, style: on ? JobType.win14Bold : JobType.win14)),
        ]),
      ),
    );
  }

  /// What happens when the job is cancelled, with the people on this job.
  List<_Happens> _happens(JobContext c) {
    final j = c.job;
    final doc = _firstWithRole(c, 'doc_coordinator');
    final inv = _firstWithRole(c, 'inventory');
    final dispatched = c.detail.steps.any((s) => s.recipeKey == 'dispatch' && s.isDone);
    final amount = _refund == 'all' ? _paid : (_refund == 'other' ? (double.tryParse(_amount.text.trim().replaceAll(',', '')) ?? 0) : 0);
    final reason = _reasonWords?.toLowerCase();
    return [
      _Happens(ArkaIcons.registration, ArkaTileColor.purple, '$doc gets a task: close the application',
          'On the PM Surya Ghar portal and the ${discomShort(j.discom)} file, where they allow it, with the reference number'),
      _Happens(
        ArkaIcons.truck,
        ArkaTileColor.gray,
        dispatched ? '$inv gets a return task' : '$inv: no return task',
        dispatched
            ? 'The material went out, so it comes back against the dispatch list and the serials go back to stock.'
            : 'Nothing was dispatched for this job. Had it been, he would get a return task against the dispatch list, and the serials go back to stock.',
      ),
      _Happens(ArkaIcons.rupee, ArkaTileColor.yellow, amount > 0 ? 'Money shows the refund to pay' : 'Nothing to refund',
          amount > 0 ? '${inr(amount)}${_by == null ? '' : ' by ${dayWords(_by, now: c.now)}'}, until it is marked paid' : 'The booking amount stays with us, as decided'),
      _Happens(ArkaIcons.whatsapp, ArkaTileColor.blue, '${possessive(firstName(j.customerName))} page closes with a short, polite line', 'No more stage updates go out'),
      _Happens(ArkaIcons.attention, ArkaTileColor.red, 'Reports count it as Lost after booking', 'By reason${reason == null ? '' : ', $reason'}, and the stage it reached, ${c.names.numbered(j.stage)}'),
      const _Happens(ArkaIcons.lock, ArkaTileColor.green, 'Owner only', 'Cancel and refund are owner rights in Roles and Settings. Everyone on the job can flag Customer wants to cancel.'),
    ];
  }

  static String _firstWithRole(JobContext c, String role) {
    for (final s in c.staff.values) {
      if (s.active && s.roleKeys.contains(role)) return s.name;
    }
    return JobContext.roleWord(role)[0].toUpperCase() + JobContext.roleWord(role).substring(1);
  }
}

class _Happens {
  const _Happens(this.icon, this.color, this.title, this.line);

  final IconData icon;
  final ArkaTileColor color;
  final String title;
  final String line;
}

class _WinHappens extends StatelessWidget {
  const _WinHappens(this.h);

  final _Happens h;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ArkaTile(icon: h.icon, color: h.color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(h.title, style: JobType.win14Bold),
            Text(h.line, style: ArkaType.small),
          ]),
        ),
      ]),
    );
  }
}

/// .inp on gray: a label and a typed value on one line, 48 high (the refund's How).
class _InlineInput extends StatelessWidget {
  const _InlineInput({required this.label, required this.controller, this.hint});

  final String label;
  final TextEditingController controller;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: ArkaColors.bg, borderRadius: BorderRadius.circular(ArkaRadius.input)),
      child: Row(children: [
        Text(label, style: ArkaType.input.copyWith(color: ArkaColors.ink3)),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: controller,
            textAlign: TextAlign.right,
            style: JobType.win14Bold,
            cursorColor: ArkaColors.tint,
            decoration: InputDecoration(isCollapsed: true, isDense: true, border: InputBorder.none, filled: false, contentPadding: EdgeInsets.zero, hintText: hint, hintStyle: JobType.win14.copyWith(color: ArkaColors.placeholder)),
          ),
        ),
      ]),
    );
  }
}

/// .inp on gray with a date that opens the picker (the refund's By).
class _InlineDate extends StatelessWidget {
  const _InlineDate({required this.label, required this.value, required this.onTap});

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ArkaColors.bg,
      borderRadius: BorderRadius.circular(ArkaRadius.input),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(children: [
            Text(label, style: ArkaType.input.copyWith(color: ArkaColors.ink3)),
            const Spacer(),
            Text(value, style: JobType.win14Bold.copyWith(fontFeatures: ArkaType.tabular)),
          ]),
        ),
      ),
    );
  }
}
