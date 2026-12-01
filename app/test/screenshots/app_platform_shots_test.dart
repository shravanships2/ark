@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/core/ui/arka_ui.dart';
import 'package:arka/modules/attendance/attendance_screen.dart';
import 'package:arka/modules/attendance/leave.dart';
import 'package:arka/modules/customers/customer_screen.dart';
import 'package:arka/modules/customers/customers_models.dart';
import 'package:arka/modules/customers/customers_screen.dart';
import 'package:arka/modules/people/people_screen.dart';
import 'package:arka/modules/people/person_screen.dart';
import 'package:arka/modules/settings/drive_screen.dart';
import 'package:arka/modules/settings/hours_screen.dart';
import 'package:arka/modules/settings/office_hours.dart';
import 'package:arka/modules/settings/places.dart';
import 'package:arka/modules/settings/places_screen.dart';
import 'package:arka/modules/settings/proof_editor.dart';
import 'package:arka/modules/settings/proof_rules.dart';
import 'package:arka/modules/settings/role_screen.dart';
import 'package:arka/modules/settings/sales_settings_screen.dart';
import 'package:arka/modules/settings/settings_models.dart';
import 'package:arka/modules/settings/settings_screen.dart';
import 'package:arka/modules/settings/settings_sheets.dart';
import 'package:arka/modules/settings/settings_words.dart';
import 'package:arka/modules/shared/more_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_platform_fakes.dart';
import 'fakes.dart';
import 'shots.dart';

// Build 15, app-platform. There are no new boards: these pages are built in the look of today's Settings,
// People, Profile and Attendance pages (the Profile, Rules, CheckIn, Attendance and Main boards).
void main() {
  Widget sheet(Widget child) => Scaffold(backgroundColor: ArkaColors.bg, body: child);

  // ----- roles: the CEO with the locks, the Founder read only, the Operations manager

  testWidgets('the CEO role, phone: the locks, Give tasks and plan trips, View everything', (tester) async {
    await shoot(
      tester,
      'platform_role_ceo_phone',
      const AppShell(location: '/more/settings/roles/r-owner', child: RoleScreen(roleId: 'r-owner', base: '/more/settings', peopleBase: '/more/people')),
      height: 2980,
      overrides: platformOverrides(),
    );
  });

  testWidgets('the Founder role, windows: View everything is read only', (tester) async {
    await shoot(
      tester,
      'platform_role_founder_windows',
      const AppShell(location: '/settings/roles/r-founder', child: RoleScreen(roleId: 'r-founder')),
      size: windows,
      height: 1720,
      overrides: platformOverrides(),
    );
  });

  testWidgets('the Operations manager role, phone: the jobs, the money and the approvals, no leads', (tester) async {
    await shoot(
      tester,
      'platform_role_ops_phone',
      const AppShell(location: '/more/settings/roles/r-manager', child: RoleScreen(roleId: 'r-manager', base: '/more/settings', peopleBase: '/more/people')),
      height: 2980,
      overrides: platformOverrides(),
    );
  });

  testWidgets('roles and settings, phone, as the Founder: everything read only', (tester) async {
    await shoot(
      tester,
      'platform_settings_founder_phone',
      const AppShell(location: '/more/settings', child: SettingsScreen(base: '/more/settings', peopleBase: '/more/people')),
      height: 2560,
      overrides: platformOverrides(me: platformSonveer, rights: platformFounderRights),
    );
  });

  // ----- people, as the Founder (read only)

  testWidgets('people, phone, as the Founder: read only', (tester) async {
    await shoot(
      tester,
      'platform_people_founder_phone',
      const AppShell(location: '/more/people', child: PeopleScreen()),
      height: 1120,
      overrides: platformOverrides(me: platformSonveer, rights: platformFounderRights),
    );
  });

  testWidgets('a person, windows, as the Founder: Mukesh, nothing to change', (tester) async {
    await shoot(
      tester,
      'platform_person_founder_windows',
      const AppShell(
        location: '/settings/people/mukesh',
        child: PersonScreen(staffId: 'mukesh', base: '/settings/people', backWord: 'Roles and Settings', backPath: '/settings'),
      ),
      size: windows,
      height: 1240,
      overrides: platformOverrides(me: platformSonveer, rights: platformFounderRights),
    );
  });

  // ----- attendance approvals, by the Operations manager (never his own)

  testWidgets('attendance, phone, the Operations manager: two to decide, his own waits for another', (tester) async {
    await shoot(
      tester,
      'platform_attendance_ops_phone',
      const AppShell(location: '/attendance', child: AttendanceScreen()),
      height: 2480,
      overrides: platformOverrides(me: platformMukesh, rights: platformOpsRights),
    );
  });

  testWidgets('attendance, windows, the Operations manager', (tester) async {
    await shoot(
      tester,
      'platform_attendance_ops_windows',
      const AppShell(location: '/attendance', child: AttendanceScreen()),
      size: windows,
      height: 1460,
      overrides: platformOverrides(me: platformMukesh, rights: platformOpsRights),
    );
  });

  // ----- leave (Build 20, R89)

  testWidgets('Ask for leave, phone (Aryan): the days, the part of a single day, why', (tester) async {
    await shoot(
      tester,
      'leave_ask_phone',
      sheet(LeaveSheet(initialFrom: DateTime.utc(2026, 11, 2))),
      height: 900,
      overrides: platformOverrides(me: demoAryan, rights: const {'leads.work'}),
    );
  });

  testWidgets('Put on leave, phone (the Operations manager): who, then the same', (tester) async {
    await shoot(
      tester,
      'leave_put_phone',
      sheet(LeaveSheet(put: true, initialFrom: DateTime.utc(2026, 10, 30), initialPerson: 'pankaj')),
      height: 1000,
      overrides: platformOverrides(me: platformMukesh, rights: platformOpsRights),
    );
  });

  testWidgets('one request to decide, phone: Gaurav checking in away tomorrow', (tester) async {
    await shoot(
      tester,
      'platform_attendance_sheet_phone',
      sheet(RequestSheet(request: platformRequests.waiting[1], name: 'Gaurav', now: demoNow)),
      height: 1000,
      overrides: platformOverrides(me: platformMukesh, rights: platformOpsRights),
    );
  });

  // ----- office hours and holidays

  testWidgets('office hours and holidays, phone', (tester) async {
    await shoot(
      tester,
      'platform_hours_phone',
      const AppShell(location: '/more/settings/hours', child: HoursScreen(base: '/more/settings')),
      height: 1500,
      overrides: platformOverrides(),
    );
  });

  testWidgets('office hours and holidays, windows', (tester) async {
    await shoot(
      tester,
      'platform_hours_windows',
      const AppShell(location: '/settings/hours', child: HoursScreen()),
      size: windows,
      overrides: platformOverrides(),
    );
  });

  testWidgets('the office hours sheet, phone', (tester) async {
    await shoot(
      tester,
      'platform_hours_sheet_phone',
      sheet(SettingSheet(item: hoursItems.first, canEdit: true, settingKey: 'attendance', initial: AttendanceSettings(platformAttendance))),
      height: 900,
      overrides: platformOverrides(),
    );
  });

  testWidgets('add a holiday, phone: Bhai Dooj', (tester) async {
    await shoot(
      tester,
      'platform_holiday_sheet_phone',
      sheet(HolidaySheet(existing: platformHolidays, day: DateTime.utc(2026, 11, 11), name: 'Bhai Dooj')),
      height: 1080,
      overrides: platformOverrides(),
    );
  });

  // ----- the two new Needs attention limits (note 27)

  testWidgets('sales settings, phone: the quote and technical check limits', (tester) async {
    await shoot(
      tester,
      'platform_limits_phone',
      const AppShell(location: '/more/settings/sales', child: SalesSettingsScreen(base: '/more/settings')),
      height: 2700,
      overrides: platformOverrides(),
    );
  });

  testWidgets('sales settings, windows: the limits', (tester) async {
    await shoot(
      tester,
      'platform_limits_windows',
      const AppShell(location: '/settings/sales', child: SalesSettingsScreen()),
      size: windows,
      height: 1400,
      overrides: platformOverrides(),
    );
  });

  testWidgets('a quote overdue, phone: in office hours, one working day', (tester) async {
    final item = salesGroups.expand((g) => g.items).firstWhere((i) => i.title == 'A quote overdue');
    await shoot(
      tester,
      'platform_limit_sheet_phone',
      sheet(SettingSheet(item: item, canEdit: true, initial: SalesSettings(platformCrm))),
      height: 820,
      overrides: platformOverrides(),
    );
  });

  // ----- places

  testWidgets('places, phone', (tester) async {
    await shoot(
      tester,
      'platform_places_phone',
      const AppShell(location: '/more/settings/places', child: PlacesScreen(base: '/more/settings')),
      height: 1500,
      overrides: platformOverrides(),
    );
  });

  testWidgets('places, windows', (tester) async {
    await shoot(
      tester,
      'platform_places_windows',
      const AppShell(location: '/settings/places', child: PlacesScreen()),
      size: windows,
      overrides: platformOverrides(),
    );
  });

  testWidgets('a place, phone: the DVVNL office, the pin just found', (tester) async {
    await shoot(
      tester,
      'platform_place_sheet_phone',
      sheet(PlaceSheet(draft: const PlaceDraft(kind: 'discom', name: 'DVVNL division office'), others: platformPlaces, found: (lat: 27.17631, lng: 78.00912, accuracy: 8.0))),
      height: 1200,
      overrides: platformOverrides(),
    );
  });

  // ----- the Drive test

  testWidgets('google drive, phone: set up, the test file uploaded', (tester) async {
    await shoot(
      tester,
      'platform_drive_phone',
      AppShell(location: '/more/settings/drive', child: DriveScreen(base: '/more/settings', last: platformDriveTest)),
      height: 1100,
      overrides: platformOverrides(),
    );
  });

  testWidgets('google drive, windows: not set up yet', (tester) async {
    await shoot(
      tester,
      'platform_drive_windows',
      const AppShell(location: '/settings/drive', child: DriveScreen()),
      size: windows,
      overrides: [...platformOverrides(), driveStatusProviderOverride(platformDriveNotSet)],
    );
  });

  // ----- the checklist field (Steps of each stage)

  testWidgets('a checklist field, phone: the papers of the DVVNL file', (tester) async {
    await shoot(tester, 'platform_checklist_field_phone', sheet(const ProofFieldSheet(field: platformDvvnlFile)), height: 1900, overrides: platformOverrides());
  });

  testWidgets('a new checklist field, phone: no items yet', (tester) async {
    await shoot(
      tester,
      'platform_checklist_new_phone',
      sheet(const ProofFieldSheet(field: ProofField(key: 'bank_file', label: 'Papers in the bank file', type: 'checklist', items: []))),
      height: 1100,
      overrides: platformOverrides(),
    );
  });

  testWidgets('one checklist item, phone: the JCR, kept in Arka', (tester) async {
    await shoot(
      tester,
      'platform_checklist_item_phone',
      sheet(ChecklistItemSheet(item: platformDvvnlFile.items!.first, taken: [for (final i in platformDvvnlFile.items!) i.key])),
      height: 1300,
      overrides: platformOverrides(),
    );
  });

  // ----- customers

  testWidgets('customers, phone', (tester) async {
    await shoot(tester, 'platform_customers_phone', const AppShell(location: '/customers', child: CustomersScreen()), height: 1180, overrides: platformOverrides());
  });

  testWidgets('customers, phone: Torrent customers who pay with a loan', (tester) async {
    await shoot(
      tester,
      'platform_customers_filtered_phone',
      const AppShell(location: '/customers', child: CustomersScreen(initial: CustomerFilter(discom: 'Torrent Power', payWay: 'bank_loan'))),
      height: 900,
      overrides: platformOverrides(),
    );
  });

  testWidgets('customers, windows', (tester) async {
    await shoot(tester, 'platform_customers_windows', const AppShell(location: '/customers', child: CustomersScreen()), size: windows, overrides: platformOverrides());
  });

  testWidgets('a customer, phone: Rajendra Prasad Bhatt, a loan job at Net meter', (tester) async {
    await shoot(
      tester,
      'platform_customer_phone',
      const AppShell(location: '/customers/c1', child: CustomerScreen(leadId: 'c1')),
      height: 3000,
      overrides: platformOverrides(),
    );
  });

  testWidgets('a customer, windows', (tester) async {
    await shoot(
      tester,
      'platform_customer_windows',
      const AppShell(location: '/customers/c1', child: CustomerScreen(leadId: 'c1')),
      size: windows,
      height: 1300,
      overrides: platformOverrides(),
    );
  });

  // ----- More

  testWidgets('more, phone, the Operations manager: Customers, Outside work, Attendance with 2 waiting', (tester) async {
    await shoot(
      tester,
      'platform_more_ops_phone',
      const AppShell(location: '/more', child: MoreScreen(android: true)),
      height: 1320,
      overrides: platformOverrides(me: platformMukesh, rights: platformOpsRights),
    );
  });

  testWidgets('more, windows, the Founder: People and Roles and Settings read only', (tester) async {
    await shoot(
      tester,
      'platform_more_founder_windows',
      const AppShell(location: '/more', child: MoreScreen(android: false)),
      size: windows,
      overrides: platformOverrides(me: platformSonveer, rights: platformFounderRights),
    );
  });

  // ----- the polish list (5.6): a focused field with no outline, a disabled quick action, words never cut

  testWidgets('the polish, phone: a focused field, the other fields, a disabled quick action, long buttons', (tester) async {
    await shoot(tester, 'platform_polish_phone', const _PolishPage(focus: _Focus.field), height: 1700, overrides: platformOverrides());
  });

  testWidgets('the polish, phone: the search field focused', (tester) async {
    await shoot(tester, 'platform_polish_search_phone', const _PolishPage(focus: _Focus.search), height: 1700, overrides: platformOverrides());
  });
}

enum _Focus { field, search }

/// The polish of contract 5.6 on one page: the fields (one focused: no green outline around its text), digits
/// only with a formatter, the four quick actions with one not available, buttons with long words in a narrow
/// row (smaller, never cut), the three new icons, and sub, caption and tiny with the board's spacing.
class _PolishPage extends StatelessWidget {
  const _PolishPage({required this.focus});

  final _Focus focus;

  @override
  Widget build(BuildContext context) {
    return ArkaPage(
      navBar: const ArkaNavBar(title: 'The polish', back: 'Settings'),
      children: [
        const ArkaLabel('Fields', first: true),
        ArkaForm(children: [
          ArkaField(
            label: 'Mobile number, digits only',
            child: ArkaFieldText(
              controller: TextEditingController(text: '98370'),
              hint: '98370 12345',
              keyboardType: TextInputType.phone,
              autofocus: focus == _Focus.field,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
            ),
          ),
          const ArkaField(label: 'Full name', child: ArkaFieldText(hint: 'Full name')),
        ]),
        const ArkaGap(),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: ArkaInput(hint: 'Your mobile number', icon: ArkaIcons.call)),
        const ArkaGap(),
        ArkaSearchField(hint: 'Name, phone, job or consumer number', autofocus: focus == _Focus.search),
        const ArkaGap(),
        const ArkaTextArea(hint: 'What the customer said', margin: EdgeInsets.symmetric(horizontal: 16)),
        const ArkaLabel('Quick actions: Maps and Lead not available'),
        ArkaQuickActions(children: [
          ArkaQuickAction(icon: ArkaIcons.call, label: 'Call', onTap: () {}),
          ArkaQuickAction(icon: ArkaIcons.whatsapp, label: 'WhatsApp', onTap: () {}),
          const ArkaQuickAction(icon: ArkaIcons.directions, label: 'Maps'),
          const ArkaQuickAction(icon: ArkaIcons.leads, label: 'Lead'),
        ]),
        const ArkaLabel('Buttons keep their words'),
        ArkaActions(padding: const EdgeInsets.symmetric(horizontal: 16), columns: 2, children: [
          ArkaButton('Set to where I am now', icon: ArkaIcons.place, kind: ArkaButtonKind.tint, block: true, onPressed: () {}),
          ArkaButton('Type or paste the pin', kind: ArkaButtonKind.white, block: true, onPressed: () {}),
        ]),
        const ArkaGap(10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(child: ArkaButton('Decline the request', kind: ArkaButtonKind.gray, small: true, onPressed: () {})),
            const SizedBox(width: 8),
            Expanded(child: ArkaButton('Approve the request', small: true, onPressed: () {})),
          ]),
        ),
        const ArkaLabel('The new icons'),
        const ArkaGroup(children: [
          ArkaCell(leading: ArkaTile(icon: ArkaIcons.office, color: ArkaTileColor.blue), title: 'Office', subtitle: 'A door: the office, an office visit'),
          ArkaCell(leading: ArkaTile(icon: ArkaIcons.battery, color: ArkaTileColor.green), title: 'Battery', subtitle: 'Battery saving off for Arka'),
          ArkaCell(leading: ArkaTile(icon: ArkaIcons.bellRing, color: ArkaTileColor.orange), title: 'A ringing bell', subtitle: 'A notification that rings'),
        ]),
        const ArkaLabel('Type with the board\'s spacing'),
        ArkaCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Sub: the line under a title, 13 px', style: ArkaType.sub),
            const SizedBox(height: 6),
            Text('Caption: a gray line under a group, 13 px', style: ArkaType.caption),
            const SizedBox(height: 6),
            Text('Tiny: a small line in a table, 12 px', style: ArkaType.tiny),
          ]),
        ),
      ],
    );
  }
}
