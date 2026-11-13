import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/contact.dart';
import '../../core/ui/arka_ui.dart';
import '../people/people_photo.dart';
import 'check_sheets.dart';
import 'job_access.dart';
import 'job_issues.dart';
import 'job_sheets.dart';
import 'job_waits.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_widgets.dart';
import 'jobs_words.dart';
import 'money_ledger.dart';
import 'step_sheets.dart';

// The pieces of the job page, each as the phone group and the Windows card: the stage now with its
// steps, all stages, money, the loan track, people, documents, service, cancelling and the activity.

/// The stage's state on a stepper: done before here, now (late when we are late) here, next after.
ArkaStepState stageState(JobContext c, int position, {required JobHealth health}) {
  final here = c.names.position('job', c.job.stage);
  if (position < here) return ArkaStepState.done;
  if (position > here) return ArkaStepState.next;
  if (c.job.isCancelled) return ArkaStepState.pend;
  return health == JobHealth.late ? ArkaStepState.late : ArkaStepState.now;
}

/// What the job page knows about the stage now: the step it waits for, the status and the lines.
class StageNow {
  StageNow(this.c) {
    steps = c.detail.currentSteps;
    waiting = waitingStep(steps, started: c.started);
    usual = c.usualDays(waiting);
    PaymentStep? promised;
    for (final p in c.detail.payments) {
      if (p.status == 'promised' && !p.paidInFull) promised = p;
    }
    final w = waiting;
    status = jobStatus(
      job: c.job,
      waiting: w,
      usualDays: usual,
      now: c.now,
      stageSteps: steps,
      promised: promised,
      afterKeys: w == null ? const [] : c.afterKeysOf(w),
    );
    next = c.detail.nextStage(c.names);
    line = nowLine(
      job: c.job,
      waiting: w,
      staff: c.staff,
      usualDays: usual,
      now: c.now,
      bank: c.bank,
      nextStage: next == null ? null : c.names.stage(next!),
      place: w == null ? null : c.placeOf(w),
    );
    since = waitingSince(steps, c.job.stageSince, c.now);
    others = c.stepsFromOtherStages;
    hold = w == null ? null : c.detail.holdOf(w.id);
  }

  final JobContext c;
  late final List<JobStep> steps;

  /// Open steps of other stages that can be done now: a DISCOM correction early, a reopened step.
  late final List<JobStep> others;
  late final JobStep? waiting;
  late final int? usual;
  late final JobStatus status;
  late final String? next;
  late final String line;
  late final String since;

  /// The open issue that holds the step the stage waits for.
  late final JobIssue? hold;

  int get done => steps.where((s) => !s.isTodo).length;
  int get position => c.names.position('job', c.job.stage);

  /// The day of a check's wait: from its wait_since, else from the stage's start.
  int _day(JobStep w) => Ist.daysBetween(Ist.dayOf(w.waitSince ?? c.job.stageSince), Ist.dayOf(c.now));

  /// "Torrent: day 6 of 15" on a Check step, "On hold: issue open" when an issue holds it, else the
  /// status words.
  String get headerTag {
    final w = waiting;
    if (hold != null) return 'On hold: issue open';
    if (w != null && w.kind == 'check' && status.health == JobHealth.waiting) {
      return '${partyOf(w, c.job, bank: c.bank, place: c.placeOf(w))}: day ${_day(w)} of ${usual ?? 15}';
    }
    return status.words;
  }

  /// "Day 6 of 15" on the stage row.
  String get shortTag {
    final w = waiting;
    if (hold != null) return 'On hold';
    if (w != null && w.kind == 'check' && status.health == JobHealth.waiting) {
      return 'Day ${_day(w)} of ${usual ?? 15}';
    }
    return status.words;
  }

  ArkaStatus get color => hold != null ? ArkaStatus.late : statusOf(status.health);
}

/// The words on the open step's button for its owner: Check now on a Check (note 41), Open on the
/// dispatch list, Scan on the serials, Done.
String stepButtonWords(JobStep s) {
  if (s.kind == 'check') return 'Check now';
  if (s.recipeKey == 'dispatch') return 'Open';
  if (s.recipeKey == 'serials') return 'Scan';
  return 'Done';
}

/// What the open step's button does for its owner: the check sheet on a Check step (note 41), the
/// dispatch list or the scanner, the installation page, or the confirm sheet with the step's proof
/// (then the Undo bar).
void doStep(BuildContext context, JobContext c, JobStep s) {
  final j = c.job;
  if (s.kind == 'check') {
    openCheckSheet(context, c, s);
    return;
  }
  switch (s.recipeKey) {
    case 'dispatch':
      context.push('/jobs/${j.id}/dispatch');
    case 'serials':
      context.push('/jobs/${j.id}/serials');
    case 'install':
      if (s.stage == j.stage) {
        context.push('/jobs/${j.id}/installation');
      } else {
        openStepDone(context, c, s);
      }
    default:
      openStepDone(context, c, s);
  }
}

/// The step cells of the stage now, as the Stage board draws them: done ones with who and when, the
/// open one in soft gold with its button for its owner only; then the steps of other stages that can
/// be done now (a DISCOM correction from booking on, a reopened step). A tap opens the step's sheet:
/// its proof, its history, Reopen.
List<Widget> stepCells(BuildContext context, JobContext c, StageNow now, {bool onStagePage = false}) {
  final cells = <Widget>[];
  for (final s in [...now.steps, ...now.others]) {
    final elsewhere = s.stage != c.job.stage;
    final open = s.isTodo && (s.id == now.waiting?.id || elsewhere);
    final view = c.viewOf(s, open: open);
    final guide = stepGuide(s, c.job, bank: c.bank, sales: c.salesName);
    final where = stepNeedsCustomer(s)
        ? 'Needs ${possessive(c.job.customerName)} one-time code'
        : (c.locked(s) ? 'Locked until the agreement is approved' : (elsewhere ? (c.names.position('job', s.stage) < c.names.position('job', c.job.stage) ? 'Reopened' : 'From ${c.names.numbered(s.stage)}') : null));
    // the step's own state (waiting to send, on hold, days over) says more than where it is from
    final tag = view.tag ?? where;
    final tagStatus = view.tag != null ? view.tagStatus : (elsewhere ? ArkaStatus.out : ArkaStatus.cust);
    // on the stage page the open step reads what it needs, unless its own state says more
    final plainLine = view.tag == null && !(s.kind == 'check' && open);
    cells.add(StepCell(
      check: view.check,
      title: s.title,
      bold: open,
      line: open && onStagePage && plainLine && guide.what != null ? guide.what : view.line,
      lineStyle: view.red ? ArkaType.subRed : null,
      above: (open && onStagePage) || elsewhere || view.tag != null
          ? Row(children: [
              ArkaKind(s.kind == 'check' ? ArkaTaskKind.check : (s.kind == 'ask' ? ArkaTaskKind.ask : ArkaTaskKind.doIt)),
              if (tag != null) ...[const SizedBox(width: 6), Flexible(child: ArkaTag(tag, status: tagStatus, small: true))],
            ])
          : null,
      background: open && !elsewhere ? ArkaColors.attentionRow : ArkaColors.card,
      trailing: view.button && !onStagePage ? ArkaButton(stepButtonWords(s), kind: ArkaButtonKind.tint, small: true, onPressed: () => doStep(context, c, s)) : null,
      onTap: () => showStepSheet(context, c, s),
    ));
  }
  return cells;
}

/// The owner's or the manager's one button that closes the stage from the top.
Widget closeStageButton(BuildContext context, JobContext c, {bool block = true}) {
  final left = c.detail.currentSteps.where((s) => s.isTodo && !s.optional && !s.noButton).length;
  return ArkaButton(
    'Close ${c.names.stage(c.job.stage)}: tick the ${left == 1 ? 'step' : '$left steps'} left',
    icon: ArkaIcons.check,
    kind: ArkaButtonKind.tint,
    block: block,
    onPressed: () => openJobSheet(context, c.job.id, (_) => CloseStageSheet(c: c), done: '${c.names.stage(c.job.stage)} closed. The job moved on.'),
  );
}

/// The Now card on the phone: one line with what is next and whose it is, the tag and the waiting
/// time, then the steps as the board draws them, then the owner's close button.
class NowCard extends StatelessWidget {
  const NowCard({super.key, required this.c, required this.now});

  final JobContext c;
  final StageNow now;

  @override
  Widget build(BuildContext context) {
    final j = c.job;
    final tile = now.hold != null
        ? ArkaTileColor.softRed
        : switch (now.status.health) {
            JobHealth.late => ArkaTileColor.softRed,
            JobHealth.outside => ArkaTileColor.softBlue,
            JobHealth.customer => ArkaTileColor.softGold,
            JobHealth.waiting => ArkaTileColor.softGray,
            _ => ArkaTileColor.softGreen,
          };
    return ArkaGroup(children: [
      ArkaCell(
        leading: ArkaTile(color: tile, child: stageIcon(now.position, size: 17)),
        title: now.line,
        titleStyle: ArkaType.titleBold,
        subtitleWidget: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          ArkaTag(now.hold != null ? 'On hold: issue open' : now.status.words, status: now.color, small: true),
          if (!j.isCancelled) Text(now.since, style: ArkaType.sub),
        ]),
        chevron: true,
        onTap: () => context.push('/jobs/${j.id}/stage/${j.stage}'),
      ),
      if (now.hold != null) IssueCell(c: c, issue: now.hold!),
      ...stepCells(context, c, now),
      if (c.canCloseStage) Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 14), child: closeStageButton(context, c)),
      if (c.canMoveOn && now.next != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: ArkaButton('Move to ${c.names.numbered(now.next!)}', icon: ArkaIcons.chevron, kind: ArkaButtonKind.tint, block: true,
              onPressed: () => openJobSheet(context, j.id, (_) => MoveOnSheet(c: c, next: now.next!), done: 'Moved to ${c.names.stage(now.next!)}.')),
        ),
    ]);
  }
}

/// The list of all 9 stages on the phone: done ones with when and what, the one now in soft gold,
/// the rest with who does them. Tap one to open its page.
class AllStages extends StatelessWidget {
  const AllStages({super.key, required this.c, required this.now});

  final JobContext c;
  final StageNow now;

  @override
  Widget build(BuildContext context) {
    final here = now.position;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('All stages', trailing: Text('Tap one to see its steps', style: ArkaType.label)),
      ArkaGroup(inset: ArkaInset.avatar, children: [
        for (final st in c.names.jobStages)
          Builder(builder: (context) {
            final steps = c.detail.stepsOf(st.key);
            final state = steps.isEmpty && st.position != here ? ArkaStepState.next : stageState(c, st.position, health: now.status.health);
            final String line;
            if (steps.isEmpty && st.position != here) {
              line = 'Not on this job';
            } else if (st.position < here) {
              line = doneStageLine(stage: st.key, job: c.job, steps: steps, staff: c.staff, visit: c.detail.lastVisit(st.key), now: c.now, bank: c.bank);
            } else if (st.position == here) {
              line = c.job.isCancelled ? 'Stopped here · ${now.done} of ${steps.length} steps done' : 'Now · ${now.done} of ${steps.length} steps done';
            } else {
              line = futureStageLine(stage: st.key, job: c.job, steps: steps, staff: c.staff, bank: c.bank);
            }
            final isNow = st.position == here;
            return StageCell(
              icon: stageIcon(st.position, size: 20),
              state: state,
              title: '${st.position} ${st.label}',
              line: line,
              now: isNow,
              trailing: isNow ? ArkaTag(now.shortTag, status: now.color, small: true) : null,
              chevron: steps.isNotEmpty,
              onTap: steps.isEmpty ? null : () => context.push('/jobs/${c.job.id}/stage/${st.key}'),
            );
          }),
      ]),
    ]);
  }
}

// ------------------------------------------------------------------ money

/// The label of a payment step on the job page: "Booking amount", "Margin money", "Loan disbursement 1".
String paymentLabel(JobContext c, PaymentStep p) => dueLabel(p, bankDues: c.detail.bankSteps.length);

/// The gold note when the material went out before the bank paid.
Widget? bankRiskNote(JobContext c, {EdgeInsets? margin}) {
  final risk = c.detail.bankAtRisk;
  if (risk <= 0) return null;
  return ArkaNote(
    icon: ArkaIcons.info,
    kind: ArkaNoteKind.gold,
    text: 'The material went out before ${c.bank ?? 'the bank'} paid, so ${inr(risk)} is at risk until the bank pays.',
    margin: margin ?? const EdgeInsets.fromLTRB(16, 12, 16, 0),
  );
}

/// The day a payment step's money came in: the latest receipt that went to it on the ledger, else the
/// latest one given for it that stands (not bounced, not reversed).
DateTime? paidOn(JobContext c, PaymentStep p) {
  final ledger = Ledger.of(c.detail.payments, c.detail.collections);
  DateTime? at;
  DateTime? given;
  for (final col in c.detail.collections) {
    if ((ledger.of(col)?.shares.any((s) => s.stepId == p.id) ?? false) && (at == null || col.collectedAt.isAfter(at))) at = col.collectedAt;
    if (col.stepId == p.id && col.state != 'bounced' && !col.isReversed && !col.isReversal && (given == null || col.collectedAt.isAfter(given))) given = col.collectedAt;
  }
  return at ?? given;
}

/// Money still on its way: cheques in hand, at the office or deposited, cash to verify, bounced.
List<Collection> collectionsInMotion(JobContext c) =>
    [for (final col in c.detail.collections) if (!col.settled && !col.isReversed && !col.isReversal && !col.isRefund) col];

/// What to do when a payment line is tapped: collect it, or set its date.
VoidCallback? paymentTap(BuildContext context, JobContext c, PaymentStep p) {
  if (c.canCollect(p)) return () => context.push('/jobs/${c.job.id}/collect/${p.id}');
  if (c.canSchedule(p) && !p.fromBank) return () => openJobSheet(context, c.job.id, (_) => ScheduleSheet(c: c, step: p), done: 'Date saved.');
  return null;
}

/// Money on the phone: the price, each payment with its tag, the note, then the receipts and cheques.
/// Only for those who see money (the rows come back empty otherwise).
class MoneySection extends StatelessWidget {
  const MoneySection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final d = c.detail;
    if (d.payments.isEmpty) return const SizedBox.shrink();
    final j = d.job;
    final note = bankRiskNote(c);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Money', action: 'Receipts', onAction: () => context.push('/jobs/${j.id}/money')),
      ArkaGroup(inset: ArkaInset.none, children: [
        MoneyCell(label: 'Price', amount: inr(j.price ?? (d.customerTotal + d.bankTotal))),
        for (final p in d.payments)
          MoneyCell(
            label: paymentLabel(c, p),
            amount: inr(p.amountDue),
            tag: c.canCollect(p) && !p.fromBank
                ? ArkaButton('Collect', kind: ArkaButtonKind.tint, small: true, onPressed: () => context.push('/jobs/${j.id}/collect/${p.id}'))
                : paymentTag(p, now: c.now, small: true, paidOn: paidOn(c, p)),
            onTap: paymentTap(context, c, p),
          ),
      ]),
      if (note != null) note,
      if (collectionsInMotion(c).isNotEmpty) ...[
        const ArkaLabel('Cheques and cash on their way'),
        ArkaGroup(children: [for (final col in collectionsInMotion(c)) _CollectionCell(c: c, collection: col)]),
      ],
    ]);
  }
}

class _CollectionCell extends StatelessWidget {
  const _CollectionCell({required this.c, required this.collection});

  final JobContext c;
  final Collection collection;

  @override
  Widget build(BuildContext context) {
    final col = collection;
    String? stepLabel;
    String? collector;
    for (final p in c.detail.payments) {
      if (p.id == col.stepId) {
        stepLabel = paymentLabel(c, p);
        collector = p.collectorId;
      }
    }
    final holder = c.name(col.heldBy ?? collector ?? col.collectedBy);
    final line = [
      'Receipt ${col.receiptNo}',
      if (stepLabel != null) stepLabel,
      momentDay(col.collectedAt, now: c.now),
      c.name(col.collectedBy),
      if (col.isCheque) '${col.chequeBank ?? ''} ${col.chequeNo ?? ''}'.trim(),
    ].join(' · ');
    return ArkaCell(
      leading: ArkaTile(icon: col.isCheque ? ArkaIcons.document : ArkaIcons.rupee, color: col.state == 'bounced' ? ArkaTileColor.red : ArkaTileColor.yellow),
      title: '${inr(col.amount)} ${modeIn(col.mode)}',
      titleStyle: col.state == 'bounced' ? ArkaType.title.copyWith(color: ArkaColors.ink3, decoration: TextDecoration.lineThrough) : null,
      subtitle: line,
      trailing: collectionTag(col, holder),
      chevron: collectionHasActions(c, col),
      onTap: () => showCollectionSheet(context, c, col),
    );
  }
}

/// The money card on Windows: the price in the header, a row per payment, the note.
class WinMoneyCard extends StatelessWidget {
  const WinMoneyCard({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final d = c.detail;
    final j = d.job;
    final note = bankRiskNote(c, margin: const EdgeInsets.only(top: 10));
    return ArkaWinCard(
      title: 'Money',
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('Price ${inr(j.price ?? (d.customerTotal + d.bankTotal))}', style: ArkaType.small),
        const SizedBox(width: 10),
        ArkaButton('Receipts', kind: ArkaButtonKind.tint, small: true, onPressed: () => context.push('/jobs/${j.id}/money')),
      ]),
      children: [
        ArkaRows(children: [
          for (final p in d.payments)
            ArkaRow(
              title: paymentLabel(c, p),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(inr(p.amountDue), style: ArkaType.rowName.copyWith(fontFeatures: ArkaType.tabular)),
                const SizedBox(width: 12),
                if (c.canCollect(p) && !p.fromBank)
                  ArkaButton('Collect', kind: ArkaButtonKind.tint, small: true, onPressed: () => context.push('/jobs/${j.id}/collect/${p.id}'))
                else
                  paymentTag(p, now: c.now, small: true, paidOn: paidOn(c, p)),
              ]),
              minHeight: 48,
              padding: const EdgeInsets.symmetric(vertical: 10),
              onTap: paymentTap(context, c, p),
            ),
          for (final col in collectionsInMotion(c))
            Builder(builder: (context) {
              String? collector;
              for (final p in d.payments) {
                if (p.id == col.stepId) collector = p.collectorId;
              }
              return ArkaRow(
                leading: ArkaTile(icon: col.isCheque ? ArkaIcons.document : ArkaIcons.rupee, color: ArkaTileColor.yellow),
                title: '${inr(col.amount)} ${modeIn(col.mode)}',
                subtitle: 'Receipt ${col.receiptNo} · ${momentDay(col.collectedAt, now: c.now)} · ${c.name(col.collectedBy)}',
                trailing: collectionTag(col, c.name(col.heldBy ?? collector ?? col.collectedBy)),
                minHeight: 52,
                onTap: () => showCollectionSheet(context, c, col),
              );
            }),
        ]),
        if (note != null) note,
      ],
    );
  }
}

// ------------------------------------------------------------------ the loan track

const loanStepIcons = {
  'pre_check': ArkaIcons.badgeCheck,
  'jan_samarth': ArkaIcons.registration,
  'branch_visit': ArkaIcons.bank,
  'sanction': ArkaIcons.discomApproval,
  'wcr_bank_visit': ArkaIcons.document,
  'bank_payments': ArkaIcons.rupee,
};

const loanStepShort = {
  'pre_check': 'Pre-check',
  'jan_samarth': 'Jan Samarth',
  'branch_visit': 'Branch visit',
  'sanction': 'Sanction',
  'wcr_bank_visit': 'WCR and visit',
  'bank_payments': 'Bank payments',
};

/// The same names on two lines under the phone's stepper, as the Job board breaks them.
const loanStepLines = {
  'pre_check': 'Pre-check',
  'jan_samarth': 'Jan\nSamarth',
  'branch_visit': 'Branch\nvisit',
  'sanction': 'Sanction',
  'wcr_bank_visit': 'WCR and\nvisit',
  'bank_payments': 'Bank\npayments',
};

/// The loan track's six steps in order (without "done").
List<({String key, String label, int position})> loanLane(JobContext c) => [for (final s in c.names.loanSteps) if (s.key != 'done') s];

/// The position the loan track stands at, 1 to 6, or 7 when complete.
int loanPosition(JobContext c, Loan loan) => loan.done ? loanLane(c).length + 1 : c.names.position('loan', loan.step);

/// The words of a loan step on the Windows card: what it is, and its date on the right.
({String words, String date}) loanStepWords(JobContext c, Loan loan, String key, int position) {
  final here = loanPosition(c, loan);
  final now = c.now;
  switch (key) {
    case 'pre_check':
      return (words: 'Pre-check', date: position < here ? momentShort(c.job.bookedAt, now: now) : '');
    case 'jan_samarth':
      return (words: loan.eToken == null ? 'Apply on Jan Samarth' : 'Applied on Jan Samarth', date: position < here ? 'done' : '');
    case 'branch_visit':
      return (words: loan.officerName == null ? 'Branch visit, papers signed' : 'Branch visit, ${loan.officerName} signed the papers', date: position < here ? 'done' : '');
    case 'sanction':
      return (words: loan.sanctionAmount == null ? 'Sanction and bank check' : 'Sanctioned ${inr(loan.sanctionAmount)} and checked', date: shortDate(loan.sanctionedOn ?? loan.bankCheckedOn, now: now));
    case 'wcr_bank_visit':
      final checked = loan.bankCheckedOn;
      return (
        words: loan.wcrSentOn == null ? 'WCR and bank visit' : 'WCR filed; bank visit ${position < here ? 'done' : 'awaited'}',
        date: position < here ? shortDate(loan.wcrSentOn, now: now) : (checked == null ? '' : 'checked ${shortDate(checked, now: now)}'),
      );
    case 'bank_payments':
      final total = c.detail.bankTotal;
      final verified = c.detail.bankSteps.fold(0.0, (sum, p) => sum + p.amountVerified);
      return (words: 'Bank payments${total > 0 ? ', ${inr(total)}' : ''}', date: verified >= total && total > 0 ? 'received' : (verified > 0 ? '${inr(verified)} in' : 'not yet'));
  }
  return (words: c.names.label('loan', key), date: '');
}

/// The line under the loan stepper: where the track stands, in a sentence.
String loanLine(JobContext c, Loan loan) {
  final now = c.now;
  final by = loan.updatedBy == null ? '' : ' by ${c.name(loan.updatedBy)}';
  switch (loan.step) {
    case 'pre_check':
      final pre = loan.preCheck;
      final parts = [if (pre['cibil'] != null) 'CIBIL ${pre['cibil']}', if (pre['age'] != null) 'age ${pre['age']}', if (pre['co_borrower'] != null) 'co-borrower ${pre['co_borrower']}'];
      return parts.isEmpty ? 'The pre-check runs at booking: CIBIL, running loans, age and a co-borrower where age needs one.' : 'Pre-check: ${parts.join(', ')}.';
    case 'jan_samarth':
      return loan.eToken == null ? 'Apply on Jan Samarth with the customer once the registration is done.' : 'Applied on Jan Samarth, e-token ${loan.eToken}.';
    case 'branch_visit':
      return loan.officerName == null ? 'The customer signs the loan papers at the branch.' : 'Branch visit with ${loan.officerName}${loan.officerPhone == null ? '' : ', ${loan.officerPhone}'}.';
    case 'sanction':
      return loan.sanctionAmount == null
          ? 'Waiting for the sanction letter; installation can start once the bank has checked the loan.'
          : 'Sanctioned ${inr(loan.sanctionAmount)}${loan.sanctionedOn == null ? '' : ' on ${shortDate(loan.sanctionedOn, now: now)}'}${loan.loanAccountNo == null ? '' : ', account ${loan.loanAccountNo}'}; waiting for the bank\'s check.';
    case 'wcr_bank_visit':
      final checked = loan.bankCheckedOn ?? loan.bankVisitAskedOn;
      return '${loan.wcrSentOn == null ? 'The WCR goes to the branch' : 'WCR filed ${shortDate(loan.wcrSentOn, now: now)}'}; the bank visit is awaited${checked == null ? '' : ', checked ${shortDate(checked, now: now)}$by'}.';
    case 'bank_payments':
      final total = c.detail.bankTotal;
      final verified = c.detail.bankSteps.fold(0.0, (sum, p) => sum + p.amountVerified);
      return 'Bank payments: ${inr(verified)} of ${inr(total)} verified${loan.nextCheckOn == null ? '' : ', next check ${dayWords(loan.nextCheckOn, now: now)}'}.';
  }
  return 'The loan track is complete: both bank payments verified.';
}

/// The loan's own steps on this job (the bank loan job of 13 Nov): the ones done at the bank or on
/// JanSamarth, and the ones only loan jobs have, in the order of the stages. The margin money clears
/// from the receipts and stays on the Money page.
List<JobStep> loanSteps(JobContext c) {
  final list = [
    for (final s in c.detail.steps)
      if (!s.clearsByLedger && (c.recipeOf(s)?.loanWork ?? false)) s,
  ];
  list.sort((a, b) {
    final p = c.names.position('job', a.stage).compareTo(c.names.position('job', b.stage));
    return p != 0 ? p : a.position.compareTo(b.position);
  });
  return list;
}

/// The track is built from the loan steps when the recipe gives the job its bank and JanSamarth steps;
/// a job that never got them keeps the loan record's six steps.
bool hasLoanSteps(JobContext c) => c.detail.steps.any((s) => c.placeOf(s) == 'bank' || c.placeOf(s) == 'jansamarth');

/// The loan record in a line: the officer, the sanction, the account and the next check.
String loanRecordLine(JobContext c, Loan loan) => [
      if (loan.officerName != null) 'Officer ${loan.officerName}${loan.officerPhone == null ? '' : ', ${spacedPhone(loan.officerPhone!)}'}',
      if (loan.sanctionAmount != null) 'sanctioned ${inr(loan.sanctionAmount)}${loan.sanctionedOn == null ? '' : ' on ${shortDate(loan.sanctionedOn, now: c.now)}'}',
      if (loan.loanAccountNo != null) 'account ${loan.loanAccountNo}',
      if (loan.nextCheckOn != null) 'next check ${dayIn(loan.nextCheckOn!, c.now)}',
    ].join(' · ');

/// One loan step in the track: its check, its title and where it stands; the owner's button when open.
StepCell loanStepCell(BuildContext context, JobContext c, JobStep s) {
  final open = s.isTodo && c.openNow(s);
  final view = c.viewOf(s, open: open);
  return StepCell(
    check: view.check,
    title: s.title,
    bold: open,
    line: view.line,
    lineStyle: view.red ? ArkaType.subRed : null,
    minHeight: 56,
    above: view.tag == null ? null : Row(children: [Flexible(child: ArkaTag(view.tag!, status: view.tagStatus, small: true))]),
    trailing: view.button ? ArkaButton(stepButtonWords(s), kind: ArkaButtonKind.tint, small: true, onPressed: () => doStep(context, c, s)) : null,
    onTap: () => showStepSheet(context, c, s),
  );
}

/// The loan track on the phone. From the loan steps: each step with its state, then the bank's two
/// disbursements, then the loan record; else the six steps of the loan record in a row.
class LoanSection extends StatelessWidget {
  const LoanSection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final loan = c.detail.loan;
    if (loan == null) return const SizedBox.shrink();
    if (hasLoanSteps(c)) return _steps(context, loan);
    final lane = loanLane(c);
    final pos = loanPosition(c, loan);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel(loan.bankWords.isEmpty ? 'Loan' : 'Loan · ${loan.bankWords}', trailing: Text(loan.done ? 'Complete' : 'Step $pos of ${lane.length}', style: ArkaType.label)),
      ArkaCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ArkaStepperWide(
            size: ArkaStepSize.sm,
            steps: [
              for (final s in lane)
                ArkaStep(
                  icon: Icon(loanStepIcons[s.key] ?? ArkaIcons.bank, size: 16),
                  state: s.position < pos ? ArkaStepState.done : (s.position == pos ? ArkaStepState.now : ArkaStepState.next),
                ),
            ],
          ),
          // the names under the six steps, 11 px as the board sets them, on two lines where they need it
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final s in lane)
                Expanded(
                  child: Text(
                    loanStepLines[s.key] ?? s.label,
                    textAlign: TextAlign.center,
                    style: s.position == pos ? ArkaType.rungLabelOn : ArkaType.rungLabel,
                  ),
                ),
            ]),
          ),
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(loanLine(c, loan), style: ArkaType.sub)),
          if (c.canEditLoan)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ArkaButton('Update the loan', icon: ArkaIcons.edit, kind: ArkaButtonKind.tint, small: true, onPressed: () => openJobSheet(context, c.job.id, (_) => LoanSheet(c: c), done: 'Loan saved.')),
            ),
        ]),
      ),
    ]);
  }

  Widget _steps(BuildContext context, Loan loan) {
    final steps = loanSteps(c);
    final done = steps.where((s) => !s.isTodo).length;
    final record = loanRecordLine(c, loan);
    final bankDues = c.detail.bankSteps;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel(loan.bankWords.isEmpty ? 'Loan' : 'Loan · ${loan.bankWords}', trailing: Text('$done of ${steps.length} done', style: ArkaType.label)),
      ArkaGroup(inset: ArkaInset.icon, children: [
        for (final s in steps) loanStepCell(context, c, s),
        for (final p in bankDues)
          MoneyCell(label: paymentLabel(c, p), amount: inr(p.amountDue), tag: paymentTag(p, now: c.now, small: true, paidOn: paidOn(c, p))),
      ]),
      if (record.isNotEmpty) ArkaCaption(record),
      if (c.canEditLoan)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: ArkaButton('Update the loan record', icon: ArkaIcons.edit, kind: ArkaButtonKind.tint, block: true, onPressed: () => openJobSheet(context, c.job.id, (_) => LoanSheet(c: c), done: 'Loan saved.')),
        ),
    ]);
  }
}

/// The loan card on Windows: a row per step with its check and date.
class WinLoanCard extends StatelessWidget {
  const WinLoanCard({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final loan = c.detail.loan!;
    if (hasLoanSteps(c)) return _steps(context, loan);
    final lane = loanLane(c);
    final pos = loanPosition(c, loan);
    return ArkaWinCard(
      title: loan.bankWords.isEmpty ? 'Loan' : 'Loan · ${loan.bankWords}',
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (c.canEditLoan) ...[
          ArkaButton('Update', kind: ArkaButtonKind.tint, small: true, onPressed: () => openJobSheet(context, c.job.id, (_) => LoanSheet(c: c), done: 'Loan saved.')),
          const SizedBox(width: 8),
        ],
        ArkaTag(loan.done ? 'Complete' : 'Step $pos of ${lane.length}', status: ArkaStatus.wait),
      ]),
      children: [
        ArkaRows(children: [
          for (final s in lane)
            Builder(builder: (context) {
              final w = loanStepWords(c, loan, s.key, s.position);
              return ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 46),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(children: [
                    ArkaCheck(state: s.position < pos ? ArkaCheckState.done : (s.position == pos ? ArkaCheckState.part : ArkaCheckState.open)),
                    const SizedBox(width: 12),
                    Expanded(child: Text(w.words, style: JobType.win14)),
                    if (w.date.isNotEmpty) Text(w.date, style: ArkaType.tiny),
                  ]),
                ),
              );
            }),
        ]),
      ],
    );
  }

  Widget _steps(BuildContext context, Loan loan) {
    final steps = loanSteps(c);
    final done = steps.where((s) => !s.isTodo).length;
    final record = loanRecordLine(c, loan);
    return ArkaWinCard(
      title: loan.bankWords.isEmpty ? 'Loan' : 'Loan · ${loan.bankWords}',
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (c.canEditLoan) ...[
          ArkaButton('Update', kind: ArkaButtonKind.tint, small: true, onPressed: () => openJobSheet(context, c.job.id, (_) => LoanSheet(c: c), done: 'Loan saved.')),
          const SizedBox(width: 8),
        ],
        ArkaTag('$done of ${steps.length} done', status: ArkaStatus.wait),
      ]),
      children: [
        ArkaRows(children: [
          for (final s in steps)
            Builder(builder: (context) {
              final open = s.isTodo && c.openNow(s);
              final view = c.viewOf(s, open: open);
              return InkWell(
                onTap: () => showStepSheet(context, c, s),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 50),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(children: [
                      ArkaCheck(state: view.check),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text(s.title, style: open ? JobType.win14Bold : JobType.win14),
                          Text(view.line, style: view.red ? ArkaType.tiny.copyWith(color: ArkaColors.late) : ArkaType.tiny),
                        ]),
                      ),
                      if (view.tag != null) ...[const SizedBox(width: 8), ArkaTag(view.tag!, status: view.tagStatus, small: true)],
                      if (view.button) ...[const SizedBox(width: 8), ArkaButton(stepButtonWords(s), kind: ArkaButtonKind.tint, small: true, onPressed: () => doStep(context, c, s))],
                    ]),
                  ),
                ),
              );
            }),
          for (final p in c.detail.bankSteps)
            ArkaRow(
              title: paymentLabel(c, p),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(inr(p.amountDue), style: ArkaType.rowName.copyWith(fontFeatures: ArkaType.tabular)),
                const SizedBox(width: 12),
                paymentTag(p, now: c.now, small: true, paidOn: paidOn(c, p)),
              ]),
              minHeight: 46,
              padding: const EdgeInsets.symmetric(vertical: 8),
            ),
        ]),
        if (record.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(record, style: ArkaType.tiny)),
      ],
    );
  }
}

// ------------------------------------------------------------------ people

/// Who is on the job, each once, with what they do: "Aryan · sales, loan work".
List<({String id, String name, String words})> peopleWords(JobContext c) {
  final order = <String>[];
  final roles = <String, List<String>>{};
  for (final p in c.detail.people) {
    if (!roles.containsKey(p.staffId)) order.add(p.staffId);
    final word = personRoleShort[p.role] ?? p.role.replaceAll('_', ' ');
    final list = roles.putIfAbsent(p.staffId, () => []);
    if (!list.contains(word)) list.add(word);
  }
  return [for (final id in order) (id: id, name: c.name(id), words: roles[id]!.join(', '))];
}

class PeopleSection extends StatelessWidget {
  const PeopleSection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final people = peopleWords(c);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ArkaLabel('People on this job'),
      ArkaGroup(inset: ArkaInset.avatar, children: [
        if (people.isEmpty) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.person, color: ArkaTileColor.soft), title: 'Nobody yet', dense: true),
        for (final p in people) ArkaCell(leading: PersonAvatar(name: p.name), title: p.name, subtitle: p.words, dense: true),
        if (c.canAddPerson)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.addPerson, color: ArkaTileColor.soft),
            title: 'Add a person',
            titleStyle: ArkaType.titleSmall.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600),
            dense: true,
            onTap: () => openJobSheet(context, c.job.id, (_) => AddPersonSheet(c: c), done: 'Added to the job.'),
          ),
      ]),
    ]);
  }
}

class WinPeopleCard extends StatelessWidget {
  const WinPeopleCard({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final people = peopleWords(c);
    return ArkaWinCard(
      title: 'People on this job',
      trailing: c.canAddPerson ? ArkaButton('Add', kind: ArkaButtonKind.tint, small: true, onPressed: () => openJobSheet(context, c.job.id, (_) => AddPersonSheet(c: c), done: 'Added to the job.')) : null,
      children: [
        ArkaRows(children: [
          if (people.isEmpty) const ArkaRow(title: 'Nobody yet', minHeight: 44),
          for (final p in people)
            ArkaRow(
              leading: PersonAvatar(name: p.name, size: ArkaAvatarSize.sm),
              title: '${p.name} · ${p.words}',
              minHeight: 44,
              padding: const EdgeInsets.symmetric(vertical: 8),
            ),
        ]),
      ],
    );
  }
}

// ------------------------------------------------------------------ documents

ArkaTileColor documentTile(JobDocument d) => switch (d.status) {
      'verified' => ArkaTileColor.softGreen,
      'received' => ArkaTileColor.softBlue,
      'rejected' => ArkaTileColor.softRed,
      _ => d.required ? ArkaTileColor.softGold : ArkaTileColor.softGray,
    };

ArkaStatus documentStatus(JobDocument d) => switch (d.status) {
      'verified' => ArkaStatus.ok,
      'received' => ArkaStatus.out,
      'rejected' => ArkaStatus.late,
      _ => d.required ? ArkaStatus.cust : ArkaStatus.wait,
    };

String documentLine(JobContext c, JobDocument d) {
  switch (d.status) {
    case 'verified':
      return 'Verified ${momentDay(d.verifiedAt, now: c.now)} by ${c.name(d.verifiedBy)}';
    case 'received':
      return 'Received ${momentDay(d.receivedAt, now: c.now)} by ${c.name(d.receivedBy)}, to verify';
    case 'rejected':
      return 'Rejected: ${d.rejectReason ?? 'no reason given'}';
  }
  return d.required ? 'Needed for the booking' : 'Optional';
}

/// The documents checklist (Module 3), for those who see ID and bank documents; hidden otherwise.
class DocumentsSection extends StatelessWidget {
  const DocumentsSection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final docs = c.detail.documents;
    if (docs.isEmpty) return const SizedBox.shrink();
    final main = [for (final d in docs) if (!d.inBankFolder) d];
    final bank = [for (final d in docs) if (d.inBankFolder) d];
    final needed = [for (final d in main) if (d.required) d];
    final verified = needed.where((d) => d.status == 'verified').length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Documents', trailing: Text('$verified of ${needed.length} verified', style: ArkaType.label)),
      if (main.isNotEmpty) ArkaGroup(children: [for (final d in main) _DocumentCell(c: c, document: d)]),
      if (bank.isNotEmpty) ...[
        const ArkaLabel('Bank folder'),
        ArkaGroup(children: [for (final d in bank) _DocumentCell(c: c, document: d)]),
      ],
      if (c.acts)
        ArkaGroup(margin: const EdgeInsets.fromLTRB(16, 12, 16, 0), children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.add, color: ArkaTileColor.soft),
            title: 'Add another document',
            titleStyle: ArkaType.titleSmall.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600),
            dense: true,
            onTap: () => openJobSheet(context, c.job.id, (_) => AddDocumentSheet(c: c), done: 'Document added.'),
          ),
        ]),
    ]);
  }
}

class _DocumentCell extends StatelessWidget {
  const _DocumentCell({required this.c, required this.document});

  final JobContext c;
  final JobDocument document;

  @override
  Widget build(BuildContext context) {
    final d = document;
    return ArkaCell(
      leading: ArkaTile(icon: ArkaIcons.document, color: documentTile(d)),
      title: d.label,
      subtitle: documentLine(c, d),
      trailing: ArkaTag(wordFor(documentStatusWords, d.status), status: documentStatus(d), small: true),
      onTap: () => showDocumentSheet(context, c, d),
    );
  }
}

class WinDocumentsCard extends StatelessWidget {
  const WinDocumentsCard({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final docs = c.detail.documents;
    final needed = [for (final d in docs) if (d.required && !d.inBankFolder) d];
    final verified = needed.where((d) => d.status == 'verified').length;
    return ArkaWinCard(
      title: 'Documents',
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (c.acts) ...[
          ArkaButton('Add', kind: ArkaButtonKind.tint, small: true, onPressed: () => openJobSheet(context, c.job.id, (_) => AddDocumentSheet(c: c), done: 'Document added.')),
          const SizedBox(width: 8),
        ],
        Text('$verified of ${needed.length} verified', style: ArkaType.small),
      ]),
      children: [
        ArkaRows(children: [
          for (final d in docs)
            ArkaRow(
              leading: ArkaTile(icon: ArkaIcons.document, color: documentTile(d)),
              title: d.inBankFolder ? '${d.label} · Bank folder' : d.label,
              subtitle: documentLine(c, d),
              trailing: ArkaTag(wordFor(documentStatusWords, d.status), status: documentStatus(d), small: true),
              minHeight: 52,
              onTap: () => showDocumentSheet(context, c, d),
            ),
        ]),
      ],
    );
  }
}

// ------------------------------------------------------------------ service

List<ServiceTicket> sortedTickets(JobContext c) => [...c.detail.tickets]..sort((a, b) {
      if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
      return a.isOpen ? a.dueAt.compareTo(b.dueAt) : b.openedAt.compareTo(a.openedAt);
    });

({String title, String line, ArkaTag tag}) ticketWords(JobContext c, ServiceTicket t) {
  final title = [
    '${wordFor(ticketKindWords, t.kind)} ${t.ticketNo}',
    if (t.category != null) wordFor(ticketCategoryWords, t.category),
  ].join(' · ');
  if (t.isOpen) {
    final reply = t.replyBy;
    final overdue = t.dueAt.isBefore(c.now) || (reply != null && reply.isBefore(c.now));
    final line = [t.description, c.name(t.ownerId), if (reply != null) 'reply by ${momentWords(reply, now: c.now)}', 'due ${momentWords(t.dueAt, now: c.now)}'].join(' · ');
    return (title: title, line: line, tag: overdue ? const ArkaTag('Late', status: ArkaStatus.late, small: true) : const ArkaTag('Open', status: ArkaStatus.cust, small: true));
  }
  final line = [
    t.resolution ?? 'Closed',
    'closed ${momentDay(t.closedAt, now: c.now)} by ${c.name(t.closedBy)}',
    if (t.customerConfirmed == true) 'the customer confirmed',
    if (t.rating != null) 'rated ${t.rating} of 5',
  ].join(' · ');
  return (title: title, line: line, tag: const ArkaTag('Closed', status: ArkaStatus.ok, small: true));
}

/// Service: complaints, AMC visits, portal complaints, inspection defects and the first bill check.
class ServiceSection extends StatelessWidget {
  const ServiceSection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final tickets = sortedTickets(c);
    final open = tickets.where((t) => t.isOpen).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Service', trailing: open == 0 ? null : Text('$open open', style: ArkaType.label)),
      ArkaGroup(children: [
        if (tickets.isEmpty)
          const ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.service, color: ArkaTileColor.softGray),
            title: 'No complaints or visits yet',
            subtitle: 'AMC visits, complaints, portal complaints and inspection defects show here with their clocks',
          ),
        for (final t in tickets)
          Builder(builder: (context) {
            final w = ticketWords(c, t);
            return ArkaCell(
              leading: ArkaTile(icon: ArkaIcons.service, color: t.isOpen ? ArkaTileColor.orange : ArkaTileColor.softGreen),
              title: w.title,
              subtitle: w.line,
              trailing: w.tag,
              onTap: c.canCloseTicket(t) ? () => openJobSheet(context, c.job.id, (_) => CloseTicketSheet(c: c, ticket: t), done: 'Ticket closed.') : null,
            );
          }),
        if (c.canOpenTicket)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.add, color: ArkaTileColor.soft),
            title: 'Open a ticket',
            titleStyle: ArkaType.titleSmall.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600),
            dense: true,
            onTap: () => openJobSheet(context, c.job.id, (_) => OpenTicketSheet(c: c), done: 'Ticket opened. Its owner has the task.'),
          ),
      ]),
    ]);
  }
}

class WinServiceCard extends StatelessWidget {
  const WinServiceCard({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final tickets = sortedTickets(c);
    return ArkaWinCard(
      title: 'Service',
      trailing: c.canOpenTicket ? ArkaButton('Open a ticket', kind: ArkaButtonKind.tint, small: true, onPressed: () => openJobSheet(context, c.job.id, (_) => OpenTicketSheet(c: c), done: 'Ticket opened. Its owner has the task.')) : null,
      children: [
        ArkaRows(children: [
          if (tickets.isEmpty) const ArkaRow(leading: ArkaTile(icon: ArkaIcons.service, color: ArkaTileColor.softGray), title: 'No complaints or visits yet', subtitle: 'AMC visits and complaints show here with their clocks'),
          for (final t in tickets)
            Builder(builder: (context) {
              final w = ticketWords(c, t);
              return ArkaRow(
                leading: ArkaTile(icon: ArkaIcons.service, color: t.isOpen ? ArkaTileColor.orange : ArkaTileColor.softGreen),
                title: w.title,
                subtitle: w.line,
                trailing: w.tag,
                onTap: c.canCloseTicket(t) ? () => openJobSheet(context, c.job.id, (_) => CloseTicketSheet(c: c, ticket: t), done: 'Ticket closed.') : null,
              );
            }),
        ]),
      ],
    );
  }
}

// ------------------------------------------------------------------ cancelling

/// The words of a cancel request: who flagged it, when, why.
String cancelAskedWords(JobContext c, Cancellation x) =>
    '${dayLower(Ist.of(x.askedAt), c.now)} at ${clockWords(x.askedAt)}: ${x.reason}.${x.note == null ? '' : ' "${x.note}"'} Only the owner can cancel a booked job and decide the refund; staff can only flag it.';

/// When a booked customer cancels: anyone on the job flags it; the owner decides on the cancel page.
class CancelSection extends StatelessWidget {
  const CancelSection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final j = c.job;
    final d = c.detail;
    if (j.isCancelled) {
      final x = d.decidedCancel;
      final words = x == null
          ? 'This booking is cancelled. It is never deleted: the reason, the money, the paperwork and the stock stay on it.'
          : [
              'Cancelled ${momentDay(x.decidedAt, now: c.now)} by ${c.name(x.decidedBy)}: ${x.reason}, at ${c.names.stage(x.stageReached)}.',
              if (x.paidAmount != null) 'The customer had paid ${inr(x.paidAmount)}.',
              if ((x.refundAmount ?? 0) > 0)
                'Refund ${inr(x.refundAmount)}${x.refundHow == null ? '' : ' by ${x.refundHow}'}, ${x.refundPaidOn == null ? 'still to pay' : 'paid ${dayWords(x.refundPaidOn, now: c.now)}'}.',
              if ((x.keptAmount ?? 0) > 0) 'Kept ${inr(x.keptAmount)}.',
              if (x.decisionNote != null) '"${x.decisionNote}"',
            ].join(' ');
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const ArkaLabel('Cancelled'),
        ArkaNote(icon: ArkaIcons.close, kind: ArkaNoteKind.red, text: words, margin: const EdgeInsets.symmetric(horizontal: 16)),
        if (c.canMarkRefundPaid)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: ArkaButton('Mark the refund paid', kind: ArkaButtonKind.tint, block: true, onPressed: () => openJobSheet(context, j.id, (_) => RefundPaidSheet(c: c), done: 'Refund marked paid.')),
          ),
      ]);
    }
    if (j.cancelAsked) {
      final x = d.askedCancel;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const ArkaLabel('Cancel asked'),
        ArkaNote(
          icon: ArkaIcons.warning,
          kind: ArkaNoteKind.red,
          strong: x == null ? 'Customer wants to cancel.' : '${c.name(x.askedBy)} flagged Customer wants to cancel',
          text: x == null ? 'Only the owner can cancel a booked job and decide the refund.' : cancelAskedWords(c, x),
          margin: const EdgeInsets.symmetric(horizontal: 16),
        ),
        if (c.canDecideCancel)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: ArkaButton('Decide: keep the job or cancel it', block: true, onPressed: () => context.push('/jobs/${j.id}/cancel')),
          ),
      ]);
    }
    if (!c.canAskCancel) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('If ${firstName(j.customerName)} wants to cancel'),
      ArkaGroup(children: [
        ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.close, color: ArkaTileColor.red),
          title: 'Customer wants to cancel',
          titleStyle: ArkaType.title.copyWith(color: ArkaColors.late),
          subtitle: 'Flag it with the reason; Shravan decides and does the refund',
          onTap: () => openJobSheet(context, j.id, (_) => AskCancelSheet(c: c), done: 'Flagged. Shravan decides.'),
        ),
      ]),
    ]);
  }
}

// ------------------------------------------------------------------ activity

/// The job's activity: every line with who and when, newest first (Module 2's history lines).
class ActivitySection extends StatefulWidget {
  const ActivitySection({super.key, required this.c, this.wide = false});

  final JobContext c;
  final bool wide;

  @override
  State<ActivitySection> createState() => _ActivitySectionState();
}

class _ActivitySectionState extends State<ActivitySection> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final lines = c.detail.timeline;
    if (lines.isEmpty) return const SizedBox.shrink();
    final shown = _all ? lines : lines.take(8).toList();
    final rows = [for (final l in shown) _HistoryLine(c: c, line: l)];
    final more = lines.length > shown.length ? ArkaButton('Show all ${lines.length}', kind: ArkaButtonKind.plain, onPressed: () => setState(() => _all = true)) : null;
    if (widget.wide) {
      return ArkaWinCard(
        title: 'Activity',
        trailing: Text('${lines.length}${lines.length >= 40 ? ', the latest' : ''}', style: ArkaType.small),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        children: [ArkaRows(children: rows), if (more != null) Align(alignment: Alignment.centerLeft, child: more)],
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Activity', trailing: Text('${lines.length}', style: ArkaType.label)),
      ArkaGroup(inset: ArkaInset.none, children: rows),
      if (more != null) Padding(padding: const EdgeInsets.fromLTRB(12, 4, 16, 0), child: Align(alignment: Alignment.centerLeft, child: more)),
    ]);
  }
}

/// .hl: one line of history: what happened, the note in the person's words, and who and when on the right.
class _HistoryLine extends StatelessWidget {
  const _HistoryLine({required this.c, required this.line});

  final JobContext c;
  final TimelineLine line;

  @override
  Widget build(BuildContext context) {
    final l = line;
    return Container(
      color: ArkaColors.card,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(l.summary, style: ArkaType.titleSmall),
            if (l.note != null)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                decoration: BoxDecoration(color: ArkaColors.bg, borderRadius: BorderRadius.circular(10)),
                child: Text('"${l.note}"', style: ArkaType.caption.copyWith(color: ArkaColors.ink)),
              ),
          ]),
        ),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
          if (l.byStaff != null) Text(c.name(l.byStaff), style: ArkaType.tiny.copyWith(fontWeight: FontWeight.w600)),
          Text(momentWords(l.at, now: c.now), style: ArkaType.tiny.copyWith(color: ArkaColors.ink3)),
        ]),
      ]),
    );
  }
}
