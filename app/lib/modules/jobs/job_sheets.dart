import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import 'job_access.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_widgets.dart';

// The dialogs and sheets of the job page. Each dialog calls one database function and stays open with
// the reason in plain words when the database refuses (SavingState).

const _body = TextStyle(fontSize: 14, height: 1.4, color: ArkaColors.ink2);
const _small = TextStyle(fontSize: 13, height: 1.4, color: ArkaColors.ink2);

// ------------------------------------------------------------------ steps

/// What a step takes when it is done (SCHEMA.md, "Job steps: keys and what they need").
class StepNeed {
  const StepNeed({this.valueLabel, this.keyboard, this.proofLabel, this.proofRequired = false, this.hint});

  final String? valueLabel;
  final TextInputType? keyboard;
  final String? proofLabel;
  final bool proofRequired;
  final String? hint;
}

StepNeed stepNeed(String key, JobRow job, double tolerancePercent) {
  switch (key) {
    case 'portal_register':
      return const StepNeed(valueLabel: 'Application number', hint: 'From PM Surya Ghar. It starts the portal age clock.');
    case 'dcr_number':
      return const StepNeed(
          valueLabel: 'DCR certificate number',
          keyboard: TextInputType.number,
          hint: '16 digits, from the NISE DCR portal. PM Surya Ghar pulls the module serials and capacity from it.');
    case 'install':
      final applied = job.systemKw;
      final range = applied == null
          ? null
          : 'Applied ${kw(applied)}. It must be within ${plainNumber(tolerancePercent)}%: '
              '${plainNumber(applied * (1 - tolerancePercent / 100))} to ${plainNumber(applied * (1 + tolerancePercent / 100))} kW.';
      return StepNeed(
          valueLabel: 'Installed kW',
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          proofLabel: 'After photos (optional)',
          hint: range);
    case 'net_meter':
      return const StepNeed(valueLabel: 'Net meter number', proofLabel: 'Photo of the net meter with its number', proofRequired: true);
    case 'handover':
      return const StepNeed(proofLabel: 'Photo of the handover sheet the customer signed', proofRequired: true);
    case 'agreement_approved':
      return const StepNeed(
          proofLabel: 'Portal screenshot (optional)',
          hint: 'We do this for the customer: the portal sends a one-time code to their phone, so call them for it, '
              'then approve. Do it last, as any edit after approval cancels it.');
    case 'dispatch':
      return const StepNeed(proofLabel: 'Photo of the loaded vehicle (optional)');
    case 'estimate_paid':
      return const StepNeed(proofLabel: 'Receipt photo (optional)');
    case 'wcr_signed':
      return const StepNeed(proofLabel: 'Photo of the signed WCR (optional)');
    case 'cash_before_dispatch':
      return const StepNeed(hint: 'Done once the before-dispatch payment is verified against the bank.');
    case 'loan_sanctioned':
      return const StepNeed(hint: 'Done once the loan track is past its sanction step.');
    case 'discom_feasibility':
      return const StepNeed(hint: 'Saves today as the DISCOM approval date.');
    case 'switch_on':
      return const StepNeed(hint: 'Saves now as the Solar ON time.');
    case 'central_subsidy':
      return const StepNeed(hint: 'Saves today as the day the central subsidy was credited.');
    case 'state_subsidy':
      return const StepNeed(hint: 'Saves today as the day the UP subsidy was credited.');
  }
  return const StepNeed();
}

class StepDoneDialog extends StatefulWidget {
  const StepDoneDialog({super.key, required this.c, required this.step});

  final JobContext c;
  final JobStep step;

  @override
  State<StepDoneDialog> createState() => _StepDoneDialogState();
}

class _StepDoneDialogState extends State<StepDoneDialog> with SavingState<StepDoneDialog> {
  final _value = TextEditingController();
  final _note = TextEditingController();
  final _proof = TextEditingController();
  late final StepNeed _need = stepNeed(widget.step.recipeKey, widget.c.job, widget.c.settings.capacityTolerancePercent);
  late final String _suggested = fileFor(widget.c.job.jobNo, widget.step.recipeKey);

  @override
  void initState() {
    super.initState();
    if (_need.proofRequired) _proof.text = _suggested;
  }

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
    final label = _need.valueLabel;
    if (label != null && value.isEmpty) return refuse('Type the ${label.toLowerCase()}.');
    if (s.recipeKey == 'dcr_number' && !RegExp(r'^[0-9]{16}$').hasMatch(value)) return refuse('The DCR certificate number has 16 digits.');
    if (s.recipeKey == 'install' && double.tryParse(value) == null) return refuse('Type the installed kW as a number, for example 3.24.');
    if (_need.proofRequired && _proof.text.trim().isEmpty) return refuse('Add the photo.');
    final needs = switch (s.recipeKey) {
      'portal_register' => 'Type the application number.',
      'install' => 'Type the installed kW.',
      'net_meter' => 'Type the meter number and add its photo.',
      _ => null,
    };
    save(
      () => widget.c.repo.stepDone(s.id, value: value, note: _note.text, proofPath: _proof.text),
      words: {
        if (s.recipeKey == 'install_approve') 'not_allowed': 'Only the manager or the owner gives the final approval.',
        if (needs != null) 'value_required': needs,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.step;
    final c = widget.c;
    final label = _need.valueLabel;
    final proof = _need.proofLabel;
    final hint = _need.hint;
    return actionDialog(
      context: context,
      title: s.title,
      saveLabel: 'Done',
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        Text('${wordFor(kindWords, s.kind)} · ${c.name(s.ownerId)}${s.optional ? ' · if needed' : ''}', style: _body),
        if (hint != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(hint, style: _small)),
        if (label != null) Field(controller: _value, label: label, keyboard: _need.keyboard, autofocus: true),
        if (proof != null) FileField(controller: _proof, label: proof, suggestion: _suggested),
        Field(controller: _note, label: 'Note (optional)', lines: 2),
      ],
    );
  }
}

class SkipStepDialog extends StatefulWidget {
  const SkipStepDialog({super.key, required this.c, required this.step});

  final JobContext c;
  final JobStep step;

  @override
  State<SkipStepDialog> createState() => _SkipStepDialogState();
}

class _SkipStepDialogState extends State<SkipStepDialog> with SavingState<SkipStepDialog> {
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
    return actionDialog(
      context: context,
      title: 'Not needed on this job?',
      saveLabel: 'Skip it',
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        Text(widget.step.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('For a step this job does not need, or one done before the app. The reason stays in the activity.', style: _small),
        ),
        Field(controller: _reason, label: 'Reason', autofocus: true, lines: 2),
      ],
    );
  }
}

class NextStageDialog extends StatefulWidget {
  const NextStageDialog({super.key, required this.c, required this.next});

  final JobContext c;
  final String next;

  @override
  State<NextStageDialog> createState() => _NextStageDialogState();
}

class _NextStageDialogState extends State<NextStageDialog> with SavingState<NextStageDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final left = [for (final s in c.detail.currentSteps) if (s.isTodo) s.title];
    return actionDialog(
      context: context,
      title: 'Move to ${c.names.numbered(widget.next)}?',
      saveLabel: 'Move on',
      onSave: () => save(() => c.repo.nextStage(c.job.id, note: _note.text)),
      saving: saving,
      problem: problem,
      children: [
        Text(
            'Every required step of ${c.names.stage(c.job.stage)} is done. The next stage\'s steps become tasks for their '
            'owners, and payments due at ${c.names.stage(widget.next)} fall due.',
            style: _body),
        if (left.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text('Marked not needed: ${left.join('; ')}.', style: _small)),
        Field(controller: _note, label: 'Note (optional)', lines: 2),
      ],
    );
  }
}

/// A step: who does it, what it recorded, and its buttons.
void showStepSheet(BuildContext context, JobContext c, JobStep s) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) {
      void run(Widget dialog, String done) {
        Navigator.pop(sheet);
        openJobDialog(context, c.job.id, dialog, done: done);
      }

      final usual = c.recipe[s.recipeKey]?.dueDays;
      final String status;
      if (s.isDone) {
        status = 'Done ${momentWords(s.doneAt)} by ${c.name(s.doneBy)}';
      } else if (s.isSkipped) {
        status = 'Not needed, marked ${momentWords(s.doneAt)} by ${c.name(s.doneBy)}';
      } else if (s.doneByItself) {
        status = s.recipeKey == 'token' ? 'Done at Won' : 'Done by itself when the documents are in and verified';
      } else if (c.locked(s)) {
        status = 'Locked until the customer approves the agreement';
      } else {
        status = s.stage == c.job.stage ? 'To do now' : 'Comes at ${c.names.stage(s.stage)}';
      }
      final need = stepNeed(s.recipeKey, c.job, c.settings.capacityTolerancePercent);
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ListTile(
              title: Text(s.title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text([
                wordFor(kindWords, s.kind),
                c.names.numbered(s.stage),
                if (s.optional) 'if needed',
              ].join(' · ')),
            ),
            KeyValue('Owner', c.name(s.ownerId)),
            KeyValue('Where it is', status),
            if (s.value != null) KeyValue(need.valueLabel ?? 'Recorded', s.value!),
            if (s.nextCheckOn != null && s.isTodo) KeyValue('Next check', dayWords(s.nextCheckOn)),
            if (usual != null && s.kind != 'ask') KeyValue(s.kind == 'check' ? 'Usual time' : 'Days to do it', dayCount(usual)),
            if (s.note != null) KeyValue('Note', s.note!),
            if (s.proofPath != null)
              ListTile(
                leading: const Icon(Icons.photo_outlined),
                title: const Text('Photo or file'),
                subtitle: SelectableText(s.proofPath!),
              ),
            if (need.hint != null && s.isTodo) Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 4), child: Text(need.hint!, style: _small)),
            if (c.canDoStep(s) && !c.locked(s))
              ListTile(
                leading: const Icon(Icons.check_circle_outline, color: ArkaColors.ok),
                title: const Text('Done'),
                onTap: () => run(StepDoneDialog(c: c, step: s), '${s.title}: done.'),
              ),
            if (c.canSkipStep(s))
              ListTile(
                leading: const Icon(Icons.redo, color: ArkaColors.ink2),
                title: const Text('Not needed on this job'),
                subtitle: const Text('Skip it, with the reason'),
                onTap: () => run(SkipStepDialog(c: c, step: s), 'Step skipped.'),
              ),
            const SizedBox(height: 8),
          ]),
        ),
      );
    },
  );
}

// ------------------------------------------------------------------ people

class AddPersonDialog extends StatefulWidget {
  const AddPersonDialog({super.key, required this.c});

  final JobContext c;

  @override
  State<AddPersonDialog> createState() => _AddPersonDialogState();
}

class _AddPersonDialogState extends State<AddPersonDialog> with SavingState<AddPersonDialog> {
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
    return actionDialog(
      context: context,
      title: 'Add a person to the job',
      saveLabel: 'Add',
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        ChoiceField<String>(
          label: 'Person',
          value: _staff,
          items: {for (final p in people) p.id: p.roleNames.isEmpty ? p.name : '${p.name}, ${p.roleNames.join(', ')}'},
          onChanged: (v) => setState(() => _staff = v),
        ),
        ChoiceField<String>(label: 'On the job as', value: _role, items: roles, onChanged: (v) => setState(() => _role = v ?? _role)),
        const Padding(padding: EdgeInsets.only(top: 8), child: Text('They get a push and see the job from now on.', style: _small)),
      ],
    );
  }
}

// ------------------------------------------------------------------ documents

class ReceiveDocumentDialog extends StatefulWidget {
  const ReceiveDocumentDialog({super.key, required this.c, required this.kind, required this.label});

  final JobContext c;
  final String kind;
  final String label;

  @override
  State<ReceiveDocumentDialog> createState() => _ReceiveDocumentDialogState();
}

class _ReceiveDocumentDialogState extends State<ReceiveDocumentDialog> with SavingState<ReceiveDocumentDialog> {
  late final String _suggested = fileFor(widget.c.job.jobNo, widget.label, ext: 'pdf');
  late final TextEditingController _file = TextEditingController(text: _suggested);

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
    return actionDialog(
      context: context,
      title: 'Received: ${widget.label}',
      saveLabel: 'Received',
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        const Text('Scan it with the phone\'s document scanner as one PDF. The document coordinator verifies it next.', style: _small),
        FileField(controller: _file, label: 'File', suggestion: _suggested),
      ],
    );
  }
}

class RejectDocumentDialog extends StatefulWidget {
  const RejectDocumentDialog({super.key, required this.c, required this.document});

  final JobContext c;
  final JobDocument document;

  @override
  State<RejectDocumentDialog> createState() => _RejectDocumentDialogState();
}

class _RejectDocumentDialogState extends State<RejectDocumentDialog> with SavingState<RejectDocumentDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    if (_reason.text.trim().isEmpty) return refuse('Give the reason.');
    save(() => widget.c.repo.markDocument(widget.c.job.id, widget.document.kind, 'rejected', reason: _reason.text));
  }

  @override
  Widget build(BuildContext context) {
    return actionDialog(
      context: context,
      title: 'Reject: ${widget.document.label}',
      saveLabel: 'Reject',
      onSave: _save,
      saving: saving,
      problem: problem,
      danger: true,
      children: [
        const Text('The sales executive gets a task to bring it again.', style: _small),
        Field(controller: _reason, label: 'What is wrong with it', autofocus: true, lines: 2),
      ],
    );
  }
}

class AddDocumentDialog extends StatefulWidget {
  const AddDocumentDialog({super.key, required this.c});

  final JobContext c;

  @override
  State<AddDocumentDialog> createState() => _AddDocumentDialogState();
}

class _AddDocumentDialogState extends State<AddDocumentDialog> with SavingState<AddDocumentDialog> {
  String? _kind;
  final _file = TextEditingController();

  @override
  void dispose() {
    _file.dispose();
    super.dispose();
  }

  String? get _suggested {
    final k = _kind;
    return k == null ? null : fileFor(widget.c.job.jobNo, wordFor(documentKindWords, k), ext: 'pdf');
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
    final kinds = {for (final k in documentKinds) if (!have.contains(k)) k: wordFor(documentKindWords, k)};
    return actionDialog(
      context: context,
      title: 'Add a document',
      saveLabel: 'Received',
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        ChoiceField<String>(
          label: 'Document',
          value: _kind,
          items: kinds,
          onChanged: (v) => setState(() {
            _kind = v;
            final name = _suggested;
            if (name != null) _file.text = name;
          }),
        ),
        FileField(controller: _file, label: 'File', suggestion: _suggested),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Loan papers, the sanction letter, the WCR and the other bank papers go into the Bank folder by themselves.', style: _small),
        ),
      ],
    );
  }
}

/// A document: its file, who received and verified it, and its buttons.
void showDocumentSheet(BuildContext context, JobContext c, JobDocument d) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) {
      void run(Widget dialog, String done) {
        Navigator.pop(sheet);
        openJobDialog(context, c.job.id, dialog, done: done);
      }

      final checks = c.canCheckDocument(d);
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ListTile(
              title: Text(d.label, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text([
                wordFor(documentStatusWords, d.status),
                d.inBankFolder ? 'Bank folder' : 'Documents',
                if (!d.required) 'only where it is needed',
              ].join(' · ')),
            ),
            if (d.filePath != null)
              ListTile(leading: const Icon(Icons.description_outlined), title: const Text('File'), subtitle: SelectableText(d.filePath!)),
            if (d.receivedAt != null) KeyValue('Received', '${momentWords(d.receivedAt)} by ${c.name(d.receivedBy)}'),
            if (d.verifiedAt != null)
              KeyValue(d.status == 'rejected' ? 'Rejected' : 'Verified', '${momentWords(d.verifiedAt)} by ${c.name(d.verifiedBy)}'),
            if (d.rejectReason != null) KeyValue('Reason', d.rejectReason!),
            if (c.canReceiveDocument)
              ListTile(
                leading: const Icon(Icons.file_upload_outlined, color: ArkaColors.tint),
                title: Text(d.status == 'missing' ? 'Mark received' : 'Received again, with a new file'),
                onTap: () => run(ReceiveDocumentDialog(c: c, kind: d.kind, label: d.label), '${d.label}: received.'),
              ),
            if (checks && d.status == 'received')
              ListTile(
                leading: const Icon(Icons.verified_outlined, color: ArkaColors.ok),
                title: const Text('Verify'),
                subtitle: const Text('You checked the scan against the original'),
                onTap: () => run(
                  ConfirmDialog(
                    title: 'Verify ${d.label}?',
                    body: d.kind == 'passbook'
                        ? 'You checked the scan, with the bank\'s stamp or signature where it is needed.'
                        : 'You checked the scan: it is clear, complete and the names match.',
                    saveLabel: 'Verify',
                    action: () => c.repo.markDocument(c.job.id, d.kind, 'verified'),
                  ),
                  '${d.label}: verified.',
                ),
              ),
            if (checks && (d.status == 'received' || d.status == 'verified'))
              ListTile(
                leading: const Icon(Icons.block, color: ArkaColors.late),
                title: const Text('Reject'),
                subtitle: const Text('With the reason; the sales executive gets a task'),
                onTap: () => run(RejectDocumentDialog(c: c, document: d), 'Rejected. The sales executive gets a task to bring it again.'),
              ),
            const SizedBox(height: 8),
          ]),
        ),
      );
    },
  );
}

// ------------------------------------------------------------------ yes or no

class ConfirmDialog extends StatefulWidget {
  const ConfirmDialog({super.key, required this.title, required this.body, required this.saveLabel, required this.action, this.danger = false});

  final String title;
  final String body;
  final String saveLabel;
  final Future<void> Function() action;
  final bool danger;

  @override
  State<ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<ConfirmDialog> with SavingState<ConfirmDialog> {
  @override
  Widget build(BuildContext context) {
    return actionDialog(
      context: context,
      title: widget.title,
      saveLabel: widget.saveLabel,
      onSave: () => save(widget.action),
      saving: saving,
      problem: problem,
      danger: widget.danger,
      children: [Text(widget.body, style: _body)],
    );
  }
}

// ------------------------------------------------------------------ money

class ScheduleDialog extends StatefulWidget {
  const ScheduleDialog({super.key, required this.c, required this.step});

  final JobContext c;
  final PaymentStep step;

  @override
  State<ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends State<ScheduleDialog> with SavingState<ScheduleDialog> {
  DateTime? _at;
  String? _collector;
  final _reason = TextEditingController();

  @override
  void initState() {
    super.initState();
    final had = widget.step.collectAt;
    _at = had != null && had.isAfter(DateTime.now().toUtc()) ? had : null;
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
    if (!at.isAfter(DateTime.now().toUtc())) return refuse('That time has passed. Pick a later one.');
    final c = widget.c;
    final newCollector = c.canChangeCollector && _collector != p.collectorId ? _collector : null;
    save(() => c.repo.schedulePayment(p.id, at, collectorId: newCollector, reason: _reason.text));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final p = widget.step;
    final people = [for (final s in c.staff.values) if (s.active || s.id == _collector) s]..sort((a, b) => a.name.compareTo(b.name));
    return actionDialog(
      context: context,
      title: p.collectAt == null ? 'Set the collection' : 'A new date',
      saveLabel: 'Save the date',
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        Text('${p.label}: ${inr(p.balance)} to collect from ${c.job.customerName}.', style: _body),
        PickRow(
          icon: Icons.event_outlined,
          label: 'Date and time',
          value: _at == null ? 'Pick a date and time' : momentWords(_at),
          onTap: () async {
            final m = await pickOfficeMoment(context, initial: _at);
            if (m != null && mounted) setState(() => _at = m);
          },
        ),
        if (c.canChangeCollector)
          ChoiceField<String>(
            label: 'Who collects',
            value: _collector,
            items: {for (final s in people) s.id: s.name},
            onChanged: (v) => setState(() => _collector = v),
          )
        else
          Padding(padding: const EdgeInsets.only(top: 12), child: Text('Collects: ${c.name(p.collectorId)}', style: _body)),
        Field(
          controller: _reason,
          label: p.collectAt == null ? 'Reason (optional)' : 'Why the new date (optional)',
          help: 'With a reason it shows as promised: a promise or a slip. The old date stays in the history.',
          lines: 2,
        ),
      ],
    );
  }
}

class DepositDialog extends StatefulWidget {
  const DepositDialog({super.key, required this.c, required this.collection});

  final JobContext c;
  final Collection collection;

  @override
  State<DepositDialog> createState() => _DepositDialogState();
}

class _DepositDialogState extends State<DepositDialog> with SavingState<DepositDialog> {
  final _bank = TextEditingController();
  late final String _suggested = fileFor(widget.c.job.jobNo, 'Deposit slip ${widget.collection.chequeNo ?? ''}');
  late final TextEditingController _slip = TextEditingController(text: _suggested);
  DateTime _on = Ist.today();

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
    return actionDialog(
      context: context,
      title: 'Deposited in the bank',
      saveLabel: 'Save',
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        Text('Cheque ${col.chequeNo ?? ''}, ${col.chequeBank ?? ''}, ${inr(col.amount)}.', style: _body),
        Field(controller: _bank, label: 'Bank and branch it went into', autofocus: true),
        PickRow(
          icon: Icons.event_outlined,
          label: 'Deposited on',
          value: dayWords(_on),
          onTap: () async {
            final d = await pickOfficeDate(context, initial: _on, last: Ist.today());
            if (d != null && mounted) setState(() => _on = d);
          },
        ),
        FileField(controller: _slip, label: 'Photo of the deposit slip', suggestion: _suggested),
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
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) {
      void run(Widget dialog, String done) {
        Navigator.pop(sheet);
        openJobDialog(context, c.job.id, dialog, done: done);
      }

      String? collector;
      for (final p in c.detail.payments) {
        if (p.id == col.stepId) collector = p.collectorId;
      }
      final who = c.name(collector ?? col.collectedBy);
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ListTile(
              title: Text('${inr(col.amount)} ${modeIn(col.mode)}', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('Receipt ${col.receiptNo} · ${momentWords(col.collectedAt)} · ${c.name(col.collectedBy)}'),
            ),
            if (col.isCheque) KeyValue('Cheque', '${col.chequeBank ?? ''} ${col.chequeNo ?? ''}, dated ${dayWords(col.chequeDate, relative: false)}'),
            if (col.reference != null) KeyValue('Reference', col.reference!),
            if (col.depositBank != null) KeyValue('Deposited', '${col.depositBank}, ${dayWords(col.depositOn)}'),
            if (col.note != null) KeyValue('Note', col.note!),
            for (final path in [col.receiptPath, col.chequePhotoPath, col.depositSlipPath])
              if (path != null) ListTile(leading: const Icon(Icons.photo_outlined), title: const Text('Photo'), subtitle: SelectableText(path)),
            if (c.canVerify(col))
              ListTile(
                leading: const Icon(Icons.verified_outlined, color: ArkaColors.ok),
                title: const Text('Verify against the bank'),
                subtitle: const Text('You found it in the bank statement'),
                onTap: () => run(
                  ConfirmDialog(
                    title: 'Verify ${inr(col.amount)}?',
                    body: 'Receipt ${col.receiptNo}, ${modeIn(col.mode)}. It counts as received once verified.',
                    saveLabel: 'Verify',
                    action: () => c.repo.verifyCollection(col.id),
                  ),
                  'Verified.',
                ),
              ),
            for (final to in col.nextPlaces)
              if (c.canMoveCheque(col, to))
                ListTile(
                  leading: Icon(to == 'bounced' ? Icons.error_outline : Icons.arrow_forward, color: to == 'bounced' ? ArkaColors.late : ArkaColors.tint),
                  title: Text(_placeWords[to] ?? to),
                  subtitle: Text(_placeHelp[to] ?? ''),
                  onTap: () => run(
                    to == 'deposited'
                        ? DepositDialog(c: c, collection: col)
                        : ConfirmDialog(
                            title: '${_placeWords[to]}?',
                            body: to == 'bounced'
                                ? 'Cheque ${col.chequeNo ?? ''} for ${inr(col.amount)} stops counting. It goes back to $who as a task, and the payment is due again.'
                                : 'Cheque ${col.chequeNo ?? ''} for ${inr(col.amount)}.',
                            saveLabel: _placeWords[to] ?? 'Save',
                            danger: to == 'bounced',
                            action: () => c.repo.moveCheque(col.id, to),
                          ),
                    to == 'bounced' ? 'Marked bounced.' : 'Saved: ${(_placeWords[to] ?? '').toLowerCase()}.',
                  ),
                ),
            const SizedBox(height: 8),
          ]),
        ),
      );
    },
  );
}

/// "in cash", "by cheque", "by UPI", "by bank transfer".
String modeIn(String mode) => mode == 'cash' ? 'in cash' : 'by ${mode == 'upi' ? 'UPI' : wordFor(modeWords, mode).toLowerCase()}';

// ------------------------------------------------------------------ the loan track

/// What moves each loan step on (Module 4, the 6-step loan track).
String loanHint(String step) {
  switch (step) {
    case 'pre_check':
      return 'At booking: CIBIL and running loans, the Aadhaar-linked mobile, age and co-borrower. Mark it done to start the bank work.';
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

class LoanDialog extends StatefulWidget {
  const LoanDialog({super.key, required this.c});

  final JobContext c;

  @override
  State<LoanDialog> createState() => _LoanDialogState();
}

class _LoanDialogState extends State<LoanDialog> with SavingState<LoanDialog> {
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
    return PickRow(
      icon: Icons.event_outlined,
      label: label,
      value: value == null ? 'Not set' : dayWords(value),
      onTap: () async {
        final d = await pickOfficeDate(context, initial: value);
        if (d != null && mounted) setState(() => onPick(d));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final step = _loan.step;
    final stepWords = c.names.label('loan', step);
    return actionDialog(
      context: context,
      title: 'Loan: $stepWords',
      saveLabel: _stepDone ? 'Save and move on' : 'Save',
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        Text(loanHint(step), style: _small),
        Field(controller: _bank, label: 'Bank'),
        Field(controller: _branch, label: 'Branch'),
        if (step == 'pre_check') ...[
          Field(controller: _cibil, label: 'CIBIL score', keyboard: TextInputType.number),
          Field(controller: _age, label: 'Customer\'s age', keyboard: TextInputType.number),
          Field(controller: _coBorrower, label: 'Co-borrower, if age needs one'),
        ],
        if (step == 'jan_samarth') Field(controller: _eToken, label: 'Jan Samarth e-token'),
        if (step == 'branch_visit') ...[
          Field(controller: _officer, label: 'Loan officer\'s name'),
          Field(controller: _officerPhone, label: 'Officer\'s phone', keyboard: TextInputType.phone),
        ],
        if (step == 'sanction') ...[
          Field(controller: _amount, label: 'Sanction amount in rupees', keyboard: TextInputType.number),
          Field(controller: _account, label: 'Loan account number'),
          _date('Sanctioned on', _sanctionedOn, (d) => _sanctionedOn = d),
          _date('The bank checked it on', _bankCheckedOn, (d) => _bankCheckedOn = d),
        ],
        if (step == 'wcr_bank_visit') ...[
          _date('WCR sent to the branch on', _wcrSentOn, (d) => _wcrSentOn = d),
          _date('Bank visit asked for on', _visitAskedOn, (d) => _visitAskedOn = d),
        ],
        _date('Next check', _nextCheck, (d) => _nextCheck = d),
        if (!_loan.done)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _stepDone,
            onChanged: (v) => setState(() => _stepDone = v),
            title: Text('$stepWords is done'),
            subtitle: const Text('Moves the loan track to the next step'),
          ),
        if (_stepDone) Field(controller: _note, label: 'Note (optional)'),
      ],
    );
  }
}

// ------------------------------------------------------------------ when a booked customer cancels

class AskCancelDialog extends StatefulWidget {
  const AskCancelDialog({super.key, required this.c});

  final JobContext c;

  @override
  State<AskCancelDialog> createState() => _AskCancelDialogState();
}

class _AskCancelDialogState extends State<AskCancelDialog> with SavingState<AskCancelDialog> {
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
    return actionDialog(
      context: context,
      title: 'Customer wants to cancel',
      saveLabel: 'Flag it',
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        const Text('Staff only flag it. The owner decides: the job goes on, or it is cancelled and the refund decided case by case.',
            style: _small),
        for (final r in [...cancelReasons, _typeIt])
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: r,
            groupValue: _reason,
            onChanged: (v) => setState(() => _reason = v),
            title: Text(r),
          ),
        if (_reason == _typeIt) Field(controller: _typed, label: 'The reason', autofocus: true),
        Field(controller: _note, label: 'What the customer said (optional)', lines: 2),
      ],
    );
  }
}

class DecideCancelDialog extends StatefulWidget {
  const DecideCancelDialog({super.key, required this.c});

  final JobContext c;

  @override
  State<DecideCancelDialog> createState() => _DecideCancelDialogState();
}

class _DecideCancelDialogState extends State<DecideCancelDialog> with SavingState<DecideCancelDialog> {
  bool _cancel = true;
  String _refund = 'all';
  bool _paidNow = false;
  DateTime _paidOn = Ist.today();
  final _amount = TextEditingController();
  final _how = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _how.dispose();
    _note.dispose();
    super.dispose();
  }

  /// What the customer paid, as the database counts it for the refund: every customer collection that
  /// did not bounce.
  double get _paid {
    var sum = 0.0;
    for (final col in widget.c.detail.collections) {
      if (col.payer == 'customer' && col.state != 'bounced') sum += col.amount;
    }
    return sum;
  }

  void _save() {
    final c = widget.c;
    if (!_cancel) {
      save(() => c.repo.decideCancel(c.job.id, cancel: false, note: _note.text));
      return;
    }
    double amount;
    if (_refund == 'all') {
      amount = _paid;
    } else if (_refund == 'none') {
      amount = 0;
    } else {
      final typed = double.tryParse(_amount.text.trim().replaceAll(',', ''));
      if (typed == null || typed < 0) return refuse('Type the refund in rupees, for example 3750.');
      amount = typed;
    }
    if (amount > _paid) return refuse('The refund is more than the customer paid (${inr(_paid)}).');
    save(() => c.repo.decideCancel(
          c.job.id,
          cancel: true,
          refundAmount: amount,
          refundHow: amount > 0 ? _how.text : null,
          refundPaidOn: amount > 0 && _paidNow ? _paidOn : null,
          note: _note.text,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final asked = c.detail.askedCancel;
    final paid = _paid;
    return actionDialog(
      context: context,
      title: 'Cancel ${c.job.customerName}\'s booking?',
      saveLabel: _cancel ? 'Cancel the job' : 'Keep the job',
      danger: _cancel,
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        if (asked != null)
          Text(
            '${c.name(asked.askedBy)} flagged it ${momentWords(asked.askedAt)}: ${asked.reason}.'
            '${asked.note == null ? '' : ' "${asked.note}"'}',
            style: _body,
          ),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment<bool>(value: false, label: Text('Keep the job')),
              ButtonSegment<bool>(value: true, label: Text('Cancel it')),
            ],
            selected: {_cancel},
            onSelectionChanged: (s) => setState(() => _cancel = s.first),
          ),
        ),
        if (_cancel) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text('Paid by the customer: ${inr(paid)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
          for (final o in [('all', 'Refund all of it, ${inr(paid)}'), ('none', 'Keep it all'), ('other', 'Another amount')])
            RadioListTile<String>(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: o.$1,
              groupValue: _refund,
              onChanged: (v) => setState(() => _refund = v ?? _refund),
              title: Text(o.$2),
            ),
          if (_refund == 'other') Field(controller: _amount, label: 'Refund in rupees', keyboard: TextInputType.number),
          if (_refund != 'none' && paid > 0) ...[
            Field(controller: _how, label: 'How it goes back', help: 'For example UPI to the customer\'s number'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _paidNow,
              onChanged: (v) => setState(() => _paidNow = v),
              title: const Text('Already paid back'),
              subtitle: const Text('Otherwise it waits on Money until it is marked paid'),
            ),
            if (_paidNow)
              PickRow(
                icon: Icons.event_outlined,
                label: 'Paid back on',
                value: dayWords(_paidOn),
                onTap: () async {
                  final d = await pickOfficeDate(context, initial: _paidOn, last: Ist.today());
                  if (d != null && mounted) setState(() => _paidOn = d);
                },
              ),
          ],
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'The job is never deleted; it closes with the reason. The document coordinator gets a task to close the '
              'application where the portal or the DISCOM allows, the inventory manager a stock return if anything was '
              'dispatched, and the customer\'s page closes with a short polite line.',
              style: _small,
            ),
          ),
        ],
        Field(controller: _note, label: 'Note (optional)', lines: 2),
      ],
    );
  }
}

class RefundPaidDialog extends StatefulWidget {
  const RefundPaidDialog({super.key, required this.c});

  final JobContext c;

  @override
  State<RefundPaidDialog> createState() => _RefundPaidDialogState();
}

class _RefundPaidDialogState extends State<RefundPaidDialog> with SavingState<RefundPaidDialog> {
  late final TextEditingController _how = TextEditingController(text: widget.c.detail.decidedCancel?.refundHow ?? '');
  DateTime _on = Ist.today();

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
    return actionDialog(
      context: context,
      title: 'Refund paid',
      saveLabel: 'Mark paid',
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        Text('${inr(x?.refundAmount)} back to ${widget.c.job.customerName}.', style: _body),
        Field(controller: _how, label: 'How it went back', autofocus: true),
        PickRow(
          icon: Icons.event_outlined,
          label: 'Paid on',
          value: dayWords(_on),
          onTap: () async {
            final d = await pickOfficeDate(context, initial: _on, last: Ist.today());
            if (d != null && mounted) setState(() => _on = d);
          },
        ),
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

class OpenTicketDialog extends StatefulWidget {
  const OpenTicketDialog({super.key, required this.c});

  final JobContext c;

  @override
  State<OpenTicketDialog> createState() => _OpenTicketDialogState();
}

class _OpenTicketDialogState extends State<OpenTicketDialog> with SavingState<OpenTicketDialog> {
  String _kind = 'complaint';
  String? _category;
  String _source = 'call';
  String _owner = '';
  final _description = TextEditingController();

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  void _save() {
    if (_description.text.trim().isEmpty) return refuse('Say what the problem is.');
    final c = widget.c;
    save(() => c.repo.openTicket(
          c.job.id,
          kind: _kind,
          description: _description.text,
          category: _category,
          source: _source,
          ownerId: _owner.isEmpty ? null : _owner,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final owners = [for (final s in c.staff.values) if (s.active) s]..sort((a, b) => a.name.compareTo(b.name));
    return actionDialog(
      context: context,
      title: 'Open a ticket',
      saveLabel: 'Open it',
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        ChoiceField<String>(label: 'What', value: _kind, items: ticketKindWords, onChanged: (v) => setState(() => _kind = v ?? _kind)),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(ticketClock(_kind), style: _small)),
        ChoiceField<String>(
          label: 'Problem (optional)',
          value: _category,
          items: ticketCategoryWords,
          onChanged: (v) => setState(() => _category = v),
        ),
        ChoiceField<String>(label: 'Came by', value: _source, items: ticketSourceWords, onChanged: (v) => setState(() => _source = v ?? _source)),
        Field(controller: _description, label: 'What the customer says', lines: 3),
        if (c.office)
          ChoiceField<String>(
            label: 'Owner',
            value: _owner,
            items: {'': 'The inventory manager (the usual owner)', for (final s in owners) s.id: s.name},
            onChanged: (v) => setState(() => _owner = v ?? ''),
          ),
      ],
    );
  }
}

class CloseTicketDialog extends StatefulWidget {
  const CloseTicketDialog({super.key, required this.c, required this.ticket});

  final JobContext c;
  final ServiceTicket ticket;

  @override
  State<CloseTicketDialog> createState() => _CloseTicketDialogState();
}

class _CloseTicketDialogState extends State<CloseTicketDialog> with SavingState<CloseTicketDialog> {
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
    save(() => widget.c.repo.closeTicket(
          widget.ticket.id,
          resolution: _resolution.text,
          customerConfirmed: _confirmed,
          rating: _rating,
          inverterReading: _reading.text,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    return actionDialog(
      context: context,
      title: 'Close ${wordFor(ticketKindWords, t.kind).toLowerCase()} ${t.ticketNo}',
      saveLabel: 'Close it',
      onSave: _save,
      saving: saving,
      problem: problem,
      children: [
        Text(t.description, style: _body),
        Field(controller: _resolution, label: 'What was done', lines: 3, autofocus: true),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _confirmed,
          onChanged: (v) => setState(() => _confirmed = v),
          title: const Text('The customer confirmed the fix'),
        ),
        const Padding(padding: EdgeInsets.only(top: 4, bottom: 6), child: Text('The customer\'s rating (optional)', style: _small)),
        Wrap(spacing: 6, children: [
          for (var r = 1; r <= 5; r++)
            ChoiceChip(label: Text('$r'), selected: _rating == r, onSelected: (on) => setState(() => _rating = on ? r : null)),
        ]),
        Field(controller: _reading, label: 'Inverter reading (optional)'),
      ],
    );
  }
}
