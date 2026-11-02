import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import '../people/people_actions.dart';
import '../people/people_repository.dart';
import 'proof_editor.dart';
import 'proof_rules.dart';
import 'settings_words.dart';

/// Opens the sheet for one step of the recipe, or for a new step in [stage] (then [stageSteps] are the
/// steps already in it, to put the new one after). Shows what happened when it closes.
Future<void> openStepSheet(
  BuildContext context, {
  RecipeStepInfo? step,
  required JobStage stage,
  List<RecipeStepInfo> stageSteps = const [],
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final done = await showArkaSheet<String>(
    context,
    builder: (sheet) => StepSheet(step: step, stage: stage, stageSteps: stageSteps),
  );
  if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
}

/// One step: what is done, its kind (the team's own steps), who does it (a role, or one named person in its
/// place), in how many days, whether it is optional, and the proof Done needs; for a new step also which jobs
/// and where it goes.
class StepSheet extends ConsumerStatefulWidget {
  const StepSheet({super.key, this.step, required this.stage, this.stageSteps = const []});

  final RecipeStepInfo? step;
  final JobStage stage;
  final List<RecipeStepInfo> stageSteps;

  @override
  ConsumerState<StepSheet> createState() => _StepSheetState();
}

class _StepSheetState extends ConsumerState<StepSheet> {
  late final TextEditingController _title = TextEditingController(text: widget.step?.title ?? '');
  late String _kind = widget.step?.kind ?? 'do';
  late String _role = widget.step?.roleKey ?? 'manager';
  late String? _staff = widget.step?.staffId;
  late int _days = widget.step?.dueDays ?? 1;
  late bool _optional = widget.step?.optional ?? false;
  late List<ProofField> _proof = widget.step?.proof ?? const [];
  String _applies = 'all';
  String? _after;
  bool _moveOpen = true;
  bool _busy = false;

  bool get _isNew => widget.step == null;

  /// The kind can change on a new step and on the team's own steps; Arka's own steps keep theirs.
  bool get _kindEditable => _isNew || widget.step!.custom;

  bool get _whoChanged => !_isNew && (_role != widget.step!.roleKey || _staff != widget.step!.staffId);

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Say what is done in the step.')));
      return;
    }
    final proofProblem = proofListProblem(_proof, widget.step?.proof ?? const []);
    if (proofProblem != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(proofProblem)));
      return;
    }
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final repo = ref.read(peopleRepositoryProvider);
    setState(() => _busy = true);
    try {
      if (_isNew) {
        await repo.addStep(
          stage: widget.stage.key,
          title: title,
          kind: _kind,
          roleKey: _role,
          staffId: _staff,
          dueDays: _days,
          optional: _optional,
          appliesTo: _applies,
          afterKey: _after,
          proof: _proof,
        );
        refreshPeople(container);
        navigator.pop('Step added. It is on the running jobs that have not passed ${widget.stage.label}.');
      } else {
        final step = widget.step!;
        await repo.updateStep(
          step,
          title: title,
          roleKey: _role,
          staffId: _staff,
          dueDays: _days,
          optional: _optional,
          moveOpen: _moveOpen,
          kind: step.custom && _kind != step.kind ? _kind : null,
          proof: sameProof(_proof, step.proof) ? null : _proof,
        );
        refreshPeople(container);
        navigator.pop(_whoChanged && _moveOpen ? 'Saved. The open ones on running jobs moved too.' : 'Saved.');
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(PeopleRepository.explain(e))));
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    final step = widget.step!;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final go = await confirmSheet(
      context,
      title: 'Take "${step.title}" out?',
      line: 'It leaves the jobs where it is still open, and new jobs no longer get it. Jobs where it was done keep it.',
      yes: 'Take it out',
    );
    if (!go) return;
    try {
      await ref.read(peopleRepositoryProvider).removeStep(step);
      refreshPeople(container);
      navigator.pop('Step taken out.');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(PeopleRepository.explain(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final roles = ref.watch(rolesProvider).valueOrNull ?? const <Role>[];
    final people = teamOf(ref.watch(peopleProvider).valueOrNull ?? const <Person>[]);
    final step = widget.step;
    final stageName = widget.stage.label;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: _isNew ? 'New step in $stageName' : 'Step in $stageName',
        subtitle: _isNew
            ? 'It goes on every running job that has not passed $stageName.'
            : step!.custom
                ? 'One of the team\'s own steps.'
                : 'One of Arka\'s steps: change the words, who does it, the days and the proof.',
        children: [
          const ArkaGap(14),
          ArkaForm(children: [
            ArkaField(
              label: 'What is done',
              child: ArkaFieldText(controller: _title, hint: 'Call the customer about the agreement', onChanged: (_) => setState(() {})),
            ),
          ]),
          const ArkaLabel('Kind'),
          if (_kindEditable) ...[
            ArkaSegmented<String>(
              items: const [ArkaSegment('do', 'Do'), ArkaSegment('check', 'Check'), ArkaSegment('ask', 'Ask')],
              selected: _kind,
              onSelect: (k) => setState(() => _kind = k),
            ),
            ArkaCaption(kindHelp(_kind)),
          ] else ...[
            ArkaGroup(inset: ArkaInset.none, children: [
              ArkaCell(
                title: kindWords(_kind),
                subtitle: kindHelp(_kind),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  ArkaKind(kindOf(_kind)),
                  const SizedBox(width: 10),
                  const Icon(ArkaIcons.lock, size: 16, color: ArkaColors.ink3),
                ]),
              ),
            ]),
            const ArkaCaption('Arka\'s own steps keep their kind: the rules wait on it.'),
          ],
          const ArkaLabel('Who does it'),
          ArkaChips(children: [
            for (final r in roles)
              ArkaChip(roleWords(r.key, roles), state: _role == r.key ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _role = r.key)),
          ]),
          const ArkaLabel('Or one named person'),
          ArkaChips(children: [
            for (final p in people)
              ArkaChip(p.name,
                  state: _staff == p.id ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _staff = _staff == p.id ? null : p.id)),
          ]),
          const ArkaCaption('A named person does it in the role\'s place. If they leave the team, the role takes it back.'),
          ArkaLabel(_kind == 'check' ? 'Days before looking again' : 'Days to do it'),
          ArkaChips(children: [
            for (final d in dayChoices(_days))
              ArkaChip(d == 0 ? 'Same day' : '$d', state: _days == d ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _days = d)),
          ]),
          const ArkaLabel('Required or optional'),
          ArkaGroup(inset: ArkaInset.none, children: [
            ArkaCell(
              title: 'Optional',
              subtitle: 'The stage can move on without it',
              trailing: ArkaSwitch(value: _optional, onChanged: (v) => setState(() => _optional = v)),
            ),
            if (_whoChanged)
              ArkaCell(
                title: 'Move the open ones too',
                subtitle: 'Running jobs where this step is open go to the new owner, with their tasks',
                trailing: ArkaSwitch(value: _moveOpen, onChanged: (v) => setState(() => _moveOpen = v)),
              ),
          ]),
          ProofEditor(fields: _proof, before: step?.proof ?? const [], onChanged: (fields) => setState(() => _proof = fields)),
          if (_isNew) ...[
            const ArkaLabel('Which jobs'),
            ArkaChips(children: [
              for (final (value, words) in const [('all', 'All jobs'), ('own_funds', 'Own funds jobs'), ('bank_loan', 'Loan jobs'), ('dvvnl', 'DVVNL jobs')])
                ArkaChip(words, state: _applies == value ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _applies = value)),
            ]),
            const ArkaLabel('Where it goes'),
            ArkaGroup(inset: ArkaInset.none, children: [
              _PlaceCell(title: 'At the end of $stageName', on: _after == null, onTap: () => setState(() => _after = null)),
              for (final s in widget.stageSteps)
                _PlaceCell(title: 'After: ${s.title}', on: _after == s.key, onTap: () => setState(() => _after = s.key)),
            ]),
          ],
          ArkaActions(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), children: [
            ArkaButton(_isNew ? 'Add the step' : 'Save', block: true, onPressed: _busy ? null : _save),
            if (!_isNew && step!.custom) ArkaButton('Take this step out', kind: ArkaButtonKind.red, block: true, onPressed: _busy ? null : _remove),
            ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
          ]),
          if (!_isNew && !step!.custom)
            const ArkaCaption('Arka\'s own steps stay on every job; the rules wait for them.', center: true),
        ],
      ),
    );
  }
}

/// A choice of place with a tick when it is the one picked.
class _PlaceCell extends StatelessWidget {
  const _PlaceCell({required this.title, required this.on, required this.onTap});

  final String title;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ArkaCell(
      title: title,
      dense: true,
      trailing: on ? const Icon(ArkaIcons.check, color: ArkaColors.tint, size: 20) : null,
      onTap: onTap,
    );
  }
}
