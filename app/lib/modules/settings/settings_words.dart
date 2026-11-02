import 'package:flutter/widgets.dart';

import '../../core/ui/arka_ui.dart';
import '../people/people_repository.dart';

/// The icon and tile colour of a role, so each one is easy to spot in a list.
(IconData, ArkaTileColor) roleLook(String key) => switch (key) {
      'owner' => (ArkaIcons.badgeCheck, ArkaTileColor.green),
      'manager' => (ArkaIcons.team, ArkaTileColor.blue),
      'telecaller' => (ArkaIcons.call, ArkaTileColor.teal),
      'sales_exec' => (ArkaIcons.visits, ArkaTileColor.orange),
      'doc_coordinator' => (ArkaIcons.document, ArkaTileColor.purple),
      'inventory' => (ArkaIcons.truck, ArkaTileColor.yellow),
      'installation_lead' || 'installer' => (ArkaIcons.build, ArkaTileColor.indigo),
      'bank_coordinator' => (ArkaIcons.bank, ArkaTileColor.pink),
      _ => (ArkaIcons.person, ArkaTileColor.gray),
    };

/// "Aryan", "Aryan and Gaurav", "Anjali, Aryan and Gaurav".
String namesList(List<String> names) {
  if (names.isEmpty) return '';
  if (names.length == 1) return names.first;
  return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
}

/// The people who hold a role, by name.
List<Person> holdersOf(Role role, List<Person> people) => [for (final p in people) if (p.roleIds.contains(role.id)) p];

/// Who holds it, in words, for a role's line in a list: "Aryan and Gaurav", "Nobody yet".
String holdersLine(Role role, List<Person> people) {
  final names = [for (final p in holdersOf(role, people)) p.name];
  return names.isEmpty ? 'Nobody yet' : namesList(names);
}

/// "7 ticks", "1 tick", "Nothing ticked".
String ticksWords(int n) => n == 0 ? 'Nothing ticked' : (n == 1 ? '1 tick' : '$n ticks');

/// What a role adds, in the editor's words: "Their own leads, Quotes, Collect payments".
String rightsSummary(Role role, List<RightInfo> catalogue) {
  if (role.rights.isEmpty) return 'Only what they have a step or a task on';
  final labels = [for (final r in catalogue) if (role.rights.contains(r.key)) r.label];
  if (labels.length <= 4) return labels.join(', ');
  return '${labels.take(4).join(', ')} and ${labels.length - 4} more';
}

/// How long a step has, in words: "the same day", "1 day", "15 days".
String dueWords(RecipeStepInfo s) => s.dueDays <= 0 ? 'the same day' : (s.dueDays == 1 ? '1 day' : '${s.dueDays} days');

/// Which jobs a step is on, when not all of them.
String? appliesWords(String appliesTo) => switch (appliesTo) {
      'own_funds' => 'own funds jobs',
      'bank_loan' => 'loan jobs',
      'dvvnl' => 'DVVNL jobs',
      'no_survey' => 'jobs booked without a survey',
      _ => null,
    };

/// What a step takes, in words: "2 days · loan jobs · if needed".
String stepFacts(RecipeStepInfo s) => [
      dueWords(s),
      if (appliesWords(s.appliesTo) != null) appliesWords(s.appliesTo)!,
      if (s.optional) 'if needed',
    ].join(' · ');

/// A step's line on the role page: "Registration · 2 days · loan jobs · if needed".
String stepLine(RecipeStepInfo s) => '${s.stageName} · ${stepFacts(s)}';

/// Who does a step: the named person, or the role ("The job's sales executive" for sales_exec).
String whoDoes(RecipeStepInfo s, List<Role> roles, List<Person> people) {
  if (s.staffId != null) {
    for (final p in people) {
      if (p.id == s.staffId) return p.name;
    }
  }
  return roleWords(s.roleKey, roles);
}

/// A role by key, in the words of the step recipe.
String roleWords(String key, List<Role> roles) {
  if (key == 'sales_exec') return 'The job\'s sales executive';
  for (final r in roles) {
    if (r.key == key) return r.name;
  }
  return key.replaceAll('_', ' ');
}

/// DO, CHECK or ASK for a step's kind.
ArkaTaskKind kindOf(String kind) => switch (kind) {
      'check' => ArkaTaskKind.check,
      'ask' => ArkaTaskKind.ask,
      _ => ArkaTaskKind.doIt,
    };

/// The days a step can be given, with its own days among them.
List<int> dayChoices(int current) {
  final days = {0, 1, 2, 3, 5, 7, 15, 30, 45, 60, 90, current}.toList()..sort();
  return days;
}

/// The steps a role does on jobs (the ones given to a named person instead are not the role's).
List<RecipeStepInfo> stepsOf(Role role, List<RecipeStepInfo> recipe) =>
    [for (final s in recipe) if (s.roleKey == role.key && s.staffId == null) s];

/// Why a role cannot be removed, or null when it can.
String? whyKept(Role role, List<Person> holders, List<RecipeStepInfo> steps) {
  if (role.isSystem) return 'Arka\'s rules need this role, so it stays. You can rename it.';
  if (holders.isNotEmpty) return 'To remove it, take it off ${namesList([for (final p in holders) p.name])} first.';
  if (steps.isNotEmpty) {
    return 'It does ${steps.length == 1 ? 'a step' : '${steps.length} steps'} on jobs. Give ${steps.length == 1 ? 'it' : 'them'} to another role first.';
  }
  return null;
}

/// The login of a person in a word, as a tag.
class LoginTag extends StatelessWidget {
  const LoginTag({super.key, required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    if (!person.active) return const ArkaTag('Turned off', status: ArkaStatus.late, small: true);
    if (person.hasLogin) return const ArkaTag('Can log in', status: ArkaStatus.ok, small: true);
    return const ArkaTag('No login', status: ArkaStatus.wait, small: true);
  }
}
