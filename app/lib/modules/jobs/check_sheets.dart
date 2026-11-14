import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contact.dart';
import '../../core/ui/arka_ui.dart';
import 'job_access.dart';
import 'job_issues.dart';
import 'job_sheets.dart';
import 'job_waits.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'step_sheets.dart';

// Check now on an outside wait (testing note 41; the loan status of 13 Nov): who we wait on, since when,
// the expected days and the next check; then one tap ends it: Still waiting with the next date (in 3
// days, in a week, or a date), Issue, Done, or Rejected on the loan status (job_step_check).

/// How the check sheet closed: an answer saved, or on to the issue sheet or the step's proof.
enum CheckOutcome { saved, issue, proof }

class CheckResult {
  const CheckResult(this.outcome, {this.answer, this.nextOn, this.note});

  final CheckOutcome outcome;
  final CheckAnswer? answer;
  final DateTime? nextOn;
  final String? note;
}

/// The check lines of a step (kind `wait`), newest first: each check with its answer and what was said.
List<TimelineLine> checkLines(JobContext c, JobStep s) => [
      for (final l in c.detail.timeline)
        if (l.kind == 'wait' && '${l.detail['step_id']}' == s.id) l,
    ]..sort((a, b) => b.at.compareTo(a.at));

/// Check now: the sheet, then what the answer leads to: the next date said, the Undo bar after Done
/// (the stage closes after it when that was its last step), the issue sheet, or the step's proof.
Future<void> openCheckSheet(BuildContext context, JobContext c, JobStep s) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final r = await showArkaSheet<CheckResult>(context, builder: (_) => CheckSheet(c: c, step: s));
  if (r == null || !context.mounted) return;
  switch (r.outcome) {
    case CheckOutcome.issue:
      await openJobSheet(context, c.job.id, (_) => RaiseIssueSheet(c: c, step: s, fromCheck: true, checkNote: r.note), done: 'Issue raised. The step is on hold until it is resolved.');
    case CheckOutcome.proof:
      await openStepDone(context, c, s);
    case CheckOutcome.saved:
      reloadJob(container, c.job.id);
      final a = r.answer;
      if (a == CheckAnswer.done) {
        showUndoBarOn(messenger, container, detail: c.detail, step: s, names: c.names);
      } else if (a == CheckAnswer.waiting && r.nextOn != null) {
        messenger.showSnackBar(SnackBar(content: Text('Still waiting. The next check is ${dayIn(r.nextOn!, c.now)}, on My Day that day.')));
      } else if (a == CheckAnswer.rejected) {
        messenger.showSnackBar(const SnackBar(content: Text('Rejected. The application steps are open again, with the reason.')));
      }
  }
}

/// The check sheet: the wait, a line on what was said, and the answers, each one tap.
class CheckSheet extends StatefulWidget {
  const CheckSheet({super.key, required this.c, required this.step});

  final JobContext c;
  final JobStep step;

  @override
  State<CheckSheet> createState() => _CheckSheetState();
}

class _CheckSheetState extends State<CheckSheet> {
  final _note = TextEditingController();
  bool _saving = false;
  String? _problem;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _answer(CheckAnswer a, {DateTime? nextOn}) async {
    final c = widget.c;
    final wrong = checkProblem(a, now: c.now, nextOn: nextOn, note: _note.text);
    if (wrong != null) return setState(() => _problem = wrong);
    if (_saving) return;
    setState(() {
      _saving = true;
      _problem = null;
    });
    try {
      await c.repo.stepCheck(widget.step.id, a, note: _note.text, nextOn: nextOn);
      if (mounted) Navigator.of(context).pop(CheckResult(CheckOutcome.saved, answer: a, nextOn: nextOn, note: _note.text));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _problem = JobsRepository.explain(e, const {'issue_open': 'An open issue holds this step. Once it is resolved, check again.'});
      });
    }
  }

  Future<void> _pickDate() async {
    final c = widget.c;
    final today = Ist.dayOf(c.now);
    final d = await pickOfficeDate(context, initial: today.add(const Duration(days: 10)), first: today.add(const Duration(days: 1)), now: c.now);
    if (d != null && mounted) await _answer(CheckAnswer.waiting, nextOn: d);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final s = widget.step;
    final r = c.recipeOf(s);
    final loan = isLoanStatusCheck(s, r);
    final w = c.waitOfStep(s);
    final answers = checkAnswers(s, r);
    final proof = [for (final f in s.proof) if (f.required) lowerFirst(f.label)];
    final earlier = checkLines(c, s).take(3).toList();
    final atBank = c.placeOf(s) == 'bank' || loan;
    final officer = atBank ? c.detail.loan?.officerName : null;
    final officerPhone = atBank ? c.detail.loan?.officerPhone : null;
    final checkTag = w.nextCheck == null
        ? null
        : (w.nextCheck!.isBefore(w.today)
            ? ArkaTag('${dayCount(Ist.daysBetween(w.nextCheck!, w.today))} late', status: ArkaStatus.late, small: true)
            : (w.checkDue ? const ArkaTag('Due', status: ArkaStatus.cust, small: true) : null));
    return ArkaSheet(
      title: loan ? 'Loan status at ${c.bank ?? 'the bank'}' : 'Check: ${s.title}',
      subtitle: '${c.job.customerName} · ${c.names.numbered(s.stage)} · ${c.name(s.ownerId)}',
      children: [
        const ArkaGap(14),
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaKeyValue(label: 'Waiting on', value: capitalFirst(w.party)),
          if (officer != null)
            ArkaKeyValue(
              label: 'Officer',
              value: officerPhone == null ? officer : '$officer, ${spacedPhone(officerPhone)}',
              trailing: officerPhone == null ? null : ArkaIconButton(icon: ArkaIcons.call, label: 'Call', size: 18, onPressed: () => dialOrCopy(context, officerPhone, who: officer)),
            ),
          if (w.since != null)
            ArkaKeyValue(label: 'Since', value: '${dayWords(w.since, now: c.now)} · day ${w.days}${w.expected == null ? '' : ' of ${w.expected}'}'),
          ArkaKeyValue(label: 'Next check', value: w.nextCheck == null ? 'Not set' : dayWords(w.nextCheck, now: c.now), trailing: checkTag),
        ]),
        if (w.over)
          ArkaNote(
            icon: ArkaIcons.warning,
            kind: ArkaNoteKind.red,
            text: 'Past its usual ${dayCount(w.expected!)}: it shows red and goes to Needs attention under ${c.name(s.ownerId)}.',
          ),
        ArkaLabel(loan ? 'What the branch said' : 'What was said'),
        ArkaForm(children: [textField(loan ? 'A line on the visit' : 'A line on the check (optional)', _note, hint: loan ? 'Manager on leave till Monday' : 'Survey team comes this week')]),
        const ArkaLabel('The answer'),
        ArkaGroup(children: [
          for (final a in answers)
            switch (a) {
              CheckAnswer.waiting => _AnswerCell(
                  icon: ArkaIcons.later,
                  color: ArkaTileColor.softGray,
                  title: checkAnswerWords(a, loan: loan),
                  line: 'The next check date, in one tap',
                  below: ArkaChips(padding: EdgeInsets.zero, children: [
                    for (final ch in nextCheckChoices(c.now))
                      ArkaChip('${ch.label} · ${shortDate(ch.day, now: c.now)}', onTap: _saving ? null : () => _answer(CheckAnswer.waiting, nextOn: ch.day)),
                    ArkaChip('A date', icon: ArkaIcons.visits, onTap: _saving ? null : _pickDate),
                  ]),
                ),
              CheckAnswer.issue => _AnswerCell(
                  icon: ArkaIcons.problem,
                  color: ArkaTileColor.softRed,
                  title: checkAnswerWords(a, loan: loan),
                  line: loan ? 'What the bank asked for, who gets it and by when; the step goes on hold' : 'What is wrong, who fixes it and by when; the step goes on hold',
                  chevron: true,
                  onTap: _saving ? null : () => Navigator.of(context).pop(CheckResult(CheckOutcome.issue, note: _note.text)),
                ),
              CheckAnswer.done => _AnswerCell(
                  icon: ArkaIcons.check,
                  color: ArkaTileColor.green,
                  title: checkAnswerWords(a, loan: loan),
                  line: proof.isNotEmpty
                      ? 'With its proof: ${joinAnd(proof)}'
                      : (loan ? 'The bank pays by itself; record it as Loan disbursement 1 when it comes' : 'The wait is over and the job moves on'),
                  chevron: proof.isNotEmpty,
                  onTap: _saving ? null : () => proof.isNotEmpty ? Navigator.of(context).pop(const CheckResult(CheckOutcome.proof)) : _answer(CheckAnswer.done),
                ),
              CheckAnswer.rejected => _AnswerCell(
                  icon: ArkaIcons.close,
                  color: ArkaTileColor.red,
                  title: checkAnswerWords(a, loan: loan),
                  line: 'Write why in the line above. The application is made again: its steps open again',
                  onTap: _saving ? null : () => _answer(CheckAnswer.rejected),
                ),
            },
        ]),
        if (earlier.isNotEmpty) ...[
          ArkaLabel('Earlier checks', trailing: Text('${checkLines(c, s).length}', style: ArkaType.label)),
          ArkaGroup(inset: ArkaInset.none, children: [
            for (final l in earlier)
              ArkaCell(
                title: l.summary,
                titleStyle: ArkaType.titleSmall,
                subtitle: [momentWords(l.at, now: c.now), if (l.byStaff != null) c.name(l.byStaff), if (l.note != null) '"${l.note}"'].join(' · '),
                dense: true,
              ),
          ]),
        ],
        ProblemNote(_problem),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: ArkaButton(_saving ? 'Saving' : 'Cancel', kind: ArkaButtonKind.white, block: true, onPressed: _saving ? null : () => Navigator.of(context).pop()),
        ),
      ],
    );
  }
}

/// One answer of a check: its tile, words and line, and the date chips under Still waiting.
class _AnswerCell extends StatelessWidget {
  const _AnswerCell({required this.icon, required this.color, required this.title, required this.line, this.below, this.onTap, this.chevron = false});

  final IconData icon;
  final ArkaTileColor color;
  final String title;
  final String line;
  final Widget? below;
  final VoidCallback? onTap;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ArkaColors.card,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(crossAxisAlignment: below == null ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
              ArkaTile(icon: icon, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: ArkaType.title),
                  Padding(padding: const EdgeInsets.only(top: 2), child: Text(line, style: ArkaType.sub)),
                  if (below != null) Padding(padding: const EdgeInsets.only(top: 10), child: below),
                ]),
              ),
              if (chevron) ...[const SizedBox(width: 14), const ArkaChevron()],
            ]),
          ),
        ),
      ),
    );
  }
}
