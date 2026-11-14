import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/contact.dart';
import '../../core/data/offline.dart';
import '../../core/data/photos.dart';
import '../../core/ui/arka_ui.dart';
import '../outside/outside_widgets.dart';
import 'job_access.dart';
import 'job_issues.dart';
import 'job_outbox.dart';
import 'job_proof.dart';
import 'job_sections.dart';
import 'job_sheets.dart';
import 'job_waits.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'jobs_words.dart';

// A step, from Done to its history (notes 15 to 18): the confirm sheet with the step's proof, the Undo
// bar after Done, the step's own sheet with what was given and every done, reopen and add, Reopen with
// a reason, Add a step for the DISCOM corrections, and the referral ask on WhatsApp.

/// How long the Undo bar stays after Done (the database allows 30 seconds).
const undoSeconds = 10;

// ------------------------------------------------------------------ Done

/// Done on a step: the confirm sheet with its proof. Once saved, the Undo bar shows for 10 seconds;
/// when it was the stage's last required step the job moves on after the bar, so Undo stays possible.
/// With no network the Done is saved on the phone (the outbox) and goes up by itself later; the step
/// shows "Waiting to send" until then. [photos] taken on the step's own page (the loading photo, the
/// labels) start in its first photo field; [note] starts the note (the dispatch list, the serials).
Future<bool> openStepDone(BuildContext context, JobContext c, JobStep s, {String? note, List<StoredPhoto> photos = const []}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final result = await showArkaSheet<Object>(context, builder: (_) => StepDoneSheet(c: c, step: s, note: note, photos: photos));
  if (result == stepQueued) {
    messenger.showSnackBar(SnackBar(content: Text('${s.title}: saved on this phone. It goes up by itself when the network returns.'), duration: const Duration(seconds: 6)));
    return true;
  }
  if (result != true) return false;
  reloadJob(container, c.job.id);
  showUndoBarOn(messenger, container, detail: c.detail, step: s, names: c.names);
  return true;
}

/// The Undo bar after a step was done, on the page of [context].
void showUndoBar(BuildContext context, {required JobDetail detail, required JobStep step, required StageNames names}) =>
    showUndoBarOn(ScaffoldMessenger.of(context), ProviderScope.containerOf(context, listen: false), detail: detail, step: step, names: names);

/// The Undo bar: "Estimate paid: done." with Undo and the seconds left. Undo calls job_step_undo.
/// When the bar goes without Undo and the step closed its stage, the job moves on (job_next_stage).
void showUndoBarOn(ScaffoldMessengerState messenger, ProviderContainer container, {required JobDetail detail, required JobStep step, required StageNames names}) {
  final jobId = detail.job.id;
  final closes = JobsRepository.closesStage(detail, step);
  final stage = names.stage(detail.job.stage);
  final next = detail.nextStage(names);
  messenger.hideCurrentSnackBar();
  final bar = messenger.showSnackBar(SnackBar(
    content: UndoBarContent(
      words: '${step.title}: done.',
      line: closes ? (next == null ? 'The last step of $stage.' : 'The last step of $stage: the job moves on to ${names.stage(next)}.') : null,
      seconds: undoSeconds,
    ),
    duration: const Duration(seconds: undoSeconds),
    action: SnackBarAction(label: 'Undo', onPressed: () => _undo(messenger, container, jobId, step)),
  ));
  bar.closed.then((reason) async {
    if (reason == SnackBarClosedReason.action || !closes) return;
    try {
      final moved = await container.read(jobsRepositoryProvider).moveOnAfter(jobId);
      reloadJob(container, jobId);
      if (moved) messenger.showSnackBar(SnackBar(content: Text(next == null ? '$stage closed.' : '$stage closed. The job moved on to ${names.stage(next)}.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(JobsRepository.explain(e))));
    }
  });
}

Future<void> _undo(ScaffoldMessengerState messenger, ProviderContainer container, String jobId, JobStep step) async {
  try {
    await container.read(jobsRepositoryProvider).stepUndo(step.id);
    reloadJob(container, jobId);
    messenger.showSnackBar(SnackBar(content: Text('Undone: ${step.title} is to do again.')));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(JobsRepository.explain(e)), duration: const Duration(seconds: 6)));
  }
}

/// What the Undo bar says: the step done, a line when it closes the stage, the seconds left and a
/// thin gold bar running out.
class UndoBarContent extends StatefulWidget {
  const UndoBarContent({super.key, required this.words, required this.seconds, this.line});

  final String words;
  final String? line;
  final int seconds;

  @override
  State<UndoBarContent> createState() => _UndoBarContentState();
}

class _UndoBarContentState extends State<UndoBarContent> with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(vsync: this, duration: Duration(seconds: widget.seconds))..forward();

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _time,
      builder: (context, _) {
        final left = (widget.seconds * (1 - _time.value)).ceil();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text(widget.words, style: ArkaType.body.copyWith(color: Colors.white, fontWeight: FontWeight.w600))),
            const SizedBox(width: 8),
            Text('$left s', style: ArkaType.tiny.copyWith(color: const Color(0xB3FFFFFF), fontFeatures: ArkaType.tabular)),
          ]),
          if (widget.line != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(widget.line!, style: ArkaType.sub.copyWith(color: const Color(0xCCFFFFFF)))),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(value: 1 - _time.value, minHeight: 3, color: ArkaColors.gold, backgroundColor: const Color(0x33FFFFFF)),
            ),
          ),
        ]);
      },
    );
  }
}

/// The confirm sheet of Done: what the step is, its proof fields (photos with their count, a number
/// with its unit, a text with its shape, a date, a choice, yes or no) marked Required or Optional, the
/// extra photos any step takes, and a note. Nothing is saved until every required field is in; then
/// job_step_done gets the values, and a refusal names what is missing ("Needs the receipt photo.").
class StepDoneSheet extends ConsumerStatefulWidget {
  const StepDoneSheet({super.key, required this.c, required this.step, this.note, this.photos = const [], this.draft});

  final JobContext c;
  final JobStep step;
  final String? note;
  final List<StoredPhoto> photos;

  /// What is entered so far, from a test.
  final ProofDraft? draft;

  @override
  ConsumerState<StepDoneSheet> createState() => _StepDoneSheetState();
}

class _StepDoneSheetState extends ConsumerState<StepDoneSheet> with SavingState<StepDoneSheet> {
  late final ProofDraft _draft = widget.draft ?? ProofDraft.forStep(widget.c.job.id, widget.step, photos: widget.photos);
  late final TextEditingController _note = TextEditingController(text: widget.note ?? '');
  late final StepGuide _guide = stepGuide(widget.step, widget.c.job, bank: widget.c.bank, sales: widget.c.salesName);

  @override
  void dispose() {
    if (widget.draft == null) _draft.dispose();
    _note.dispose();
    super.dispose();
  }

  Map<String, String> get _words => {
        if (widget.step.recipeKey == 'install_approve') 'not_allowed': 'Only the manager or the owner gives the final approval.',
        'value_required': 'This step needs its values and photos: fill in the ones marked Required.',
        'issue_open': 'An open issue holds this step. Once the issue is resolved, the step can be done.',
      };

  /// Sends the Done; with no network (or a photo kept on the phone) it waits in the outbox instead.
  Future<void> _save() async {
    final wrong = _draft.problem();
    if (wrong != null) return refuse(wrong);
    if (saving) return;
    setState(() {
      saving = true;
      problem = null;
    });
    final s = widget.step;
    try {
      if (_draft.hasPhotosOnPhone) return await _queue();
      await widget.c.repo.stepDone(s.id, note: _note.text, values: _draft.values());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (isOfflineError(e)) return await _queue();
      if (!mounted) return;
      setState(() {
        saving = false;
        problem = JobsRepository.explain(e, _words);
      });
    }
  }

  /// The Done saved on the phone: the photos in the outbox's folder, the rest as it would be sent.
  Future<void> _queue() async {
    final s = widget.step;
    try {
      await queueStepDone(
        ref.read(jobStepOutboxProvider),
        jobId: widget.c.job.id,
        stepId: s.id,
        title: s.title,
        values: _draft.values(),
        photos: _draft.photosOnPhone(),
        note: _note.text,
      );
      if (mounted) Navigator.of(context).pop(stepQueued);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        problem = 'There is no network, and the Done could not be kept on this phone either. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.step;
    final c = widget.c;
    final tolerance = c.settings.capacityTolerancePercent;
    final applied = c.job.systemKw;
    return ArkaSheet(
      title: s.title,
      subtitle: '${c.names.numbered(s.stage)} · ${c.name(s.ownerId)}',
      children: [
        if (_guide.what != null) sheetWords(_guide.what!),
        if (s.recipeKey == 'install' && applied != null)
          sheetWords('Applied ${kw(applied)}: the installed kW must be within ${plainNumber(tolerance)}%, '
              '${plainNumber(applied * (1 - tolerance / 100))} to ${plainNumber(applied * (1 + tolerance / 100))} kW.'),
        if (s.recipeKey == 'referral_ask') ReferralCard(c: c),
        ProofFields(draft: _draft, now: c.now, onProblem: refuse, inArka: c.inArkaKinds),
        const ArkaLabel('Note'),
        ArkaForm(children: [textField('Note (optional)', _note)]),
        ProblemNote(problem),
        sheetButtons(context, save: _guide.doneWords, onSave: _save, saving: saving, icon: ArkaIcons.check),
      ],
    );
  }
}

// ------------------------------------------------------------------ the step's own sheet

/// A step's own sheet, from a tap on it anywhere: where it stands, what was given when it was done
/// (the values and the photos), its wait and its issues, its history from the step lines, and what the
/// person may do now: Done (Check now on a check), Report an issue, Give to, Reopen, Not applicable.
Future<void> showStepSheet(BuildContext context, JobContext c, JobStep s) => showArkaSheet<void>(
      context,
      builder: (sheet) {
        void then(VoidCallback action) {
          Navigator.pop(sheet);
          action();
        }

        final mine = c.canDoStep(s) && !c.locked(s);
        final task = c.taskOf(s);
        return StepSheet(
          c: c,
          step: s,
          onDone: mine ? () => then(() => doStep(context, c, s)) : null,
          onIssue: c.canRaiseIssue(s)
              ? () => then(() => openJobSheet(context, c.job.id, (_) => RaiseIssueSheet(c: c, step: s), done: 'Issue raised. Whoever fixes it has the task.'))
              : null,
          onGive: c.canGive(s) && task != null
              ? () => then(() => openGiveSheet(
                    context,
                    GiveTarget(taskId: task.id, title: s.title, ownerId: task.ownerId ?? s.ownerId, jobLine: '${c.job.customerName} · ${c.job.jobNoText}', place: c.placeOf(s), jobId: c.job.id),
                    c.staff,
                  ))
              : null,
          onPlanTrip: mine && task != null && c.placeOf(s) != null ? () => then(() => GoRouter.of(context).push(planTripPath(task: task.id))) : null,
          onReopen: c.canReopen(s)
              ? () => then(() => openJobSheet(context, c.job.id, (_) => ReopenSheet(c: c, step: s), done: '${s.title}: back to to do. ${c.name(s.ownerId)} has its task again.'))
              : null,
          onSkip: c.canSkipStep(s) ? () => then(() => openJobSheet(context, c.job.id, (_) => SkipStepSheet(c: c, step: s), done: '${s.title}: not applicable.')) : null,
          onClose: () => Navigator.pop(sheet),
        );
      },
    );

class StepSheet extends ConsumerWidget {
  const StepSheet({super.key, required this.c, required this.step, this.onDone, this.onIssue, this.onGive, this.onPlanTrip, this.onReopen, this.onSkip, this.onClose});

  final JobContext c;
  final JobStep step;
  final VoidCallback? onDone;
  final VoidCallback? onIssue;
  final VoidCallback? onGive;
  final VoidCallback? onPlanTrip;
  final VoidCallback? onReopen;
  final VoidCallback? onSkip;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = step;
    final lines = ref.watch(jobStepLinesProvider(c.job.id)).valueOrNull ?? const <TimelineLine>[];
    final events = stepHistory(s, lines);
    final values = proofLines(s.proof, s.values, now: c.now);
    final kept = valuePhotos(s.values, skip: checklistKeys(s.proof));
    final photos = [...kept, if (s.proofPath != null && !kept.contains(s.proofPath)) s.proofPath!];
    final guide = stepGuide(s, c.job, bank: c.bank, sales: c.salesName);
    final issues = [for (final i in c.detail.issues) if (i.stepId == s.id && i.isOpen) i];
    final waiting = c.outbox[s.id];
    final task = c.taskOf(s);
    final isCheck = s.kind == 'check';
    final w = isCheck && s.isTodo && c.openNow(s) ? c.waitOfStep(s) : null;
    final required = [for (final f in s.proof) if (f.required) lowerFirst(f.label)];
    return ArkaSheet(
      title: s.title,
      subtitle: '${c.names.numbered(s.stage)} · ${c.name(s.ownerId)}',
      children: [
        const ArkaGap(14),
        ArkaGroup(children: [_status(s)]),
        if (s.isTodo && guide.what != null) Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 0), child: Text(guide.what!, style: ArkaType.sub)),
        if (waiting != null && s.isTodo) ...[
          const ArkaGap(),
          _OutboxCell(item: waiting, now: c.now),
        ],
        if (w != null) ...[
          const ArkaLabel('The wait'),
          ArkaGroup(inset: ArkaInset.none, children: [
            ArkaKeyValue(label: 'Waiting on', value: capitalFirst(w.party)),
            if (w.since != null) ArkaKeyValue(label: 'Since', value: '${dayWords(w.since, now: c.now)} · day ${w.days}${w.expected == null ? '' : ' of ${w.expected}'}'),
            ArkaKeyValue(label: 'Next check', value: w.nextCheck == null ? 'Not set' : dayWords(w.nextCheck, now: c.now)),
          ]),
        ],
        if (issues.isNotEmpty) ...[
          ArkaLabel('Issues', trailing: Text('${issues.length} open', style: ArkaType.label)),
          ArkaGroup(children: [for (final i in issues) IssueCell(c: c, issue: i)]),
        ],
        if (task != null && s.isTodo && c.placeOf(s) != null && c.meId != null && task.ownerId == c.meId) TakeAlongHint(taskId: task.id, onPlan: onPlanTrip),
        if (s.isDone && (values.isNotEmpty || photos.isNotEmpty)) ...[
          ArkaLabel('What was given', trailing: Text(momentShort(s.doneAt, now: c.now), style: ArkaType.label)),
          if (values.isNotEmpty) ArkaGroup(inset: ArkaInset.none, children: [for (final v in values) AccountRow(label: v.label, amount: v.words, strong: true)]),
          if (photos.isNotEmpty) ...[
            if (values.isNotEmpty) const ArkaGap(),
            ArkaCard(padding: const EdgeInsets.all(12), child: StoredPhotos(photos)),
          ],
        ],
        if (events.isNotEmpty) ...[
          ArkaLabel('History', trailing: Text('${events.length}', style: ArkaType.label)),
          ArkaGroup(children: [for (final e in events) _event(e)]),
        ],
        if (onDone != null || onIssue != null || onGive != null || onReopen != null || onSkip != null) ...[
          const ArkaGap(14),
          ArkaGroup(children: [
            if (onDone != null)
              ArkaCell(
                leading: ArkaTile(icon: isCheck ? ArkaIcons.later : ArkaIcons.check, color: ArkaTileColor.green),
                title: isCheck ? 'Check now' : guide.doneWords,
                subtitle: isCheck
                    ? 'Still waiting with the next date, an issue, or done'
                    : (required.isEmpty ? 'Tick it as done' : 'With its proof: ${joinAnd(required)}'),
                chevron: true,
                onTap: onDone,
              ),
            if (onIssue != null)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.problem, color: ArkaTileColor.red),
                title: 'Report an issue',
                subtitle: 'Something wrong at the bank, the DISCOM or the portal: who fixes it, by when',
                chevron: true,
                onTap: onIssue,
              ),
            if (onGive != null)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.addPerson, color: ArkaTileColor.blue),
                title: 'Give to someone else',
                subtitle: 'The task moves to their My Day, with a one-tap reason',
                chevron: true,
                onTap: onGive,
              ),
            if (onReopen != null)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.refresh, color: ArkaTileColor.orange),
                title: 'Reopen, with a reason',
                subtitle: 'Back to to do; what was given stays in its history',
                chevron: true,
                onTap: onReopen,
              ),
            if (onSkip != null)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.close, color: ArkaTileColor.gray),
                title: 'Not applicable, with a reason',
                subtitle: 'A step this job does not need',
                chevron: true,
                onTap: onSkip,
              ),
          ]),
        ],
        if (onClose != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: ArkaButton('Close', kind: ArkaButtonKind.white, block: true, onPressed: onClose),
          ),
      ],
    );
  }

  Widget _status(JobStep s) {
    final who = c.name(s.ownerId);
    if (s.isDone) {
      return ArkaCell(
        leading: const ArkaCheck(state: ArkaCheckState.done),
        title: s.doneBy == null ? 'Done' : 'Done by ${c.name(s.doneBy)}',
        subtitle: momentWords(s.doneAt, now: c.now),
      );
    }
    if (s.isSkipped) {
      return ArkaCell(
        leading: const ArkaCheck(state: ArkaCheckState.open),
        title: 'Not applicable',
        subtitle: [if (s.doneBy != null) c.name(s.doneBy), if (s.note != null) s.note!].join(' · '),
      );
    }
    final hold = c.detail.holdOf(s.id);
    final String line;
    if (s.clearsByLedger) {
      line = 'Clears by itself when the money is in · $who follows it up';
    } else if (s.doneByItself) {
      line = stepLine(s: s, staff: c.staff, now: c.now, current: true);
    } else if (c.locked(s)) {
      line = 'Locked until the agreement is approved · $who';
    } else if (hold != null) {
      line = 'On hold: issue open · ${c.name(hold.fixerId)} fixes it${hold.dueOn == null ? '' : ' by ${dayIn(hold.dueOn!, c.now)}'}';
    } else if (!c.started(s)) {
      line = 'Starts after ${joinAnd([for (final b in c.waitsFor(s)) b.title])} · $who';
    } else if (!c.openNow(s)) {
      line = 'Opens at ${c.names.numbered(c.startStageOf(s))} · $who';
    } else {
      line = s.kind == 'check' ? '$who checks it on the check date' : '$who does it${s.optional ? ' · Optional' : ''}';
    }
    return ArkaCell(leading: ArkaCheck(state: hold != null ? ArkaCheckState.warn : ArkaCheckState.part), title: hold != null ? 'On hold' : 'To do', subtitle: line);
  }

  Widget _event(StepEvent e) {
    final (IconData icon, ArkaTileColor color, String words) = switch (e.action) {
      'reopened' => (ArkaIcons.refresh, ArkaTileColor.orange, 'Reopened'),
      'skipped' => (ArkaIcons.close, ArkaTileColor.gray, 'Not applicable'),
      'added' => (ArkaIcons.add, ArkaTileColor.blue, 'Added'),
      _ => (ArkaIcons.check, ArkaTileColor.green, 'Done'),
    };
    final summary = proofSummary(step.proof, e.values, now: c.now);
    final photos = valuePhotos(e.values);
    // A history line can run long (a reason, the photos), so the tile stays at the top, as on a timeline.
    return Container(
      color: ArkaColors.card,
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ArkaTile(icon: icon, color: color),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(e.by == null ? words : '$words by ${c.name(e.by)}', style: ArkaType.title),
            Padding(padding: const EdgeInsets.only(top: 2), child: Text(momentWords(e.at, now: c.now), style: ArkaType.sub)),
            if (summary.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(summary, style: ArkaType.sub.copyWith(color: ArkaColors.ink))),
            if (e.reason != null)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                decoration: BoxDecoration(color: ArkaColors.bg, borderRadius: BorderRadius.circular(10)),
                child: Text('"${e.reason}"', style: ArkaType.caption.copyWith(color: ArkaColors.ink)),
              ),
            if (photos.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: StoredPhotos(photos, size: 48)),
          ]),
        ),
      ]),
    );
  }
}

/// A Done kept on this phone: waiting to send, with Send now; or refused by the database, with the
/// reason and Remove, so the step can be done again.
class _OutboxCell extends ConsumerWidget {
  const _OutboxCell({required this.item, required this.now});

  final OutboxItem item;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final box = ref.watch(jobStepOutboxProvider);
    final refused = item.refused;
    return ArkaGroup(children: [
      ArkaCell(
        leading: ArkaTile(icon: ArkaIcons.offline, color: refused ? ArkaTileColor.softRed : ArkaTileColor.softGold),
        title: refused ? 'Done on this phone, not sent' : 'Waiting to send',
        subtitle: refused
            ? JobsRepository.explain(item.error ?? '')
            : 'Done on this phone ${momentWords(item.createdAt, now: now)}; it goes up by itself when the network returns',
        subtitleStyle: refused ? ArkaType.subRed : null,
        trailing: refused
            ? ArkaButton('Remove', kind: ArkaButtonKind.tint, small: true, onPressed: () => box.dismiss(item.id))
            : ArkaButton('Send now', kind: ArkaButtonKind.tint, small: true, onPressed: () => box.flush()),
      ),
    ]);
  }
}

// ------------------------------------------------------------------ Reopen

/// Reopen with a reason (job_step_reopen): back to to do; its values move into the history line and
/// its task opens again for the step's owner.
class ReopenSheet extends StatefulWidget {
  const ReopenSheet({super.key, required this.c, required this.step});

  final JobContext c;
  final JobStep step;

  @override
  State<ReopenSheet> createState() => _ReopenSheetState();
}

class _ReopenSheetState extends State<ReopenSheet> with SavingState<ReopenSheet> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    if (_reason.text.trim().isEmpty) return refuse('Give the reason.');
    save(
      () => widget.c.repo.stepReopen(widget.step.id, _reason.text),
      words: {
        'not_allowed': 'The person who did it reopens it while the stage is open and no later step is done; otherwise someone who may reopen any step.',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final s = widget.step;
    return ArkaSheet(
      title: 'Reopen ${s.title}',
      subtitle: c.names.numbered(s.stage),
      children: [
        sheetWords('Back to to do, with the reason. What was given stays in its history, and ${c.name(s.ownerId)} gets its task again.'),
        const ArkaGap(14),
        ArkaForm(children: [textField('Why it is reopened', _reason, autofocus: true, hint: 'The wrong receipt photo')]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Reopen', onSave: _save, saving: saving, icon: ArkaIcons.refresh),
      ],
    );
  }
}

// ------------------------------------------------------------------ Add a step

/// Add a step by hand (job_step_add): Name correction or Load enhancement at the DISCOM, with the
/// reason. Arka adds them when the lead is won and the bill or the load calls for them; this is for
/// what comes up later.
class AddStepSheet extends StatefulWidget {
  const AddStepSheet({super.key, required this.c});

  final JobContext c;

  @override
  State<AddStepSheet> createState() => _AddStepSheetState();
}

class _AddStepSheetState extends State<AddStepSheet> with SavingState<AddStepSheet> {
  late String? _key = widget.c.addableSteps.isEmpty ? null : widget.c.addableSteps.first.key;
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    final key = _key;
    if (key == null) return refuse('Pick the step.');
    if (_reason.text.trim().isEmpty) return refuse('Give the reason.');
    save(() => widget.c.repo.stepAdd(widget.c.job.id, key, _reason.text), words: {'invalid_value': 'Only the DISCOM corrections are added by hand.'});
  }

  /// "Pankaj · can be done from 1 Booking".
  String _line(RecipeStep r) {
    final c = widget.c;
    String? person;
    for (final s in c.staff.values) {
      if (s.active && s.roleKeys.contains(r.roleKey)) {
        person = s.name;
        break;
      }
    }
    final who = person ?? capital(JobContext.roleWord(r.roleKey));
    final from = r.startStage == null || r.startStage!.isEmpty ? r.stage : r.startStage!;
    return '$who · can be done from ${c.names.numbered(from)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final steps = c.addableSteps;
    return ArkaSheet(
      title: 'Add a step',
      subtitle: 'A correction this job needs at ${discomShort(c.job.discom)}',
      children: [
        sheetWords('Arka adds these when the lead is won, if the bill is in another name or the sanctioned load is short. Add one here when it comes up later.'),
        const ArkaLabel('Which step'),
        if (steps.isEmpty)
          const ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Both are on this job already')])
        else
          ChoiceGroup<String>(choices: [for (final r in steps) (r.key, r.title, _line(r))], value: _key, onPick: (v) => setState(() => _key = v)),
        const ArkaLabel('Why'),
        ArkaForm(children: [textField('The reason', _reason, hint: 'The bill is in the father\'s name')]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Add the step', onSave: _save, saving: saving, icon: ArkaIcons.add),
      ],
    );
  }
}

// ------------------------------------------------------------------ the referral ask

/// The words of the referral ask, when Settings has none yet.
const _referralFallback =
    'Hello {name}, thank you for choosing solar with {company}. If your neighbours or relatives may want solar too, please share their names and numbers with us. {staff}';

/// The referral step's card: the message from Settings (settings.crm.whatsapp.referral_ask) filled in,
/// and Open WhatsApp. Where WhatsApp cannot open (a PC without it), the number and the text to copy.
class ReferralCard extends ConsumerWidget {
  const ReferralCard({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = ref.watch(jobWhatsappTextsProvider).valueOrNull ?? const <String, String>{};
    final company = ref.watch(jobCompanyProvider).valueOrNull;
    final template = (texts['referral_ask'] ?? '').trim().isEmpty ? _referralFallback : texts['referral_ask']!;
    final message = fillTemplate(template, {
      'name': firstName(c.job.customerName),
      'staff': c.meId == null ? null : c.name(c.meId),
      'company': company == null || company.name.isEmpty ? null : company.name,
    });
    final phone = c.job.customerPhones.isEmpty ? null : c.job.customerPhones.first;
    return ArkaCard(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Ask on WhatsApp', style: ArkaType.titleBold),
        Padding(padding: const EdgeInsets.only(top: 4), child: Text('"$message"', style: ArkaType.sub)),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: ArkaButton(
            'Open WhatsApp',
            icon: ArkaIcons.whatsapp,
            kind: ArkaButtonKind.tint,
            block: true,
            onPressed: phone == null
                ? null
                : () async {
                    final opened = await openWhatsApp(phone, text: message);
                    if (!opened && context.mounted) showTextToCopy(context, title: 'WhatsApp did not open', phone: phone, text: message);
                  },
          ),
        ),
      ]),
    );
  }
}

/// The number and the message to copy, where WhatsApp cannot open.
void showTextToCopy(BuildContext context, {required String title, required String phone, required String text}) {
  showArkaSheet<void>(
    context,
    builder: (sheet) => ArkaSheet(
      title: title,
      subtitle: 'Send it from the phone: the number and the message are here',
      children: [
        const ArkaGap(14),
        ArkaGroup(inset: ArkaInset.none, children: [ArkaKeyValue(label: 'Number', value: spacedPhone(phone))]),
        const ArkaGap(),
        ArkaCard(child: Text(text, style: ArkaType.body)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: ArkaActions(children: [
            ArkaButton('Copy the message', icon: ArkaIcons.document, block: true, onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (sheet.mounted) Navigator.pop(sheet);
            }),
            ArkaButton('Close', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet)),
          ]),
        ),
      ],
    ),
  );
}
