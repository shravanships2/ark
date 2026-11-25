// The lead page boards' story (LeadPage, LeadDetails, CallDone, LogSheet, NextAction, LeadWin): Ritu
// Agrawal, 98370 10015, Sikandra, 4 kW on-grid, own funds, with Aryan. Torrent Power, consumer number
// 1102 3344 56, 3 kW single phase sanctioned, a bill of about Rs 3,800 or 450 units; eligible after one
// correction (load enhancement 3 to 4 kW); decides with Rajesh by Fri 6 Nov. Survey Sat 31 Oct 12:30 pm,
// quote R-118 sent Sat 31 Oct 5:10 pm, valid until 15 Nov. Today, Mon 2 Nov: two unanswered tries at 10:05
// and 10:50, then a 6 minute connected call at 11:40. Next action: a call Fri 6 Nov 11:00 am, follow-up 2
// of 4 after the quote. Nothing here reaches the database.
import 'package:arka/modules/attendance/attendance_models.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/leads_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Anjali, the telecaller, who watches the sales team's leads.
const Staff demoAnjali = Staff(id: 'anjali', name: 'Anjali', tracked: true);

/// A moment on the office clock (India, 5 h 30 min ahead of UTC).
DateTime ist(int month, int day, int hour, int minute) =>
    DateTime.utc(2026, month, day, hour, minute).subtract(const Duration(hours: 5, minutes: 30));

String _iso(DateTime t) => t.toUtc().toIso8601String();

/// The boards' clocks: LeadPage and LeadDetails 11:52 am, CallDone 11:46 am, NextAction 11:55 am,
/// LogSheet 4:42 pm, all on Mon 2 Nov 2026.
final DateTime rituNow = ist(11, 2, 11, 52);
final DateTime rituCallNow = ist(11, 2, 11, 46);
final DateTime rituNextNow = ist(11, 2, 11, 55);
final DateTime rituLogNow = ist(11, 2, 16, 42);

const String rituId = 'ritu';

StaffMember _staff(String id, String name, String role, List<String> rights) =>
    StaffMember(id: id, name: name, active: true, roleKeys: {role}, rights: rights.toSet());

/// The team as the Leads screens read it.
final StaffDirectory rituStaff = StaffDirectory([
  _staff('shravan', 'Shravan', 'owner', ['leads.all', 'leads.assign', 'jobs.all', 'money.all']),
  _staff('anjali', 'Anjali', 'telecaller', ['leads.new', 'leads.assign', 'leads.watch']),
  _staff('aryan', 'Aryan', 'sales_exec', ['leads.assigned', 'quotes.make']),
  _staff('gaurav', 'Gaurav', 'sales_exec', ['leads.assigned', 'quotes.make']),
  _staff('akansha', 'Akansha', 'doc_coordinator', ['jobs.all', 'documents.view']),
  _staff('pankaj', 'Pankaj', 'inventory', []),
  _staff('saurav', 'Saurav', 'installation_lead', ['site_checks.do']),
]);

/// Ritu's row from lead_list, with the Build 14 columns. [access] `watch` shows the watch mode.
Map<String, dynamic> rituLeadRow({String access = 'full'}) => {
      'id': rituId,
      'name': 'Ritu Agrawal',
      'phones': ['9837010015'],
      'second_contact_name': 'Rajesh Agrawal, her husband',
      'second_contact_phone': '9837010016',
      'address': '14, Sector 7, Avas Vikas Colony, Sikandra, Agra 282007',
      'area': 'Sikandra',
      'lat': 27.26,
      'lng': 77.92,
      'source': 'website',
      'campaign': 'Meta ad',
      'own_house': true,
      'name_on_bill': 'Ritu Agrawal',
      'names_match': true,
      'monthly_bill': 3800,
      'monthly_units': 450,
      'discom': 'Torrent Power',
      'consumer_no': '1102 3344 56',
      'connection_type': 'Domestic',
      'sanctioned_kw': 3,
      'phase': 'single',
      'roof_type': 'rcc',
      'shadow_free_sqft': 420,
      'floors': 2,
      'pay_way': 'own_funds',
      'loan_precheck_done': false,
      'decider': 'Ritu and Rajesh',
      'decides_by': '2026-11-06',
      'worry': 'How long the load enhancement takes',
      'suggested_kw': 4,
      'owner_id': 'aryan',
      'owner_name': 'Aryan',
      'telecaller_id': 'anjali',
      'telecaller_name': 'Anjali',
      'stage': 'quote_sent',
      'stage_label': 'Quote sent',
      'status': 'open',
      'temperature': 'warm',
      'dots': 4,
      'dots_why': {
        'adds': ['Own house', 'Bill of Rs 2,500 a month or more', 'Decides within 30 days', 'Asked for the quote'],
        'takes': <String>[],
        'grey': false,
      },
      'dots_word': 'Strong',
      // Build 16 (D1): the rating, as lead_refresh works it out
      'rating': 'hot',
      'rating_why': {
        'why': ['Own house', 'Bill ₹3,800 a month', 'Decides by 6 Nov', 'A visit is booked or done'],
        'risks': ['Comparing other installers'],
        'ask': <String>[],
      },
      'last_talk_at': _iso(ist(11, 2, 11, 40)),
      // Build 16 (E1): the visit done on 31 Oct, the quote after it
      'visit_state': 'done',
      'quote_before_visit': false,
      'help_open': false,
      'form_answers': <String, dynamic>{},
      'next_step': 'Call Ritu Agrawal',
      'next_step_at': _iso(ist(11, 6, 11, 0)),
      'next_step_owner': 'aryan',
      'created_at': _iso(ist(10, 29, 10, 2)),
      'updated_at': _iso(ist(11, 2, 11, 41)),
      'next_task_id': 't-fu2',
      'next_action': 'call',
      'next_kind': 'follow_up',
      'next_reason': 'she decides with her husband by Friday',
      'next_is_late': false,
      'next_cadence': 'proposal',
      'next_cadence_step': 2,
      'next_cadence_of': 4,
      'next_tries': 0,
      'enquiries': 1,
      'last_source': 'website',
      'last_activity_at': _iso(ist(11, 2, 11, 40)),
      'visit_id': 'v-1031',
      'visit_at': _iso(ist(10, 31, 11, 30)),
      'visit_status': 'done',
      'quote_no': 'R-118',
      'quote_valid_until': '2026-11-15',
      'access': access,
      'bill_photo_path': 'ritu/bill-1761713400000.jpg',
    };

TimelineLine _line(int id, DateTime at, String kind, String summary,
        {String? by, String? result, String? note, List<String> tags = const [], Map<String, dynamic> detail = const {}, bool? verified, String? refTable, String? refId}) =>
    TimelineLine(
      id: id,
      at: at,
      kind: kind,
      summary: summary,
      tags: tags,
      detail: detail,
      byStaff: by,
      leadId: rituId,
      note: note,
      result: result,
      verified: verified,
      refTable: refTable,
      refId: refId,
    );

/// Everything that happened on the lead, as the timeline holds it (newest last here; the page sorts).
final List<TimelineLine> rituTimeline = [
  _line(1, ist(10, 29, 10, 2), 'created', 'New lead from Website form, added by Arka'),
  _line(2, ist(10, 29, 10, 5), 'call', 'Call by Anjali: Talked',
      by: 'anjali',
      result: 'talked',
      verified: true,
      detail: {'call_id': 'c-1029', 'seconds': 240, 'direction': 'outgoing', 'source': 'arka', 'answers': {'wants': 'Solar for the summer bills'}}),
  _line(3, ist(10, 29, 10, 5), 'stage', 'Stage: Contacted', by: 'anjali', detail: {'from': 'new', 'to': 'contacted'}),
  _line(4, ist(10, 29, 10, 20), 'whatsapp', 'WhatsApp chat logged by Anjali', by: 'anjali', detail: {'from': 'customer', 'received': ['bill_photo']}),
  _line(5, ist(10, 29, 10, 21), 'details', 'Details updated by Anjali',
      by: 'anjali', detail: {'fields': ['consumer_no', 'discom', 'monthly_bill', 'monthly_units', 'name_on_bill', 'sanctioned_kw']}),
  _line(6, ist(10, 29, 10, 31), 'survey', 'Visit booked for Sat 31 Oct, 11:30 am with Aryan by Anjali', by: 'anjali', refTable: 'survey_bookings', refId: 'v-1031'),
  _line(7, ist(10, 29, 10, 31), 'assigned', 'Given to Aryan by Anjali', by: 'anjali', note: 'Own funds, 4 kW, decides with her husband', detail: {'from': null, 'to': 'aryan'}),
  _line(8, ist(10, 29, 10, 31), 'stage', 'Stage: Survey booked', by: 'anjali', detail: {'from': 'contacted', 'to': 'survey_booked'}),
  _line(9, ist(10, 31, 12, 30), 'survey', 'Survey done by Aryan: Feasible, 4 kW', by: 'aryan', refTable: 'surveys', refId: 's-1031'),
  _line(10, ist(10, 31, 12, 30), 'stage', 'Stage: Survey done', by: 'aryan', detail: {'from': 'survey_booked', 'to': 'survey_done'}),
  _line(11, ist(10, 31, 17, 10), 'quote', 'Quote 1 sent by Aryan: 4 kW, Rs 2,40,000', by: 'aryan', refTable: 'quotes', refId: 'q-118'),
  _line(12, ist(10, 31, 17, 10), 'stage', 'Stage: Quote sent', by: 'aryan', detail: {'from': 'survey_done', 'to': 'quote_sent'}),
  _line(13, ist(10, 31, 18, 5), 'reminder', 'Reminder from Anjali', by: 'anjali', note: 'Ask when she can decide'),
  _line(14, ist(11, 2, 10, 5), 'call', 'Call by Aryan: No answer',
      by: 'aryan', result: 'no_answer', verified: true, refTable: 'tasks', refId: 't-fu1', detail: {'try': true, 'call_id': 'c-1005', 'seconds': 0, 'source': 'arka'}),
  _line(15, ist(11, 2, 10, 50), 'call', 'Call by Aryan: No answer',
      by: 'aryan', result: 'no_answer', verified: true, refTable: 'tasks', refId: 't-fu1', detail: {'try': true, 'call_id': 'c-1050', 'seconds': 0, 'source': 'arka'}),
  _line(16, ist(11, 2, 11, 40), 'call', 'Call by Aryan: Talked',
      by: 'aryan',
      result: 'talked',
      verified: true,
      note: 'Has ours and one more. Will decide with Rajesh by Friday.',
      tags: ['comparing', 'family_decides', 'load_enhancement'],
      refTable: 'tasks',
      refId: 't-fu1',
      detail: {
        'call_id': 'c-1140',
        'seconds': 360,
        'direction': 'outgoing',
        'source': 'arka',
        'answers': {'decider': 'Ritu and Rajesh', 'decides_by': '2026-11-06', 'worry': 'How long the load enhancement takes'},
      }),
  _line(17, ist(11, 2, 11, 41), 'details', 'Details updated by Aryan', by: 'aryan', detail: {'fields': ['decider', 'decides_by', 'worry']}),
];

/// The follow-up the 11:40 call proposed and saved: Fri 6 Nov 11:00 am, 2 of 4 after the quote.
final LeadTask rituFollowUp = LeadTask(
  id: 't-fu2',
  kind: 'follow_up',
  title: 'Call Ritu Agrawal',
  dueAt: ist(11, 6, 11, 0),
  status: 'open',
  filterGroup: 'calls',
  reason: 'she decides with her husband by Friday',
  leadId: rituId,
  ownerId: 'aryan',
  createdBy: 'aryan',
  action: 'call',
  cadence: 'proposal',
  cadenceStep: 2,
  cadenceOf: 4,
);

final VisitBooking rituVisit = VisitBooking(
  id: 'v-1031',
  leadId: rituId,
  day: DateTime(2026, 10, 31),
  slot: 'morning',
  visitAt: ist(10, 31, 11, 30),
  status: 'done',
  overCap: false,
  exactTime: '11:30',
  executiveId: 'aryan',
  area: 'Sikandra',
  bookedBy: 'anjali',
);

final SurveyFacts rituSurvey = SurveyFacts(
  id: 's-1031',
  doneAt: ist(10, 31, 12, 30),
  photoCount: 6,
  eligibility: const {'names_match': true, 'own_name': true, 'no_dues': true, 'load_ok': false, 'phase_ok': true, 'domestic': true, 'no_earlier_subsidy': true},
  result: 'feasible',
  recommendedKw: 4,
  panelCount: 8,
  shadowFreeSqft: 420,
  floors: 2,
  doneBy: 'aryan',
  sanctionedKw: 3,
);

final QuoteRow rituQuote = QuoteRow(
  id: 'q-118',
  version: 1,
  status: 'sent',
  isEstimate: false,
  discount: 0,
  requirementChanged: false,
  lineId: 'rl-1',
  lineVersion: 1,
  quoteNo: 'R-118',
  systemKw: 4,
  kit: 'Waaree 540 W x 8, Solis 4 kW on-grid',
  price: 240000,
  netCost: 162000,
  sentAt: ist(10, 31, 17, 10),
  sentBy: 'aryan',
  sentHow: 'whatsapp',
  madeBy: 'aryan',
  madeAt: ist(10, 31, 17, 5),
  validUntil: DateTime(2026, 11, 15),
);

final RequirementLine rituLine = RequirementLine.fromMap({
  'id': 'rl-1',
  'lead_id': rituId,
  'version': 1,
  'name': '4 kW on-grid',
  'basis': 'measured',
  'made_how': 'visit',
  'made_by': 'aryan',
  'updated_by': 'aryan',
  'made_at': _iso(ist(10, 31, 12, 40)),
  'updated_at': _iso(ist(10, 31, 12, 40)),
  'active': true,
  'system_type': 'on_grid',
  'system_kw': 4,
  'panel_brand': 'Waaree',
  'panel_watt': '540',
  'panel_count': 8,
  'panel_in_list': true,
  'inverter_brand': 'Solis',
  'inverter_model': '4 kW',
  'inverter_in_list': true,
  'load_enhancement': true,
  'load_enhancement_kw': 4,
});

/// The lead page as the boards draw it. [access] `watch` is Anjali's watch mode.
LeadPage rituPage({String access = 'full'}) => LeadPage(
      lead: LeadRow.fromMap(rituLeadRow(access: access)),
      tasks: [rituFollowUp],
      visits: [rituVisit],
      checks: const [],
      lines: [rituLine],
      quotes: [rituQuote],
      timeline: [...rituTimeline]..sort(TimelineLine.newestFirst),
      help: const [],
      helperIds: const [],
      jobs: const [],
      surveys: [rituSurvey],
    );

/// The CRM settings with the saved WhatsApp messages and the office pin (Sanjay Place).
const CrmSettings rituSettings = CrmSettings(
  whatsapp: {
    'intro': 'Namaste {name}, this is {staff} from {company}. Here is our brochure on rooftop solar under PM Surya Ghar.',
    'bill_ask': 'Namaste {name}, please send a photo of your latest electricity bill, so we can check the load and the subsidy.',
    'documents_list':
        'Namaste {name}, for the booking please keep ready: Aadhaar, PAN, the latest electricity bill, the bank passbook or a cancelled cheque, and access to the roof.',
    'visit_confirm': 'Namaste {name}, {staff} from {company} will visit on {visit}.',
    'quote_follow_up': 'Namaste {name}, a reminder that quote {quote_no} holds until {valid_until}.',
    'nurture': 'Namaste {name}, checking in from {company}. Is now a good time to talk about solar?',
    'referral_ask': 'Namaste {name}, do you know neighbours or relatives who may want solar?',
  },
  officeLat: 27.2000,
  officeLng: 78.0064,
);

/// The proposal after the 11:40 call: the next follow-up, Fri 6 Nov 11:00 am.
final NextProposal rituProposal = NextProposal(
  type: 'call',
  at: ist(11, 6, 11, 0),
  ownerId: 'aryan',
  ownerName: 'Aryan',
  cadence: 'proposal',
  step: 2,
  of: 4,
  label: 'Follow-up 2 of 4 after the quote',
);

/// The 11:40 call, 6 minutes, from the call log.
final CallRecord rituCall = CallRecord(
  id: 'c-1140',
  phone: '9837010015',
  direction: 'outgoing',
  startedAt: ist(11, 2, 11, 40),
  seconds: 360,
  status: 'to_log',
  staffId: 'aryan',
  leadId: rituId,
  taskId: 't-fu1',
  source: 'arka',
);

/// The lead page's providers, with Ritu's story.
List<Override> rituOverrides({String access = 'full'}) => [
      leadPageProvider(rituId).overrideWith((ref) async => rituPage(access: access)),
      leadStaffProvider.overrideWith((ref) async => rituStaff),
      crmSettingsProvider.overrideWith((ref) async => rituSettings),
      callRecordProvider.overrideWith((ref, id) async => id == rituCall.id ? rituCall : null),
      leadProposalProvider.overrideWith((ref, key) async => rituProposal),
    ];
