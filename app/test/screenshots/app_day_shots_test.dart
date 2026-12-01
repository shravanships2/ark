@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/core/theme/theme.dart';
import 'package:arka/modules/home/home_screen.dart';
import 'package:arka/modules/location/location_screens.dart';
import 'package:arka/modules/my_day/my_day_screen.dart';
import 'package:arka/modules/updates/update_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_day_fakes.dart';
import 'app_leads_fakes.dart' show demoSonveer;
import 'fakes.dart';
import 'jobs_fakes.dart' show demoPankaj, demoInventoryRights;
import 'shots.dart';

// Build 15, app-day (docs/build-15.md, 5.4): Home with the Today feed and Needs attention in two sides for
// the CEO (phone) and the Founder (Windows, read only); Pankaj's My Day with a check, an issue, a message
// and a Done waiting on the phone, and the same day from the phone's copy; Last seen and a day of stops;
// a new build offered, its sheet and the Updates page. There are no boards for these: they are built in
// the look of the Main and My Day boards.

/// Like shoot, with [act] run on the page before the picture (a tap that opens a sheet).
Future<void> _after(
  WidgetTester tester,
  String name,
  Widget screen, {
  required double height,
  required List<Override> overrides,
  required Future<void> Function(WidgetTester tester) act,
}) async {
  await loadFonts();
  final logical = Size(phone.width, height);
  tester.view.physicalSize = logical * 2.0;
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await precacheAllPictures(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: buildArkaTheme(),
        debugShowCheckedModeBanner: false,
        home: MediaQuery(data: MediaQueryData(size: logical, devicePixelRatio: 2.0, padding: phoneInsets), child: screen),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await act(tester);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await precachePictures(tester);
  await tester.pump();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  if (!narrowPass) return;
  // the same screen, its sheet still open, on a small phone with a big font
  final small = narrowSize(height);
  tester.view.physicalSize = small * 2.0;
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: buildArkaTheme(),
        debugShowCheckedModeBanner: false,
        home: MediaQuery(
          data: MediaQueryData(size: small, devicePixelRatio: 2.0, padding: phoneInsets, textScaler: const TextScaler.linear(narrowScale)),
          child: screen,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await precachePictures(tester);
  await tester.pump();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/narrow/$name.png'));
}

void main() {
  testWidgets('home, phone (Shravan, CEO): the Today feed and Needs attention with the leads and the jobs side', (tester) async {
    await shoot(
      tester,
      'b15_home_ceo_phone',
      const AppShell(location: '/home', child: HomeScreen()),
      height: 2600,
      overrides: [...demoOverrides(me: demoShravan, rights: dayCeoRights), ...dayOverrides()],
    );
  });

  testWidgets('home, windows (Sonveer, the Founder): every side, read only', (tester) async {
    await shoot(
      tester,
      'b15_home_founder_windows',
      const AppShell(location: '/home', child: HomeScreen()),
      size: windows,
      height: 1400,
      overrides: [...demoOverrides(me: demoSonveer, rights: dayFounderRights, myDay: demoOwnerMyDay), ...dayOverrides()],
    );
  });

  testWidgets('my day, phone (Pankaj): a check, an issue, a message, a Done waiting on the phone', (tester) async {
    await shoot(
      tester,
      'b15_my_day_pankaj_phone',
      const AppShell(location: '/my-day', child: MyDayScreen()),
      height: 1900,
      overrides: [...demoOverrides(me: demoPankaj, rights: demoInventoryRights, myDay: dayPankaj), ...dayOverrides(waiting: dayWaiting)],
    );
  });

  testWidgets('my day, phone (Pankaj): no network, the day from the phone\'s copy', (tester) async {
    await shoot(
      tester,
      'b15_my_day_saved_copy_phone',
      const AppShell(location: '/my-day', child: MyDayScreen()),
      height: 1300,
      overrides: [...demoOverrides(me: demoPankaj, rights: demoInventoryRights, myDay: dayPankajSaved), ...dayOverrides(waiting: dayWaiting)],
    );
  });

  testWidgets('last seen, windows (Shravan): one line per tracked person, a silent phone marked', (tester) async {
    await shoot(
      tester,
      'b15_last_seen_windows',
      const AppShell(location: '/location', child: LastSeenScreen()),
      size: windows,
      height: 900,
      overrides: [...demoOverrides(me: demoShravan, rights: dayCeoRights), ...dayOverrides()],
    );
  });

  testWidgets('a day of stops, phone (Shravan looking at Pankaj)', (tester) async {
    await shoot(
      tester,
      'b15_day_stops_phone',
      const AppShell(location: '/location/pankaj', child: DayStopsScreen(staffId: 'pankaj', name: 'Pankaj', day: '2026-10-30')),
      height: 1300,
      overrides: [...demoOverrides(me: demoShravan, rights: dayCeoRights), ...dayOverrides()],
    );
  });

  testWidgets('a new build offered, phone (Aryan): the strip at the top of Home', (tester) async {
    await shoot(
      tester,
      'b15_update_banner_phone',
      const AppShell(location: '/home', child: HomeScreen()),
      height: 1000,
      overrides: [...demoOverrides(), ...dayOverrides(update: dayUpdate())],
    );
  });

  testWidgets('a new build offered, phone (Aryan): its sheet', (tester) async {
    await _after(
      tester,
      'b15_update_sheet_phone',
      const AppShell(location: '/home', child: HomeScreen()),
      height: 1000,
      overrides: [...demoOverrides(), ...dayOverrides(update: dayUpdate())],
      act: (tester) async {
        await tester.tap(find.textContaining('New build, tap to update').first);
      },
    );
  });

  testWidgets('updates, windows (Shravan): this build, the latest, Update now', (tester) async {
    final c = dayUpdate();
    await shoot(
      tester,
      'b15_updates_windows',
      AppShell(location: '/updates', child: UpdatesScreen(controller: c)),
      size: windows,
      height: 800,
      overrides: [...demoOverrides(me: demoShravan, rights: dayCeoRights), ...dayOverrides(update: c)],
    );
  });
}
