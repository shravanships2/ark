import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import '../people/people_photo.dart';
import 'job_access.dart';
import 'job_proof.dart';
import 'job_sheets.dart';
import 'job_waits.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';

// Issues and Give to (testing notes 39 and 42): a problem found at the bank, the DISCOM or the portal
// raised from a step or a check, with who fixes it and by when; the step on hold while it is open; the
// job's open issues with their owner and age; Resolve, Give and Cancel. And Give to: an outside task to
// someone else, with a one-tap reason and how much of the job's work goes with it.

// ------------------------------------------------------------------ words

/// "Document missing · Bank query".
String issueTitle(JobIssue i) => '${wordFor(issueTypeWords, i.type)} · ${wordFor(issueSourceWords, i.source)}';

/// The step an issue is on, when it is on this job.
JobStep? issueStep(JobContext c, JobIssue i) {
  for (final s in c.detail.steps) {
    if (s.id == i.stepId) return s;
  }
  return null;
}

/// The line under an issue: what is wrong in the person's words, the step, who fixes it and by when,
/// and how long it has held the job.
String issueLine(JobContext c, JobIssue i, {bool withStep = true}) {
  final step = withStep ? issueStep(c, i) : null;
  if (!i.isOpen) {
    final by = i.isCancelled ? 'Cancelled' : 'Resolved${i.resolvedBy == null ? '' : ' by ${c.name(i.resolvedBy)}'}';
    return [
      if (step != null) step.title,
      '$by ${momentDay(i.resolvedAt, now: c.now)}'.trim(),
      if (!i.isCancelled) issueAge(i, c.now),
    ].join(' · ');
  }
  final due = i.dueOn == null ? '' : ' by ${dayIn(i.dueOn!, c.now)}';
  return [
    if (i.note != null && i.note!.trim().isNotEmpty) '"${i.note!.trim()}"',
    if (step != null) step.title,
    '${c.name(i.fixerId)} fixes it$due',
    issueAge(i, c.now),
  ].join(' · ');
}

/// The tag of an issue: holds the step, open (a small one), resolved or cancelled.
ArkaTag issueTag(JobIssue i, DateTime now) {
  if (i.isCancelled) return const ArkaTag('Cancelled', status: ArkaStatus.wait, small: true);
  if (!i.isOpen) return const ArkaTag('Resolved', status: ArkaStatus.ok, small: true);
  if (issueLate(i, now)) return const ArkaTag('Past its date', status: ArkaStatus.late, small: true);
  return i.holdsStep ? const ArkaTag('Holds the step', status: ArkaStatus.late, small: true) : const ArkaTag('Small, open', status: ArkaStatus.cust, small: true);
}

ArkaTileColor _issueTile(JobIssue i) => !i.isOpen ? ArkaTileColor.softGreen : (i.holdsStep ? ArkaTileColor.softRed : ArkaTileColor.softGold);

/// The job's sales executive: the one who gets what the customer must give.
String? salesIdOf(JobContext c) {
  for (final p in c.detail.people) {
    if (p.role == 'sales_executive') return p.staffId;
  }
  return c.job.bookedBy;
}

/// The job's document coordinator: on the job for the documents, else the first holder of the role.
String? documentsIdOf(JobContext c) {
  for (final p in c.detail.people) {
    if (p.role == 'documents') return p.staffId;
  }
  for (final s in c.staff.values) {
    if (s.active && s.roleKeys.contains('doc_coordinator')) return s.id;
  }
  return null;
}

// ------------------------------------------------------------------ on the job page

/// One issue as a cell: what is wrong, who fixes it, by when, how long it has held the job.
class IssueCell extends StatelessWidget {
  const IssueCell({super.key, required this.c, required this.issue, this.withStep = false});

  final JobContext c;
  final JobIssue issue;
  final bool withStep;

  @override
  Widget build(BuildContext context) {
    final i = issue;
    return ArkaCell(
      leading: ArkaTile(icon: ArkaIcons.problem, color: _issueTile(i)),
      title: issueTitle(i),
      subtitle: issueLine(c, i, withStep: withStep),
      subtitleStyle: issueLate(i, c.now) ? ArkaType.subRed : null,
      trailing: issueTag(i, c.now),
      onTap: () => showIssueSheet(context, c, i),
    );
  }
}

/// The job's issues on the phone: the open ones with their owner and age, then the last few closed.
class IssuesSection extends StatelessWidget {
  const IssuesSection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final all = c.detail.issues;
    if (all.isEmpty) return const SizedBox.shrink();
    final open = [for (final i in all) if (i.isOpen) i];
    final closed = [for (final i in all) if (!i.isOpen) i].take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Issues', trailing: Text(open.isEmpty ? 'none open' : '${open.length} open', style: ArkaType.label)),
      ArkaGroup(children: [for (final i in [...open, ...closed]) IssueCell(c: c, issue: i, withStep: true)]),
    ]);
  }
}

/// The job's issues on Windows.
class WinIssuesCard extends StatelessWidget {
  const WinIssuesCard({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final all = c.detail.issues;
    final open = [for (final i in all) if (i.isOpen) i];
    final closed = [for (final i in all) if (!i.isOpen) i].take(3).toList();
    return ArkaWinCard(
      title: 'Issues',
      trailing: Text(open.isEmpty ? 'None open' : '${open.length} open', style: ArkaType.small),
      children: [
        ArkaRows(children: [
          for (final i in [...open, ...closed])
            ArkaRow(
              leading: ArkaTile(icon: ArkaIcons.problem, color: _issueTile(i)),
              title: issueTitle(i),
              subtitle: issueLine(c, i),
              trailing: issueTag(i, c.now),
              minHeight: 52,
              onTap: () => showIssueSheet(context, c, i),
            ),
        ]),
      ],
    );
  }
}

/// An issue's own sheet: what is wrong, who raised it and when, who fixes it by when, whether it holds
/// the step, how it was resolved; and Resolve, Give to someone else, Cancel for those who may.
Future<void> showIssueSheet(BuildContext context, JobContext c, JobIssue i) => showArkaSheet<void>(
      context,
      builder: (sheet) {
        void run(WidgetBuilder builder, String done) {
          Navigator.pop(sheet);
          openJobSheet(context, c.job.id, builder, done: done);
        }

        final step = issueStep(c, i);
        final now = c.now;
        return ArkaSheet(
          title: wordFor(issueTypeWords, i.type),
          subtitle: [wordFor(issueSourceWords, i.source), if (step != null) step.title].join(' · '),
          children: [
            const ArkaGap(14),
            ArkaGroup(inset: ArkaInset.none, children: [
              if (i.note != null && i.note!.trim().isNotEmpty) ArkaKeyValue(label: 'What is wrong', value: i.note!.trim()),
              ArkaKeyValue(label: 'Raised', value: '${momentWords(i.raisedAt, now: now)}${i.raisedBy == null ? '' : ' by ${c.name(i.raisedBy)}'}'),
              ArkaKeyValue(label: 'Fixes it', value: '${c.name(i.fixerId)}${i.dueOn == null ? '' : ', by ${dayIn(i.dueOn!, now)}'}'),
              ArkaKeyValue(label: 'The step', value: !i.isOpen ? 'Free again' : (i.holdsStep ? 'On hold until it is resolved' : 'Not held: a small issue')),
              ArkaKeyValue(label: 'Time', value: issueAge(i, now)),
              if (i.resolvedAt != null) ArkaKeyValue(label: i.isCancelled ? 'Cancelled' : 'Resolved', value: '${momentWords(i.resolvedAt, now: now)}${i.resolvedBy == null ? '' : ' by ${c.name(i.resolvedBy)}'}'),
              if (i.resolutionNote != null && i.resolutionNote!.trim().isNotEmpty) ArkaKeyValue(label: i.isCancelled ? 'Why' : 'What was done', value: i.resolutionNote!.trim()),
            ]),
            if (i.photos.isNotEmpty || i.resolutionPhotos.isNotEmpty) ...[
              const ArkaGap(),
              ArkaCard(padding: const EdgeInsets.all(12), child: StoredPhotos([...i.photos, ...i.resolutionPhotos])),
            ],
            if (c.canResolve(i) || c.canGiveIssue(i) || c.canCancelIssue(i)) ...[
              const ArkaGap(14),
              ArkaGroup(children: [
                if (c.canResolve(i))
                  ArkaCell(
                    leading: const ArkaTile(icon: ArkaIcons.check, color: ArkaTileColor.green),
                    title: 'Resolved',
                    subtitle: '${c.name(step?.ownerId)} is told and gets the next task with a new check date',
                    chevron: true,
                    onTap: () => run((_) => ResolveIssueSheet(c: c, issue: i), 'Resolved. ${c.name(step?.ownerId)} has the next task.'),
                  ),
                if (c.canGiveIssue(i))
                  ArkaCell(
                    leading: const ArkaTile(icon: ArkaIcons.addPerson, color: ArkaTileColor.blue),
                    title: 'Give to someone else',
                    subtitle: 'Another person fixes it, with a reason',
                    chevron: true,
                    onTap: () => run((_) => GiveIssueSheet(c: c, issue: i), 'Given. The new person has the task.'),
                  ),
                if (c.canCancelIssue(i))
                  ArkaCell(
                    leading: const ArkaTile(icon: ArkaIcons.close, color: ArkaTileColor.gray),
                    title: 'Cancel it',
                    subtitle: 'Raised by mistake, with the reason',
                    chevron: true,
                    onTap: () => run((_) => CancelIssueSheet(c: c, issue: i), 'Issue cancelled.'),
                  ),
              ]),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: ArkaButton('Close', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet)),
            ),
          ],
        );
      },
    );

// ------------------------------------------------------------------ pickers

/// A list of people, one picked: the avatar, the name, their roles; [proposed] carries a small tag.
class PersonPicker extends StatelessWidget {
  const PersonPicker({super.key, required this.people, required this.value, required this.onPick, this.proposed, this.proposedWords = 'Proposed'});

  final List<StaffInfo> people;
  final String? value;
  final ValueChanged<String> onPick;
  final String? proposed;
  final String proposedWords;

  @override
  Widget build(BuildContext context) {
    return ArkaGroup(inset: ArkaInset.avatar, children: [
      for (final p in people)
        ArkaCell(
          leading: PersonAvatar(staffId: p.id, name: p.name, size: ArkaAvatarSize.sm),
          title: p.name,
          subtitle: p.roleNames.isEmpty ? null : p.roleNames.join(', '),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (p.id == proposed) ...[ArkaTag(proposedWords, status: ArkaStatus.mint, small: true), const SizedBox(width: 10)],
            ArkaCheck(state: value == p.id ? ArkaCheckState.done : ArkaCheckState.open),
          ]),
          dense: true,
          onTap: () => onPick(p.id),
        ),
    ]);
  }
}

/// The one-tap reasons of Give to, as chips.
Widget giveReasonChips(String? value, ValueChanged<String> onPick) => ArkaChips(children: [
      for (final r in giveReasonWords.entries) ArkaChip(r.value, state: value == r.key ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => onPick(r.key)),
    ]);

// ------------------------------------------------------------------ Report an issue

/// Report an issue from a step or a check (note 42): where it came from, what is wrong (a type and a
/// line in the person's own words), a photo if there is one, who fixes it (proposed from the type,
/// changeable) and by when. It holds the step unless marked small. From a check it is the check's
/// answer (job_step_check with the issue); from a step, issue_raise.
class RaiseIssueSheet extends ConsumerStatefulWidget {
  const RaiseIssueSheet({super.key, required this.c, required this.step, this.fromCheck = false, this.checkNote});

  final JobContext c;
  final JobStep step;

  /// The answer of a check: Issue (the bank asked for something).
  final bool fromCheck;

  /// What was said at the check, kept on the check's line.
  final String? checkNote;

  @override
  ConsumerState<RaiseIssueSheet> createState() => _RaiseIssueSheetState();
}

class _RaiseIssueSheetState extends ConsumerState<RaiseIssueSheet> with SavingState<RaiseIssueSheet> {
  static const _photoField = ProofField(key: 'issue', label: 'Photo', type: 'photo');

  late String? _source = sourceFor(widget.c.placeOf(widget.step));
  String? _type;
  String? _fixer;
  bool _fixerPicked = false;
  late DateTime? _due = fixByChoices(widget.c.now)[1].day;
  bool _holds = true;
  late final TextEditingController _note = TextEditingController(text: widget.checkNote ?? '');
  late final ProofDraft _photo = ProofDraft(jobId: widget.c.job.id, stepId: widget.step.id, fields: const [_photoField]);

  @override
  void dispose() {
    _note.dispose();
    _photo.dispose();
    super.dispose();
  }

  String? get _proposed => proposedFixer(type: _type, stepOwner: widget.step.ownerId, salesId: salesIdOf(widget.c), documentsId: documentsIdOf(widget.c));

  void _pickType(String t) => setState(() {
        _type = t;
        if (!_fixerPicked) _fixer = proposedFixer(type: t, stepOwner: widget.step.ownerId, salesId: salesIdOf(widget.c), documentsId: documentsIdOf(widget.c));
      });

  void _save() {
    final c = widget.c;
    if (_photo.uploading) return refuse('Wait a moment: the photo is still uploading.');
    if (_photo.hasPhotosOnPhone || _photo.failed) return refuse('The photo did not go up. Take it again once the network is back, or raise the issue without it.');
    final input = IssueInput(
      source: _source ?? '',
      type: _type ?? '',
      note: _note.text,
      photos: [for (final p in (_photo.values()['issue'] as List? ?? const [])) if (p is Map) Map<String, dynamic>.from(p)],
      fixerId: _fixer ?? _proposed,
      dueOn: _due,
      holds: _holds,
    );
    final wrong = input.problem;
    if (wrong != null) return refuse(wrong);
    if (input.fixerId == null) return refuse('Pick who fixes it.');
    save(
      () => widget.fromCheck
          ? c.repo.stepCheck(widget.step.id, CheckAnswer.issue, note: widget.checkNote, issue: input)
          : c.repo.issueRaise(c.job.id, widget.step.id, input),
      words: {'not_a_check_step': 'This step is not a check; report the issue from the step itself.'},
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final s = widget.step;
    final people = giveTargets(c.staff);
    final fixer = _fixer ?? _proposed;
    final choices = fixByChoices(c.now);
    return ArkaSheet(
      title: widget.fromCheck && isLoanStatusCheck(s, c.recipeOf(s)) ? 'The bank asked for something' : 'Report an issue',
      subtitle: '${s.title} · ${c.job.customerName}',
      children: [
        sheetWords('Whoever fixes it gets a task. ${_holds ? 'The step stays on hold until it is resolved.' : 'A small issue does not hold the step.'}'),
        const ArkaLabel('Where it came from'),
        ArkaChips(children: [
          for (final e in issueSourceWords.entries) ArkaChip(e.value, state: _source == e.key ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _source = e.key)),
        ]),
        const ArkaLabel('What is wrong'),
        ArkaChips(children: [
          for (final e in issueTypeWords.entries) ArkaChip(e.value, state: _type == e.key ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => _pickType(e.key)),
        ]),
        const ArkaGap(),
        ArkaForm(children: [textField('In a line, in your words', _note, hint: 'PAN copy not attested by the customer')]),
        ProofFields(draft: _photo, now: c.now, onProblem: refuse, extra: false),
        ArkaLabel('Who fixes it', trailing: Text(_type == null ? 'Proposed from what is wrong' : 'Change it if needed', style: ArkaType.label)),
        PersonPicker(
          people: people,
          value: fixer,
          proposed: _proposed,
          onPick: (id) => setState(() {
            _fixer = id;
            _fixerPicked = true;
          }),
        ),
        const ArkaLabel('Fixed by'),
        ArkaChips(children: [
          for (final ch in choices)
            ArkaChip('${ch.label} · ${shortDate(ch.day, now: c.now)}', state: _due == ch.day ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _due = ch.day)),
          ArkaChip(
            _due != null && !choices.any((ch) => ch.day == _due) ? dayWords(_due, now: c.now) : 'A date',
            icon: ArkaIcons.visits,
            state: _due != null && !choices.any((ch) => ch.day == _due) ? ArkaChipState.selected : ArkaChipState.plain,
            onTap: () async {
              final d = await pickOfficeDate(context, initial: _due, first: Ist.dayOf(c.now), now: c.now);
              if (d != null && mounted) setState(() => _due = d);
            },
          ),
        ]),
        const ArkaGap(),
        ArkaGroup(children: [
          ArkaCell(
            title: 'Holds the step',
            subtitle: _holds ? 'Done waits until the issue is resolved' : 'A small issue: the step can still be done',
            trailing: ArkaSwitch(value: _holds, onChanged: (v) => setState(() => _holds = v)),
          ),
        ]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Report the issue', onSave: _save, saving: saving, icon: ArkaIcons.problem),
      ],
    );
  }
}

// ------------------------------------------------------------------ Resolve, Give, Cancel

/// Resolved, with a note or a photo (issue_resolve): the step's owner is told and gets the next task,
/// submit again or check again, with a new check date.
class ResolveIssueSheet extends ConsumerStatefulWidget {
  const ResolveIssueSheet({super.key, required this.c, required this.issue});

  final JobContext c;
  final JobIssue issue;

  @override
  ConsumerState<ResolveIssueSheet> createState() => _ResolveIssueSheetState();
}

class _ResolveIssueSheetState extends ConsumerState<ResolveIssueSheet> with SavingState<ResolveIssueSheet> {
  static const _photoField = ProofField(key: 'resolution', label: 'Photo', type: 'photo');

  final _note = TextEditingController();
  late final ProofDraft _photo = ProofDraft(jobId: widget.c.job.id, stepId: widget.issue.stepId ?? 'issues', fields: const [_photoField]);

  @override
  void dispose() {
    _note.dispose();
    _photo.dispose();
    super.dispose();
  }

  void _save() {
    if (_photo.uploading) return refuse('Wait a moment: the photo is still uploading.');
    if (_photo.hasPhotosOnPhone || _photo.failed) return refuse('The photo did not go up. Take it again once the network is back.');
    final photos = [for (final p in (_photo.values()['resolution'] as List? ?? const [])) if (p is Map) Map<String, dynamic>.from(p)];
    if (_note.text.trim().isEmpty && photos.isEmpty) return refuse('Say what was done, or add a photo.');
    save(() => widget.c.repo.issueResolve(widget.issue.id, _note.text, photos: photos));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final i = widget.issue;
    final step = issueStep(c, i);
    return ArkaSheet(
      title: 'Resolved',
      subtitle: issueTitle(i),
      children: [
        sheetWords('${c.name(step?.ownerId)} is told and gets the next task: submit again or check again, with a new check date.'),
        const ArkaGap(14),
        ArkaForm(children: [textField('What was done', _note, autofocus: true, hint: 'Attested PAN copy given at the branch')]),
        ProofFields(draft: _photo, now: c.now, onProblem: refuse, extra: false),
        ProblemNote(problem),
        sheetButtons(context, save: 'Resolved', onSave: _save, saving: saving, icon: ArkaIcons.check),
      ],
    );
  }
}

/// The issue to another fixer, with a one-tap reason (issue_give).
class GiveIssueSheet extends StatefulWidget {
  const GiveIssueSheet({super.key, required this.c, required this.issue});

  final JobContext c;
  final JobIssue issue;

  @override
  State<GiveIssueSheet> createState() => _GiveIssueSheetState();
}

class _GiveIssueSheetState extends State<GiveIssueSheet> with SavingState<GiveIssueSheet> {
  String? _to;
  String? _reason;

  void _save() {
    final to = _to;
    final reason = _reason;
    if (to == null) return refuse('Pick who fixes it now.');
    if (reason == null) return refuse('Tap the reason.');
    save(() => widget.c.repo.issueGive(widget.issue.id, to, reason));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final i = widget.issue;
    return ArkaSheet(
      title: 'Give to someone else',
      subtitle: '${issueTitle(i)} · now with ${c.name(i.fixerId)}',
      children: [
        const ArkaLabel('Who fixes it now'),
        PersonPicker(people: giveTargets(c.staff, owner: i.fixerId), value: _to, onPick: (id) => setState(() => _to = id)),
        const ArkaLabel('Why'),
        giveReasonChips(_reason, (r) => setState(() => _reason = r)),
        ProblemNote(problem),
        sheetButtons(context, save: 'Give it', onSave: _save, saving: saving, icon: ArkaIcons.addPerson),
      ],
    );
  }
}

/// Raised by mistake: cancelled with the reason (issue_cancel); the step is free again.
class CancelIssueSheet extends StatefulWidget {
  const CancelIssueSheet({super.key, required this.c, required this.issue});

  final JobContext c;
  final JobIssue issue;

  @override
  State<CancelIssueSheet> createState() => _CancelIssueSheetState();
}

class _CancelIssueSheetState extends State<CancelIssueSheet> with SavingState<CancelIssueSheet> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    if (_reason.text.trim().isEmpty) return refuse('Give the reason.');
    save(() => widget.c.repo.issueCancel(widget.issue.id, _reason.text));
  }

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: 'Cancel the issue',
      subtitle: issueTitle(widget.issue),
      children: [
        sheetWords('For an issue raised by mistake. The step is free again; the issue stays in the history with the reason.'),
        const ArkaGap(14),
        ArkaForm(children: [textField('Why', _reason, autofocus: true, hint: 'The bank had the copy already')]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Cancel the issue', onSave: _save, saving: saving),
      ],
    );
  }
}

// ------------------------------------------------------------------ Give to (note 39)

/// What Give to moves: the task, its step's title, whose it is now, where it is done and the job.
class GiveTarget {
  const GiveTarget({required this.taskId, required this.title, required this.ownerId, required this.jobLine, this.place, this.jobId});

  final String taskId;
  final String title;
  final String? ownerId;

  /// "Kavita Rawat · STG-2026-045".
  final String jobLine;

  /// The recipe place or the outside_work place key: the scopes follow it.
  final String? place;
  final String? jobId;
}

/// Opens Give to; once given, the job and the outside work read again and a line says who has it.
Future<bool> openGiveSheet(BuildContext context, GiveTarget target, Map<String, StaffInfo> staff, {VoidCallback? reload}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final given = await showArkaSheet<({int moved, String to})>(context, builder: (_) => GiveTaskSheet(target: target, staff: staff));
  if (given == null) return false;
  if (target.jobId != null) reloadJob(container, target.jobId!);
  reload?.call();
  final to = staff[given.to]?.name ?? 'them';
  final was = target.ownerId == null ? null : staff[target.ownerId]?.name;
  messenger.showSnackBar(SnackBar(
    content: Text(given.moved > 1 ? '${given.moved} tasks given to $to.${was == null ? '' : ' $was is told.'}' : 'Given to $to.${was == null ? '' : ' $was is told.'}'),
  ));
  return true;
}

/// Give to (task_give): pick the person, tap one reason (nothing to type), and choose only this task or
/// all the job's open bank or DISCOM tasks. The task moves to the new person's My Day, the earlier owner
/// is told, and the job's history keeps who gave it and why.
class GiveTaskSheet extends ConsumerStatefulWidget {
  const GiveTaskSheet({super.key, required this.target, required this.staff});

  final GiveTarget target;
  final Map<String, StaffInfo> staff;

  @override
  ConsumerState<GiveTaskSheet> createState() => _GiveTaskSheetState();
}

class _GiveTaskSheetState extends ConsumerState<GiveTaskSheet> {
  String? _to;
  String? _reason;
  String _scope = 'task';
  bool _saving = false;
  String? _problem;

  Future<void> _save() async {
    final to = _to;
    final reason = _reason;
    if (to == null) return setState(() => _problem = 'Pick the person.');
    if (reason == null) return setState(() => _problem = 'Tap the reason.');
    if (_saving) return;
    setState(() {
      _saving = true;
      _problem = null;
    });
    try {
      final moved = await ref.read(jobsRepositoryProvider).taskGive(widget.target.taskId, to, reason, scope: _scope);
      if (mounted) Navigator.of(context).pop((moved: moved, to: to));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _problem = JobsRepository.explain(e, const {'not_allowed': 'Giving a task needs "Give tasks and plan trips": the document coordinator, the Operations manager or the CEO.'});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.target;
    final scopes = giveScopes(t.place);
    final owner = t.ownerId == null ? null : widget.staff[t.ownerId]?.name;
    return ArkaSheet(
      title: 'Give to someone else',
      subtitle: [t.title, t.jobLine, if (owner != null) 'now with $owner'].join(' · '),
      children: [
        const ArkaLabel('Who'),
        PersonPicker(people: giveTargets(widget.staff, owner: t.ownerId), value: _to, onPick: (id) => setState(() => _to = id)),
        const ArkaLabel('Why'),
        giveReasonChips(_reason, (r) => setState(() => _reason = r)),
        if (scopes.length > 1) ...[
          const ArkaLabel('Which tasks'),
          ChoiceGroup<String>(
            choices: [
              for (final s in scopes)
                (
                  s,
                  giveScopeWords[s]!,
                  switch (s) {
                    'job_bank' => 'Every open bank task of this job goes with it',
                    'job_discom' => 'Every open DISCOM task of this job goes with it',
                    _ => 'The other tasks of this job keep their owners',
                  },
                ),
            ],
            value: _scope,
            onPick: (v) => setState(() => _scope = v),
          ),
        ],
        ArkaCaption('${owner ?? 'The earlier owner'} is told, and the job keeps who gave it and why. Other jobs keep the usual person.'),
        ProblemNote(_problem),
        sheetButtons(context, save: 'Give it', onSave: _save, saving: _saving, icon: ArkaIcons.addPerson),
      ],
    );
  }
}
