// The Leads queues' demo values, with the names and numbers of the boards LeadQueue (Anjali, Friday 30
// October 10:05 am), LeadQueueExec (Aryan, Wednesday 28 October 11:50 am), AddLead (a known number) and
// Pipeline (the Windows table). Everything else a screen reads comes from fakes.dart.
import 'package:arka/app/shell.dart';
import 'package:arka/core/clock.dart';
import 'package:arka/modules/attendance/attendance_models.dart';
import 'package:arka/modules/attendance/attendance_repository.dart';
import 'package:arka/modules/leads/leads_queue_models.dart';
import 'package:arka/modules/leads/leads_queue_repository.dart';
import 'package:arka/modules/people/people_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fakes.dart';

/// An office time in 2026 as the instant it is (India time, 5 h 30 min ahead of UTC).
DateTime ist(int month, int day, int hour, int minute) => DateTime.utc(2026, month, day, hour, minute).subtract(const Duration(hours: 5, minutes: 30));

const Staff demoAnjali = Staff(id: 'anjali', name: 'Anjali', tracked: true);

/// The telecaller's rights after Build 14: New leads (a role right) and, as a person, the two watch switches.
const Set<String> demoTelecallerRights = {'leads.new', 'leads.assign', 'customers.edit', 'quotes.make', 'attendance.view_all'};
const Set<String> demoTelecallerWatchRights = {...demoTelecallerRights, 'leads.watch', 'tasks.watch'};
const Set<String> demoOwnerQueueRights = {...demoOwnerRights, 'leads.watch'};

/// The team as the Leads screens read it: names and the rights that matter.
const List<QueueStaff> demoQueueStaff = [
  QueueStaff(id: 'shravan', name: 'Shravan', rights: {'leads.all', 'leads.assign'}),
  QueueStaff(id: 'anjali', name: 'Anjali', rights: {'leads.new', 'leads.assign'}),
  QueueStaff(id: 'aryan', name: 'Aryan', rights: {'leads.assigned'}),
  QueueStaff(id: 'gaurav', name: 'Gaurav', rights: {'leads.assigned'}),
  QueueStaff(id: 'akansha', name: 'Akansha', rights: {'jobs.all'}),
  QueueStaff(id: 'pankaj', name: 'Pankaj'),
  QueueStaff(id: 'saurav', name: 'Saurav', rights: {'site_checks.do'}),
];

const _names = {'shravan': 'Shravan', 'anjali': 'Anjali', 'aryan': 'Aryan', 'gaurav': 'Gaurav'};

int _n = 0;

QueueLead demoLead(
  String name, {
  String stage = 'contacted',
  String status = 'open',
  String? kind,
  String? action,
  DateTime? next,
  int score = 0,
  String access = 'full',
  String? owner,
  String telecaller = 'anjali',
  String? nextOwner,
  String? title,
  String? reason,
  int tries = 0,
  String? visitStatus,
  DateTime? visitAt,
  String? area,
  String source = 'call',
  String payWay = 'not_asked',
  double? bill,
  double? kw,
  String? quoteNo,
  DateTime? quoteValidUntil,
  DateTime? reviveOn,
  DateTime? created,
  String? temperature,
  bool helpOpen = false,
  String? rating,
  bool rated = true,
  bool quoteFirst = false,
}) {
  _n++;
  return QueueLead(
    id: 'q$_n-${name.toLowerCase().replaceAll(' ', '-')}',
    name: name,
    phones: ['98370${(10000 + _n).toString()}'],
    stage: stage,
    stageLabel: null,
    status: status,
    nextKind: kind,
    nextAction: action ?? (kind == null ? null : 'call'),
    nextAt: next,
    score: score,
    access: access,
    ownerId: owner,
    ownerName: owner == null ? null : _names[owner],
    telecallerId: telecaller,
    telecallerName: _names[telecaller],
    nextOwnerId: nextOwner ?? owner ?? telecaller,
    nextTitle: title,
    nextReason: reason,
    nextTries: tries,
    visitId: visitStatus == null ? null : 'v$_n',
    visitStatus: visitStatus,
    visitAt: visitAt,
    area: area,
    source: source,
    payWay: payWay,
    monthlyBill: bill,
    suggestedKw: kw,
    quoteNo: quoteNo,
    quoteValidUntil: quoteValidUntil,
    reviveOn: reviveOn,
    createdAt: created ?? ist(10, 20, 11, 0),
    temperature: temperature,
    helpOpen: helpOpen,
    hasRating: rated,
    rating: rating,
    // Build 16 (E1): the visit's own answer, from the stage unless the quote went first
    visitState: quoteFirst
        ? 'not_booked'
        : switch (stage) { 'survey_booked' => 'booked', 'survey_done' || 'quote_sent' || 'won' => 'done', _ => 'not_booked' },
    quoteBeforeVisit: quoteFirst,
  );
}

// ------------------------------------------------------------------ LeadQueue: Anjali, Friday 30 October, 10:05 am

final DateTime demoQueueNow = ist(10, 30, 10, 5);

/// Anjali's 31 open leads and 6 in Nurture: Due now 5, New 3, Follow-ups 9, Visits 2, All 31.
final List<QueueLead> demoAnjaliLeads = [
  // Due now
  demoLead('Vikas Jain', stage: 'new', kind: 'first_call', title: 'First call: Vikas Jain', next: ist(10, 30, 9, 0), tries: 4, score: 1, area: 'Sikandra', source: 'justdial', created: ist(10, 29, 18, 40)),
  demoLead('Komal Sinha', stage: 'new', kind: 'first_call', title: 'First call: Komal Sinha', next: ist(10, 30, 10, 8), score: 1, area: 'Dayal Bagh', source: 'meta_form', created: ist(10, 30, 10, 3)),
  demoLead('Neha Rastogi', rating: 'warm', kind: 'call_back', title: 'Call back: Neha Rastogi', next: ist(10, 30, 10, 30), score: 3, area: 'Kamla Nagar', source: 'website', payWay: 'not_decided'),
  demoLead('Sanjay Mittal', rating: 'hot', stage: 'survey_booked', kind: 'assign_visit', action: 'site_visit', title: 'Assign the visit: Sanjay Mittal', reason: 'wants Sat 11:00', next: ist(10, 30, 19, 0), score: 3, area: 'Sikandra', source: 'meta_form', payWay: 'own_funds', visitStatus: 'pencilled', visitAt: ist(10, 31, 11, 0)),
  demoLead('Sandeep Yadav', rating: 'cold', stage: 'quote_sent', kind: 'help_request', action: 'other', title: 'Help request from Aryan: Sandeep Yadav', reason: 'try the office number', next: ist(10, 30, 9, 56), owner: 'aryan', nextOwner: 'anjali', score: 3, area: 'Shahganj', source: 'meta_form', payWay: 'bank_loan', helpOpen: true),
  // later today
  demoLead('Anita Verma', rating: 'warm', kind: 'call_back', title: 'Call back: Anita Verma', reason: 'she asked for the evening', next: ist(10, 30, 18, 0), score: 2, area: 'Khandari', source: 'ivr', payWay: 'not_decided'),
  demoLead('Deepak Verma', kind: 'whatsapp', action: 'whatsapp', title: 'WhatsApp: the brochure, then call 4 of 6', next: ist(10, 30, 14, 0), score: 1, area: 'Shahganj', source: 'ivr'),
  // the rest of the 31, a week or more away
  demoLead('Pooja Bansal', stage: 'new', kind: 'follow_up', title: 'Call 3 of 6: Pooja Bansal', next: ist(11, 6, 11, 0), score: 1, area: 'Rambagh', source: 'website'),
  for (final (name, area, day) in [
    ('Harish Pal', 'Tajganj', 6),
    ('Kavita Rawat', 'Kamla Nagar', 7),
    ('Mohit Arora', 'Balkeshwar', 9),
    ('Rekha Sharma', 'Sikandra', 10),
    ('Vinod Kumar', 'Dayal Bagh', 11),
    ('Asha Gupta', 'Shahganj', 12),
  ])
    demoLead(name, rating: 'warm', kind: 'follow_up', title: 'Follow-up 2 of 3: $name', next: ist(11, day, 11, 0), score: 2, area: area, source: 'ivr', payWay: 'not_decided'),
  demoLead('Yogesh Saini', rating: 'hot', stage: 'survey_booked', kind: 'visit', action: 'site_visit', title: 'Visit: Yogesh Saini, Avas Vikas', next: ist(11, 7, 12, 0), score: 3, area: 'Avas Vikas', owner: 'gaurav', payWay: 'bank_loan', visitStatus: 'confirmed', visitAt: ist(11, 7, 12, 0)),
  for (final (name, area, day, rating) in [
    ('Ramesh Bhardwaj', 'Shahganj', 6, 'warm'),
    ('Kamlesh Tomar', 'Shahganj', 7, 'cold'),
    ('Deepa Chauhan', 'Kalindi Vihar', 9, 'warm'),
    ('Suresh Tyagi', 'Kamla Nagar', 9, 'warm'),
    ('Manju Devi', 'Lohamandi', 10, 'cold'),
    ('Alok Mishra', 'Sikandra', 11, 'warm'),
    ('Nisha Jain', 'Dayal Bagh', 12, 'warm'),
    ('Pradeep Singh', 'Tajganj', 13, 'cold'),
  ])
    demoLead(name, rating: rating, stage: 'quote_sent', kind: 'quote', action: 'quote', title: 'Re-quote: $name', next: ist(11, day, 19, 0), score: 2, area: area, payWay: 'own_funds', quoteNo: 'R-1$day', quoteValidUntil: DateTime(2026, 11, day)),
  for (final (name, area, day, rating) in [
    ('Shree Balaji Traders', 'Lohamandi', 6, 'warm'),
    ('Arvind Singhal', 'Balkeshwar', 9, 'hot'),
    ('Meena Saxena', 'Dayal Bagh', 10, 'hot'),
    ('Sushil Goel', 'Kamla Nagar', 11, 'warm'),
    ('Geeta Devi', 'Sikandra', 12, 'hot'),
    ('Anil Bansal', 'Shahganj', 13, 'hot'),
    ('Rohit Chahar', 'Tajganj', 16, 'hot'),
    ('Lata Kushwaha', 'Rambagh', 17, 'warm'),
  ])
    demoLead(name, rating: rating, stage: 'survey_done', kind: 'other', action: 'other', title: 'Send the documents list: $name', next: ist(11, day, 12, 0), score: 3, area: area, payWay: 'bank_loan'),
  // Nurture
  for (final (name, day) in [('Ravi Tiwari', 10), ('Sunil Yadav', 12), ('Pankhuri Jain', 15), ('Om Prakash', 18), ('Kiran Bala', 20), ('Shalini Gupta', 25)])
    demoLead(name, rating: 'cold', status: 'later', kind: 'call_back', title: 'Call back: $name', next: ist(11, day, 11, 0), score: 1, reviveOn: DateTime(2026, 11, day)),
];

/// The same with Team: Anjali reads the sales team's leads (leads.watch).
final List<QueueLead> demoTeamLeads = [
  demoLead('Ritu Agrawal', rating: 'hot', stage: 'quote_sent', kind: 'follow_up', title: 'Follow-up 2 of 4 after the quote: Ritu Agrawal', reason: 'decides by Friday', next: ist(10, 30, 11, 0), access: 'watch', owner: 'aryan', score: 4, payWay: 'own_funds'),
  demoLead('Sunita Gupta', rating: 'warm', stage: 'survey_done', kind: 'quote', action: 'quote', title: 'Make the quote: Sunita Gupta', reason: '3 kW, SBI loan', next: ist(10, 30, 9, 45), access: 'watch', owner: 'aryan', score: 5, payWay: 'bank_loan'),
  demoLead('Rakesh Sharma', rating: 'hot', stage: 'survey_booked', kind: 'visit', action: 'site_visit', title: 'Visit: Rakesh Sharma, Kamla Nagar', next: ist(10, 30, 14, 0), access: 'watch', owner: 'aryan', score: 4, area: 'Kamla Nagar', payWay: 'bank_loan', visitStatus: 'confirmed', visitAt: ist(10, 30, 14, 0)),
  demoLead('Kamlesh Tomar', rating: 'cold', stage: 'quote_sent', kind: 'follow_up', title: 'Follow-up 3 of 4 after the quote: Kamlesh Tomar', reason: 'no answer since Tue', tries: 6, next: ist(10, 30, 9, 30), access: 'watch', owner: 'gaurav', score: 2, payWay: 'own_funds'),
  demoLead('Shree Balaji Traders', rating: 'warm', stage: 'quote_sent', kind: 'follow_up', title: 'Follow-up 1 of 4 after the quote: Shree Balaji Traders', reason: 'wants more instalments', next: ist(10, 30, 15, 0), access: 'watch', owner: 'gaurav', score: 3, payWay: 'own_funds'),
];

// ------------------------------------------------------------------ LeadQueueExec: Aryan, Wednesday 28 October, 11:50 am

final DateTime demoExecNow = ist(10, 28, 11, 50);

/// Aryan's 12 open leads and 2 in Nurture: Due now 3, Visits 2, Follow-ups 5, Quotes to make 1, All 12.
final List<QueueLead> demoAryanLeads = [
  demoLead('Sunita Gupta', rating: 'warm', stage: 'survey_done', kind: 'quote', action: 'quote', title: 'Make the quote: Sunita Gupta', reason: '3 kW, SBI loan', next: ist(10, 28, 10, 45), owner: 'aryan', score: 5, payWay: 'bank_loan', area: 'Kamla Nagar'),
  demoLead('Rakesh Sharma', rating: 'hot', stage: 'survey_booked', kind: 'call_before_visit', title: 'Call before you leave: Rakesh Sharma', next: ist(10, 28, 12, 0), owner: 'aryan', score: 4, payWay: 'bank_loan', area: 'Kamla Nagar', visitStatus: 'confirmed', visitAt: ist(10, 28, 12, 30)),
  demoLead('Neeraj Goyal', rating: 'warm', stage: 'quote_sent', kind: 'follow_up', title: 'Follow-up 1 of 4 after the quote: Neeraj Goyal', next: ist(10, 28, 12, 30), owner: 'aryan', score: 3, payWay: 'own_funds', area: 'Avas Vikas'),
  demoLead('Ritu Agrawal', rating: 'hot', stage: 'quote_sent', kind: 'follow_up', title: 'Follow-up 2 of 4: Ritu Agrawal', reason: 'decides by Friday', next: ist(10, 30, 11, 0), owner: 'aryan', score: 4, payWay: 'own_funds', area: 'Sikandra'),
  demoLead('Manoj Kushwaha', rating: 'warm', stage: 'survey_booked', kind: 'visit', action: 'site_visit', title: 'Visit: Manoj Kushwaha, Kamla Nagar', next: ist(10, 31, 10, 30), owner: 'aryan', score: 3, payWay: 'not_decided', area: 'Kamla Nagar', visitStatus: 'confirmed', visitAt: ist(10, 31, 10, 30)),
  for (final (name, day) in [('Harish Pal', 5), ('Kavita Rawat', 6), ('Mohit Arora', 9)])
    demoLead(name, rating: 'warm', stage: 'quote_sent', kind: 'follow_up', title: 'Follow-up 3 of 4 after the quote: $name', next: ist(11, day, 11, 0), owner: 'aryan', score: 3, payWay: 'own_funds'),
  for (final (name, day, rating) in [('Geeta Devi', 5, 'hot'), ('Anil Bansal', 6, 'hot'), ('Sushil Goel', 9, 'warm'), ('Lata Kushwaha', 10, 'warm')])
    demoLead(name, rating: rating, stage: 'quote_sent', kind: 'other', action: 'other', title: 'Loan papers to the bank: $name', next: ist(11, day, 12, 0), owner: 'aryan', score: 3, payWay: 'bank_loan'),
  for (final (name, day) in [('Ravi Tiwari', 10), ('Sunil Yadav', 20)])
    demoLead(name, rating: 'cold', status: 'later', kind: 'call_back', title: 'Call back: $name', next: ist(11, day, 11, 0), owner: 'aryan', score: 1, reviveOn: DateTime(2026, 11, day)),
];

/// One conversation waiting for its outcome: Ritu Agrawal, 6 min at 11:40 am.
final List<CallToLog> demoCallsToLog = [
  CallToLog(callId: 'c1', leadId: 'l-ritu', leadName: 'Ritu Agrawal', phone: '9837010015', direction: 'outgoing', startedAt: ist(10, 28, 11, 40), seconds: 362),
];

// ------------------------------------------------------------------ AddLead: a known number

final DateTime demoAddNow = ist(10, 30, 12, 20);

const String demoKnownNumber = '9837010015';

final List<PhoneMatch> demoKnownMatches = [
  PhoneMatch(
    leadId: 'l-ritu',
    name: 'Ritu Agrawal',
    area: 'Sikandra',
    stage: 'quote_sent',
    status: 'open',
    ownerId: 'aryan',
    ownerName: 'Aryan',
    telecallerName: 'Anjali',
    canOpen: true,
    lastActivityAt: ist(10, 30, 11, 40),
  ),
];

// ------------------------------------------------------------------ Pipeline: Shravan on Windows, Friday 30 October, 10:05 am

/// The open leads of the Pipeline board, every stage, with their owners.
final List<QueueLead> demoPipelineLeads = [
  demoLead('Vikas Jain', stage: 'new', kind: 'follow_up', title: 'Call 4 of 6: Vikas Jain', next: ist(10, 29, 10, 0), score: 1, area: 'Sikandra', bill: 1900, source: 'justdial'),
  demoLead('Komal Sinha', stage: 'new', kind: 'first_call', title: 'First call: Komal Sinha', next: ist(10, 30, 10, 10), score: 1, area: 'Dayal Bagh', source: 'meta_form', created: ist(10, 30, 10, 2)),
  demoLead('Sandeep Yadav', rating: 'cold', stage: 'quote_sent', kind: 'help_request', action: 'other', title: 'Help request from Aryan: Sandeep Yadav', reason: 'try from the office number', next: ist(10, 30, 9, 56), owner: 'aryan', nextOwner: 'anjali', score: 3, area: 'Shahganj', kw: 3, source: 'meta_form', payWay: 'bank_loan', quoteNo: 'R-112', quoteValidUntil: DateTime(2026, 11, 8), helpOpen: true),
  demoLead('Neha Rastogi', rating: 'warm', kind: 'understand_call', title: 'First call by Aryan, from Anjali\'s task: Neha Rastogi', next: ist(10, 30, 10, 30), owner: 'aryan', score: 3, area: 'Kamla Nagar', source: 'website', payWay: 'not_decided'),
  demoLead('Ramesh Bhardwaj', rating: 'warm', quoteFirst: true, stage: 'quote_sent', kind: 'follow_up', title: 'Follow-up 3 of 4 after the quote: Ramesh Bhardwaj', next: ist(10, 30, 12, 0), owner: 'anjali', score: 3, area: 'Shahganj', kw: 3, source: 'meta_form', payWay: 'not_decided', quoteNo: 'R-109', quoteValidUntil: DateTime(2026, 11, 1)),
  demoLead('Rakesh Sharma', rating: 'hot', stage: 'survey_booked', kind: 'visit', action: 'site_visit', title: 'Visit with Aryan, moved at his request: Rakesh Sharma', next: ist(10, 30, 14, 0), owner: 'aryan', score: 4, area: 'Kamla Nagar', kw: 3, source: 'ivr', payWay: 'bank_loan', visitStatus: 'confirmed', visitAt: ist(10, 30, 14, 0)),
  demoLead('Shree Balaji Traders', rating: 'warm', stage: 'quote_sent', kind: 'follow_up', title: 'Follow-up 1 of 4 after the quote: Shree Balaji Traders', reason: 'wants more instalments', next: ist(10, 30, 15, 0), owner: 'gaurav', score: 3, area: 'Lohamandi', kw: 10, source: 'indiamart', payWay: 'own_funds', quoteNo: 'R-116', quoteValidUntil: DateTime(2026, 11, 14)),
  demoLead('Anita Verma', rating: 'warm', kind: 'call_back', title: 'Call back: Anita Verma', reason: 'she asked for the evening', next: ist(10, 30, 18, 0), score: 2, area: 'Khandari', bill: 2600, source: 'ivr', payWay: 'not_decided'),
  demoLead('Kamlesh Tomar', rating: 'cold', stage: 'quote_sent', kind: 'follow_up', title: 'Follow-up 3 of 4 after the quote: Kamlesh Tomar', reason: 'no answer since Tue', tries: 6, next: ist(10, 30, 11, 0), owner: 'gaurav', score: 2, area: 'Shahganj', kw: 3, source: 'meta_form', payWay: 'own_funds', quoteNo: 'R-111', quoteValidUntil: DateTime(2026, 11, 2)),
  demoLead('Sanjay Mittal', rating: 'hot', stage: 'survey_booked', kind: 'assign_visit', action: 'site_visit', title: 'Assign the visit: Sanjay Mittal', reason: 'wants Sat 11:00', next: ist(10, 30, 19, 0), score: 3, area: 'Sikandra', source: 'meta_form', payWay: 'own_funds', visitStatus: 'pencilled', visitAt: ist(10, 31, 11, 0)),
  demoLead('Sunita Gupta', rating: 'warm', stage: 'survey_booked', kind: 'visit', action: 'site_visit', title: 'Visit: Sunita Gupta, Kamla Nagar', next: ist(10, 31, 10, 30), owner: 'aryan', score: 5, area: 'Kamla Nagar', source: 'meta_form', payWay: 'bank_loan', visitStatus: 'confirmed', visitAt: ist(10, 31, 10, 30), temperature: 'hot'),
  demoLead('Neeraj Goyal', rating: 'warm', stage: 'survey_booked', kind: 'visit', action: 'site_visit', title: 'Visit: Neeraj Goyal, Avas Vikas', next: ist(10, 31, 12, 0), owner: 'aryan', score: 3, area: 'Avas Vikas', kw: 4, source: 'referral', payWay: 'bank_loan', visitStatus: 'confirmed', visitAt: ist(10, 31, 12, 0)),
  demoLead('Meena Saxena', rating: 'hot', stage: 'survey_done', kind: 'quote', action: 'quote', title: 'Make the quote: Meena Saxena', reason: '5 kW fits the roof', next: ist(10, 30, 19, 0), owner: 'gaurav', score: 4, area: 'Dayal Bagh', kw: 5, source: 'website', payWay: 'own_funds'),
  demoLead('Deepa Chauhan', rating: 'cold', status: 'later', stage: 'quote_sent', kind: 'call_back', title: 'Call back after Diwali: Deepa Chauhan', next: ist(11, 10, 11, 0), score: 2, area: 'Kalindi Vihar', kw: 2, source: 'meta_form', payWay: 'own_funds', quoteNo: 'R-104', reviveOn: DateTime(2026, 11, 10)),
];

// ------------------------------------------------------------------ Needs attention

final List<AttentionItem> demoAttention = [
  AttentionItem(kind: 'first_call_late', leadId: 'l-vikas', leadName: 'Vikas Jain', ownerId: 'anjali', ownerName: 'Anjali', dueAt: ist(10, 30, 9, 0), lateMinutes: 65),
  AttentionItem(kind: 'attempt_overdue', leadId: 'l-kamlesh', leadName: 'Kamlesh Tomar', ownerId: 'gaurav', ownerName: 'Gaurav', dueAt: ist(10, 29, 16, 0), lateMinutes: 1145),
  // Build 19: 2 working days late, on the watcher's list Late with the team; Build 20: a cover call is on it
  AttentionItem(kind: 'attempt_overdue', leadId: 'l-geeta', leadName: 'Geeta Devi Sharma', ownerId: 'aryan', ownerName: 'Aryan', dueAt: ist(10, 27, 11, 0), lateMinutes: 3 * 24 * 60, detail: const {'take_back': true, 'covered': true}),
  // Build 20 (section 25): a visit the customer says did not happen, and a concern still open after 2 working days
  AttentionItem(kind: 'visit_disputed', leadId: 'l-neeraj', leadName: 'Neeraj Goyal', ownerId: 'aryan', ownerName: 'Aryan', dueAt: ist(10, 29, 12, 40), lateMinutes: 21 * 60, detail: const {'feedback_id': 'f-neeraj'}),
  AttentionItem(kind: 'concern_open', leadId: 'l-shree', leadName: 'Shree Balaji Traders', ownerId: 'gaurav', ownerName: 'Gaurav', dueAt: ist(10, 27, 15, 10), lateMinutes: 3 * 24 * 60, detail: const {'feedback_id': 'f-shree', 'concern': 'price'}),
  AttentionItem(kind: 'attempt_overdue', leadId: 'l-sunita', leadName: 'Sunita Gupta', ownerId: 'aryan', ownerName: 'Aryan', dueAt: ist(10, 30, 7, 50), lateMinutes: 135),
  AttentionItem(kind: 'outcome_missing', leadId: 'l-ritu', leadName: 'Ritu Agrawal', callId: 'c1', ownerId: 'aryan', ownerName: 'Aryan', dueAt: ist(10, 30, 9, 20), lateMinutes: 45),
  AttentionItem(kind: 'survey_unassigned', leadId: 'l-sanjay', leadName: 'Sanjay Mittal', ownerId: 'anjali', ownerName: 'Anjali', dueAt: ist(10, 29, 19, 0), lateMinutes: 905),
  AttentionItem(kind: 'quote_late', leadId: 'l-meena', leadName: 'Meena Saxena', ownerId: 'gaurav', ownerName: 'Gaurav', dueAt: ist(10, 29, 19, 0), lateMinutes: 905),
  const AttentionItem(kind: 'unlogged_calls', ownerId: 'aryan', ownerName: 'Aryan', detail: {'count': 2}),
];

// ------------------------------------------------------------------ the overrides

/// What the Leads screens and the shell read, replaced by demo values. Built here rather than on
/// demoOverrides() so that the clock can be each board's.
List<Override> queueOverrides({
  required Staff me,
  required Set<String> rights,
  required DateTime now,
  List<QueueLead> leads = const [],
  List<CallToLog> calls = const [],
  List<AttentionItem> attention = const [],
  Map<String, List<PhoneMatch>> matches = const {},
}) =>
    [
      clockProvider.overrideWithValue(() => now),
      meProvider.overrideWith((ref) async => me),
      myRightsProvider.overrideWith((ref) async => rights),
      myPersonProvider.overrideWith((ref) async => demoPeople.where((p) => p.id == me.id).firstOrNull),
      staffPhotosProvider.overrideWith((ref) async => StaffPhotos.none),
      attentionCountProvider.overrideWithValue(attention.length),
      queueRightsProvider.overrideWith((ref) async => QueueRights(rights)),
      queueLeadsProvider.overrideWith((ref) async => leads),
      queueStaffProvider.overrideWith((ref) async => demoQueueStaff),
      callsToLogProvider.overrideWith((ref) async => calls),
      needsAttentionProvider.overrideWith((ref) async => attention),
      for (final e in matches.entries) phoneMatchesProvider(e.key).overrideWith((ref) async => e.value),
    ];
