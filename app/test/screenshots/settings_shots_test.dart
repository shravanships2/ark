@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/core/ui/arka_ui.dart';
import 'package:arka/modules/people/people_screen.dart';
import 'package:arka/modules/people/person_screen.dart';
import 'package:arka/modules/settings/role_screen.dart';
import 'package:arka/modules/settings/settings_screen.dart';
import 'package:arka/modules/settings/step_sheet.dart';
import 'package:arka/modules/settings/steps_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'shots.dart';

// Roles and Settings, a role, People and a person, as Shravan (owner) sees them. There is no board
// for these pages; they are built from the design system's pieces (the Profile, Team and Jobs boards).
void main() {
  testWidgets('roles and settings, windows (Shravan)', (tester) async {
    await shoot(
      tester,
      'settings_windows',
      const AppShell(location: '/settings', child: SettingsScreen()),
      size: windows,
      height: 1000,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('roles and settings, phone (Shravan)', (tester) async {
    await shoot(
      tester,
      'settings_phone',
      const AppShell(location: '/more/settings', child: SettingsScreen(base: '/more/settings', peopleBase: '/more/people')),
      height: 1640,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('a role, phone: the telecaller', (tester) async {
    await shoot(
      tester,
      'role_phone',
      const AppShell(location: '/more/settings/roles/r-telecaller', child: RoleScreen(roleId: 'r-telecaller', base: '/more/settings', peopleBase: '/more/people')),
      height: 2560,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('a role, windows: the document coordinator, with her steps', (tester) async {
    await shoot(
      tester,
      'role_windows',
      const AppShell(location: '/settings/roles/r-doc', child: RoleScreen(roleId: 'r-doc')),
      size: windows,
      height: 1240,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('a new role, phone', (tester) async {
    await shoot(
      tester,
      'role_new_phone',
      const AppShell(location: '/more/settings/roles/new', child: RoleScreen(base: '/more/settings', peopleBase: '/more/people')),
      height: 2300,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('people, phone (Shravan)', (tester) async {
    await shoot(
      tester,
      'people_phone',
      const AppShell(location: '/more/people', child: PeopleScreen()),
      height: 1000,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('people, windows (Shravan)', (tester) async {
    await shoot(
      tester,
      'people_windows',
      const AppShell(location: '/more/people', child: PeopleScreen()),
      size: windows,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('a person, phone: Saurav', (tester) async {
    await shoot(
      tester,
      'person_phone',
      const AppShell(location: '/more/people/saurav', child: PersonScreen(staffId: 'saurav')),
      height: 2000,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('a person, windows: Saurav', (tester) async {
    await shoot(
      tester,
      'person_windows',
      const AppShell(
        location: '/settings/people/saurav',
        child: PersonScreen(staffId: 'saurav', base: '/settings/people', backWord: 'Roles and Settings', backPath: '/settings'),
      ),
      size: windows,
      height: 1000,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('a new person, phone', (tester) async {
    await shoot(
      tester,
      'person_new_phone',
      const AppShell(location: '/more/people/new', child: PersonScreen()),
      height: 1900,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('steps of each stage, phone', (tester) async {
    await shoot(
      tester,
      'steps_phone',
      const AppShell(location: '/more/settings/steps', child: StepsScreen(base: '/more/settings')),
      height: 4300,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('steps of each stage, windows', (tester) async {
    await shoot(
      tester,
      'steps_windows',
      const AppShell(location: '/settings/steps', child: StepsScreen()),
      size: windows,
      height: 1900,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('a step, phone: the agreement stamp, one of Arka\'s steps', (tester) async {
    await shoot(
      tester,
      'step_sheet_phone',
      Scaffold(
        backgroundColor: ArkaColors.bg,
        body: StepSheet(step: demoRecipe.firstWhere((s) => s.key == 'agreement_stamped'), stage: demoStages[1]),
      ),
      height: 1500,
      overrides: demoOverrides(me: demoShravan),
    );
  });

  testWidgets('a new step, phone: in Registration', (tester) async {
    await shoot(
      tester,
      'step_new_phone',
      Scaffold(
        backgroundColor: ArkaColors.bg,
        body: StepSheet(stage: demoStages[1], stageSteps: [for (final s in demoRecipe) if (s.stage == 'registration') s]),
      ),
      height: 2200,
      overrides: demoOverrides(me: demoShravan),
    );
  });
}
