import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../people/people_photo.dart';
import 'job_access.dart';
import 'job_issues.dart';
import 'job_outbox.dart';
import 'job_sections.dart';
import 'job_sheets.dart';
import 'job_waits.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'jobs_words.dart';
import 'step_sheets.dart';

/// One stage of a job, as the Stage board draws it: the stage with its owner, the steps (done ones
/// with who and when, the open one with what it needs), the action for the open step's owner (or the
/// owner's close button), a note where the process has one, and the next stage.
class StageScreen extends ConsumerWidget {
  const StageScreen({super.key, required this.id, required this.stage});

  final String id;
  final String stage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final detail = ref.watch(jobDetailProvider(id));
    final names = ref.watch(jobStageNamesProvider).valueOrNull ?? StageNames.fallback;
    ref.watch(jobStepOutboxProvider);
    final wide = ArkaFrame.isWide(context);
    final title = names.numbered(stage);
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
        context.go('/jobs/$id');
      }
    }

    Widget shell(List<Widget> children, {String? name}) => wide
        ? WinNarrow(title: title, sub: name, crumb: WinCrumb(first: 'Jobs', firstPath: '/jobs', name: name ?? 'Job'), onRefresh: refresh, actions: [RefreshButton(onPressed: refresh)], children: children)
        : ArkaPage(navBar: ArkaNavBar(back: 'Job', title: title, onBack: back), onRefresh: refresh, children: [const ArkaGap(6), ...children]);

    return detail.when(
      loading: () => shell(const [LoadingCell('Opening the stage')]),
      error: (e, _) => shell([ErrorCell(title: 'The stage could not load', error: e, onRetry: refresh)]),
      data: (d) {
        if (d == null) return shell(const [ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Not on your list')])]);
        final c = JobContext.watch(ref, d, now);
        return shell(_StageBody(c: c, stage: stage).pieces(context), name: d.job.customerName);
      },
    );
  }
}

class _StageBody {
  _StageBody({required this.c, required this.stage});

  final JobContext c;
  final String stage;

  List<Widget> pieces(BuildContext context) {
    final j = c.job;
    final names = c.names;
    final position = names.position('job', stage);
    final here = names.position('job', j.stage);
    final steps = c.detail.stepsOf(stage);
    final current = stage == j.stage;
    final now = StageNow(c);
    final state = steps.isEmpty && !current ? ArkaStepState.next : stageState(c, position, health: now.status.health);
    final done = steps.where((s) => !s.isTodo).length;
    final JobStep? lead = current ? now.waiting : (steps.isEmpty ? null : steps.first);
    final ownerId = lead?.ownerId;
    final ownerName = c.name(ownerId);
    final role = c.roleOf(ownerId);
    final stageLine = position < here
        ? doneStageLine(stage: stage, job: j, steps: steps, staff: c.staff, visit: c.detail.lastVisit(stage), now: c.now, bank: c.bank)
        : (current ? '$done of ${steps.length} steps done' : futureStageLine(stage: stage, job: j, steps: steps, staff: c.staff, bank: c.bank));
    final next = _after(position);

    return [
      ArkaCard(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        child: Column(children: [
          ArkaStepIcon(icon: stageIcon(position, size: 26), state: state, size: ArkaStepSize.xl),
          Padding(padding: const EdgeInsets.only(top: 16), child: Text(names.stage(stage), style: JobType.stage, textAlign: TextAlign.center)),
          Padding(padding: const EdgeInsets.only(top: 6), child: Text('${j.customerName} · ${j.jobNoText} · $stageLine', style: ArkaType.sub, textAlign: TextAlign.center)),
          if (ownerId != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                PersonAvatar(name: ownerName, size: ArkaAvatarSize.sm),
                const SizedBox(width: 8),
                Flexible(
                  child: Text.rich(
                    TextSpan(children: [
                      const TextSpan(text: 'Owner: '),
                      TextSpan(text: ownerName, style: ArkaType.sub.copyWith(color: ArkaColors.ink, fontWeight: FontWeight.w600)),
                      if (role.isNotEmpty) TextSpan(text: ', $role'),
                    ]),
                    style: ArkaType.sub,
                  ),
                ),
              ]),
            ),
        ]),
      ),
      const ArkaLabel('Steps'),
      if (steps.isEmpty)
        const ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Not on this job', subtitle: 'This stage has no steps on this job')])
      else if (current)
        ArkaGroup(children: stepCells(context, c, now, onStagePage: true))
      else
        ArkaGroup(children: [
          for (final s in steps)
            Builder(builder: (context) {
              final open = s.isTodo && c.openNow(s);
              final view = c.viewOf(s, open: open);
              return StepCell(
                check: view.check,
                title: s.title,
                line: open && view.tag == null && s.kind != 'check' ? stepLine(s: s, staff: c.staff, now: c.now, current: true, extra: 'can be done now') : view.line,
                lineStyle: view.red ? ArkaType.subRed : null,
                above: view.tag == null ? null : Row(children: [Flexible(child: ArkaTag(view.tag!, status: view.tagStatus, small: true))]),
                trailing: view.button ? ArkaButton(stepButtonWords(s), kind: ArkaButtonKind.tint, small: true, onPressed: () => doStep(context, c, s)) : null,
                onTap: () => showStepSheet(context, c, s),
              );
            }),
        ]),
      if (stage == 'discom_approval' && c.addableSteps.isNotEmpty)
        ArkaGroup(margin: const EdgeInsets.fromLTRB(16, 12, 16, 0), children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.add, color: ArkaTileColor.soft),
            title: 'Add a step',
            titleStyle: ArkaType.titleSmall.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600),
            subtitle: joinAnd([for (final r in c.addableSteps) r.title]),
            onTap: () => openJobSheet(context, j.id, (_) => AddStepSheet(c: c), done: 'Step added. Its owner has the task.'),
          ),
        ]),
      if (current) ..._action(context, now),
      if (next != null) ...[
        const ArkaLabel('Next stage'),
        ArkaGroup(inset: ArkaInset.avatar, children: [
          StageCell(
            icon: stageIcon(next.position, size: 20),
            state: ArkaStepState.next,
            title: '${next.position} ${next.label}',
            line: futureStageLine(stage: next.key, job: j, steps: c.detail.stepsOf(next.key), staff: c.staff, bank: c.bank),
            chevron: true,
            onTap: () => context.push('/jobs/${j.id}/stage/${next.key}'),
          ),
        ]),
      ],
      const ArkaGap(30),
    ];
  }

  /// The stage after this one on this job (a stage with no steps is skipped).
  ({String key, String label, int position})? _after(int position) {
    for (final s in c.names.jobStages) {
      if (s.position > position && c.detail.stepsOf(s.key).isNotEmpty) return s;
    }
    return null;
  }

  /// The card under the steps: what the open step's owner does now, or the owner's close button.
  List<Widget> _action(BuildContext context, StageNow now) {
    final j = c.job;
    final s = now.waiting;
    final out = <Widget>[];
    if (s == null) {
      if (c.canMoveOn && now.next != null) {
        out.add(ArkaCard(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Every required step is done', style: ArkaType.titleBold),
            Padding(padding: const EdgeInsets.only(top: 2), child: Text('The job moves on by itself when the last step is ticked; it stayed here, so move it on.', style: ArkaType.sub)),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ArkaButton('Move to ${c.names.numbered(now.next!)}', icon: ArkaIcons.chevron, block: true,
                  onPressed: () => openJobSheet(context, j.id, (_) => MoveOnSheet(c: c, next: now.next!), done: 'Moved to ${c.names.stage(now.next!)}.')),
            ),
          ]),
        ));
      }
      return out;
    }
    final hold = c.detail.holdOf(s.id);
    if (hold != null) {
      final due = hold.dueOn == null ? '' : ' by ${dayIn(hold.dueOn!, c.now)}';
      out.add(ArkaCard(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('On hold: ${lowerFirst(wordFor(issueTypeWords, hold.type))}', style: ArkaType.titleBold),
          Padding(padding: const EdgeInsets.only(top: 2), child: Text('${c.name(hold.fixerId)} fixes it$due. ${s.title} can be done once it is resolved.', style: ArkaType.sub)),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ArkaActions(children: [ArkaButton('Open the issue', icon: ArkaIcons.problem, kind: ArkaButtonKind.tint, onPressed: () => showIssueSheet(context, c, hold))]),
          ),
        ]),
      ));
      return out;
    }
    final queued = c.outbox[s.id];
    if (queued != null && !queued.refused) {
      out.add(ArkaCard(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Waiting to send', style: ArkaType.titleBold),
          Padding(padding: const EdgeInsets.only(top: 2), child: Text('${s.title} was done on this phone ${momentWords(queued.createdAt, now: c.now)}. It goes up by itself when the network returns.', style: ArkaType.sub)),
        ]),
      ));
      return out;
    }
    final guide = stepGuide(s, j, bank: c.bank, sales: c.salesName);
    final mine = c.canDoStep(s) && !c.locked(s);
    final first = firstName(j.customerName);
    final phone = j.customerPhones.isEmpty ? null : j.customerPhones.first;
    final String title;
    final String line;
    final buttons = <Widget>[];
    if (s.clearsByLedger) {
      title = '${c.name(s.ownerId)} follows up the money with $first';
      line = 'It clears by itself once the dues are paid; nobody ticks it. Each payment is a receipt on the Money page.';
      if (c.seesMoney) {
        buttons.add(ArkaButton('Open the money page', icon: ArkaIcons.rupee, kind: ArkaButtonKind.tint, onPressed: () => context.push('/jobs/${j.id}/money')));
      }
    } else if (mine && s.kind == 'check') {
      final w = c.waitOfStep(s);
      title = 'Check: ${s.title}';
      line = 'Waiting on ${w.party} · ${w.words(c.now, withParty: false)}. One tap ends the check: still waiting with the next date, an issue, or done.';
      buttons.add(ArkaButton('Check now', icon: ArkaIcons.later, onPressed: () => doStep(context, c, s)));
    } else if (mine) {
      title = guide.actionTitle ?? capital(stepPhrase(s, j, bank: c.bank));
      line = guide.actionLine ?? guide.what ?? 'Tick it when it is done.';
      if (s.recipeKey == 'agreement_approved' && phone != null) {
        buttons.add(ArkaButton('Call $first', icon: ArkaIcons.call, onPressed: () => dialOrCopy(context, phone, who: j.customerName)));
      }
      final icon = switch (s.recipeKey) {
        'dispatch' || 'serials' || 'install' => ArkaIcons.chevron,
        'agreement_approved' => ArkaIcons.gallery,
        _ => ArkaIcons.check,
      };
      buttons.add(ArkaButton(guide.doneWords, icon: icon, kind: buttons.isEmpty ? ArkaButtonKind.filled : ArkaButtonKind.tint, onPressed: () => doStep(context, c, s)));
    } else if (c.locked(s)) {
      title = 'Locked until the agreement is approved';
      line = 'The portal opens the installation upload once the customer has approved the agreement from their login.';
    } else if (c.canCloseStage) {
      final left = c.detail.currentSteps.where((x) => x.isTodo && !x.optional && !x.noButton).length;
      title = 'Close ${c.names.stage(j.stage)} from the top';
      line = 'The ${left == 1 ? 'step' : '$left steps'} left ${left == 1 ? 'is' : 'are'} ticked as done by you. Only the proof the DISCOM or the bank will want later is asked for.';
      buttons.add(closeStageButton(context, c));
    } else {
      final who = c.name(s.ownerId);
      title = s.kind == 'check' ? '$who checks on the check date' : (s.kind == 'ask' ? '$who asks $first' : "$who's step");
      line = s.kind == 'ask'
          ? 'It is ticked when $first has done it. ${guide.what ?? ''}'.trim()
          : '$who ticks it from My Day or from here; the stage closes by itself when its last step is ticked.';
    }
    out.add(ArkaCard(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: ArkaType.titleBold),
        Padding(padding: const EdgeInsets.only(top: 2), child: Text(line, style: ArkaType.sub)),
        if (buttons.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: ArkaActions(children: buttons)),
      ]),
    ));
    if (guide.note != null) out.add(ArkaNote(icon: ArkaIcons.lock, text: guide.note!));
    if (c.canSkipStep(s) && !mine) {
      out.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: ArkaButton('Not applicable, with a reason', kind: ArkaButtonKind.plain, onPressed: () => openJobSheet(context, j.id, (_) => SkipStepSheet(c: c, step: s), done: '${s.title}: not applicable.')),
      ));
    }
    return out;
  }
}
