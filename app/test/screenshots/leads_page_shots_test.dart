@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/core/clock.dart';
import 'package:arka/core/theme/theme.dart';
import 'package:arka/core/ui/arka_ui.dart' show ArkaIconButton, ArkaSwitch;
import 'package:arka/modules/leads/lead_screen.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/leads_repository.dart' show leadPageProvider;
import 'package:arka/modules/leads/roof_design.dart';
import 'package:arka/modules/my_day/my_day_repository.dart' show myPersonRightsProvider;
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
  final scale = ValueNotifier(1.0);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: buildArkaTheme(),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => scaledText(context, scale, ProviderScope(overrides: [clockProvider.overrideWithValue(() => now)], child: child!)),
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
  if (size == phone) await shootNarrowView(tester, name, height, scale);
}

const Widget _ritu = AppShell(location: '/leads/ritu', child: LeadScreen(leadId: 'ritu'));

/// Build 20 (section 25): Ritu after the visit. [open]: Anjali's feedback call waits; else it found a concern of price,
/// beside Aryan's pick (Comparing other installers).
LeadPage _withFeedback({required bool open}) {
  final p = rituPage();
  final task = LeadTask(id: 't-vf', kind: 'visit_feedback', title: 'Visit feedback', dueAt: ist(11, 2, 19, 0), status: 'open', ownerId: 'anjali', leadId: rituId);
  final said = TimelineLine(
    id: 40,
    at: ist(10, 31, 12, 31),
    kind: 'visit',
    summary: 'Site visit by Aryan',
    tags: const [],
    detail: const {'said': 'comparing'},
    result: 'met',
    byStaff: 'aryan',
    leadId: rituId,
  );
  final feedback = VisitFeedback(
    id: 'f-ritu',
    leadId: rituId,
    callerId: 'anjali',
    madeAt: ist(10, 31, 12, 30),
    dueAt: ist(10, 31, 19, 0),
    executiveId: 'aryan',
    taskId: open ? 't-vf' : null,
    result: open ? null : 'concern',
    concern: open ? null : 'price',
    note: open ? null : 'Thinks ZAM costs too much',
    doneAt: open ? null : ist(10, 31, 18, 10),
  );
  return LeadPage(
    lead: p.lead,
    tasks: [...p.tasks, if (open) task],
    visits: p.visits,
    checks: p.checks,
    lines: p.lines,
    quotes: p.quotes,
    timeline: [said, ...p.timeline]..sort(TimelineLine.newestFirst),
    help: p.help,
    helperIds: p.helperIds,
    jobs: p.jobs,
    surveys: p.surveys,
    feedback: [feedback],
  );
}

void main() {
  testWidgets('lead page, phone (Aryan): design/boards/LeadPage.png', (tester) async {
    await shootLead(tester, 'lead_page_phone', _ritu, height: 2080, now: rituNow, overrides: [...demoOverrides(), ...rituOverrides()]);
  });

  // request R95: Roof and site carries the roof design SuryaX keeps on the lead; a tap opens its PDF, and
  // SuryaX (for whoever has Use SuryaX, on a phone) opens the plan
  testWidgets('lead details with the roof design from SuryaX, phone (Aryan)', (tester) async {
    await shootLead(
      tester,
      'lead_details_roof_design_phone',
      _ritu,
      height: 1920,
      now: rituNow,
      overrides: [
        ...demoOverrides(),
        ...rituOverrides(),
        roofPlansProvider(rituId).overrideWith((ref) async => [
              RoofPlan(
                id: 'plan-20261207-abcde',
                leadId: rituId,
                version: 3,
                updatedAt: rituNow.subtract(const Duration(hours: 2)),
                summary: const {'kwp': 4.96, 'panels': 8, 'fits': true},
                updatedBy: 'aryan',
                hasPdf: true,
                pdfAt: rituNow.subtract(const Duration(hours: 1)),
                pdfVersion: 3,
              ),
            ]),
        myPersonRightsProvider.overrideWith((ref) async => {'suryax.use'}),
      ],
      act: (tester) async {
        await tester.tap(find.text('Details').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      },
    );
    expect(find.text('4.96 kWp · 8 panels'), findsOneWidget);
    expect(find.text('SuryaX'), findsOneWidget);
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

  testWidgets('Ask for a cover call, phone (Aryan): Build 20, section 25: why and by when; the lead stays his', (tester) async {
    await shootLead(
      tester,
      'lead_cover_ask_phone',
      _ritu,
      height: 1000,
      now: rituNextNow,
      overrides: [...demoOverrides(), ...rituOverrides()],
      act: (tester) async {
        await tester.tap(find.text("Can't today").first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('Ask for a cover call').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('At a site all day'));
        await tester.pump();
      },
    );
  });

  testWidgets('Give up the lead, phone (Aryan): Build 20, section 25: the reason, to the office', (tester) async {
    await shootLead(
      tester,
      'lead_give_up_phone',
      _ritu,
      height: 1000,
      now: rituNextNow,
      overrides: [...demoOverrides(), ...rituOverrides()],
      act: (tester) async {
        await tester.tap(find.byWidgetPredicate((w) => w is ArkaIconButton && w.label == 'More').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('Give up the lead').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('Too far'));
        await tester.pump();
      },
    );
  });

  testWidgets('Visit feedback, phone (Anjali): Build 20, section 25: the result as tiles, the concern as picks', (tester) async {
    await shootLead(
      tester,
      'lead_visit_feedback_phone',
      const AppShell(location: '/leads/ritu', child: LeadScreen(leadId: 'ritu', feedbackTask: 't-vf')),
      height: 1000,
      now: rituNextNow,
      overrides: [
        ...demoOverrides(me: demoAnjali, rights: const {'leads.new', 'leads.assign', 'leads.watch', 'tasks.watch'}),
        leadPageProvider(rituId).overrideWith((ref) async => _withFeedback(open: true)),
        ...rituOverrides().skip(1),
      ],
      act: (tester) async {
        await tester.tap(find.text('Has a concern'));
        await tester.pump();
        await tester.tap(find.text('Price').last);
        await tester.pump();
        await tester.enterText(find.byType(TextField).last, 'Thinks ZAM costs too much');
        await tester.pump();
        FocusManager.instance.primaryFocus?.unfocus();
      },
    );
  });

  testWidgets('lead page with a concern, phone (Aryan): Build 20, section 25: the brief and the two views', (tester) async {
    await shootLead(
      tester,
      'lead_concern_phone',
      _ritu,
      height: 1400,
      now: rituNow,
      overrides: [
        ...demoOverrides(),
        leadPageProvider(rituId).overrideWith((ref) async => _withFeedback(open: false)),
        ...rituOverrides().skip(1),
      ],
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
