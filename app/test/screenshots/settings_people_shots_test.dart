@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/core/ui/arka_ui.dart';
import 'package:arka/modules/attendance/attendance_place.dart';
import 'package:arka/modules/attendance/check_in_screen.dart';
import 'package:arka/modules/people/people_archive.dart';
import 'package:arka/modules/people/people_screen.dart';
import 'package:arka/modules/people/person_screen.dart';
import 'package:arka/modules/settings/company_screen.dart';
import 'package:arka/modules/settings/office_screen.dart';
import 'package:arka/modules/settings/proof_editor.dart';
import 'package:arka/modules/settings/role_screen.dart';
import 'package:arka/modules/settings/sales_settings_screen.dart';
import 'package:arka/modules/settings/settings_models.dart';
import 'package:arka/modules/settings/settings_screen.dart';
import 'package:arka/modules/settings/settings_sheets.dart';
import 'package:arka/modules/settings/settings_words.dart';
import 'package:arka/modules/settings/step_sheet.dart';
import 'package:arka/modules/shared/more_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'shots.dart';

// Build 14, settings-people. There are no new boards for these pages: they are built in the look of today's
// Settings and People pages (the Profile, Rules, CheckIn and Attendance boards for reference).
void main() {
  Widget sheet(Widget child) => Scaffold(backgroundColor: ArkaColors.bg, body: child);

  // ----- People

  testWidgets('a person, phone: Anjali with the two watch switches and a backup', (tester) async {
    await shoot(
      tester,
      'person_watch_phone',
      const AppShell(location: '/more/people/anjali', child: PersonScreen(staffId: 'anjali')),
      height: 2620,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('a person, windows: Anjali', (tester) async {
    await shoot(
      tester,
      'person_watch_windows',
      const AppShell(
        location: '/settings/people/anjali',
        child: PersonScreen(staffId: 'anjali', base: '/settings/people', backWord: 'Roles and Settings', backPath: '/settings'),
      ),
      size: windows,
      height: 1360,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('archive a person, phone: Aryan, his open work to Gaurav', (tester) async {
    await shoot(
      tester,
      'archive_sheet_phone',
      sheet(ArchiveSheet(person: demoPerson14('aryan'), typed: 'Aryan', to: 'gaurav')),
      height: 1140,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('the backup for leave cover, phone: for Aryan', (tester) async {
    final aryan = demoPerson14('aryan');
    await shoot(
      tester,
      'backup_sheet_phone',
      sheet(BackupSheet(name: aryan.name, current: aryan.backupId, choices: handOverChoices(aryan, demoPeople14))),
      height: 1000,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('an archived person, phone: Deepak, with Restore', (tester) async {
    await shoot(
      tester,
      'person_archived_phone',
      const AppShell(location: '/more/people/deepak', child: PersonScreen(staffId: 'deepak')),
      height: 1300,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('people, phone: the archived apart', (tester) async {
    await shoot(
      tester,
      'people_archived_phone',
      const AppShell(location: '/more/people', child: PeopleScreen()),
      height: 1060,
      overrides: demoOverrides14(),
    );
  });

  // ----- Roles

  testWidgets('the owner role, phone: the kept rights locked on, no person rights', (tester) async {
    await shoot(
      tester,
      'role_owner_phone',
      const AppShell(location: '/more/settings/roles/r-owner', child: RoleScreen(roleId: 'r-owner', base: '/more/settings', peopleBase: '/more/people')),
      height: 2700,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('the owner role, windows', (tester) async {
    await shoot(
      tester,
      'role_owner_windows',
      const AppShell(location: '/settings/roles/r-owner', child: RoleScreen(roleId: 'r-owner')),
      size: windows,
      height: 1580,
      overrides: demoOverrides14(),
    );
  });

  // ----- Steps of each stage

  testWidgets('a step with its proof, phone: Install, the installed kW locked', (tester) async {
    await shoot(
      tester,
      'step_proof_phone',
      sheet(StepSheet(step: demoInstallStep, stage: demoStages[4])),
      height: 1860,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('a proof field, phone: the after photos', (tester) async {
    await shoot(tester, 'proof_field_phone', sheet(ProofFieldSheet(field: demoInstallProof[1])), height: 1000, overrides: demoOverrides14());
  });

  testWidgets('a locked proof field, phone: the installed kW', (tester) async {
    await shoot(tester, 'proof_locked_phone', sheet(ProofFieldSheet(field: demoInstallProof[0])), height: 960, overrides: demoOverrides14());
  });

  testWidgets('one of the team\'s own steps, phone: its kind can change', (tester) async {
    await shoot(
      tester,
      'step_custom_phone',
      sheet(StepSheet(step: demoCustomStep, stage: demoStages[1])),
      height: 1520,
      overrides: demoOverrides14(),
    );
  });

  // ----- Settings

  testWidgets('roles and settings, phone: the settings group', (tester) async {
    await shoot(
      tester,
      'settings_group_phone',
      const AppShell(location: '/more/settings', child: SettingsScreen(base: '/more/settings', peopleBase: '/more/people')),
      height: 2180,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('sales settings, phone', (tester) async {
    await shoot(
      tester,
      'sales_settings_phone',
      const AppShell(location: '/more/settings/sales', child: SalesSettingsScreen(base: '/more/settings')),
      height: 2420,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('sales settings, windows', (tester) async {
    await shoot(
      tester,
      'sales_settings_windows',
      const AppShell(location: '/settings/sales', child: SalesSettingsScreen()),
      size: windows,
      height: 1250,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('a follow-up sheet, phone: a new lead', (tester) async {
    await shoot(
      tester,
      'cadence_sheet_phone',
      sheet(SettingSheet(item: salesGroups[1].items.first, canEdit: true, initial: SalesSettings(demoCrm14))),
      height: 960,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('a WhatsApp message with its preview, phone: visit confirmed', (tester) async {
    await shoot(
      tester,
      'template_sheet_phone',
      sheet(TemplateSheet(templateKey: 'visit_confirm', canEdit: true, initial: SalesSettings(demoCrm14))),
      height: 1060,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('the default telecaller, phone', (tester) async {
    await shoot(
      tester,
      'telecaller_sheet_phone',
      sheet(TelecallerSheet(canEdit: true, initial: SalesSettings(demoCrm14))),
      height: 760,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('the office pin, phone: a new place just found', (tester) async {
    await shoot(
      tester,
      'office_pin_phone',
      const AppShell(location: '/more/settings/office', child: OfficeScreen(base: '/more/settings', found: (lat: 27.19962, lng: 78.00571, accuracy: 9.0))),
      height: 1520,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('the office pin, windows', (tester) async {
    await shoot(
      tester,
      'office_pin_windows',
      const AppShell(location: '/settings/office', child: OfficeScreen()),
      size: windows,
      overrides: demoOverrides14(),
    );
  });

  testWidgets('company details, phone', (tester) async {
    await shoot(
      tester,
      'company_phone',
      const AppShell(location: '/more/settings/company', child: CompanyScreen(base: '/more/settings')),
      height: 1160,
      overrides: demoOverrides14(),
    );
  });

  // ----- More and check-in

  testWidgets('more, phone on Android: Anjali, with People and Calls on this phone', (tester) async {
    await shoot(
      tester,
      'more_android_phone',
      const AppShell(location: '/more', child: MoreScreen(android: true)),
      height: 1000,
      overrides: demoOverrides14(me: demoAnjali, rights: demoTelecallerRights14),
    );
  });

  testWidgets('check in, phone: at the office', (tester) async {
    await shoot(
      tester,
      'check_in_office_phone',
      CheckInBody(rules: demoRulesWithPin, now: demoNow, streak: 14, place: PlaceHere(pin: demoRulesWithPin.office, meters: 40)),
      height: 1150,
    );
  });

  testWidgets('check in, phone: away, with the area', (tester) async {
    await shoot(
      tester,
      'check_in_away_phone',
      CheckInBody(rules: demoRulesWithPin, now: demoNow, place: PlaceHere(pin: demoRulesWithPin.office, meters: 2400, area: 'Sikandra')),
      height: 1150,
    );
  });

  // the words on these pages follow the glossary
  test('no dashes in the settings words', () {
    for (final g in salesGroups) {
      for (final i in g.items) {
        expect(RegExp('[${String.fromCharCodes(const [0x2013, 0x2014])}]').hasMatch('${g.title}${i.title}${i.help}'), isFalse);
      }
    }
  });
}
