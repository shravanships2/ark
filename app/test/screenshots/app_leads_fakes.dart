// Build 15 (app-leads) stories, beside Ritu's (leads_page_fakes.dart), on Fri 13 Nov 2026:
// - Pooja Mittal (note 26): survey done on 4 Nov, the quote to make with Aryan, and a technical check by
//   Saurav asked for Thu 5 Nov 10:00 am, still open, 8 days late.
// - Kavita Sharma (note 25): a new referral lead with Anjali, no bill yet, the DISCOM, how she pays and who
//   decides still to ask.
// - Ritu Agrawal (notes 30, 31, 36): quote Q-0118 replaced by Q-0118 R2 (4 kW to 5 kW, sent before the
//   technical check), both with their files; a landmark, the best time to call, Aadhaar and PAN offered.
// - Rajendra Prasad Bhatt (Anjali's status card): won, Job 1043 at the net meter, waiting for the Torrent
//   inspection with Pankaj, next expected Fri 20 Nov.
// - Needs attention: the leads side with Saurav's late check, the jobs side with a late step, a wait past
//   its days and an open issue.
// Nothing here reaches the database.
import 'package:arka/core/clock.dart';
import 'package:arka/core/theme/theme.dart';
import 'package:arka/modules/attendance/attendance_models.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/leads_queue_models.dart';
import 'package:arka/modules/leads/leads_queue_repository.dart';
import 'package:arka/modules/leads/leads_repository.dart';
import 'package:arka/modules/leads/quote_desk_screen.dart';
import 'package:arka/modules/leads/visit_bar.dart';
import 'package:arka/modules/leads/visits_board_screen.dart';
import 'package:arka/modules/my_day/my_day_models.dart' show DayTask;
import 'package:arka/modules/my_day/my_day_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart' show demoTasks;
import 'leads_page_fakes.dart';
import 'shots.dart';

/// Like shoot, with the story's clock for the page and its sheets (the clock wraps the navigator, so a
/// sheet reads it too), the phone's insets on the view, and [act] run before the picture.
Future<void> shootApp(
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

String _iso(DateTime t) => t.toUtc().toIso8601String();

/// Fri 13 Nov 2026, 11:20 am on the office clock.
final DateTime appNow = ist(11, 13, 11, 20);

/// Sonveer, the Founder: View everything, read only.
const Staff demoSonveer = Staff(id: 'sonveer', name: 'Sonveer', tracked: false);
const Set<String> founderRights = {'view.all', 'attendance.view_all', 'attendance.approve'};

/// Shravan, the CEO, as Build 15 has him: every lead and job, and Give tasks and plan trips.
const Set<String> ceoRights = {'leads.all', 'leads.assign', 'leads.watch', 'jobs.all', 'money.all', 'tasks.give', 'settings.edit', 'people.manage'};

// ------------------------------------------------------------------ Pooja Mittal (note 26)

Map<String, dynamic> poojaRow() => {
      ...rituLeadRow(),
      'id': 'pooja',
      'name': 'Pooja Mittal',
      'phones': ['9837010021'],
      'second_contact_name': null,
      'second_contact_phone': null,
      'address': '22, Shastri Nagar, Agra 282002',
      'area': 'Shastri Nagar',
      'source': 'referral',
      'campaign': null,
      'decider': 'Pooja',
      'decides_by': null,
      'worry': 'Whether the roof can take the panels',
      'suggested_kw': 5,
      'sanctioned_kw': 5,
      'stage': 'survey_done',
      'stage_label': 'Survey done',
      'next_step': 'Make the quote: Pooja Mittal',
      'next_step_at': _iso(ist(11, 13, 19, 0)),
      'next_task_id': 't-quote',
      'next_action': 'quote',
      'next_kind': 'quote',
      'next_reason': '5 kW fits the roof',
      'next_cadence': null,
      'next_cadence_step': null,
      'next_cadence_of': null,
      'quote_no': null,
      'quote_valid_until': null,
      'visit_id': 'v-pooja',
      'visit_at': _iso(ist(11, 4, 11, 0)),
      'created_at': _iso(ist(11, 2, 10, 0)),
      'missing': <String>['decides_by'],
      // Build 16 (D1): Warm, the visit 9 days ago; when she decides is still to ask
      'rating': 'warm',
      'rating_why': {
        'why': ['Own house', 'Bill ₹3,800 a month', 'A visit is booked or done'],
        'risks': <String>[],
        'ask': ['decides_by'],
      },
      'last_talk_at': _iso(ist(11, 4, 12, 20)),
      'check_id': 'sc-pooja',
      'check_at': _iso(ist(11, 5, 10, 0)),
      'check_owner_name': 'Saurav',
      'check_late': true,
      'next_owner_name': 'Aryan',
      'bill_photo_path': 'pooja/bill-1.jpg',
    };

final LeadTask poojaQuoteTask = LeadTask(
  id: 't-quote',
  kind: 'quote',
  title: 'Make the quote: Pooja Mittal',
  dueAt: ist(11, 13, 19, 0),
  status: 'open',
  reason: '5 kW fits the roof',
  leadId: 'pooja',
  ownerId: 'aryan',
  createdBy: 'aryan',
  action: 'quote',
  progress: 'requirement_saved',
);

final SiteCheck poojaCheck = SiteCheck(
  id: 'sc-pooja',
  leadId: 'pooja',
  installerId: 'saurav',
  checkAt: ist(11, 5, 10, 0),
  what: const ['roof_strength'],
  status: 'asked',
  askedBy: 'aryan',
  askedAt: ist(11, 4, 12, 30),
);

final RequirementLine poojaLine = RequirementLine.fromMap({
  'id': 'rl-pooja',
  'lead_id': 'pooja',
  'version': 1,
  'name': '5 kW on-grid',
  'basis': 'measured',
  'made_how': 'visit',
  'made_by': 'aryan',
  'active': true,
  'system_type': 'on_grid',
  'system_kw': 5,
  'panel_brand': 'Waaree',
  'panel_watt': '545',
  'panel_count': 10,
  'panel_in_list': true,
  'inverter_brand': 'Growatt',
  'inverter_model': '5 kW',
  'inverter_in_list': true,
});

final VisitBooking poojaVisit = VisitBooking(
  id: 'v-pooja',
  leadId: 'pooja',
  day: DateTime(2026, 11, 4),
  slot: 'morning',
  visitAt: ist(11, 4, 11, 0),
  status: 'done',
  overCap: false,
  exactTime: '11:00',
  executiveId: 'aryan',
  area: 'Shastri Nagar',
  bookedBy: 'anjali',
);

final SurveyFacts poojaSurvey = SurveyFacts.fromMap({
  'id': 's-pooja',
  'booking_id': 'v-pooja',
  'done_at': _iso(ist(11, 4, 12, 20)),
  'done_by': 'aryan',
  'result': 'feasible_with_fixes',
  'recommended_kw': 5,
  'panel_count': 10,
  'shadow_free_sqft': 520,
  'floors': 2,
  'keen': 'warm',
  'photos': {
    'house_front': ['pooja/survey/house_front-1.jpg'],
    'roof_corners': ['pooja/survey/roof_corners-1.jpg', 'pooja/survey/roof_corners-2.jpg', 'pooja/survey/roof_corners-3.jpg', 'pooja/survey/roof_corners-4.jpg'],
    'shade_objects': ['pooja/survey/shade_objects-1.jpg'],
  },
  'eligibility': {'names_match': true, 'load_ok': true},
});

LeadPage poojaPage({List<LeadTask>? tasks, List<VisitBooking>? visits}) => LeadPage(
      lead: LeadRow.fromMap(poojaRow()),
      tasks: tasks ?? [poojaQuoteTask],
      visits: visits ?? [poojaVisit],
      checks: [poojaCheck],
      lines: [poojaLine],
      quotes: const [],
      timeline: [
        TimelineLine(id: 1, at: ist(11, 2, 10, 0), kind: 'created', summary: 'New lead from Referral', tags: const [], detail: const {}, leadId: 'pooja'),
        TimelineLine(id: 2, at: ist(11, 4, 12, 20), kind: 'survey', summary: 'Survey done by Aryan: Fixes needed, 5 kW', tags: const [], detail: const {}, byStaff: 'aryan', leadId: 'pooja', refTable: 'surveys', refId: 's-pooja'),
        TimelineLine(id: 3, at: ist(11, 4, 12, 30), kind: 'site_check', summary: 'Technical check asked of Saurav by Aryan', tags: const [], detail: const {}, byStaff: 'aryan', leadId: 'pooja'),
      ]..sort(TimelineLine.newestFirst),
      help: const [],
      helperIds: const [],
      jobs: const [],
      surveys: [poojaSurvey],
    );

/// Pooja with the survey visit still to record (the Survey page).
final VisitBooking poojaOpenVisit = VisitBooking(
  id: 'v-pooja-2',
  leadId: 'pooja',
  day: DateTime(2026, 11, 13),
  slot: 'morning',
  visitAt: ist(11, 13, 11, 0),
  status: 'confirmed',
  overCap: false,
  exactTime: '11:00',
  executiveId: 'aryan',
  area: 'Shastri Nagar',
  bookedBy: 'anjali',
);

// ------------------------------------------------------------------ Kavita Sharma (note 25)

Map<String, dynamic> kavitaRow() => {
      'id': 'kavita',
      'name': 'Kavita Sharma',
      'phones': ['9837010033'],
      'area': 'Kamla Nagar',
      'source': 'referral',
      'referrer_name': 'Ritu Agrawal',
      'own_house': true,
      'pay_way': 'not_asked',
      'telecaller_id': 'anjali',
      'telecaller_name': 'Anjali',
      'stage': 'new',
      'stage_label': 'New',
      'status': 'open',
      'dots': 1,
      'dots_why': {'adds': <String>[], 'takes': <String>[], 'grey': false},
      // Build 16 (D1): nobody has talked to her yet, so no rating
      'rating': null,
      'rating_why': <String, dynamic>{},
      'last_talk_at': null,
      'visit_state': 'not_booked',
      'quote_before_visit': false,
      'form_answers': <String, dynamic>{},
      'created_at': _iso(ist(11, 13, 10, 40)),
      'updated_at': _iso(ist(11, 13, 10, 40)),
      'next_step': 'First call: Kavita Sharma',
      'next_step_at': _iso(ist(11, 13, 10, 45)),
      'next_step_owner': 'anjali',
      'next_task_id': 't-first',
      'next_action': 'call',
      'next_kind': 'first_call',
      'next_reason': 'New lead from Referral',
      'next_is_late': true,
      'next_tries': 0,
      'enquiries': 1,
      'last_source': 'referral',
      'access': 'full',
      'missing': <String>['monthly_bill', 'discom', 'pay_way', 'decider'],
      'next_owner_name': 'Anjali',
    };

/// Build 16 (D2): Kavita's first Connected call, with what Anjali has tapped so far on the first call form:
/// a ₹4,200 bill, 4 kW on-grid, single phase, own house, a bank loan with the pre-check done, this month.
Map<String, dynamic> kavitaFirstCallRow() => {
      ...kavitaRow(),
      'monthly_bill': 4200,
      'size_wanted_kw': 4,
      'system_type': 'on_grid',
      'phase': 'single',
      'pay_way': 'bank_loan',
      'registry': 'family_name',
      'bill_same_name': true,
      'applicant_over_age': false,
      'precheck': {
        'verdict': 'note',
        'notes': ['Registry in a family member\'s name: that person joins as co-applicant'],
      },
      'decides_when': 'this_month',
      'first_call_at': null,
    };

LeadPage kavitaFirstCallPage() {
  final p = kavitaPage();
  return LeadPage(
    lead: LeadRow.fromMap(kavitaFirstCallRow()),
    tasks: p.tasks,
    visits: p.visits,
    checks: p.checks,
    lines: p.lines,
    quotes: p.quotes,
    timeline: p.timeline,
    help: p.help,
    helperIds: p.helperIds,
    jobs: p.jobs,
    surveys: p.surveys,
    documents: p.documents,
  );
}

/// The call Anjali just made to Kavita: 4 min, from Arka, waiting for its outcome.
final CallRecord kavitaCall = CallRecord(
  id: 'c-kavita',
  phone: '9837010033',
  direction: 'outgoing',
  startedAt: ist(11, 13, 11, 12),
  seconds: 240,
  status: 'to_log',
  staffId: 'anjali',
  leadId: 'kavita',
  taskId: 't-first',
  source: 'arka',
);

final LeadTask kavitaFirstCall = LeadTask(
  id: 't-first',
  kind: 'first_call',
  title: 'First call: Kavita Sharma',
  dueAt: ist(11, 13, 10, 45),
  status: 'open',
  reason: 'New lead from Referral',
  leadId: 'kavita',
  ownerId: 'anjali',
  createdBy: 'anjali',
  action: 'call',
);

LeadPage kavitaPage() => LeadPage(
      lead: LeadRow.fromMap(kavitaRow()),
      tasks: [kavitaFirstCall],
      visits: const [],
      checks: const [],
      lines: const [],
      quotes: const [],
      timeline: [
        TimelineLine(
          id: 1,
          at: ist(11, 13, 10, 40),
          kind: 'created',
          summary: 'New lead from Referral, added by Aryan, with Anjali',
          tags: const [],
          detail: const {'owner': null, 'telecaller': 'anjali'},
          byStaff: 'aryan',
          leadId: 'kavita',
        ),
      ],
      help: const [],
      helperIds: const [],
      jobs: const [],
    );

// ------------------------------------------------------------------ Ritu: quotes, documents, landmark

final QuoteRow rituQ118 = QuoteRow.fromMap({
  'id': 'q-118',
  'version': 1,
  'status': 'sent',
  'is_estimate': false,
  'discount': 0,
  'requirement_changed': false,
  'line_id': 'rl-1',
  'quote_no': 'Q-0118',
  'revision': 1,
  'state': 'replaced',
  'system_kw': 4,
  'kit': 'Waaree 540 W x 8, Solis 4 kW on-grid',
  'price': 240000,
  'sent_at': _iso(ist(10, 31, 17, 10)),
  'sent_by': 'aryan',
  'sent_how': 'whatsapp',
  'made_at': _iso(ist(10, 31, 17, 5)),
  'valid_until': '2026-11-15',
  'file_path': 'ritu/quotes/q-118-1.jpg',
});

final QuoteRow rituQ118R2 = QuoteRow.fromMap({
  'id': 'q-118-r2',
  'version': 2,
  'status': 'sent',
  'is_estimate': false,
  'discount': 5000,
  'requirement_changed': false,
  'line_id': 'rl-1',
  'quote_no': 'Q-0118',
  'revision': 2,
  'replaces': 'q-118',
  'changes': '4 kW to 5 kW',
  'state': 'current',
  'before_check': true,
  'system_kw': 5,
  'kit': 'Waaree 545 W x 10, Solis 5 kW on-grid',
  'price': 290000,
  'sent_at': _iso(ist(11, 9, 16, 30)),
  'sent_by': 'aryan',
  'sent_how': 'whatsapp',
  'made_at': _iso(ist(11, 9, 16, 20)),
  'valid_until': '2026-11-24',
  'file_path': 'ritu/quotes/q-118-r2.jpg',
});

final List<LeadDocument> rituDocuments = [
  LeadDocument(id: 'd-1', kind: 'aadhaar_front', label: 'Aadhaar, front', filePath: 'ritu/documents/aadhaar_front-1.jpg', status: 'received', receivedBy: 'aryan', receivedAt: ist(10, 31, 12, 50)),
  LeadDocument(id: 'd-2', kind: 'pan', label: 'PAN card', filePath: 'ritu/documents/pan-1.jpg', status: 'received', receivedBy: 'aryan', receivedAt: ist(10, 31, 12, 52)),
];

/// Ritu as Build 15 sees her: [access] `view` is the Founder's read only.
LeadPage rituPage15({String access = 'full', bool quotes = false, bool documents = false}) {
  final base = rituPage(access: access);
  return LeadPage(
    lead: LeadRow.fromMap({
      ...rituLeadRow(access: access),
      'landmark': 'Near the Shiv temple, blue gate',
      'best_time': 'After 6 pm',
      'next_owner_name': 'Aryan',
      'missing': <String>[],
      if (quotes) 'quote_no': 'Q-0118 R2',
    }),
    tasks: base.tasks,
    visits: base.visits,
    checks: base.checks,
    lines: base.lines,
    quotes: quotes ? [rituQ118R2, rituQ118] : base.quotes,
    timeline: base.timeline,
    help: base.help,
    helperIds: base.helperIds,
    jobs: base.jobs,
    surveys: base.surveys,
    documents: documents ? rituDocuments : const [],
  );
}

// ------------------------------------------------------------------ Rajendra Prasad Bhatt (status card)

LeadPage rajendraPage({String access = 'full'}) => LeadPage(
      lead: LeadRow.fromMap({
        ...rituLeadRow(access: access),
        'id': 'rajendra',
        'name': 'Rajendra Prasad Bhatt',
        'phones': ['9837010050'],
        'area': 'Dayal Bagh',
        'status': 'won',
        'stage': 'won',
        'stage_label': 'Won',
        'won_at': _iso(ist(10, 20, 15, 0)),
        'pay_way': 'bank_loan',
        'loan_bank': 'SBI',
        'next_step': null,
        'next_step_at': null,
        'next_task_id': null,
        'next_action': null,
        'next_kind': null,
        'missing': <String>[],
      }),
      tasks: const [],
      visits: const [],
      checks: const [],
      lines: const [],
      quotes: const [],
      timeline: [
        TimelineLine(id: 1, at: ist(10, 20, 15, 0), kind: 'won', summary: 'Won by Aryan: Job 1043', tags: const [], detail: const {}, byStaff: 'aryan', leadId: 'rajendra'),
      ],
      help: const [],
      helperIds: const [],
      jobs: [JobLink.fromLeadJobs({'job_id': 'j-1043', 'job_no': '1043', 'stage': 'net_meter', 'stage_name': 'Net meter', 'state': 'open', 'can_open': false})],
    );

final List<LeadJobStatus> rajendraStatus = [
  LeadJobStatus.fromMap({
    'job_id': 'j-1043',
    'job_no': '1043',
    'stage': 'net_meter',
    'stage_name': 'Net meter',
    'now_text': 'Waiting for the Torrent inspection',
    'owner_id': 'pankaj',
    'owner_name': 'Pankaj',
    'owner_phone': '9837000005',
    'next_on': '2026-11-20',
  }),
];

// ------------------------------------------------------------------ Needs attention, both sides

final List<AttentionItem> attentionLeads15 = [
  AttentionItem(kind: 'first_call_late', leadId: 'kavita', leadName: 'Kavita Sharma', ownerId: 'anjali', ownerName: 'Anjali', dueAt: ist(11, 13, 10, 45), lateMinutes: 35),
  AttentionItem(kind: 'quote_late', leadId: 'meena', leadName: 'Meena Saxena', ownerId: 'gaurav', ownerName: 'Gaurav', dueAt: ist(11, 12, 19, 0), lateMinutes: 960),
  AttentionItem(kind: 'check_late', leadId: 'pooja', leadName: 'Pooja Mittal', ownerId: 'saurav', ownerName: 'Saurav', dueAt: ist(11, 5, 10, 0), lateMinutes: 8 * 24 * 60),
];

final List<JobAttentionItem> attentionJobs15 = [
  JobAttentionItem.fromMap({
    'kind': 'step_late',
    'job_id': 'j-1040',
    'job_no': '1040',
    'customer': 'Sunil Agarwal',
    'step_title': 'Agreement made',
    'owner_id': 'akansha',
    'owner_name': 'Akansha',
    'due_at': _iso(ist(11, 10, 19, 0)),
    'late_days': 3,
  }),
  JobAttentionItem.fromMap({
    'kind': 'wait_overdue',
    'job_id': 'j-1043',
    'job_no': '1043',
    'customer': 'Rajendra Prasad Bhatt',
    'step_title': 'Torrent survey',
    'owner_id': 'pankaj',
    'owner_name': 'Pankaj',
    'late_days': 2,
    'detail': 'Waiting on Torrent Power, Sanjay Place',
  }),
  JobAttentionItem.fromMap({
    'kind': 'issue_open',
    'job_id': 'j-1037',
    'job_no': '1037',
    'customer': 'Mohan Lal Gupta',
    'step_title': 'Loan status checked',
    'owner_id': 'aryan',
    'owner_name': 'Aryan',
    'late_days': 4,
    'detail': {'words': 'SBI asks for the co-applicant\'s PAN'},
  }),
];

// ------------------------------------------------------------------ the overrides

/// The lead page's providers with [page] (and its status card and files), beside demoOverrides.
List<Override> appLeadOverrides(LeadPage page, {List<LeadJobStatus> status = const [], CallRecord? call}) => [
      leadPageProvider(page.lead.id).overrideWith((ref) async => page),
      leadStaffProvider.overrideWith((ref) async => rituStaff),
      crmSettingsProvider.overrideWith((ref) async => rituSettings),
      callRecordProvider.overrideWith((ref, id) async => id == (call ?? rituCall).id ? (call ?? rituCall) : null),
      leadProposalProvider.overrideWith((ref, key) async => rituProposal),
      leadJobStatusProvider.overrideWith((ref, id) async => id == page.lead.id ? status : const <LeadJobStatus>[]),
      leadFileLinksProvider.overrideWith((ref, paths) async => const <String, String>{}),
    ];

/// The two sides of Needs attention, beside queueOverrides.
List<Override> jobAttentionOverrides({List<JobAttentionItem> jobs = const []}) => [
      jobAttentionProvider.overrideWith((ref) async => jobs),
    ];

// ------------------------------------------------------------------ Build 16 (F1): Ritu's visit today, step by step

/// Ritu's page on a visit day: Aryan's visit at 12 noon, at [step] (confirm with one no answer, on the way,
/// reached 35 m from the pin, or a meeting running past 2 hours).
LeadPage rituVisitPage(String step) {
  final p = rituPage15();
  final visit = VisitBooking(
    id: 'v-today',
    leadId: p.lead.id,
    day: DateTime(2026, 11, 2),
    slot: 'morning',
    visitAt: ist(11, 2, 12, 0),
    status: step == 'confirm' ? 'pencilled' : 'confirmed',
    overCap: false,
    exactTime: '12:00',
    executiveId: 'aryan',
    confirmResult: step == 'confirm' ? 'no_answer' : 'confirmed',
    confirmTries: step == 'confirm' ? 1 : 0,
    leftAt: step == 'confirm' ? null : ist(11, 2, 11, 20),
    reachedAt: step == 'reached' || step == 'meeting' ? ist(11, 2, 11, 44) : null,
    reachedDistanceM: step == 'reached' || step == 'meeting' ? 35 : null,
    codeState: step == 'reached' || step == 'meeting' ? 'off' : null,
    // Build 16 (F1, the rest): a meeting that started 2 h 16 min before the screenshot's clock
    meetingStartedAt: step == 'meeting' ? ist(11, 2, 9, 30) : null,
    verified: step == 'meeting' ? false : null,
    leadName: p.lead.name,
  );
  return LeadPage(
    lead: p.lead,
    tasks: p.tasks,
    visits: [visit, ...p.visits],
    checks: p.checks,
    lines: p.lines,
    quotes: p.quotes,
    timeline: p.timeline,
    help: p.help,
    helperIds: p.helperIds,
    jobs: p.jobs,
    surveys: p.surveys,
    documents: p.documents,
  );
}

/// The visit bar's visit (Build 16, F1): Ritu's visit at [step], as the bar reads it.
List<Override> visitBarOverrides(String step) => [
      myOpenVisitProvider.overrideWith((ref) async => rituVisitPage(step).visits.first),
    ];

/// Aryan's day with one row per visit (Build 16, F1, solution section 11 B): Rakesh at 10:30, confirmed, with
/// Leave by from the office pin to his (the call before leaving rides on the row), and Meena at 1 pm still to
/// call first.
MyDayData dayWithVisits() {
  DayTask visitTask(String id, String booking, DateTime due, String name, String area) => DayTask(
        id: id,
        kind: 'visit',
        filterGroup: 'visits',
        title: 'Visit: $name, $area',
        dueAt: due,
        leadId: 'lead-$booking',
        leadName: name,
        leadArea: area,
        refTable: 'survey_bookings',
        refId: booking,
      );
  VisitBooking booking(String id, DateTime at, String name, String area, {required bool confirmed, double? lat, double? lng}) => VisitBooking(
        id: id,
        leadId: 'lead-$id',
        day: DateTime(2026, 10, 30),
        slot: 'morning',
        visitAt: at,
        status: confirmed ? 'confirmed' : 'pencilled',
        overCap: false,
        executiveId: 'aryan',
        area: area,
        leadName: name,
        confirmResult: confirmed ? 'confirmed' : null,
        leadLat: lat,
        leadLng: lng,
      );
  final rakeshAt = DateTime.utc(2026, 10, 30, 5, 0);
  final meenaAt = DateTime.utc(2026, 10, 30, 7, 30);
  return MyDayData(
    tasks: [
      visitTask('v1', 'b1', rakeshAt, 'Rakesh Sharma', 'Kamla Nagar'),
      visitTask('v2', 'b2', meenaAt, 'Meena Saxena', 'Dayal Bagh'),
      for (final t in demoTasks)
        if (const ['t3', 't4', 't8', 't9'].contains(t.id)) t,
    ],
    visits: {
      'b1': booking('b1', rakeshAt, 'Rakesh Sharma', 'Kamla Nagar', confirmed: true, lat: 27.2190, lng: 78.0180),
      'b2': booking('b2', meenaAt, 'Meena Saxena', 'Dayal Bagh', confirmed: false),
    },
    names: const {'aryan': 'Aryan', 'anjali': 'Anjali', 'shravan': 'Shravan'},
  );
}

/// The quote desk (Build 16, Step 2 C): Shravan's desk with three open requests (one late, one being made by
/// Gaurav), one ready for Aryan to send, and one sent today.
List<QuoteRequest> deskRequests() {
  QuoteRequest req(String id, String name, String state, DateTime due, {String maker = 'shravan', String asker = 'aryan', double? kw, double? budget, String? note, bool urgent = false}) =>
      QuoteRequest.fromMap({
        'id': id,
        'lead_id': 'lead-$id',
        'asked_by': asker,
        'asked_at': due.subtract(const Duration(hours: 5)).toIso8601String(),
        'due_at': due.toIso8601String(),
        'state': state,
        'maker_id': maker,
        'urgent': urgent,
        'budget': budget,
        'note': note,
        'leads': {'name': name, 'area': 'Agra', 'size_wanted_kw': kw, 'system_type': 'on_grid'},
      });
  return [
    req('q1', 'Sanjay Mittal', 'asked', ist(11, 2, 11, 0), kw: 5, budget: 300000, note: 'Wants a hybrid option too', urgent: true),
    req('q2', 'Ritu Agrawal', 'asked', ist(11, 2, 19, 0), kw: 4, budget: 240000),
    req('q3', 'Neha Rastogi', 'making', ist(11, 3, 12, 0), maker: 'gaurav', kw: 3, asker: 'gaurav'),
    req('q4', 'Anita Verma', 'ready', ist(11, 2, 12, 0), maker: 'gaurav', kw: 3),
    req('q5', 'Ravi Goel', 'sent', ist(11, 2, 10, 0), kw: 6),
  ];
}

List<Override> deskOverrides() => [
      quoteRequestsProvider.overrideWith((ref) async => deskRequests()),
      leadStaffProvider.overrideWith((ref) async => rituStaff),
    ];

/// The Visits page (Build 16, Step 2 D): Ritu's visit on the way with Aryan, Sanjay's tentative with Gaurav,
/// one still to give an executive, a technical survey with Saurav, and one meeting to check.
List<Override> visitsBoardOverrides() {
  final ritu = rituVisitPage('on_the_way').visits.first;
  VisitBooking other(String id, String name, String? exec, DateTime at, String status) =>
      VisitBooking(id: id, leadId: 'lead-$id', day: DateTime(2026, 11, 2), slot: 'afternoon', visitAt: at, status: status, overCap: false, executiveId: exec, area: 'Kamla Nagar', leadName: name);
  final VisitsDay day = (
    visits: [
      ritu,
      other('s1', 'Sanjay Mittal', 'gaurav', ist(11, 2, 15, 0), 'pencilled'),
      other('s2', 'Neha Rastogi', null, ist(11, 2, 17, 0), 'pencilled'),
    ],
    surveys: <Map<String, dynamic>>[
      {'id': 'c1', 'lead_id': 'lead-c1', 'installer_id': 'saurav', 'check_at': ist(11, 2, 16, 0).toIso8601String(), 'status': 'asked', 'left_at': ist(11, 2, 15, 30).toIso8601String(), 'leads': {'name': 'Anita Verma', 'area': 'Sikandra'}},
    ],
    toCheck: [(visit: other('s3', 'Ravi Goel', 'aryan', ist(10, 31, 11, 0), 'done'), why: 'Not verified · No photos, the customer did not allow')],
  );
  return [
    visitsDayProvider.overrideWith((ref, key) async => day),
    leadStaffProvider.overrideWith((ref) async => rituStaff),
  ];
}
