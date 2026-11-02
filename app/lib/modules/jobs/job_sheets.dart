import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/arka_ui.dart';
import '../people/people_photo.dart';
import 'job_access.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'jobs_words.dart';

// The sheets of the job pages. Each one calls one database function and stays open with the reason in
// plain words when the database refuses (SavingState); when it went through, the job and the list read
// again and a short line says what happened.

/// For sheets that call one database function: keeps the sheet open with the reason when the
/// database refuses, and closes it with true when it went through.
mixin SavingState<T extends StatefulWidget> on State<T> {
  bool saving = false;
  String? problem;

  Future<void> save(Future<void> Function() action, {Map<String, String> words = const {}}) async {
    if (saving) return;
    setState(() {
      saving = true;
      problem = null;
    });
    try {
      await action();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        problem = JobsRepository.explain(e, words);
      });
    }
  }

  /// A check before saving, in plain words.
  void refuse(String words) => setState(() => problem = words);
}

/// Opens a sheet; when it saved, the job and the list read again and [done] shows.
Future<bool> openJobSheet(BuildContext context, String jobId, WidgetBuilder builder, {String? done}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showArkaSheet<bool>(context, builder: builder);
  if (ok != true) return false;
  reloadJob(container, jobId);
  if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
  return true;
}

/// The buttons at the bottom of an action sheet: the main one and Cancel.
Widget sheetButtons(BuildContext context, {required String save, required VoidCallback onSave, required bool saving, bool red = false, IconData? icon}) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
    child: ArkaActions(children: [
      if (red)
        RedButton(saving ? 'Saving' : save, small: false, block: true, onPressed: saving ? null : onSave)
      else
        ArkaButton(saving ? 'Saving' : save, icon: icon, block: true, onPressed: saving ? null : onSave),
      ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: saving ? null : () => Navigator.of(context).pop(false)),
    ]),
  );
}

/// A line of words at the top of a sheet's content.
Widget sheetWords(String words) => Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: Text(words, style: ArkaType.sub));

/// A text field with a label, inside an ArkaForm.
ArkaField textField(String label, TextEditingController controller, {String? hint, TextInputType? keyboard, bool autofocus = false, ValueChanged<String>? onChanged}) =>
    ArkaField(label: label, child: ArkaFieldText(controller: controller, hint: hint, keyboardType: keyboard, autofocus: autofocus, onChanged: onChanged));

/// Where a photo or scan is kept. Files are text pointers until the Google Drive upload arrives
/// (SCHEMA.md); the field starts with a portal-ready name.
ArkaField fileField(String label, TextEditingController controller) =>
    ArkaField(label: label, child: ArkaFieldText(controller: controller, hint: 'jobs/STG_2026_045/...', textCapitalization: TextCapitalization.none));

const _fileWords = 'The in-app camera comes with the Drive upload. Until then, type the file\'s name in the job\'s Drive folder.';

/// A list of choices as cells with a round check, one picked.
class ChoiceGroup<T> extends StatelessWidget {
  const ChoiceGroup({super.key, required this.choices, required this.value, required this.onPick});

  final List<(T, String, String?)> choices;
  final T? value;
  final ValueChanged<T> onPick;

  @override
  Widget build(BuildContext context) {
    return ArkaGroup(children: [
      for (final c in choices)
        StepCell(
          check: c.$1 == value ? ArkaCheckState.done : ArkaCheckState.open,
          title: c.$2,
          line: c.$3,
          bold: c.$1 == value,
          minHeight: c.$3 == null ? 50 : 60,
          onTap: () => onPick(c.$1),
        ),
    ]);
  }
}

// ------------------------------------------------------------------ steps

/// A step done by its owner, with the value and the photo it needs. When it was the last required
/// step, the stage closes by itself.
class StepDoneSheet extends StatefulWidget {
  const StepDoneSheet({super.key, required this.c, required this.step});

  final JobContext c;
  final JobStep step;

  @override
  State<StepDoneSheet> createState() => _StepDoneSheetState();
}

class _StepDoneSheetState extends State<StepDoneSheet> with SavingState<StepDoneSheet> {
  final _value = TextEditingController();
  final _note = TextEditingController();
  late final StepGuide _guide = stepGuide(widget.step, widget.c.job, bank: widget.c.bank, sales: widget.c.salesName);
  late final TextEditingController _proof = TextEditingController(text: _guide.proofLabel == null ? '' : fileFor(widget.c.job.jobNo, widget.step.recipeKey));

  @override
  void dispose() {
    _value.dispose();
    _note.dispose();
    _proof.dispose();
    super.dispose();
  }

  void _save() {
    final s = widget.step;
    final value = _value.text.trim();
    final label = _guide.valueLabel;
    if (label != null && value.isEmpty) return refuse('Type the ${label.toLowerCase()}.');
    if (s.recipeKey == 'dcr_number' && !RegExp(r'^[0-9]{16}$').hasMatch(value)) return refuse('The DCR certificate number has 16 digits.');
    if (s.recipeKey == 'install' && double.tryParse(value) == null) return refuse('Type the installed kW as a number, for example 3.24.');
    if (_guide.proofRequired && _proof.text.trim().isEmpty) return refuse('Add the photo.');
    save(
      () => widget.c.repo.stepDoneAndMoveOn(widget.c.detail, s, value: value, note: _note.text, proofPath: _proof.text),
      words: {
        if (s.recipeKey == 'install_approve') 'not_allowed': 'Only the manager or the owner gives the final approval.',
        'value_required': 'This step needs its ${(label ?? 'value').toLowerCase()}${_guide.proofLabel == null ? '' : ' and its photo'}.',
      },
    );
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
        const ArkaGap(14),
        ArkaForm(children: [
          if (_guide.valueLabel != null)
            textField(_guide.valueLabel!, _value, autofocus: true, keyboard: s.recipeKey == 'dcr_number' || s.recipeKey == 'install' ? const TextInputType.numberWithOptions(decimal: true) : null),
          if (_guide.proofLabel != null) fileField('${_guide.proofLabel!}${_guide.proofRequired ? '' : ' (optional)'}', _proof),
          textField('Note (optional)', _note),
        ]),
        if (_guide.proofLabel != null) const ArkaCaption(_fileWords),
        ProblemNote(problem),
        sheetButtons(context, save: _guide.doneWords, onSave: _save, saving: saving, icon: ArkaIcons.check),
      ],
    );
  }
}

/// The owner or the manager marks a step not needed on this job.
class SkipStepSheet extends StatefulWidget {
  const SkipStepSheet({super.key, required this.c, required this.step});

  final JobContext c;
  final JobStep step;

  @override
  State<SkipStepSheet> createState() => _SkipStepSheetState();
}

class _SkipStepSheetState extends State<SkipStepSheet> with SavingState<SkipStepSheet> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    if (_reason.text.trim().isEmpty) return refuse('Give the reason.');
    save(() => widget.c.repo.stepSkip(widget.step.id, _reason.text));
  }

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: 'Not needed on this job',
      subtitle: widget.step.title,
      children: [
        sheetWords('For a step this job does not need, or one done before the app. The reason stays in the activity.'),
        const ArkaGap(14),
        ArkaForm(children: [textField('Reason', _reason, autofocus: true)]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Skip it', onSave: _save, saving: saving),
      ],
    );
  }
}

/// The owner or the manager closes the stage from the top: the steps left are ticked, with only the
/// proof the DISCOM or the bank will want later, and the job moves on.
class CloseStageSheet extends StatefulWidget {
  const CloseStageSheet({super.key, required this.c});

  final JobContext c;

  @override
  State<CloseStageSheet> createState() => _CloseStageSheetState();
}

class _CloseStageSheetState extends State<CloseStageSheet> with SavingState<CloseStageSheet> {
  final _values = <String, TextEditingController>{};
  final _proofs = <String, TextEditingController>{};
  final _note = TextEditingController();

  List<JobStep> get _left => [for (final s in widget.c.detail.currentSteps) if (s.isTodo && !s.optional && !s.doneByItself) s]..sort((a, b) => a.position.compareTo(b.position));

  @override
  void initState() {
    super.initState();
    for (final s in _left) {
      final g = stepGuide(s, widget.c.job, bank: widget.c.bank);
      if (g.valueLabel != null) _values[s.id] = TextEditingController();
      if (g.proofRequired) _proofs[s.id] = TextEditingController(text: fileFor(widget.c.job.jobNo, s.recipeKey));
    }
  }

  @override
  void dispose() {
    for (final t in [..._values.values, ..._proofs.values, _note]) {
      t.dispose();
    }
    super.dispose();
  }

  void _save() {
    final proofs = <String, ({String? value, String? proof})>{};
    for (final s in _left) {
      final g = stepGuide(s, widget.c.job, bank: widget.c.bank);
      final value = _values[s.id]?.text.trim();
      final proof = _proofs[s.id]?.text.trim();
      if (g.valueLabel != null && (value == null || value.isEmpty)) return refuse('Type the ${g.valueLabel!.toLowerCase()} for ${s.title.toLowerCase()}.');
      if (s.recipeKey == 'dcr_number' && !RegExp(r'^[0-9]{16}$').hasMatch(value ?? '')) return refuse('The DCR certificate number has 16 digits.');
      if (g.proofRequired && (proof == null || proof.isEmpty)) return refuse('Add the photo for ${s.title.toLowerCase()}.');
      proofs[s.id] = (value: value, proof: proof);
    }
    save(() => widget.c.repo.closeStage(widget.c.detail, proofs: proofs, note: _note.text));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final left = _left;
    final next = c.detail.nextStage(c.names);
    final fields = <Widget>[];
    for (final s in left) {
      final g = stepGuide(s, c.job, bank: c.bank);
      if (g.valueLabel != null) fields.add(textField(g.valueLabel!, _values[s.id]!, keyboard: s.recipeKey == 'dcr_number' || s.recipeKey == 'install' ? const TextInputType.numberWithOptions(decimal: true) : null));
      if (g.proofRequired) fields.add(fileField(g.proofLabel!, _proofs[s.id]!));
    }
    return ArkaSheet(
      title: 'Close ${c.names.stage(c.job.stage)}',
      subtitle: next == null ? 'The job moves on' : 'The job moves on to ${c.names.numbered(next)}',
      children: [
        sheetWords('${left.length == 1 ? 'The step left is ticked' : 'The ${left.length} steps left are ticked'} as done by you, with today\'s date. '
            '${fields.isEmpty ? 'None of them needs a value or a photo.' : 'Only what the DISCOM or the bank will want later is asked for.'}'),
        const ArkaGap(14),
        ArkaGroup(children: [
          for (final s in left) StepCell(check: ArkaCheckState.open, title: s.title, line: c.name(s.ownerId), minHeight: 54),
        ]),
        if (fields.isNotEmpty) ...[const ArkaLabel('What they will want later'), ArkaForm(children: fields)],
        const ArkaLabel('Note'),
        ArkaForm(children: [textField('Why you closed it (optional)', _note)]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Close ${c.names.stage(c.job.stage)}', onSave: _save, saving: saving, icon: ArkaIcons.check),
      ],
    );
  }
}

/// Moving on by hand when every required step is done but the job stayed (a step was added, or the
/// page was open while someone else ticked the last one).
class MoveOnSheet extends StatefulWidget {
  const MoveOnSheet({super.key, required this.c, required this.next});

  final JobContext c;
  final String next;

  @override
  State<MoveOnSheet> createState() => _MoveOnSheetState();
}

class _MoveOnSheetState extends State<MoveOnSheet> with SavingState<MoveOnSheet> {
  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return ArkaSheet(
      title: 'Move to ${c.names.numbered(widget.next)}',
      subtitle: 'Every required step of ${c.names.stage(c.job.stage)} is done',
      children: [
        sheetWords('The next stage\'s steps become tasks for their owners, and the payments due at ${c.names.stage(widget.next)} fall due.'),
        ProblemNote(problem),
        sheetButtons(context, save: 'Move on', onSave: () => save(() => c.repo.nextStage(c.job.id)), saving: saving),
      ],
    );
  }
}

// ------------------------------------------------------------------ people

class AddPersonSheet extends StatefulWidget {
  const AddPersonSheet({super.key, required this.c});

  final JobContext c;

  @override
  State<AddPersonSheet> createState() => _AddPersonSheetState();
}

class _AddPersonSheetState extends State<AddPersonSheet> with SavingState<AddPersonSheet> {
  String? _staff;
  String _role = 'installer';

  void _save() {
    final who = _staff;
    if (who == null) return refuse('Pick the person.');
    save(() => widget.c.repo.addPerson(widget.c.job.id, who, _role));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final people = [for (final s in c.staff.values) if (s.active) s]..sort((a, b) => a.name.compareTo(b.name));
    final roles = c.office ? personRoleWords : {'installer': personRoleWords['installer']!};
    return ArkaSheet(
      title: 'Add a person to the job',
      subtitle: 'They get a push and see the job from now on',
      children: [
        const ArkaLabel('Who'),
        ArkaGroup(inset: ArkaInset.avatar, children: [
          for (final p in people)
            ArkaCell(
              leading: PersonAvatar(name: p.name, size: ArkaAvatarSize.sm),
              title: p.name,
              subtitle: p.roleNames.isEmpty ? null : p.roleNames.join(', '),
              trailing: ArkaCheck(state: _staff == p.id ? ArkaCheckState.done : ArkaCheckState.open),
              dense: true,
              onTap: () => setState(() => _staff = p.id),
            ),
        ]),
        const ArkaLabel('On the job as'),
        ArkaChips(children: [
          for (final r in roles.entries) ArkaChip(r.value, state: _role == r.key ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _role = r.key)),
        ]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Add', onSave: _save, saving: saving, icon: ArkaIcons.addPerson),
      ],
    );
  }
}

// ------------------------------------------------------------------ documents

class ReceiveDocumentSheet extends StatefulWidget {
  const ReceiveDocumentSheet({super.key, required this.c, required this.kind, required this.label});

  final JobContext c;
  final String kind;
  final String label;

  @override
  State<ReceiveDocumentSheet> createState() => _ReceiveDocumentSheetState();
}

class _ReceiveDocumentSheetState extends State<ReceiveDocumentSheet> with SavingState<ReceiveDocumentSheet> {
  late final TextEditingController _file = TextEditingController(text: fileFor(widget.c.job.jobNo, widget.label, ext: 'pdf'));

  @override
  void dispose() {
    _file.dispose();
    super.dispose();
  }

  void _save() {
    if (_file.text.trim().isEmpty) return refuse('Add the file name of the scan.');
    save(() => widget.c.repo.markDocument(widget.c.job.id, widget.kind, 'received', filePath: _file.text));
  }

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: widget.label,
      subtitle: 'Received: one portal-ready PDF',
      children: [
        sheetWords('Scan it with the phone\'s document scanner as one PDF. The document coordinator verifies it next.'),
        const ArkaGap(14),
        ArkaForm(children: [fileField('File', _file)]),
        const ArkaCaption(_fileWords),
        ProblemNote(problem),
        sheetButtons(context, save: 'Received', onSave: _save, saving: saving),
      ],
    );
  }
}

class RejectDocumentSheet extends StatefulWidget {
  const RejectDocumentSheet({super.key, required this.c, required this.document});

  final JobContext c;
  final JobDocument document;

  @override
  State<RejectDocumentSheet> createState() => _RejectDocumentSheetState();
}

class _RejectDocumentSheetState extends State<RejectDocumentSheet> with SavingState<RejectDocumentSheet> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    if (_reason.text.trim().isEmpty) return refuse('Say what is wrong with it.');
    save(() => widget.c.repo.markDocument(widget.c.job.id, widget.document.kind, 'rejected', reason: _reason.text));
  }

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: 'Reject ${widget.document.label}',
      subtitle: 'The sales executive gets a task to bring it again',
      children: [
        const ArkaGap(14),
        ArkaForm(children: [textField('What is wrong with it', _reason, autofocus: true)]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Reject', onSave: _save, saving: saving, red: true),
      ],
    );
  }
}

class AddDocumentSheet extends StatefulWidget {
  const AddDocumentSheet({super.key, required this.c});

  final JobContext c;

  @override
  State<AddDocumentSheet> createState() => _AddDocumentSheetState();
}

class _AddDocumentSheetState extends State<AddDocumentSheet> with SavingState<AddDocumentSheet> {
  String? _kind;
  final _file = TextEditingController();

  @override
  void dispose() {
    _file.dispose();
    super.dispose();
  }

  void _save() {
    final kind = _kind;
    if (kind == null) return refuse('Pick the document.');
    if (_file.text.trim().isEmpty) return refuse('Add the file name of the scan.');
    save(() => widget.c.repo.markDocument(widget.c.job.id, kind, 'received', filePath: _file.text));
  }

  @override
  Widget build(BuildContext context) {
    final have = {for (final d in widget.c.detail.documents) d.kind};
    final kinds = [for (final k in documentKinds) if (!have.contains(k)) k];
    return ArkaSheet(
      title: 'Add a document',
      subtitle: 'One the checklist did not ask for',
      children: [
        const ArkaGap(14),
        ArkaChips(children: [
          for (final k in kinds)
            ArkaChip(
              wordFor(documentKindWords, k),
              state: _kind == k ? ArkaChipState.selected : ArkaChipState.plain,
              onTap: () => setState(() {
                _kind = k;
                _file.text = fileFor(widget.c.job.jobNo, wordFor(documentKindWords, k), ext: 'pdf');
              }),
            ),
        ]),
        const ArkaGap(14),
        ArkaForm(children: [fileField('File', _file)]),
        const ArkaCaption('Loan papers, the sanction letter, the WCR and the other bank papers go into the Bank folder by themselves.'),
        ProblemNote(problem),
        sheetButtons(context, save: 'Received', onSave: _save, saving: saving),
      ],
    );
  }
}

/// A document: its file, who received and verified it, and its buttons.
void showDocumentSheet(BuildContext context, JobContext c, JobDocument d) {
  showArkaSheet<void>(
    context,
    builder: (sheet) {
      void run(WidgetBuilder builder, String done) {
        Navigator.pop(sheet);
        openJobSheet(context, c.job.id, builder, done: done);
      }

      final checks = c.canCheckDocument(d);
      final now = c.now;
      return ArkaSheet(
        title: d.label,
        subtitle: [wordFor(documentStatusWords, d.status), d.inBankFolder ? 'Bank folder' : 'Documents', if (!d.required) 'only where it is needed'].join(' · '),
        children: [
          const ArkaGap(14),
          ArkaGroup(inset: ArkaInset.none, children: [
            if (d.filePath != null) ArkaKeyValue(label: 'File', value: d.filePath!),
            if (d.receivedAt != null) ArkaKeyValue(label: 'Received', value: '${momentWords(d.receivedAt, now: now)} by ${c.name(d.receivedBy)}'),
            if (d.verifiedAt != null) ArkaKeyValue(label: d.status == 'rejected' ? 'Rejected' : 'Verified', value: '${momentWords(d.verifiedAt, now: now)} by ${c.name(d.verifiedBy)}'),
            if (d.rejectReason != null) ArkaKeyValue(label: 'Reason', value: d.rejectReason!),
            if (d.filePath == null && d.receivedAt == null) const ArkaKeyValue(label: 'Status', value: 'Not received yet'),
          ]),
          const ArkaGap(14),
          ArkaGroup(children: [
            if (c.canReceiveDocument)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.document, color: ArkaTileColor.purple),
                title: d.status == 'missing' ? 'Mark received' : 'Received again, with a new file',
                chevron: true,
                onTap: () => run((_) => ReceiveDocumentSheet(c: c, kind: d.kind, label: d.label), '${d.label}: received.'),
              ),
            if (checks && d.status == 'received')
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.badgeCheck, color: ArkaTileColor.green),
                title: 'Verify',
                subtitle: d.kind == 'passbook' ? 'You checked the scan, with the bank\'s stamp where it is needed' : 'You checked the scan against the original',
                chevron: true,
                onTap: () => run((_) => ConfirmSheet(title: 'Verify ${d.label}', words: 'It is clear, complete and the names match.', save: 'Verify', action: () => c.repo.markDocument(c.job.id, d.kind, 'verified')), '${d.label}: verified.'),
              ),
            if (checks && (d.status == 'received' || d.status == 'verified'))
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.close, color: ArkaTileColor.red),
                title: 'Reject',
                subtitle: 'With the reason; the sales executive gets a task',
                chevron: true,
                onTap: () => run((_) => RejectDocumentSheet(c: c, document: d), 'Rejected. The sales executive gets a task to bring it again.'),
              ),
          ]),
        ],
      );
    },
  );
}

// ------------------------------------------------------------------ yes or no

class ConfirmSheet extends StatefulWidget {
  const ConfirmSheet({super.key, required this.title, required this.words, required this.save, required this.action, this.red = false, this.subtitle});

  final String title;
  final String? subtitle;
  final String words;
  final String save;
  final Future<void> Function() action;
  final bool red;

  @override
  State<ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<ConfirmSheet> with SavingState<ConfirmSheet> {
  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: widget.title,
      subtitle: widget.subtitle,
      children: [
        sheetWords(widget.words),
        ProblemNote(problem),
        sheetButtons(context, save: widget.save, onSave: () => save(widget.action), saving: saving, red: widget.red),
      ],
    );
  }
}

// ------------------------------------------------------------------ money

/// The date, time and collector of a payment; with a reason it is a promise or a slip.
class ScheduleSheet extends StatefulWidget {
  const ScheduleSheet({super.key, required this.c, required this.step});

  final JobContext c;
  final PaymentStep step;

  @override
  State<ScheduleSheet> createState() => _ScheduleSheetState();
}

class _ScheduleSheetState extends State<ScheduleSheet> with SavingState<ScheduleSheet> {
  DateTime? _at;
  String? _collector;
  final _reason = TextEditingController();

  @override
  void initState() {
    super.initState();
    final had = widget.step.collectAt;
    _at = had != null && had.isAfter(widget.c.now) ? had : null;
    _collector = widget.step.collectorId;
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    final at = _at;
    final p = widget.step;
    if (at == null) return refuse('Pick the date and time.');
    if (!at.isAfter(widget.c.now)) return refuse('That time has passed. Pick a later one.');
    final c = widget.c;
    final newCollector = c.canChangeCollector && _collector != p.collectorId ? _collector : null;
    save(() => c.repo.schedulePayment(p.id, at, collectorId: newCollector, reason: _reason.text));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final p = widget.step;
    final people = [for (final s in c.staff.values) if (s.active || s.id == _collector) s]..sort((a, b) => a.name.compareTo(b.name));
    return ArkaSheet(
      title: p.collectAt == null ? 'Set the collection' : 'A new date',
      subtitle: '${p.label}: ${inr(p.balance)} from ${c.job.customerName}',
      children: [
        const ArkaGap(14),
        ArkaGroup(children: [
          PickCell(
            label: 'Date and time',
            value: _at == null ? 'Pick' : momentWords(_at, now: c.now),
            placeholder: _at == null,
            onTap: () async {
              final m = await pickOfficeMoment(context, initial: _at, now: c.now);
              if (m != null && mounted) setState(() => _at = m);
            },
          ),
        ]),
        if (c.canChangeCollector) ...[
          const ArkaLabel('Who collects'),
          ArkaChips(children: [
            for (final s in people) ArkaChip(s.name, state: _collector == s.id ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _collector = s.id)),
          ]),
        ] else
          ArkaCaption('${c.name(p.collectorId)} collects. Shravan can change who.'),
        const ArkaLabel('Why'),
        ArkaForm(children: [textField(p.collectAt == null ? 'Reason (optional)' : 'Why the new date (optional)', _reason)]),
        const ArkaCaption('With a reason it shows as promised: a promise or a slip. The old date stays in the history.'),
        ProblemNote(problem),
        sheetButtons(context, save: 'Save the date', onSave: _save, saving: saving),
      ],
    );
  }
}

class DepositSheet extends StatefulWidget {
  const DepositSheet({super.key, required this.c, required this.collection});

  final JobContext c;
  final Collection collection;

  @override
  State<DepositSheet> createState() => _DepositSheetState();
}

class _DepositSheetState extends State<DepositSheet> with SavingState<DepositSheet> {
  final _bank = TextEditingController();
  late final TextEditingController _slip = TextEditingController(text: fileFor(widget.c.job.jobNo, 'Deposit slip ${widget.collection.chequeNo ?? ''}'));
  late DateTime _on = Ist.dayOf(widget.c.now);

  @override
  void dispose() {
    _bank.dispose();
    _slip.dispose();
    super.dispose();
  }

  void _save() {
    if (_bank.text.trim().isEmpty) return refuse('Type the bank it went into.');
    if (_slip.text.trim().isEmpty) return refuse('Add the photo of the slip.');
    save(() => widget.c.repo.moveCheque(widget.collection.id, 'deposited', details: {
          'deposit_bank': _bank.text.trim(),
          'deposit_on': Ist.dateParam(_on),
          'deposit_slip_path': _slip.text.trim(),
        }));
  }

  @override
  Widget build(BuildContext context) {
    final col = widget.collection;
    return ArkaSheet(
      title: 'Deposited in the bank',
      subtitle: 'Cheque ${col.chequeNo ?? ''}, ${col.chequeBank ?? ''}, ${inr(col.amount)}',
      children: [
        const ArkaGap(14),
        ArkaForm(children: [textField('Bank and branch it went into', _bank, autofocus: true), fileField('Photo of the deposit slip', _slip)]),
        const ArkaGap(),
        ArkaGroup(children: [
          PickCell(
            label: 'Deposited on',
            value: dayWords(_on, now: widget.c.now),
            onTap: () async {
              final d = await pickOfficeDate(context, initial: _on, last: Ist.dayOf(widget.c.now), now: widget.c.now);
              if (d != null && mounted) setState(() => _on = d);
            },
          ),
        ]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Save', onSave: _save, saving: saving),
      ],
    );
  }
}

const _placeWords = {
  'at_office': 'Received at the office',
  'deposited': 'Deposited in the bank',
  'cleared': 'Cleared',
  'bounced': 'Bounced',
};

const _placeHelp = {
  'at_office': 'When it is handed over to you; the time is saved',
  'deposited': 'The bank, the date and a photo of the slip',
  'cleared': 'After checking the bank: it counts as received',
  'bounced': 'Back to the collector as a task; the payment is due again',
};

bool collectionHasActions(JobContext c, Collection col) => c.canVerify(col) || col.nextPlaces.any((to) => c.canMoveCheque(col, to));

/// A receipt or cheque: where it is, and the next tap.
void showCollectionSheet(BuildContext context, JobContext c, Collection col) {
  showArkaSheet<void>(
    context,
    builder: (sheet) {
      void run(WidgetBuilder builder, String done) {
        Navigator.pop(sheet);
        openJobSheet(context, c.job.id, builder, done: done);
      }

      String? collector;
      for (final p in c.detail.payments) {
        if (p.id == col.stepId) collector = p.collectorId;
      }
      final who = c.name(collector ?? col.collectedBy);
      final now = c.now;
      return ArkaSheet(
        title: '${inr(col.amount)} ${modeIn(col.mode)}',
        subtitle: 'Receipt ${col.receiptNo} · ${momentWords(col.collectedAt, now: now)} · ${c.name(col.collectedBy)}',
        children: [
          const ArkaGap(14),
          ArkaGroup(inset: ArkaInset.none, children: [
            if (col.isCheque) ArkaKeyValue(label: 'Cheque', value: '${col.chequeBank ?? ''} ${col.chequeNo ?? ''}, dated ${dayWords(col.chequeDate, relative: false, now: now)}'),
            if (col.reference != null) ArkaKeyValue(label: 'Reference', value: col.reference!),
            if (col.depositBank != null) ArkaKeyValue(label: 'Deposited', value: '${col.depositBank}, ${dayWords(col.depositOn, now: now)}'),
            if (col.note != null) ArkaKeyValue(label: 'Note', value: col.note!),
            for (final path in [col.receiptPath, col.chequePhotoPath, col.depositSlipPath])
              if (path != null) ArkaKeyValue(label: 'Photo', value: path),
            ArkaKeyValue(label: 'Where it is', value: collectionTag(col, who).text),
          ]),
          if (collectionHasActions(c, col)) const ArkaGap(14),
          if (collectionHasActions(c, col))
            ArkaGroup(children: [
              if (c.canVerify(col))
                ArkaCell(
                  leading: const ArkaTile(icon: ArkaIcons.badgeCheck, color: ArkaTileColor.green),
                  title: 'Verify against the bank',
                  subtitle: 'You found it in the bank statement',
                  chevron: true,
                  onTap: () => run((_) => ConfirmSheet(title: 'Verify ${inr(col.amount)}', words: 'Receipt ${col.receiptNo}, ${modeIn(col.mode)}. It counts as received once verified.', save: 'Verify', action: () => c.repo.verifyCollection(col.id)), 'Verified.'),
                ),
              for (final to in col.nextPlaces)
                if (c.canMoveCheque(col, to))
                  ArkaCell(
                    leading: ArkaTile(icon: to == 'bounced' ? ArkaIcons.problem : ArkaIcons.chevron, color: to == 'bounced' ? ArkaTileColor.red : ArkaTileColor.soft),
                    title: _placeWords[to] ?? to,
                    subtitle: _placeHelp[to],
                    chevron: true,
                    onTap: () => run(
                      (_) => to == 'deposited'
                          ? DepositSheet(c: c, collection: col)
                          : ConfirmSheet(
                              title: _placeWords[to] ?? to,
                              words: to == 'bounced'
                                  ? 'Cheque ${col.chequeNo ?? ''} for ${inr(col.amount)} stops counting. It goes back to $who as a task, and the payment is due again.'
                                  : 'Cheque ${col.chequeNo ?? ''} for ${inr(col.amount)}.',
                              save: _placeWords[to] ?? 'Save',
                              red: to == 'bounced',
                              action: () => c.repo.moveCheque(col.id, to),
                            ),
                      to == 'bounced' ? 'Marked bounced.' : 'Saved: ${(_placeWords[to] ?? '').toLowerCase()}.',
                    ),
                  ),
            ]),
        ],
      );
    },
  );
}

// ------------------------------------------------------------------ the loan track

/// What moves each loan step on (Module 4, the 6-step loan track).
String loanHint(String step) {
  switch (step) {
    case 'pre_check':
      return 'At booking: CIBIL and running loans, the Aadhaar-linked mobile, age and a co-borrower where age needs one. Done starts the bank work.';
    case 'jan_samarth':
      return 'After the PM Surya Ghar registration: apply on Jan Samarth with the customer and save the e-token.';
    case 'branch_visit':
      return 'The customer signs the loan papers at the branch. Save the officer\'s name and phone.';
    case 'sanction':
      return 'Save the sanction amount, the loan account number and the day the bank checked it. Installation can start after this.';
    case 'wcr_bank_visit':
      return 'The WCR goes to the branch. Ask for the bank\'s visit within 2 days and check every 3 days.';
    case 'bank_payments':
      return 'The bank\'s first and last payments. When both are verified the loan track is complete.';
  }
  return 'The loan track is complete.';
}

class LoanSheet extends StatefulWidget {
  const LoanSheet({super.key, required this.c});

  final JobContext c;

  @override
  State<LoanSheet> createState() => _LoanSheetState();
}

class _LoanSheetState extends State<LoanSheet> with SavingState<LoanSheet> {
  late final Loan _loan = widget.c.detail.loan!;
  late final _bank = TextEditingController(text: _loan.bank ?? '');
  late final _branch = TextEditingController(text: _loan.branch ?? '');
  late final _cibil = TextEditingController(text: '${_loan.preCheck['cibil'] ?? ''}');
  late final _age = TextEditingController(text: '${_loan.preCheck['age'] ?? ''}');
  late final _coBorrower = TextEditingController(text: '${_loan.preCheck['co_borrower'] ?? ''}');
  late final _eToken = TextEditingController(text: _loan.eToken ?? '');
  late final _officer = TextEditingController(text: _loan.officerName ?? '');
  late final _officerPhone = TextEditingController(text: _loan.officerPhone ?? '');
  late final _amount = TextEditingController(text: _loan.sanctionAmount == null ? '' : plainNumber(_loan.sanctionAmount));
  late final _account = TextEditingController(text: _loan.loanAccountNo ?? '');
  final _note = TextEditingController();
  late DateTime? _sanctionedOn = _loan.sanctionedOn;
  late DateTime? _bankCheckedOn = _loan.bankCheckedOn;
  late DateTime? _wcrSentOn = _loan.wcrSentOn;
  late DateTime? _visitAskedOn = _loan.bankVisitAskedOn;
  late DateTime? _nextCheck = _loan.nextCheckOn;
  bool _stepDone = false;

  @override
  void dispose() {
    for (final t in [_bank, _branch, _cibil, _age, _coBorrower, _eToken, _officer, _officerPhone, _amount, _account, _note]) {
      t.dispose();
    }
    super.dispose();
  }

  static String? _t(TextEditingController t) {
    final v = t.text.trim();
    return v.isEmpty ? null : v;
  }

  static String? _d(DateTime? d) => d == null ? null : Ist.dateParam(d);

  void _save() {
    final step = _loan.step;
    final data = <String, dynamic>{'bank': _t(_bank), 'branch': _t(_branch), 'next_check_on': _d(_nextCheck)};
    if (step == 'pre_check') {
      final pre = Map<String, dynamic>.from(_loan.preCheck);
      void put(String key, TextEditingController t) {
        final v = _t(t);
        if (v == null) {
          pre.remove(key);
        } else {
          pre[key] = int.tryParse(v) ?? v;
        }
      }

      put('cibil', _cibil);
      put('age', _age);
      put('co_borrower', _coBorrower);
      data['pre_check'] = pre;
    }
    if (step == 'jan_samarth') data['e_token'] = _t(_eToken);
    if (step == 'branch_visit') {
      data['officer_name'] = _t(_officer);
      data['officer_phone'] = _t(_officerPhone);
    }
    if (step == 'sanction') {
      final typed = _t(_amount);
      final amount = typed == null ? null : double.tryParse(typed.replaceAll(',', ''));
      if (typed != null && amount == null) return refuse('Type the sanction amount as a number, for example 179000.');
      data['sanction_amount'] = amount;
      data['loan_account_no'] = _t(_account);
      data['sanctioned_on'] = _d(_sanctionedOn);
      data['bank_checked_on'] = _d(_bankCheckedOn);
    }
    if (step == 'wcr_bank_visit') {
      data['wcr_sent_on'] = _d(_wcrSentOn);
      data['bank_visit_asked_on'] = _d(_visitAskedOn);
    }
    final needs = switch (step) {
      'jan_samarth' => 'Save the Jan Samarth e-token first.',
      'branch_visit' => 'Save the loan officer\'s name first.',
      'wcr_bank_visit' => 'Save the day the WCR went to the branch and the day the bank visit was asked for.',
      _ => null,
    };
    save(
      () => widget.c.repo.saveLoan(widget.c.job.id, data, stepDone: _stepDone, note: _note.text),
      words: {if (needs != null) 'value_required': needs},
    );
  }

  Widget _date(String label, DateTime? value, ValueChanged<DateTime> onPick) {
    return PickCell(
      label: label,
      value: value == null ? 'Not set' : dayWords(value, now: widget.c.now),
      placeholder: value == null,
      onTap: () async {
        final d = await pickOfficeDate(context, initial: value, now: widget.c.now);
        if (d != null && mounted) setState(() => onPick(d));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final step = _loan.step;
    final stepWords = c.names.label('loan', step);
    return ArkaSheet(
      title: 'Loan: $stepWords',
      subtitle: _loan.bankWords.isEmpty ? null : _loan.bankWords,
      children: [
        sheetWords(loanHint(step)),
        const ArkaGap(14),
        ArkaForm(children: [
          textField('Bank', _bank),
          textField('Branch', _branch),
          if (step == 'pre_check') ...[
            textField('CIBIL score', _cibil, keyboard: TextInputType.number),
            textField('Customer\'s age', _age, keyboard: TextInputType.number),
            textField('Co-borrower, if age needs one', _coBorrower),
          ],
          if (step == 'jan_samarth') textField('Jan Samarth e-token', _eToken),
          if (step == 'branch_visit') ...[
            textField('Loan officer\'s name', _officer),
            textField('Officer\'s phone', _officerPhone, keyboard: TextInputType.phone),
          ],
          if (step == 'sanction') ...[
            textField('Sanction amount in rupees', _amount, keyboard: TextInputType.number),
            textField('Loan account number', _account),
          ],
          if (_stepDone) textField('Note (optional)', _note),
        ]),
        const ArkaGap(),
        ArkaGroup(inset: ArkaInset.none, children: [
          if (step == 'sanction') ...[
            _date('Sanctioned on', _sanctionedOn, (d) => _sanctionedOn = d),
            _date('The bank checked it on', _bankCheckedOn, (d) => _bankCheckedOn = d),
          ],
          if (step == 'wcr_bank_visit') ...[
            _date('WCR sent to the branch on', _wcrSentOn, (d) => _wcrSentOn = d),
            _date('Bank visit asked for on', _visitAskedOn, (d) => _visitAskedOn = d),
          ],
          _date('Next check', _nextCheck, (d) => _nextCheck = d),
          if (!_loan.done)
            ArkaCell(
              title: '$stepWords is done',
              subtitle: 'Moves the loan track to the next step',
              titleStyle: ArkaType.body,
              trailing: ArkaSwitch(value: _stepDone, onChanged: (v) => setState(() => _stepDone = v)),
            ),
        ]),
        ProblemNote(problem),
        sheetButtons(context, save: _stepDone ? 'Save and move on' : 'Save', onSave: _save, saving: saving),
      ],
    );
  }
}

// ------------------------------------------------------------------ when a booked customer cancels

/// Anyone on the job flags that the customer wants to cancel; the owner decides on the cancel page.
class AskCancelSheet extends StatefulWidget {
  const AskCancelSheet({super.key, required this.c});

  final JobContext c;

  @override
  State<AskCancelSheet> createState() => _AskCancelSheetState();
}

class _AskCancelSheetState extends State<AskCancelSheet> with SavingState<AskCancelSheet> {
  static const _typeIt = 'Type it in';
  String? _reason;
  final _typed = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final reason = _reason == _typeIt ? _typed.text.trim() : _reason;
    if (reason == null || reason.isEmpty) return refuse('Pick the reason, or type it in.');
    save(() => widget.c.repo.askCancel(widget.c.job.id, reason, note: _note.text));
  }

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: 'Customer wants to cancel',
      subtitle: 'Flag it with the reason. Shravan decides and does the refund.',
      children: [
        const ArkaLabel('Why'),
        ChoiceGroup<String>(
          choices: [for (final r in [...cancelReasons, _typeIt]) (r, r, null)],
          value: _reason,
          onPick: (v) => setState(() => _reason = v),
        ),
        const ArkaGap(),
        ArkaForm(children: [
          if (_reason == _typeIt) textField('The reason', _typed, autofocus: true),
          textField('What the customer said (optional)', _note),
        ]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Flag it', onSave: _save, saving: saving, red: true),
      ],
    );
  }
}

class RefundPaidSheet extends StatefulWidget {
  const RefundPaidSheet({super.key, required this.c});

  final JobContext c;

  @override
  State<RefundPaidSheet> createState() => _RefundPaidSheetState();
}

class _RefundPaidSheetState extends State<RefundPaidSheet> with SavingState<RefundPaidSheet> {
  late final TextEditingController _how = TextEditingController(text: widget.c.detail.decidedCancel?.refundHow ?? '');
  late DateTime _on = Ist.dayOf(widget.c.now);

  @override
  void dispose() {
    _how.dispose();
    super.dispose();
  }

  void _save() {
    if (_how.text.trim().isEmpty) return refuse('Say how the refund went back.');
    save(() => widget.c.repo.refundPaid(widget.c.job.id, _how.text, _on));
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.c.detail.decidedCancel;
    return ArkaSheet(
      title: 'Refund paid',
      subtitle: '${inr(x?.refundAmount)} back to ${widget.c.job.customerName}',
      children: [
        const ArkaGap(14),
        ArkaForm(children: [textField('How it went back', _how, autofocus: true, hint: 'UPI to the customer\'s number')]),
        const ArkaGap(),
        ArkaGroup(children: [
          PickCell(
            label: 'Paid on',
            value: dayWords(_on, now: widget.c.now),
            onTap: () async {
              final d = await pickOfficeDate(context, initial: _on, last: Ist.dayOf(widget.c.now), now: widget.c.now);
              if (d != null && mounted) setState(() => _on = d);
            },
          ),
        ]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Mark paid', onSave: _save, saving: saving),
      ],
    );
  }
}

// ------------------------------------------------------------------ service

/// The clocks, from Settings (ticket_days).
String ticketClock(String kind) {
  switch (kind) {
    case 'complaint':
      return 'Reply the same day and visit within 2 days. The customer confirms the fix.';
    case 'portal_complaint':
      return 'A portal complaint has 8 days for the reply, under MNRE\'s SOP.';
    case 'inspection_defect':
      return 'A third-party inspection defect has 15 days, with proof in the portal\'s format.';
    case 'amc_visit':
      return 'Cleaning before and after photos, the inverter reading, the earthing and connection check, and a rating.';
    case 'first_bill_check':
      return '30 to 45 days after Solar ON: export units visible and the bill down, otherwise a DISCOM billing complaint.';
  }
  return '';
}

class OpenTicketSheet extends StatefulWidget {
  const OpenTicketSheet({super.key, required this.c});

  final JobContext c;

  @override
  State<OpenTicketSheet> createState() => _OpenTicketSheetState();
}

class _OpenTicketSheetState extends State<OpenTicketSheet> with SavingState<OpenTicketSheet> {
  String _kind = 'complaint';
  String? _category;
  String _source = 'call';
  final _description = TextEditingController();

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  void _save() {
    if (_description.text.trim().isEmpty) return refuse('Say what the problem is.');
    final c = widget.c;
    save(() => c.repo.openTicket(c.job.id, kind: _kind, description: _description.text, category: _category, source: _source));
  }

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: 'Open a ticket',
      subtitle: 'Its owner gets the task and the clock',
      children: [
        const ArkaLabel('What'),
        ArkaChips(children: [
          for (final k in ticketKindWords.entries) ArkaChip(k.value, state: _kind == k.key ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _kind = k.key)),
        ]),
        ArkaCaption(ticketClock(_kind)),
        const ArkaLabel('Problem'),
        ArkaChips(children: [
          for (final k in ticketCategoryWords.entries) ArkaChip(k.value, state: _category == k.key ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _category = _category == k.key ? null : k.key)),
        ]),
        const ArkaLabel('Came by'),
        ArkaChips(children: [
          for (final k in ticketSourceWords.entries) ArkaChip(k.value, state: _source == k.key ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _source = k.key)),
        ]),
        const ArkaLabel('What the customer says'),
        ArkaTextArea(hint: 'In their words', controller: _description, margin: const EdgeInsets.symmetric(horizontal: 16)),
        ProblemNote(problem),
        sheetButtons(context, save: 'Open it', onSave: _save, saving: saving),
      ],
    );
  }
}

class CloseTicketSheet extends StatefulWidget {
  const CloseTicketSheet({super.key, required this.c, required this.ticket});

  final JobContext c;
  final ServiceTicket ticket;

  @override
  State<CloseTicketSheet> createState() => _CloseTicketSheetState();
}

class _CloseTicketSheetState extends State<CloseTicketSheet> with SavingState<CloseTicketSheet> {
  final _resolution = TextEditingController();
  final _reading = TextEditingController();
  bool _confirmed = false;
  int? _rating;

  @override
  void dispose() {
    _resolution.dispose();
    _reading.dispose();
    super.dispose();
  }

  void _save() {
    if (_resolution.text.trim().isEmpty) return refuse('Say what was done.');
    save(() => widget.c.repo.closeTicket(widget.ticket.id, resolution: _resolution.text, customerConfirmed: _confirmed, rating: _rating, inverterReading: _reading.text));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    return ArkaSheet(
      title: 'Close ${wordFor(ticketKindWords, t.kind).toLowerCase()} ${t.ticketNo}',
      subtitle: t.description,
      children: [
        const ArkaLabel('What was done'),
        ArkaTextArea(hint: 'What was done', controller: _resolution, margin: const EdgeInsets.symmetric(horizontal: 16), autofocus: true),
        const ArkaGap(),
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(title: 'The customer confirmed the fix', titleStyle: ArkaType.body, trailing: ArkaSwitch(value: _confirmed, onChanged: (v) => setState(() => _confirmed = v))),
        ]),
        const ArkaLabel('The customer\'s rating'),
        ArkaChips(children: [
          for (var r = 1; r <= 5; r++) ArkaChip('$r', state: _rating == r ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _rating = _rating == r ? null : r)),
        ]),
        const ArkaGap(),
        ArkaForm(children: [textField('Inverter reading (optional)', _reading)]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Close it', onSave: _save, saving: saving),
      ],
    );
  }
}

// ------------------------------------------------------------------ the job page's menu

/// The round "more" button on the job page: a note, the customer's page, a person, a ticket, cancel.
void showJobMenu(BuildContext context, JobContext c) {
  showArkaSheet<void>(
    context,
    builder: (sheet) {
      void then(VoidCallback action) {
        Navigator.pop(sheet);
        action();
      }

      final j = c.job;
      return ArkaSheet(
        title: j.customerName,
        subtitle: '${j.jobNoText} · ${c.names.numbered(j.stage)}',
        children: [
          const ArkaGap(14),
          ArkaGroup(children: [
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.addNote, color: ArkaTileColor.gray),
              title: 'Add a note',
              subtitle: 'Notes on a job come with the next database sprint',
              dense: true,
            ),
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.whatsapp, color: ArkaTileColor.teal),
              title: 'Copy the customer\'s page link',
              subtitle: 'Their tracking page, by its code',
              dense: true,
              chevron: true,
              onTap: () => then(() => copyWords(context, j.trackingCode, 'The page code is copied.')),
            ),
            if (c.canAddPerson)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.addPerson, color: ArkaTileColor.blue),
                title: 'Add a person to the job',
                dense: true,
                chevron: true,
                onTap: () => then(() => openJobSheet(context, j.id, (_) => AddPersonSheet(c: c), done: 'Added to the job.')),
              ),
            if (c.canOpenTicket)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.service, color: ArkaTileColor.orange),
                title: 'Open a service ticket',
                dense: true,
                chevron: true,
                onTap: () => then(() => openJobSheet(context, j.id, (_) => OpenTicketSheet(c: c), done: 'Ticket opened. Its owner has the task.')),
              ),
            if (c.canAskCancel)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.close, color: ArkaTileColor.red),
                title: 'Customer wants to cancel',
                titleStyle: ArkaType.titleSmall.copyWith(color: ArkaColors.late),
                dense: true,
                chevron: true,
                onTap: () => then(() => openJobSheet(context, j.id, (_) => AskCancelSheet(c: c), done: 'Flagged. Shravan decides.')),
              ),
            if (c.canDecideCancel)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.close, color: ArkaTileColor.red),
                title: 'Decide: keep the job or cancel it',
                dense: true,
                chevron: true,
                onTap: () => then(() => context.push('/jobs/${j.id}/cancel')),
              ),
          ]),
        ],
      );
    },
  );
}
