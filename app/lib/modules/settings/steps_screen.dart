import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import '../people/people_repository.dart';
import 'settings_words.dart';
import 'step_sheet.dart';

/// Steps of each stage (the step recipe): the nine job stages with their steps, each with its kind,
/// who does it and in how many days. Settings opens a step to change it, or adds one to a stage.
/// [base] is the Roles and Settings page this one opens from.
class StepsScreen extends ConsumerWidget {
  const StepsScreen({super.key, this.base = '/settings'});

  final String base;

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    final container = ProviderScope.containerOf(context, listen: false);
    container.invalidate(recipeStepsProvider);
    container.invalidate(jobStagesProvider);
    try {
      await ref.read(recipeStepsProvider.future);
    } catch (_) {
      // the page shows the error itself
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canEdit = (ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).contains('settings.edit');
    final stepsAsync = ref.watch(recipeStepsProvider);
    final stagesAsync = ref.watch(jobStagesProvider);
    final roles = ref.watch(rolesProvider).valueOrNull ?? const <Role>[];
    final people = ref.watch(peopleProvider).valueOrNull ?? const <Person>[];
    final steps = stepsAsync.valueOrNull;
    final stages = stagesAsync.valueOrNull;
    final error = stepsAsync.error ?? stagesAsync.error;
    final wide = ArkaFrame.isWide(context);
    const intro = 'A booked job gets these steps. When it reaches a stage, each step goes to the My Day of whoever does it.';

    List<RecipeStepInfo> inStage(JobStage s) => [for (final x in steps ?? const <RecipeStepInfo>[]) if (x.stage == s.key) x];
    void open(RecipeStepInfo x, JobStage s) => openStepSheet(context, step: x, stage: s);
    void add(JobStage s) => openStepSheet(context, stage: s, stageSteps: inStage(s));
    String line(RecipeStepInfo x) => '${whoDoes(x, roles, people)} · ${stepFacts(x)}';
    Widget facts(RecipeStepInfo x, TextStyle style) => Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Row(children: [
            ArkaKind(kindOf(x.kind)),
            const SizedBox(width: 8),
            Expanded(child: Text(line(x), style: style)),
          ]),
        );

    if (steps == null || stages == null) {
      final body = error != null
          ? ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: PeopleRepository.explain(error), margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0))
          : const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)));
      return wide
          ? ArkaWinPage(children: [ArkaCrumb(first: 'Roles and Settings', firstPath: base, name: 'Steps of each stage'), body])
          : ArkaPage(navBar: const ArkaNavBar(title: 'Steps of each stage', back: 'Settings'), children: [body]);
    }

    if (wide) {
      Widget card(JobStage s) => ArkaWinCard(
            title: '${s.position} ${s.label}',
            trailing: canEdit ? ArkaButton('Add a step', icon: ArkaIcons.add, kind: ArkaButtonKind.tint, small: true, onPressed: () => add(s)) : null,
            children: [
              ArkaRows(children: [
                for (final x in inStage(s))
                  ArkaRow(
                    title: x.title,
                    subtitleWidget: facts(x, ArkaType.small),
                    trailing: canEdit ? const ArkaChevron() : null,
                    onTap: canEdit ? () => open(x, s) : null,
                    minHeight: 52,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                  ),
              ]),
            ],
          );
      final half = (stages.length + 1) ~/ 2;
      Widget column(List<JobStage> list) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < list.length; i++) ...[if (i > 0) const SizedBox(height: 16), card(list[i])],
          ]);
      return ArkaWinPage(onRefresh: () => _refresh(context, ref), children: [
        ArkaCrumb(first: 'Roles and Settings', firstPath: base, name: 'Steps of each stage'),
        ArkaTop(title: 'Steps of each stage', sub: '${steps.length} steps in ${stages.length} stages'),
        const ArkaNote(icon: ArkaIcons.info, text: intro, margin: EdgeInsets.zero),
        ArkaWinColumns(children: [column(stages.sublist(0, half)), column(stages.sublist(half))]),
      ]);
    }

    return ArkaPage(
      navBar: const ArkaNavBar(title: 'Steps of each stage', back: 'Settings'),
      onRefresh: () => _refresh(context, ref),
      children: [
        const ArkaNote(icon: ArkaIcons.info, text: intro),
        for (final s in stages) ...[
          ArkaLabel('${s.position} ${s.label}', action: canEdit ? 'Add a step' : null, onAction: canEdit ? () => add(s) : null),
          ArkaGroup(inset: ArkaInset.none, children: [
            for (final x in inStage(s))
              ArkaCell(
                title: x.title,
                subtitleWidget: facts(x, ArkaType.sub),
                chevron: canEdit,
                onTap: canEdit ? () => open(x, s) : null,
              ),
          ]),
        ],
        if (!canEdit) const ArkaCaption('Only someone with Settings changes the steps.'),
      ],
    );
  }
}
