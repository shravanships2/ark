@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/modules/attendance/attendance_models.dart';
import 'package:arka/modules/calls/calls_setup_screen.dart';
import 'package:arka/modules/calls/calls_to_log_screen.dart';
import 'package:arka/modules/calls/phone_calls.dart';
import 'package:arka/modules/home/home_screen.dart';
import 'package:arka/modules/my_day/my_day_repository.dart';
import 'package:arka/modules/my_day/my_day_screen.dart';
import 'package:arka/modules/my_day/spot_checks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'calls_day_fakes.dart';
import 'fakes.dart';
import 'shots.dart';

const Staff _anjali = Staff(id: 'anjali', name: 'Anjali', tracked: true);

/// Anjali's role rights in Build 14 (the Telecaller role: leads.new); her two person rights come separately.
const Set<String> _telecallerRights = {'attendance.view_all', 'customers.edit', 'leads.new', 'leads.assign', 'quotes.make'};

void main() {
  testWidgets('my day, phone (Aryan): calls to log, tags, covering: design/boards/MyDayExec.png', (tester) async {
    await shoot(
      tester,
      'calls_day_my_day_phone',
      const AppShell(location: '/my-day', child: MyDayScreen()),
      height: 2780,
      overrides: [...demoOverrides(myDay: demoDayAryan), ...callsDayOverrides()],
    );
  });

  testWidgets('my day, windows (Aryan): the same day in the wide frame', (tester) async {
    await shoot(
      tester,
      'calls_day_my_day_windows',
      const AppShell(location: '/my-day', child: MyDayScreen()),
      size: windows,
      height: 1500,
      overrides: [...demoOverrides(myDay: demoDayAryan), ...callsDayOverrides(canDial: false)],
    );
  });

  testWidgets('my day, phone (Anjali, watcher): help request, the sales team: design/boards/MyDay.png', (tester) async {
    await shoot(
      tester,
      'calls_day_my_day_anjali_phone',
      const AppShell(location: '/my-day', child: MyDayScreen()),
      height: 1900,
      overrides: [
        ...demoOverrides(me: _anjali, rights: _telecallerRights, myDay: demoDayAnjali),
        ...callsDayOverrides(calls: const [], personRights: {'tasks.watch', 'leads.watch'}),
      ],
    );
  });

  testWidgets('my day, phone (Anjali, watcher): the day first, the spot checks as one row after it (note 103)', (tester) async {
    SpotCheck check(String id, String lead, String by, String what, int day) =>
        SpotCheck(id: id, leadId: id, leadName: lead, staffName: by, what: what, happenedAt: DateTime.utc(2026, 11, day, 6, 30));
    await shoot(
      tester,
      'calls_day_my_day_spot_checks_phone',
      const AppShell(location: '/my-day', child: MyDayScreen()),
      height: 2100,
      overrides: [
        ...demoOverrides(me: _anjali, rights: _telecallerRights, myDay: demoDayAnjali),
        ...callsDayOverrides(calls: const [], personRights: {'tasks.watch', 'leads.watch'}),
        spotChecksProvider.overrideWith((ref) async => [
              check('s1', 'Ritu Agrawal', 'Aryan', 'visit', 28),
              check('s2', 'Manoj Tiwari', 'Gaurav', 'call', 27),
              check('s3', 'Pooja Saxena', 'Aryan', 'call', 27),
              check('s4', 'Harish Goyal', 'Gaurav', 'visit', 26),
            ]),
      ],
    );
  });

  testWidgets('my day of Aryan, phone (Anjali watches): read only, a job task as one line', (tester) async {
    await shoot(
      tester,
      'calls_day_my_day_watched_phone',
      const AppShell(location: '/my-day/of/aryan', child: MyDayScreen(staffId: 'aryan', name: 'Aryan')),
      height: 1760,
      overrides: [
        ...demoOverrides(me: _anjali, rights: _telecallerRights, myDay: demoDayAnjali),
        ...callsDayOverrides(calls: const [], personRights: {'tasks.watch', 'leads.watch'}),
        dayOfProvider.overrideWith((ref, staffId) async => demoDayWatched),
      ],
    );
  });

  testWidgets('calls to log, phone (Aryan): design/boards/CallNotice.png', (tester) async {
    await shoot(
      tester,
      'calls_day_calls_to_log_phone',
      const AppShell(location: '/calls/to-log', child: CallsToLogScreen()),
      overrides: [...demoOverrides(), ...callsDayOverrides()],
    );
  });

  testWidgets('calls on this phone, phone (Aryan): the permissions, the office SIM, the last look', (tester) async {
    await shoot(
      tester,
      'calls_day_setup_phone',
      const AppShell(location: '/calls/setup', child: CallsSetupScreen()),
      height: 1420,
      overrides: [...demoOverrides(), ...callsDayOverrides()],
    );
  });

  testWidgets('calls on this phone, windows (Shravan): no calls on a PC', (tester) async {
    await shoot(
      tester,
      'calls_day_setup_windows',
      const AppShell(location: '/calls/setup', child: CallsSetupScreen()),
      size: windows,
      overrides: [...demoOverrides(me: demoShravan), ...callsDayOverrides(canDial: false, phone: PhoneCallsStatus.none)],
    );
  });

  testWidgets('home, phone (Aryan): a call to log on the My Day line: design/boards/Main.png', (tester) async {
    await shoot(
      tester,
      'calls_day_home_phone',
      const AppShell(location: '/home', child: HomeScreen()),
      height: 1120,
      overrides: [...demoOverrides(), ...callsDayOverrides(calls: [demoCallsToLog.first])],
    );
  });

  testWidgets('home, phone (Shravan): Needs attention', (tester) async {
    await shoot(
      tester,
      'calls_day_home_owner_phone',
      const AppShell(location: '/home', child: HomeScreen()),
      height: 1420,
      overrides: [...demoOverrides(me: demoShravan), ...callsDayOverrides(calls: const [], canDial: false)],
    );
  });

  testWidgets('home, windows (Shravan): Needs attention', (tester) async {
    await shoot(
      tester,
      'calls_day_home_owner_windows',
      const AppShell(location: '/home', child: HomeScreen()),
      size: windows,
      overrides: [...demoOverrides(me: demoShravan), ...callsDayOverrides(calls: const [], canDial: false)],
    );
  });
}
