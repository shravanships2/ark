@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/core/ui/arka_ui.dart' show ArkaSegmented;
import 'package:arka/modules/leads/lead_close_sheet.dart';
import 'package:arka/modules/leads/lead_location_ui.dart';
import 'package:arka/modules/leads/lead_meeting_end.dart';
import 'package:arka/modules/leads/lead_screen.dart';
import 'package:arka/modules/leads/leads_repository.dart' show closeInstallersProvider, crmSettingsProvider;
import 'package:arka/modules/leads/needs_attention_screen.dart';
import 'package:arka/modules/leads/quote_desk_screen.dart';
import 'package:arka/modules/leads/quote_make_page.dart';
import 'package:arka/modules/leads/survey_page.dart';
import 'package:arka/modules/leads/visits_board_screen.dart';
import 'package:arka/modules/my_day/my_day_screen.dart';
import 'package:arka/modules/quotes/quote_repository.dart' show quoteDueTimesProvider;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_leads_fakes.dart';
import 'fakes.dart' hide demoAnjali;
import 'leads_page_fakes.dart';
import 'leads_queue_fakes.dart' show queueOverrides;
import 'shots.dart';

// Build 15, app-leads: every screen this part changed or added, on the phone and on Windows.

Widget _lead(String id, {String? call}) => AppShell(location: '/leads/$id', child: LeadScreen(leadId: id, callId: call));

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

/// Taps a tab of the lead page (its label may carry a count, "Quotes  2"), not the sidebar's link.
Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byType(ArkaSegmented<LeadTab>), matching: find.textContaining(label, findRichText: true)).first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // ---------------------------------------------------------------- the outcome sheet, the said picks (24)

  testWidgets('after the call, phone (Aryan): what Ritu said, Thinking about it, Next follow-up', (tester) async {
    await shootApp(
      tester,
      'app_leads_call_said_phone',
      _lead(rituId, call: 'c-1140'),
      height: 1500,
      now: rituCallNow,
      overrides: [...demoOverrides(), ...appLeadOverrides(rituPage15())],
      act: (tester) async {
        await tester.tap(find.text('Thinking about it').first);
        await tester.pump();
      },
    );
  });

  testWidgets('after the call, windows (Shravan): Not interested, Nurture or Lost', (tester) async {
    await shootApp(
      tester,
      'app_leads_call_said_windows',
      _lead(rituId, call: 'c-1140'),
      size: windows,
      height: 1300,
      now: rituCallNow,
      overrides: [...demoOverrides(me: demoShravan), ...appLeadOverrides(rituPage15())],
      act: (tester) async {
        await tester.tap(find.text('Not interested').first);
        await tester.pump();
      },
    );
  });

  // ---------------------------------------------------------------- the lead page: the check line (26), names (28)

  testWidgets('lead page, phone (Aryan): Pooja, the open technical check by Saurav, 8 days late', (tester) async {
    await shootApp(tester, 'app_leads_check_phone', _lead('pooja'), height: 1700, now: appNow, overrides: [...demoOverrides(), ...appLeadOverrides(poojaPage())]);
  });

  testWidgets('lead page, windows (Shravan): Pooja, the check line and the wrench on Survey done', (tester) async {
    await shootApp(tester, 'app_leads_check_windows', _lead('pooja'), size: windows, height: 1100, now: appNow, overrides: [...demoOverrides(me: demoShravan), ...appLeadOverrides(poojaPage())]);
  });

  // ---------------------------------------------------------------- the header names what is missing (25)

  testWidgets('lead page, phone (Anjali): Kavita, still to ask, the bill once, the Change hint', (tester) async {
    await shootApp(
      tester,
      'app_leads_missing_phone',
      _lead('kavita'),
      height: 1500,
      now: appNow,
      overrides: [...demoOverrides(me: demoAnjali, rights: const {'leads.new', 'leads.assign', 'leads.watch'}), ...appLeadOverrides(kavitaPage())],
    );
  });

  testWidgets('lead page, windows (Anjali): Kavita, still to ask', (tester) async {
    await shootApp(
      tester,
      'app_leads_missing_windows',
      _lead('kavita'),
      size: windows,
      height: 1000,
      now: appNow,
      overrides: [...demoOverrides(me: demoAnjali, rights: const {'leads.new', 'leads.assign', 'leads.watch'}), ...appLeadOverrides(kavitaPage())],
    );
  });

  // ---------------------------------------------------------------- Build 16 (D2): the first call form

  testWidgets('first call, phone (Anjali): Kavita, the form in the call sheet, a bank loan with a note', (tester) async {
    await shootApp(
      tester,
      'b16_first_call_phone',
      _lead('kavita', call: 'c-kavita'),
      height: 2600,
      now: appNow,
      overrides: [...demoOverrides(me: demoAnjali, rights: const {'leads.new', 'leads.assign', 'leads.watch'}), ...appLeadOverrides(kavitaFirstCallPage(), call: kavitaCall)],
    );
  });

  testWidgets('first call, windows (Anjali): the form in two columns', (tester) async {
    await shootApp(
      tester,
      'b16_first_call_windows',
      _lead('kavita', call: 'c-kavita'),
      size: windows,
      height: 1500,
      now: appNow,
      overrides: [...demoOverrides(me: demoAnjali, rights: const {'leads.new', 'leads.assign', 'leads.watch'}), ...appLeadOverrides(kavitaFirstCallPage(), call: kavitaCall)],
    );
  });

  // ---------------------------------------------------------------- Build 16 (D3): close the lead with a reason

  testWidgets('close the lead, phone (Aryan): Price, a lower price elsewhere, the installer picks and their price', (tester) async {
    await shootApp(
      tester,
      'b16_close_phone',
      Scaffold(body: SafeArea(child: SingleChildScrollView(child: CloseLeadSheet(page: rituPage15())))),
      height: 1500,
      now: rituCallNow,
      overrides: [
        ...demoOverrides(),
        ...appLeadOverrides(rituPage15()),
        closeInstallersProvider.overrideWith((ref) async => const ['Sunrise Solar', 'Agra Solar Hub']),
      ],
      act: (tester) async {
        await _tap(tester, 'Price');
        await _tap(tester, 'Got a lower price from another installer');
        await _tap(tester, 'Sunrise Solar');
      },
    );
  });

  testWidgets('close the lead, phone (Aryan): Timing, the plan is postponed, Nurture in a month', (tester) async {
    await shootApp(
      tester,
      'b16_close_nurture_phone',
      Scaffold(body: SafeArea(child: SingleChildScrollView(child: CloseLeadSheet(page: rituPage15(), group: 'timing')))),
      height: 1200,
      now: rituCallNow,
      overrides: [
        ...demoOverrides(),
        ...appLeadOverrides(rituPage15()),
        closeInstallersProvider.overrideWith((ref) async => const <String>[]),
      ],
      act: (tester) async {
        await _tap(tester, 'The plan is postponed');
        await _tap(tester, 'In a month');
      },
    );
  });

  // ---------------------------------------------------------------- Build 16 (F1): the visit step by step

  testWidgets('visit day, phone (Aryan): confirm before leaving, one no answer', (tester) async {
    await shootApp(tester, 'b16_visit_confirm_phone', _lead(rituId), height: 1300, now: rituCallNow,
        overrides: [...demoOverrides(), ...appLeadOverrides(rituVisitPage('confirm'))]);
  });

  testWidgets('visit day, phone (Aryan): reached 35 m from the pin, start the meeting with a photo', (tester) async {
    await shootApp(tester, 'b16_visit_reached_phone', _lead(rituId), height: 1300, now: rituCallNow,
        overrides: [...demoOverrides(), ...appLeadOverrides(rituVisitPage('reached'))]);
  });

  testWidgets('visit bar, phone (Aryan): on the way to Ritu, I have reached from any screen', (tester) async {
    await shootApp(tester, 'b16_visit_bar_on_the_way_phone', _lead(rituId), height: 1300, now: rituCallNow,
        overrides: [...demoOverrides(), ...appLeadOverrides(rituVisitPage('on_the_way')), ...visitBarOverrides('on_the_way')]);
  });

  testWidgets('visit bar, phone (Aryan): still in the meeting after 2 hours', (tester) async {
    await shootApp(tester, 'b16_visit_bar_still_meeting_phone', _lead(rituId), height: 1300, now: rituCallNow,
        overrides: [...demoOverrides(), ...appLeadOverrides(rituVisitPage('meeting')), ...visitBarOverrides('meeting')]);
  });

  testWidgets('my day, phone (Aryan): one row per visit, leave by from the pins, the next step on the row', (tester) async {
    await shootApp(tester, 'b16_my_day_visit_rows_phone', const AppShell(location: '/my-day', child: MyDayScreen()), height: 1300, now: demoNow,
        overrides: [...demoOverrides(myDay: dayWithVisits()), crmSettingsProvider.overrideWith((ref) async => rituSettings)]);
  });

  // ---------------------------------------------------------------- Build 16 (F2, Step 2 C): End the meeting, the quote desk

  testWidgets('end the meeting, phone (Aryan): the musts, how ready, what comes next', (tester) async {
    // Build 17 (request R53): his own quote by today 7 pm or tomorrow 12 pm, the office's in 24, 6 or 2 hours
    String at(int day, int hour, int minute) => ist(11, day, hour, minute).toUtc().toIso8601String();
    await shootApp(tester, 'b16_meeting_end_phone', const MeetingEndPage(leadId: rituId, bookingId: 'v-today'), height: 1900, now: rituCallNow,
        overrides: [
          ...demoOverrides(),
          ...appLeadOverrides(rituVisitPage('meeting')),
          quoteDueTimesProvider.overrideWith((ref) async => {
                'today': at(2, 19, 0),
                'tomorrow': at(3, 12, 0),
                'own_default': at(2, 19, 0),
                'office': [
                  {'hours': 24, 'at': at(3, 11, 46)},
                  {'hours': 6, 'at': at(2, 17, 46)},
                  {'hours': 2, 'at': at(2, 13, 46)},
                ],
              }),
        ]);
  });

  testWidgets('quote desk, phone (Shravan): open requests by due time, one late, one being made, ready, sent', (tester) async {
    await shootApp(tester, 'b16_quote_desk_phone', const AppShell(location: '/quotes', child: QuoteDeskScreen()), height: 1700, now: rituCallNow,
        overrides: [...demoOverrides(me: demoShravan, rights: {...demoOwnerRights, 'quotes.desk'}), ...deskOverrides()]);
  });

  testWidgets('quotes page, windows (Shravan): the quote desk', (tester) async {
    await shootApp(tester, 'b16_quote_desk_windows', const AppShell(location: '/quotes', child: QuoteDeskScreen()), size: windows, height: 900, now: rituCallNow,
        overrides: [...demoOverrides(me: demoShravan, rights: {...demoOwnerRights, 'quotes.desk'}), ...deskOverrides()]);
  });

  // ---------------------------------------------------------------- Build 16 (F3): the site's location

  testWidgets('location check, phone (Anjali): a pasted pin 180 km away, the warning before saving', (tester) async {
    await shootApp(tester, 'b16_location_check_far_phone',
        Scaffold(backgroundColor: Colors.white, body: SafeArea(child: LocationCheckSheet(lead: rituPage15().lead, lat: 28.6139, lng: 77.2090, text: '28.6139, 77.2090'))),
        height: 700, now: rituCallNow, overrides: [...demoOverrides(), ...appLeadOverrides(rituPage15())]);
  });

  // ---------------------------------------------------------------- Build 16 (Step 2 D): the Visits page

  testWidgets('visits page, windows (Shravan): the day by executive, the technical surveys, the visits to check', (tester) async {
    await shootApp(tester, 'b16_visits_board_windows', const AppShell(location: '/visits', child: VisitsBoardScreen()), size: windows, height: 900, now: rituCallNow,
        overrides: [...demoOverrides(me: demoShravan, rights: {...demoOwnerRights, 'quotes.desk'}), ...visitsBoardOverrides()]);
  });

  // ---------------------------------------------------------------- quotes: numbers, states, files (30, 31)

  testWidgets('quotes tab, phone (Aryan): Q-0118 replaced by R2, Open and Share, Before technical check', (tester) async {
    await shootApp(
      tester,
      'app_leads_quotes_phone',
      _lead(rituId),
      height: 2100,
      now: appNow,
      overrides: [...demoOverrides(), ...appLeadOverrides(rituPage15(quotes: true))],
      act: (tester) => _tab(tester, 'Quotes'),
    );
  });

  testWidgets('quotes tab, windows (Shravan)', (tester) async {
    await shootApp(
      tester,
      'app_leads_quotes_windows',
      _lead(rituId),
      size: windows,
      height: 1300,
      now: appNow,
      overrides: [...demoOverrides(me: demoShravan), ...appLeadOverrides(rituPage15(quotes: true))],
      act: (tester) => _tab(tester, 'Quotes'),
    );
  });

  // ---------------------------------------------------------------- Make the quote (32)

  testWidgets('make the quote, phone (Aryan): Pooja, the requirement saved, the quote to enter', (tester) async {
    await shootApp(
      tester,
      'app_leads_make_quote_phone',
      MakeQuotePage(page: poojaPage(), task: poojaQuoteTask),
      height: 1500,
      now: appNow,
      overrides: [...demoOverrides(), ...appLeadOverrides(poojaPage())],
    );
  });

  testWidgets('make the quote, windows (Aryan): Ritu, revise Q-0118 after the change', (tester) async {
    await shootApp(
      tester,
      'app_leads_make_quote_windows',
      MakeQuotePage(page: rituPage15(quotes: true), revise: rituQ118R2),
      size: windows,
      height: 1200,
      now: appNow,
      overrides: [...demoOverrides(), ...appLeadOverrides(rituPage15(quotes: true))],
    );
  });

  // ---------------------------------------------------------------- Details: documents, landmark, best time (36)

  testWidgets('details, phone (Aryan): documents offered, landmark, best time to call, survey photos', (tester) async {
    await shootApp(
      tester,
      'app_leads_details_phone',
      _lead(rituId),
      height: 2700,
      now: appNow,
      overrides: [...demoOverrides(), ...appLeadOverrides(rituPage15(documents: true))],
      act: (tester) => _tab(tester, 'Details'),
    );
  });

  testWidgets('details, windows (Shravan)', (tester) async {
    await shootApp(
      tester,
      'app_leads_details_windows',
      _lead(rituId),
      size: windows,
      height: 1900,
      now: appNow,
      overrides: [...demoOverrides(me: demoShravan), ...appLeadOverrides(rituPage15(documents: true))],
      act: (tester) => _tab(tester, 'Details'),
    );
  });

  // ---------------------------------------------------------------- the survey photos

  testWidgets('survey, phone (Aryan): the six groups of photos and how it went', (tester) async {
    await shootApp(
      tester,
      'app_leads_survey_phone',
      SurveyPage(page: poojaPage(visits: [poojaOpenVisit]), visit: poojaOpenVisit),
      height: 1500,
      now: appNow,
      overrides: [...demoOverrides(), ...appLeadOverrides(poojaPage(visits: [poojaOpenVisit]))],
    );
  });

  testWidgets('survey, windows (Aryan)', (tester) async {
    await shootApp(
      tester,
      'app_leads_survey_windows',
      SurveyPage(page: poojaPage(visits: [poojaOpenVisit]), visit: poojaOpenVisit),
      size: windows,
      height: 1200,
      now: appNow,
      overrides: [...demoOverrides(), ...appLeadOverrides(poojaPage(visits: [poojaOpenVisit]))],
    );
  });

  testWidgets('visits tab, phone (Aryan): the survey photos of the done visit', (tester) async {
    await shootApp(
      tester,
      'app_leads_visits_phone',
      _lead('pooja'),
      height: 1500,
      now: appNow,
      overrides: [...demoOverrides(), ...appLeadOverrides(poojaPage())],
      act: (tester) => _tab(tester, 'Visits'),
    );
  });

  // ---------------------------------------------------------------- Anjali's status card

  testWidgets('status card, phone (Anjali): Job 1043, waiting for the Torrent inspection, with Pankaj', (tester) async {
    await shootApp(
      tester,
      'app_leads_status_card_phone',
      _lead('rajendra'),
      height: 1300,
      now: appNow,
      overrides: [...demoOverrides(me: demoAnjali, rights: const {'leads.new', 'leads.assign', 'leads.watch'}), ...appLeadOverrides(rajendraPage(), status: rajendraStatus)],
    );
  });

  testWidgets('status card, phone (Anjali): Pass a message', (tester) async {
    await shootApp(
      tester,
      'app_leads_pass_message_phone',
      _lead('rajendra'),
      height: 1100,
      now: appNow,
      overrides: [...demoOverrides(me: demoAnjali, rights: const {'leads.new', 'leads.assign', 'leads.watch'}), ...appLeadOverrides(rajendraPage(), status: rajendraStatus)],
      act: (tester) async {
        await _tap(tester, 'Pass a message');
        await tester.tap(find.text('Asks when the installer comes').first);
        await tester.pump();
      },
    );
  });

  testWidgets('status card, windows (Anjali)', (tester) async {
    await shootApp(
      tester,
      'app_leads_status_card_windows',
      _lead('rajendra'),
      size: windows,
      height: 900,
      now: appNow,
      overrides: [...demoOverrides(me: demoAnjali, rights: const {'leads.new', 'leads.assign', 'leads.watch'}), ...appLeadOverrides(rajendraPage(), status: rajendraStatus)],
    );
  });

  // ---------------------------------------------------------------- Needs attention in two sides (43)

  testWidgets('needs attention, phone (Shravan): the Leads side, with Saurav\'s late check', (tester) async {
    await shootApp(
      tester,
      'app_leads_attention_leads_phone',
      const AppShell(location: '/leads/attention', child: NeedsAttentionScreen()),
      height: 1100,
      now: appNow,
      overrides: [
        ...queueOverrides(me: demoShravan, rights: ceoRights, now: appNow, attention: attentionLeads15),
        ...jobAttentionOverrides(jobs: attentionJobs15),
      ],
    );
  });

  testWidgets('needs attention, phone (Sonveer): the Jobs side', (tester) async {
    await shootApp(
      tester,
      'app_leads_attention_jobs_phone',
      const AppShell(location: '/leads/attention', child: NeedsAttentionScreen(side: 'jobs')),
      height: 1000,
      now: appNow,
      overrides: [
        ...queueOverrides(me: demoSonveer, rights: founderRights, now: appNow, attention: attentionLeads15),
        ...jobAttentionOverrides(jobs: attentionJobs15),
      ],
    );
  });

  testWidgets('needs attention, windows (Shravan): the Jobs side', (tester) async {
    await shootApp(
      tester,
      'app_leads_attention_windows',
      const AppShell(location: '/leads/attention', child: NeedsAttentionScreen(side: 'jobs')),
      size: windows,
      height: 900,
      now: appNow,
      overrides: [
        ...queueOverrides(me: demoShravan, rights: ceoRights, now: appNow, attention: attentionLeads15),
        ...jobAttentionOverrides(jobs: attentionJobs15),
      ],
    );
  });

  // ---------------------------------------------------------------- read only for View everything

  testWidgets('lead page, phone (Sonveer, the Founder): read only, no button that changes anything', (tester) async {
    await shootApp(
      tester,
      'app_leads_read_only_phone',
      _lead(rituId),
      height: 1700,
      now: appNow,
      overrides: [...demoOverrides(me: demoSonveer, rights: founderRights), ...appLeadOverrides(rituPage15(access: 'view', quotes: true))],
    );
  });

  testWidgets('lead page, windows (Sonveer, the Founder): read only, the Quotes tab', (tester) async {
    await shootApp(
      tester,
      'app_leads_read_only_windows',
      _lead(rituId),
      size: windows,
      height: 1200,
      now: appNow,
      overrides: [...demoOverrides(me: demoSonveer, rights: founderRights), ...appLeadOverrides(rituPage15(access: 'view', quotes: true))],
      act: (tester) => _tab(tester, 'Quotes'),
    );
  });
}
