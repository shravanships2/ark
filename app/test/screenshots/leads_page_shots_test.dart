@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/core/clock.dart';
import 'package:arka/core/theme/theme.dart';
import 'package:arka/core/ui/arka_ui.dart' show ArkaSwitch;
import 'package:arka/modules/leads/lead_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart' hide demoAnjali;
import 'leads_page_fakes.dart';
import 'shots.dart';

/// Like shoot, with the board's own clock for the page and its sheets (the clock wraps the navigator, so a
/// sheet reads it too), the phone's insets on the view (a sheet keeps the home indicator's room), and
/// [act] run before the picture: opening a sheet, picking, typing.
Future<void> shootLead(
  WidgetTester tester,
  String name,
  Widget screen, {
  Size size = phone,
  required double height,
  required DateTime now,
  required List<Override> overrides,
  Future<void> Function(WidgetTester tester)? act,
}) async {
  await loadFonts();
  final logical = Size(size.width, height);
  final ratio = size == phone ? 2.0 : 1.0;
  final insets = size == phone ? phoneInsets : EdgeInsets.zero;
  tester.view.physicalSize = logical * ratio;
  tester.view.devicePixelRatio = ratio;
  tester.view.padding = FakeViewPadding(top: insets.top * ratio, bottom: insets.bottom * ratio);
  addTearDown(tester.view.reset);
  await precacheAllPictures(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: buildArkaTheme(),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => ProviderScope(overrides: [clockProvider.overrideWithValue(() => now)], child: child!),
        home: screen,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  if (act != null) {
    await act(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }
  await precachePictures(tester);
  await tester.pump();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

const Widget _ritu = AppShell(location: '/leads/ritu', child: LeadScreen(leadId: 'ritu'));

void main() {
  testWidgets('lead page, phone (Aryan): design/boards/LeadPage.png', (tester) async {
    await shootLead(tester, 'lead_page_phone', _ritu, height: 2080, now: rituNow, overrides: [...demoOverrides(), ...rituOverrides()]);
  });

  testWidgets('lead details, phone (Aryan): design/boards/LeadDetails.png, after tapping Details', (tester) async {
    await shootLead(
      tester,
      'lead_details_phone',
      _ritu,
      height: 1920,
      now: rituNow,
      overrides: [...demoOverrides(), ...rituOverrides()],
      act: (tester) async {
        await tester.tap(find.text('Details').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      },
    );
  });

  testWidgets('after the call, phone (Aryan): design/boards/CallDone.png, the 11:40 call from the call log', (tester) async {
    await shootLead(
      tester,
      'lead_call_done_phone',
      const AppShell(location: '/leads/ritu', child: LeadScreen(leadId: 'ritu', callId: 'c-1140')),
      height: 1130,
      now: rituCallNow,
      overrides: [...demoOverrides(), ...rituOverrides()],
      act: (tester) async {
        for (final pick in ['Comparing quotes', 'Decides with family', 'Load enhancement']) {
          await tester.tap(find.text(pick).last);
          await tester.pump();
        }
        await tester.enterText(find.byType(TextField).last, 'Has our quote and one more. Decides with Rajesh by Friday. Wants to know how long the load enhancement takes.');
        await tester.pump();
        await tester.tap(find.byType(ArkaSwitch));
        FocusManager.instance.primaryFocus?.unfocus();
      },
    );
  });

  testWidgets('log, phone (Aryan): design/boards/LogSheet.png, an office visit', (tester) async {
    await shootLead(
      tester,
      'lead_log_sheet_phone',
      _ritu,
      height: 1250,
      now: rituLogNow,
      overrides: [...demoOverrides(), ...rituOverrides()],
      act: (tester) async {
        await tester.tap(find.text('Log').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('Office visit'));
        await tester.pump();
        for (final pick in ['Saw the panels', 'Load enhancement']) {
          await tester.tap(find.text(pick).last);
          await tester.pump();
        }
        await tester.enterText(find.byType(TextField).last, 'Came with the bill. Saw the panels and the inverter. Will book once the load enhancement time is clear.');
        await tester.pump();
        FocusManager.instance.primaryFocus?.unfocus();
      },
    );
  });

  testWidgets("Can't today, phone (Aryan): Build 19, solution section 24: the honest levers only", (tester) async {
    await shootLead(
      tester,
      'lead_cant_today_phone',
      _ritu,
      height: 1120,
      now: rituNextNow,
      overrides: [...demoOverrides(), ...rituOverrides()],
      act: (tester) async {
        await tester.tap(find.text("Can't today").first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      },
    );
  });

  testWidgets('Hand back, phone (Aryan): Build 19, why and how (Take it, Try once)', (tester) async {
    await shootLead(
      tester,
      'lead_hand_back_phone',
      _ritu,
      height: 1240,
      now: rituNextNow,
      overrides: [...demoOverrides(), ...rituOverrides()],
      act: (tester) async {
        await tester.tap(find.text("Can't today").first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.textContaining('Hand back to').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text("Can't reach them"));
        await tester.pump();
      },
    );
  });

  testWidgets('lead page, windows (Shravan): design/boards/LeadWin.png', (tester) async {
    await shootLead(
      tester,
      'lead_windows',
      _ritu,
      size: windows,
      height: 1200,
      now: rituNow,
      overrides: [...demoOverrides(me: demoShravan), ...rituOverrides()],
    );
  });

  testWidgets('lead page, phone, watch mode (Anjali): no board, read only with Remind and Give to', (tester) async {
    await shootLead(
      tester,
      'lead_watch_phone',
      _ritu,
      height: 1500,
      now: rituNow,
      overrides: [
        ...demoOverrides(me: demoAnjali, rights: const {'leads.new', 'leads.assign', 'leads.watch', 'tasks.watch'}),
        ...rituOverrides(access: 'watch'),
      ],
    );
  });
}
