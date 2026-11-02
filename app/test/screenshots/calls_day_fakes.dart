// Demo values for the calls-day screenshots (My Day, the calls to log, Calls on this phone, Home), on the
// boards' Friday 30 October 2026 at 9:41 am. The tasks follow the MyDayExec board, with Build 14's columns:
// what each task does (action), a cadence step, unanswered tries, Gaurav's calls covered by Aryan today, and
// a job task Anjali cannot open on Aryan's day.
import 'package:arka/modules/calls/call_tracker.dart';
import 'package:arka/modules/calls/calls_models.dart';
import 'package:arka/modules/calls/calls_repository.dart';
import 'package:arka/modules/calls/phone_calls.dart';
import 'package:arka/modules/home/home_attention.dart';
import 'package:arka/modules/my_day/my_day_models.dart';
import 'package:arka/modules/my_day/my_day_repository.dart';
import 'package:arka/modules/my_day/my_day_time.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fakes.dart';

DayTask _t(
  String id,
  String kind,
  String group,
  String title,
  DateTime due, {
  String? action,
  String? reason,
  String? lead,
  String? name,
  String? area,
  int? dots,
  String? pay,
  String? job,
  String? jobNo,
  String? customer,
  String status = 'open',
  DateTime? doneAt,
  String? outcome,
  String owner = 'aryan',
  String? coverFor,
  int? step,
  int? of,
  int tries = 0,
  bool canOpen = true,
  bool paused = false,
  String? refId,
  int sort = 0,
}) =>
    DayTask(
      id: id,
      kind: kind,
      filterGroup: group,
      title: title,
      dueAt: due,
      reason: reason,
      status: status,
      leadId: lead,
      leadName: name,
      leadArea: area,
      dots: dots,
      payWay: pay,
      jobId: job,
      jobNo: jobNo,
      customerName: customer,
      doneAt: doneAt,
      outcome: outcome,
      ownerId: owner,
      action: action,
      cadenceStep: step,
      cadenceOf: of,
      tries: tries,
      coverFor: coverFor,
      canOpen: canOpen,
      paused: paused,
      refId: refId,
      source: job != null ? 'job' : 'lead',
      sortOrder: sort,
    );

/// Aryan's Friday, as the MyDayExec board has it, with Gaurav's calls he covers today.
final List<DayTask> demoDayTasks = [
  _t('q1', 'quote', 'quotes', 'Quote for Arvind Singhal', OfficeTime.daysLater(demoNow, -1, 19, 0),
      action: 'quote', lead: 'l7', name: 'Arvind Singhal', area: 'Balkeshwar', dots: 3, pay: 'bank_loan', reason: '3 kW on-grid and 5 kW hybrid'),
  _t('v1', 'visit', 'visits', 'Site survey, Rakesh Sharma', at(10, 30),
      action: 'site_visit', lead: 'l1', name: 'Rakesh Sharma', area: 'Kamla Nagar', dots: 4, pay: 'bank_loan', reason: 'call by 10:00, tried 9:35', refId: 'b1'),
  _t('c1', 'call_before_visit', 'calls', 'Call before you leave', at(10, 0),
      action: 'call', lead: 'l1', name: 'Rakesh Sharma', area: 'Kamla Nagar', dots: 4, pay: 'bank_loan', tries: 1, refId: 'b1'),
  _t('f1', 'first_call', 'calls', 'First call, Neha Rastogi', at(10, 30),
      action: 'call', lead: 'l10', name: 'Neha Rastogi', area: 'Dayal Bagh', dots: 3, pay: 'not_decided', reason: 'from Anjali, 9:30: call to understand what she wants', step: 1, of: 6),
  _t('m1', 'collection', 'money', 'Collect the booking payment, Anil Bansal', at(11, 30),
      job: 'j1', jobNo: 'STG-2026-041', customer: 'Anil Bansal', reason: '₹54,500 booking payment'),
  _t('v2', 'visit', 'visits', 'Site survey, Mukesh Jain', at(12, 0),
      action: 'site_visit', lead: 'l11', name: 'Mukesh Jain', area: 'Dayal Bagh', dots: 3, pay: 'own_funds', reason: '5 kW · call him by 11:30', refId: 'b2'),
  _t('w1', 'whatsapp', 'calls', 'WhatsApp Amit Chaturvedi the brochure', at(12, 30),
      action: 'whatsapp', lead: 'l12', name: 'Amit Chaturvedi', area: 'Sikandra', dots: 3, pay: 'not_decided', reason: 'Anjali reached him yesterday'),
  _t('o1', 'meeting', 'visits', 'Office meeting, Nitin Garg', at(16, 0),
      action: 'office_meeting', lead: 'l13', name: 'Nitin Garg', area: 'Sikandra', dots: 2, pay: 'bank_loan', reason: '2 kW, he brings the bill'),
  _t('d1', 'document', 'other', 'Her papers for the SBI loan sanction', at(17, 30),
      job: 'j2', jobNo: 'STG-2026-038', customer: 'Shalini Bhatia'),
  _t('q2', 'quote', 'quotes', 'Quote for Meena Saxena', at(19, 0),
      action: 'quote', lead: 'l4', name: 'Meena Saxena', area: 'Dayal Bagh', dots: 4, pay: 'own_funds', reason: '5 kW on-grid'),
  _t('cb1', 'call_back', 'calls', 'Call back Anita Verma', at(18, 0),
      action: 'call', lead: 'l6', name: 'Anita Verma', area: 'Kamla Nagar', dots: 2, pay: 'not_decided', reason: 'she asked for 6:00 pm'),
  // Gaurav is on leave today: Aryan covers his calls (apply_cover)
  _t('g1', 'follow_up', 'calls', 'Follow-up, Neeraj Goyal', at(9, 30),
      action: 'call', lead: 'l8', name: 'Neeraj Goyal', area: 'Sanjay Place', dots: 3, pay: 'bank_loan', reason: 'after the quote', owner: 'gaurav', coverFor: 'gaurav', step: 2, of: 4, tries: 1),
  _t('g2', 'call_back', 'calls', 'Call back Manoj Kushwaha', at(11, 0),
      action: 'call', lead: 'l9', name: 'Manoj Kushwaha', area: 'Tajganj', dots: 3, pay: 'own_funds', reason: 'he asked for the morning', owner: 'gaurav', coverFor: 'gaurav'),
  _t('y1', 'follow_up', 'calls', 'Follow-up, Yogesh Saini', at(11, 0),
      action: 'call', lead: 'l14', name: 'Yogesh Saini', dots: 2, pay: 'own_funds', paused: true),
  _t('done1', 'follow_up', 'calls', 'Follow-up, Sunita Gupta', at(9, 0),
      action: 'call', lead: 'l3', name: 'Sunita Gupta', status: 'done', doneAt: at(9, 12), outcome: 'Connected · tomorrow\'s survey confirmed'),
  _t('done2', 'whatsapp', 'calls', 'Loan sheet, Sunita Gupta', at(9, 15),
      action: 'whatsapp', lead: 'l3', name: 'Sunita Gupta', status: 'done', doneAt: at(9, 20), outcome: 'EMI for 3 kW, sent on WhatsApp'),
];

final MyDayData demoDayAryan = MyDayData(
  tasks: demoDayTasks,
  jobs: const {
    'j1': JobFacts(id: 'j1', jobNo: 'STG-2026-041', customerName: 'Anil Bansal', area: 'Dayal Bagh', stageLabel: '1 Booking'),
    'j2': JobFacts(id: 'j2', jobNo: 'STG-2026-038', customerName: 'Shalini Bhatia', area: 'Sikandra', stageLabel: '4 Payment'),
  },
  trying: {
    'l14': HelpAsk(
      id: 'h2',
      leadId: 'l14',
      fromStaff: 'aryan',
      toStaff: 'anjali',
      message: 'Check if he is still interested',
      createdAt: OfficeTime.daysLater(demoNow, -1, 15, 15),
    ),
  },
  names: const {'aryan': 'Aryan', 'anjali': 'Anjali', 'shravan': 'Shravan', 'gaurav': 'Gaurav', 'akansha': 'Akansha'},
);

/// Aryan's day as Anjali sees it (tasks.watch): his lead tasks, and a job task she cannot open as one line.
final MyDayData demoDayWatched = MyDayData(
  tasks: [
    ...demoDayTasks.where((t) => t.coverFor == null && !t.isJob && !t.paused),
    _t('js1', 'job_step', 'other', 'Register on PM Surya Ghar: STG-2026-041, Anil Bansal', at(12, 0),
        job: 'j1', jobNo: 'STG-2026-041', customer: 'Anil Bansal', canOpen: false),
  ],
  names: demoDayAryan.names,
);

/// Anjali's Friday, as the MyDay board has it: a help request from Aryan first, a late call, today's calls.
final MyDayData demoDayAnjali = MyDayData(
  tasks: [
    _t('h1t', 'help_request', 'calls', 'Help request from Aryan: Sandeep Yadav', at(9, 26),
        lead: 'l16', name: 'Sandeep Yadav', area: 'Shahganj', dots: 3, pay: 'bank_loan', owner: 'anjali', refId: 'h1', reason: 'no answer since Wednesday, 5 tries'),
    _t('a1', 'first_call', 'calls', 'First call, Vikas Jain', OfficeTime.daysLater(demoNow, -1, 17, 30),
        action: 'call', lead: 'l17', name: 'Vikas Jain', dots: 1, pay: 'not_asked', owner: 'anjali', step: 4, of: 6, tries: 3),
    _t('a2', 'first_call', 'calls', 'First call, Komal Sinha', at(9, 44),
        action: 'call', lead: 'l2', name: 'Komal Sinha', area: 'Dayal Bagh', dots: 1, pay: 'not_asked', owner: 'anjali', reason: 'came in 3 min ago', step: 1, of: 6),
    _t('a3', 'follow_up', 'calls', 'Follow-up, Ramesh Bhardwaj', at(12, 0),
        action: 'call', lead: 'l18', name: 'Ramesh Bhardwaj', dots: 3, pay: 'not_decided', owner: 'anjali', reason: 'day 7 after the quote', step: 3, of: 4),
    _t('a4', 'call_back', 'calls', 'Call back Anita Verma', at(18, 0),
        action: 'call', lead: 'l6', name: 'Anita Verma', dots: 2, pay: 'not_decided', owner: 'anjali', reason: 'she asked for 6:00 pm'),
    _t('a5', 'assign_visit', 'visits', 'Assign the visit: Sanjay Mittal', at(19, 0),
        action: 'site_visit', lead: 'l5', name: 'Sanjay Mittal', area: 'Shahganj', dots: 3, pay: 'own_funds', owner: 'anjali', reason: 'he wants Sat 11:00 am'),
  ],
  help: {
    'h1': HelpAsk(
      id: 'h1',
      leadId: 'l16',
      fromStaff: 'aryan',
      toStaff: 'anjali',
      message: 'On Tuesday\'s call he liked the quote and said he would call back after his brother sees it.',
      asks: const ['try_office_number', 'remind_take_call'],
      createdAt: at(9, 26),
    ),
  },
  names: demoDayAryan.names,
);

/// Aryan's conversations waiting for their outcome (my_calls_to_log), newest first.
final List<CallToLog> demoCallsToLog = [
  CallToLog(callId: 'call1', leadId: 'l15', leadName: 'Rajiv Kulshrestha', phone: '9837011223', startedAt: at(9, 36), seconds: 110),
  CallToLog(callId: 'call2', leadId: 'l16', leadName: 'Sandeep Yadav', phone: '9837044556', direction: CallDirection.incoming, startedAt: at(9, 2), seconds: 124, calls: 2),
];

/// Calls on this phone for the setup page: the call log allowed, notifications not yet, two SIMs.
final PhoneCallsStatus demoPhoneStatus = PhoneCallsStatus(
  hasCalls: true,
  calls: Access.allowed,
  notifications: Access.notYet,
  battery: Access.notYet,
  sims: const [SimCard(id: 'sim-jio', label: 'Jio'), SimCard(id: 'sim-airtel', label: 'Airtel')],
  officeSim: 'sim-jio',
  lastScan: at(9, 38),
  lastMatched: 2,
);

/// Needs attention for Shravan: the rows needs_attention gives on the boards' Friday.
final List<AttentionRow> demoAttention = [
  AttentionRow(kind: 'first_call_late', leadId: 'l2', leadName: 'Komal Sinha', ownerName: 'Anjali', dueAt: at(9, 16), lateMinutes: 25),
  AttentionRow(kind: 'first_call_late', leadId: 'l17', leadName: 'Vikas Jain', ownerName: 'Anjali', dueAt: at(7, 41), lateMinutes: 120),
  AttentionRow(kind: 'outcome_missing', leadId: 'l15', leadName: 'Rajiv Kulshrestha', ownerName: 'Aryan', callId: 'call1', lateMinutes: 35),
  AttentionRow(kind: 'quote_late', leadId: 'l7', leadName: 'Arvind Singhal', ownerName: 'Aryan', lateMinutes: 880),
  const AttentionRow(kind: 'unlogged_calls', ownerName: 'Gaurav', detail: {'count': 3}),
];

/// A tracker that can dial (as on the Android phone), so the call buttons show; it never dials.
class DialingTracker extends CallTracker {
  @override
  bool get canDial => true;

  @override
  Future<bool> dial({required String phone, required String leadId, String? taskId}) async => true;
}

/// The overrides the calls-day screens need after demoOverrides(): the calls to log, the leads' numbers, a
/// tracker that can dial, the person rights and Needs attention.
List<Override> callsDayOverrides({
  List<CallToLog>? calls,
  bool canDial = true,
  Set<String> personRights = const {},
  List<AttentionRow>? attention,
  PhoneCallsStatus? phone,
}) =>
    [
      callsToLogProvider.overrideWith((ref) async => calls ?? demoCallsToLog),
      leadPhonesProvider.overrideWith((ref) async => [
            for (final (i, t) in [...demoDayTasks, ...demoDayAnjali.tasks].indexed)
              if (t.leadId != null) LeadPhone(phone: '98370${10000 + i}', name: t.leadName ?? '', leadId: t.leadId),
          ]),
      if (canDial) callTrackerProvider.overrideWithValue(DialingTracker()),
      myPersonRightsProvider.overrideWith((ref) async => personRights),
      homeAttentionProvider.overrideWith((ref) async => attention ?? demoAttention),
      phoneCallsStatusProvider.overrideWith((ref, staffId) async => phone ?? demoPhoneStatus),
    ];
