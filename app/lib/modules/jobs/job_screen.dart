import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import 'check_sheets.dart';
import 'job_access.dart';
import 'job_issues.dart';
import 'job_outbox.dart';
import 'job_sections.dart';
import 'job_sheets.dart';
import 'job_team.dart';
import 'jobs_format.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'jobs_words.dart';
import 'step_sheets.dart';

/// The job page. On the phone as the Job board draws it: the customer, the quick actions, the 9
/// stages, the stage now with one line and its steps, money, the loan track, all stages, people,
/// documents, service, cancelling and the activity. On Windows as the JobWin board: the header card
/// with the wide stepper, the stages and steps on the left, money, the loan and people on the right.
class JobScreen extends ConsumerStatefulWidget {
  const JobScreen({super.key, required this.id, this.openStepId, this.openIssueId});

  final String id;

  /// From a task in My Day (`?step=` or `?issue=`): the sheet to open once the job is in. A Check step opens
  /// its check (Waiting, Issue, Done), any other step its own sheet; an issue opens the issue.
  final String? openStepId;
  final String? openIssueId;

  @override
  ConsumerState<JobScreen> createState() => _JobScreenState();
}

class _JobScreenState extends ConsumerState<JobScreen> {
  bool _opened = false;

  String get id => widget.id;

  /// Opens the step or issue the link names, once, after the page is drawn with who is signed in and the
  /// team's names (until then the sheet would not know whose the step is). A step or issue that is not on
  /// the job any more (done, resolved) leaves the page as it is.
  void _openNamed(JobContext c) {
    if (_opened || (widget.openStepId == null && widget.openIssueId == null)) return;
    if (c.meId == null || c.staff.isEmpty || c.recipe.isEmpty) return; // the next build, once they are in
    _opened = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final issue = widget.openIssueId == null ? null : c.detail.issues.where((i) => i.id == widget.openIssueId).firstOrNull;
      if (issue != null) {
        showIssueSheet(context, c, issue);
        return;
      }
      final step = widget.openStepId == null ? null : c.detail.steps.where((s) => s.id == widget.openStepId).firstOrNull;
      if (step == null) return;
      if (step.kind == 'check' && c.canDoStep(step)) {
        openCheckSheet(context, c, step);
      } else {
        showStepSheet(context, c, step);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final detail = ref.watch(jobDetailProvider(id));
    final wide = ArkaFrame.isWide(context);
    // Dones kept on this phone go up from here too (the outbox's sender for job steps)
    ref.watch(jobStepOutboxProvider);
    Future<void> refresh() async {
      ref.invalidate(jobDetailProvider(id));
      try {
        await ref.read(jobDetailProvider(id).future);
      } catch (_) {
        // the page shows the error itself
      }
    }

    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/jobs');
      }
    }

    Widget phoneShell(List<Widget> children) => ArkaPage(navBar: ArkaNavBar(back: 'Jobs', onBack: back), onRefresh: refresh, children: [const ArkaGap(8), ...children]);
    Widget winShell(String sub, Widget child) => ArkaWinPage(onRefresh: refresh, children: [
          const WinCrumb(first: 'Jobs', firstPath: '/jobs', name: 'Job'),
          ArkaTop(title: 'Job', sub: sub, actions: [RefreshButton(onPressed: refresh)]),
          child,
        ]);

    return detail.when(
      loading: () => wide
          ? winShell('Opening the job', ArkaWinCard(children: [Text('Opening the job', style: ArkaType.winBody)]))
          : phoneShell(const [LoadingCell('Opening the job')]),
      error: (e, _) => wide
          ? winShell('The job could not load', ArkaWinCard(children: [Text(JobsRepository.explain(e), style: ArkaType.winBody)]))
          : phoneShell([ErrorCell(title: 'The job could not load', error: e, onRetry: refresh)]),
      data: (d) {
        if (d == null) {
          const words = 'This job is not on your list. It may belong to another team, or it is no longer there.';
          return wide
              ? winShell('Not on your list', ArkaWinCard(children: [Text(words, style: ArkaType.winBody)]))
              : phoneShell(const [ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Not on your list', subtitle: words)])]);
        }
        final c = JobContext.watch(ref, d, now);
        _openNamed(c);
        return wide ? _WindowsJob(c: c, onRefresh: refresh) : _PhoneJob(c: c, onRefresh: refresh, onBack: back);
      },
    );
  }
}

/// "STG-2026-045 · 3 kW on-grid · SBI loan" and "Shastripuram · Torrent Power".
List<String> jobLines(JobContext c, {bool oneLine = false}) {
  final j = c.job;
  final pay = j.isLoan ? '${c.bank ?? 'Bank'} loan' : (j.isCommercial ? 'commercial, own funds' : 'own funds');
  final first = [j.jobNoText, j.systemWords, if (!oneLine) pay];
  final second = [if (j.customerArea != null) j.customerArea!, if (j.discom != null) j.discom!];
  if (oneLine) return [[...first, if (j.discom != null) j.discom!, pay, if (j.customerArea != null) '${j.customerArea}, Agra'].join(' · ')];
  return [first.join(' · '), second.join(' · ')];
}

/// The phone job page.
class _PhoneJob extends StatelessWidget {
  const _PhoneJob({required this.c, required this.onRefresh, required this.onBack});

  final JobContext c;
  final Future<void> Function() onRefresh;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final j = c.job;
    final now = StageNow(c);
    final phone = j.customerPhones.isEmpty ? null : j.customerPhones.first;
    return ArkaPage(
      navBar: ArkaNavBar(back: 'Jobs', onBack: onBack, actions: [ArkaIconButton(icon: ArkaIcons.menu, label: 'More', onPressed: () => showJobMenu(context, c))]),
      onRefresh: onRefresh,
      children: [
        JobHeader(name: j.customerName, lines: jobLines(c)),
        ArkaQuickActions(children: [
          ArkaQuickAction(icon: ArkaIcons.call, label: 'Call', onTap: phone == null ? null : () => dialOrCopy(context, phone, who: j.customerName)),
          ArkaQuickAction(icon: ArkaIcons.whatsapp, label: 'WhatsApp', onTap: phone == null ? null : () => whatsappOrCopy(context, phone, who: j.customerName)),
          ArkaQuickAction(icon: ArkaIcons.badgeCheck, label: 'Tracking', onTap: () => copyWords(context, j.trackingCode, 'The page code is copied.')),
          ArkaQuickAction(
            icon: ArkaIcons.note,
            label: 'Add a note',
            onTap: c.readOnly ? null : () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notes on a job come with the next database sprint.'))),
          ),
        ]),
        ...jobPageNotes(c),
        _Progress(c: c, now: now),
        const ArkaLabel('Now'),
        NowCard(c: c, now: now),
        IssuesSection(c: c),
        MoneySection(c: c),
        LoanSection(c: c),
        AllStages(c: c, now: now),
        TeamSection(c: c),
        PeopleSection(c: c),
        DocumentsSection(c: c),
        ServiceSection(c: c),
        CancelSection(c: c),
        ActivitySection(c: c),
      ],
    );
  }
}

/// The white band under the header: "Net meter · stage 6 of 9", the tag, the 9 stages, and the
/// count with what comes next.
class _Progress extends StatelessWidget {
  const _Progress({required this.c, required this.now});

  final JobContext c;
  final StageNow now;

  @override
  Widget build(BuildContext context) {
    final total = c.names.stageCount;
    final pos = now.position;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      color: ArkaColors.card,
      padding: const EdgeInsets.fromLTRB(10, 16, 10, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 16),
          child: Row(children: [
            Expanded(child: Text('${c.names.stage(c.job.stage)} · stage $pos of $total', style: ArkaType.titleBold)),
            const SizedBox(width: 8),
            ArkaTag(now.headerTag, status: now.color),
          ]),
        ),
        ArkaStepper(steps: [
          for (var n = 1; n <= total; n++) ArkaStep(icon: stageIcon(n, size: 16), state: stageState(c, n, health: now.status.health)),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 0),
          child: Row(children: [
            Expanded(child: Text(c.job.isCancelled ? 'Cancelled at stage $pos' : '${pos - 1} of $total stages done', style: ArkaType.sub)),
            if (now.next != null) Text('Next: ${c.names.stage(now.next!)}', style: ArkaType.sub),
          ]),
        ),
      ]),
    );
  }
}

/// The Windows job page.
class _WindowsJob extends StatelessWidget {
  const _WindowsJob({required this.c, required this.onRefresh});

  final JobContext c;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final j = c.job;
    final now = StageNow(c);
    final phone = j.customerPhones.isEmpty ? null : j.customerPhones.first;
    final asked = c.detail.askedCancel;
    return ArkaWinPage(
      onRefresh: onRefresh,
      children: [
        WinCrumb(first: 'Jobs', firstPath: '/jobs', name: j.customerName),
        ArkaWinCard(children: [
          Row(children: [
            const JobPhoto(),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(j.customerName, style: JobType.nameWin),
                Text(jobLines(c, oneLine: true).first, style: ArkaType.small),
              ]),
            ),
            const SizedBox(width: 16),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ArkaButton('Call', icon: ArkaIcons.call, kind: ArkaButtonKind.tint, small: true, onPressed: phone == null ? null : () => dialOrCopy(context, phone, who: j.customerName)),
              ArkaButton('WhatsApp', icon: ArkaIcons.whatsapp, kind: ArkaButtonKind.tint, small: true, onPressed: phone == null ? null : () => whatsappOrCopy(context, phone, who: j.customerName)),
              if (!c.readOnly)
                ArkaButton('Add a note', icon: ArkaIcons.note, kind: ArkaButtonKind.tint, small: true, onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notes on a job come with the next database sprint.')))),
              ArkaButton('Customer page', small: true, onPressed: () => copyWords(context, j.trackingCode, 'The page code is copied.')),
              ArkaIconButton(icon: ArkaIcons.menu, label: 'More', onPressed: () => showJobMenu(context, c)),
            ]),
          ]),
          const SizedBox(height: 16),
          ArkaStepperWide(steps: [
            for (final st in c.names.jobStages)
              ArkaStep(
                icon: stageIcon(st.position, size: 20),
                state: stageState(c, st.position, health: now.status.health),
                label: '${st.position} ${st.key == 'discom_approval' ? 'Approval' : st.label}',
              ),
          ]),
        ]),
        ...jobPageNotes(c, margin: EdgeInsets.zero),
        if (j.cancelAsked)
          ArkaNote(
            icon: ArkaIcons.warning,
            kind: ArkaNoteKind.red,
            strong: asked == null ? 'Customer wants to cancel.' : '${c.name(asked.askedBy)} flagged Customer wants to cancel',
            text: asked == null ? 'Only the owner can cancel a booked job and decide the refund.' : cancelAskedWords(c, asked),
            margin: EdgeInsets.zero,
          ),
        if (c.canDecideCancel)
          Align(alignment: Alignment.centerLeft, child: ArkaButton('Decide: keep the job or cancel it', small: true, onPressed: () => context.push('/jobs/${j.id}/cancel'))),
        ArkaWinColumns(flex: const [8, 5], children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _WinStages(c: c, now: now),
            const SizedBox(height: 16),
            ActivitySection(c: c, wide: true),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (c.detail.issues.isNotEmpty) ...[WinIssuesCard(c: c), const SizedBox(height: 16)],
            if (c.detail.payments.isNotEmpty) ...[WinMoneyCard(c: c), const SizedBox(height: 16)],
            if (c.detail.loan != null) ...[WinLoanCard(c: c), const SizedBox(height: 16)],
            WinTeamCard(c: c),
            const SizedBox(height: 16),
            WinPeopleCard(c: c),
            if (c.detail.documents.isNotEmpty) ...[const SizedBox(height: 16), WinDocumentsCard(c: c)],
            const SizedBox(height: 16),
            WinServiceCard(c: c),
            if (j.isCancelled) ...[const SizedBox(height: 16), _WinCancelled(c: c)],
            if (!j.isCancelled && !j.cancelAsked && c.canAskCancel) ...[
              const SizedBox(height: 16),
              ArkaWinCard(children: [
                ArkaRow(
                  leading: const ArkaTile(icon: ArkaIcons.close, color: ArkaTileColor.red),
                  title: 'Customer wants to cancel',
                  subtitle: 'Flag it with the reason; Shravan decides and does the refund',
                  trailing: ArkaButton('Flag it', kind: ArkaButtonKind.tint, small: true, onPressed: () => openJobSheet(context, j.id, (_) => AskCancelSheet(c: c), done: 'Flagged. Shravan decides.')),
                  padding: EdgeInsets.zero,
                  minHeight: 0,
                ),
              ]),
            ],
          ]),
        ]),
      ],
    );
  }
}

/// The white card of stages and steps on Windows: a row per stage, the stage now in soft gold with its
/// one line, its tag and the owner's close button, and its steps under it.
class _WinStages extends StatelessWidget {
  const _WinStages({required this.c, required this.now});

  final JobContext c;
  final StageNow now;

  @override
  Widget build(BuildContext context) {
    final here = now.position;
    final rows = <Widget>[];
    for (final st in c.names.jobStages) {
      final steps = c.detail.stepsOf(st.key);
      final onJob = steps.isNotEmpty || st.position == here;
      final isNow = st.position == here;
      final String line;
      if (!onJob) {
        line = 'Not on this job';
      } else if (st.position < here) {
        line = doneStageLine(stage: st.key, job: c.job, steps: steps, staff: c.staff, visit: c.detail.lastVisit(st.key), now: c.now, bank: c.bank);
      } else if (isNow) {
        line = c.job.isCancelled ? 'Stopped here · ${now.done} of ${steps.length} steps done' : '${now.line} · ${now.done} of ${steps.length} steps done';
      } else {
        line = futureStageLine(stage: st.key, job: c.job, steps: steps, staff: c.staff, bank: c.bank);
      }
      rows.add(WinStageRow(
        icon: stageIcon(st.position, size: 20),
        state: !onJob ? ArkaStepState.next : stageState(c, st.position, health: now.status.health),
        title: '${st.position} ${st.label}',
        line: line,
        now: isNow,
        trailing: isNow
            ? Row(mainAxisSize: MainAxisSize.min, children: [
                ArkaTag(now.headerTag, status: now.color),
                if (c.canCloseStage) ...[
                  const SizedBox(width: 8),
                  ArkaButton('Close the stage', kind: ArkaButtonKind.tint, small: true,
                      onPressed: () => openJobSheet(context, c.job.id, (_) => CloseStageSheet(c: c), done: '${c.names.stage(c.job.stage)} closed. The job moved on.')),
                ],
              ])
            : null,
        onTap: onJob ? () => context.push('/jobs/${c.job.id}/stage/${st.key}') : null,
      ));
      if (isNow) {
        for (final s in [...steps, ...now.others]) {
          final elsewhere = s.stage != c.job.stage;
          final open = s.isTodo && (s.id == now.waiting?.id || elsewhere);
          final view = c.viewOf(s, open: open);
          final from = !elsewhere ? null : (c.names.position('job', s.stage) < here ? 'reopened, from ${c.names.numbered(s.stage)}' : 'from ${c.names.numbered(s.stage)}, can be done now');
          rows.add(WinStepRow(
            check: view.check,
            title: s.title,
            line: [view.line, if (c.locked(s)) 'locked until the agreement is approved' else if (from != null && view.tag == null) from].join(' · '),
            red: view.red,
            trailing: view.button || view.tag != null
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    if (view.tag != null) ArkaTag(view.tag!, status: view.tagStatus, small: true),
                    if (view.tag != null && view.button) const SizedBox(width: 8),
                    if (view.button) ArkaButton(stepButtonWords(s), kind: ArkaButtonKind.tint, small: true, onPressed: () => doStep(context, c, s)),
                  ])
                : null,
            onTap: () => showStepSheet(context, c, s),
          ));
        }
        if (c.canMoveOn && now.next != null) {
          rows.add(Padding(
            padding: const EdgeInsets.fromLTRB(72, 10, 16, 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ArkaButton('Move to ${c.names.numbered(now.next!)}', kind: ArkaButtonKind.tint, small: true,
                  onPressed: () => openJobSheet(context, c.job.id, (_) => MoveOnSheet(c: c, next: now.next!), done: 'Moved to ${c.names.stage(now.next!)}.')),
            ),
          ));
        }
      }
    }
    return Container(
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.widget)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(children: [
            Expanded(child: Text('Stages and steps', style: ArkaType.winCardTitle)),
            Text('Click a stage to open it', style: ArkaType.tiny),
          ]),
        ),
        ArkaRows(children: rows),
      ]),
    );
  }
}

/// The cancelled job's card on Windows.
class _WinCancelled extends StatelessWidget {
  const _WinCancelled({required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final x = c.detail.decidedCancel;
    final words = x == null
        ? 'This booking is cancelled. It is never deleted: the reason, the money, the paperwork and the stock stay on it.'
        : [
            'Cancelled ${momentDay(x.decidedAt, now: c.now)} by ${c.name(x.decidedBy)}: ${x.reason}, at ${c.names.stage(x.stageReached)}.',
            if ((x.refundAmount ?? 0) > 0)
              'Refund ${inr(x.refundAmount)}${x.refundHow == null ? '' : ' by ${x.refundHow}'}, ${x.refundPaidOn == null ? 'still to pay' : 'paid ${dayWords(x.refundPaidOn, now: c.now)}'}.',
            if ((x.keptAmount ?? 0) > 0) 'Kept ${inr(x.keptAmount)}.',
          ].join(' ');
    return ArkaWinCard(
      title: 'Cancelled',
      trailing: c.canMarkRefundPaid ? ArkaButton('Refund paid', kind: ArkaButtonKind.tint, small: true, onPressed: () => openJobSheet(context, c.job.id, (_) => RefundPaidSheet(c: c), done: 'Refund marked paid.')) : null,
      children: [Text(words, style: ArkaType.winBody)],
    );
  }
}

/// The notes at the top of a job page: read only (View everything), and the copy saved on this phone
/// when there is no network.
List<Widget> jobPageNotes(JobContext c, {EdgeInsets margin = const EdgeInsets.fromLTRB(16, 12, 16, 0)}) => [
      if (c.readOnly)
        ArkaNote(
          icon: ArkaIcons.lock,
          kind: ArkaNoteKind.blue,
          strong: 'Read only.',
          text: 'You see everything on this job; nothing here changes from your login.',
          margin: margin,
        ),
      if (c.detail.savedAt != null)
        ArkaNote(
          icon: ArkaIcons.offline,
          kind: ArkaNoteKind.gold,
          strong: 'No network.',
          text: 'This is the copy saved on this phone ${momentWords(c.detail.savedAt, now: c.now)}. A step done now waits on the phone and goes up by itself.',
          margin: margin,
        ),
    ];
