import 'package:arka/core/data/offline.dart';
import 'package:arka/modules/home/home_attention.dart';
import 'package:arka/modules/home/home_feed.dart';
import 'package:arka/modules/location/live_models.dart';
import 'package:arka/modules/location/location_repository.dart';
import 'package:arka/modules/my_day/my_day_models.dart';
import 'package:arka/modules/my_day/my_day_repository.dart';
import 'package:arka/modules/updates/update_check.dart';
import 'package:arka/modules/updates/update_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fakes.dart';

// Build 15, app-day: the day of 30 Oct 2026 at 9:41 am (demoNow) as the CEO, the Founder and Pankaj see it.
// The Today feed (note 44), Needs attention with both sides (note 43), Pankaj's My Day with the new task
// kinds and a Done waiting on the phone (notes 41, 42, 47), the location trail (note 46) and a new build
// offered (note 48). Names and numbers are samples.

DateTime _ago(int minutes) => demoNow.subtract(Duration(minutes: minutes));

/// The CEO's rights (the owner role) and the Founder's (View everything, read only).
const Set<String> dayCeoRights = {
  'leads.all', 'leads.assign', 'discount.unlimited', 'customers.edit', 'jobs.all', 'jobs.cancel', 'money.all', 'money.refund',
  'people.manage', 'settings.edit', 'attendance.view_all', 'attendance.approve', 'jobs.reopen', 'tasks.give',
};
const Set<String> dayFounderRights = {'view.all', 'attendance.view_all', 'attendance.approve'};

final List<FeedLine> dayFeed = [
  FeedLine(at: _ago(3), kind: 'lead_new', title: 'New lead: Komal Sinha, Dayal Bagh', staffId: 'anjali', staffName: 'Anjali', leadId: 'l2',
      line: 'Website enquiry, given to Anjali'),
  FeedLine(at: _ago(11), kind: 'step_done', title: 'Agreement stamped at Torrent: STG-2026-051, Anil Bansal', staffId: 'pankaj', staffName: 'Pankaj',
      jobId: 'anil'),
  FeedLine(at: _ago(24), kind: 'payment_collected', title: 'Rs 54,500 by cheque: STG-2026-041, Anil Bansal', staffId: 'aryan', staffName: 'Aryan',
      jobId: 'anil', line: 'Clearing, at the office'),
  FeedLine(at: _ago(37), kind: 'visit_booked', title: 'Visit booked: Sanjay Mittal, Sat 11:00 am', staffId: 'anjali', staffName: 'Anjali', leadId: 'l5',
      line: 'With Aryan'),
  FeedLine(at: _ago(52), kind: 'issue_raised', title: 'Bank query, co-applicant needed: STG-2026-050, Shalini Bhatia', staffId: 'aryan', staffName: 'Aryan',
      jobId: 'shalini', line: 'The branch wants the son added as co-applicant'),
  FeedLine(at: _ago(68), kind: 'quote_sent', title: 'Quote Q-0005 B sent: Sunita Gupta, 3 kW on-grid', staffId: 'aryan', staffName: 'Aryan', leadId: 'l3'),
];

final List<AttentionRow> dayLeadAttention = [
  AttentionRow(kind: 'first_call_late', leadId: 'l2', leadName: 'Komal Sinha', ownerId: 'anjali', ownerName: 'Anjali', dueAt: _ago(40), lateMinutes: 40),
  AttentionRow(kind: 'quote_late', leadId: 'l3', leadName: 'Sunita Gupta', ownerId: 'aryan', ownerName: 'Aryan', dueAt: _ago(14 * 60), lateMinutes: 14 * 60,
      detail: '3 kW on-grid with the loan'),
  AttentionRow(kind: 'attempt_overdue', leadId: 'l6', leadName: 'Anita Verma', ownerId: 'gaurav', ownerName: 'Gaurav', dueAt: _ago(150), lateMinutes: 150),
];

final List<JobAttentionRow> dayJobAttention = [
  JobAttentionRow(kind: 'wait_overdue', jobId: 'asha', jobNo: 'STG-2026-036', customer: 'Asha Bhatnagar', stepTitle: 'Feasibility approval from Torrent or DVVNL',
      ownerId: 'akansha', ownerName: 'Akansha', dueAt: _ago(4 * 24 * 60), lateDays: 4, detail: 'Waiting on DVVNL for 19 days; expected 15'),
  JobAttentionRow(kind: 'step_late', jobId: 'kavita', jobNo: 'STG-2026-045', customer: 'Kavita Rawat', stepTitle: 'Estimate paid at Torrent',
      ownerId: 'pankaj', ownerName: 'Pankaj', dueAt: _ago(2 * 24 * 60), lateDays: 2),
  JobAttentionRow(kind: 'issue_open', jobId: 'shalini', jobNo: 'STG-2026-050', customer: 'Shalini Bhatia', stepTitle: 'Loan approved by the bank',
      ownerId: 'aryan', ownerName: 'Aryan', dueAt: demoNow.add(const Duration(days: 1)),
      detail: 'Co-applicant needed (Bank query), open 2 days: The branch wants the son added as co-applicant'),
];

DayTask _job(String id, String kind, String group, String title, DateTime due, String jobId, String customer,
        {String? reason, String? refTable, String? refId, bool late = false, int sort = 0}) =>
    DayTask(
      id: id,
      kind: kind,
      filterGroup: group,
      title: title,
      dueAt: due,
      reason: reason,
      isLate: late,
      jobId: jobId,
      customerName: customer,
      refTable: refTable,
      refId: refId,
      sortOrder: sort,
    );

/// Pankaj's day: a check of Torrent's survey, an issue given to him, a customer's message passed on, his
/// trip's stamp, and an estimate he finished on the roof with no network (waiting on the phone).
final MyDayData dayPankaj = MyDayData(
  tasks: [
    _job('p1', 'issue', 'other', 'Issue: Document wrong, DVVNL file signed by the JE at the subdivision: STG-2026-038, Vinod Rathore',
        at(8, 0).subtract(const Duration(days: 1)), 'vinod', 'Vinod Rathore',
        reason: 'The JE wants the bill of this month, not of August', refTable: 'issues', refId: 'i1', late: true, sort: 1),
    _job('p2', 'check', 'other', 'Torrent survey: STG-2026-045, Kavita Rawat', at(11, 0), 'kavita', 'Kavita Rawat',
        reason: 'Waiting on Torrent Power for 6 days; expected 7', refTable: 'job_steps', refId: 'ks1', sort: 2),
    _job('p3', 'job_step', 'other', 'Agreement stamped at Torrent or DVVNL: STG-2026-051, Anil Bansal', at(12, 0), 'anil', 'Anil Bansal',
        reason: 'On your trip to the Torrent office today', refTable: 'job_steps', refId: 'as1', sort: 3),
    _job('p4', 'message', 'other', 'Message from Harish Pal: STG-2026-048', at(13, 0), 'harish', 'Harish Pal',
        reason: 'Anjali: he asks when the name correction will be done', refTable: 'job_steps', refId: 'nc1', sort: 4),
    _job('p5', 'job_step', 'other', 'Estimate paid at Torrent: STG-2026-047, Ramesh Gupta', at(16, 0), 'ramesh', 'Ramesh Gupta',
        refTable: 'job_steps', refId: 'ep1', sort: 5),
  ],
  jobs: const {
    'vinod': JobFacts(id: 'vinod', jobNo: 'STG-2026-038', customerName: 'Vinod Rathore', area: 'Shahganj', stageLabel: '6 Net meter'),
    'kavita': JobFacts(id: 'kavita', jobNo: 'STG-2026-045', customerName: 'Kavita Rawat', area: 'Dayal Bagh', stageLabel: '6 Net meter'),
    'anil': JobFacts(id: 'anil', jobNo: 'STG-2026-051', customerName: 'Anil Bansal', area: 'Sikandra', stageLabel: '2 Registration'),
    'harish': JobFacts(id: 'harish', jobNo: 'STG-2026-048', customerName: 'Harish Pal', area: 'Kamla Nagar', stageLabel: '2 Registration'),
    'ramesh': JobFacts(id: 'ramesh', jobNo: 'STG-2026-047', customerName: 'Ramesh Gupta', area: 'Balkeshwar', stageLabel: '6 Net meter'),
  },
  names: const {'pankaj': 'Pankaj', 'anjali': 'Anjali', 'akansha': 'Akansha'},
);

/// The same day from the phone's copy, saved at 9:12 am before the network went.
final MyDayData dayPankajSaved = MyDayData(tasks: dayPankaj.tasks, jobs: dayPankaj.jobs, names: dayPankaj.names, savedAt: at(9, 12));

/// The estimate finished on the roof with no network: waiting on the phone.
final List<OutboxItem> dayWaiting = [
  OutboxItem(
    id: 'o1',
    kind: 'job_step_done',
    payload: const {'step_id': 'ep1', 'title': 'Estimate paid at Torrent: STG-2026-047'},
    files: const ['estimate.jpg'],
    createdAt: _ago(9),
    attempts: 2,
    owner: 'pankaj',
  ),
];

final List<LastSeen> dayLastSeen = [
  LastSeen(staffId: 'pankaj', name: 'Pankaj', lastAt: _ago(6), placeName: 'Torrent office, Sanjay Place', checkedIn: true),
  LastSeen(staffId: 'aryan', name: 'Aryan', lastAt: _ago(14), placeName: "Rakesh Sharma's site, Kamla Nagar", checkedIn: true),
  LastSeen(staffId: 'gaurav', name: 'Gaurav', lastAt: _ago(41), placeName: 'Sikandra', checkedIn: true, silent: true),
  LastSeen(staffId: 'saurav', name: 'Saurav', lastAt: _ago(14 * 60 + 30), placeName: 'Office, Sanjay Place'),
];

/// Pankaj's stops on 30 Oct: the office, the Torrent office, a site, still at the DVVNL subdivision.
final List<DayStop> dayStops = [
  DayStop(id: 's1', arrivedAt: at(9, 58), leftAt: at(10, 40), placeName: 'Office, Sanjay Place', placeKind: 'office', lat: 27.1967, lng: 78.0079),
  DayStop(id: 's2', arrivedAt: at(11, 5), leftAt: at(12, 20), placeName: 'Torrent office, Sanjay Place', placeKind: 'place', lat: 27.2003, lng: 78.0121),
  DayStop(id: 's3', arrivedAt: at(13, 10), leftAt: at(14, 35), placeName: "Anil Bansal's site, Sikandra", placeKind: 'lead', leadId: 'l9', lat: 27.2161, lng: 77.9502),
  DayStop(id: 's4', arrivedAt: at(15, 5), placeName: 'Shahganj', placeKind: 'area', lat: 27.1702, lng: 77.9811),
];

/// Build 20: Pankaj's pin as the CEO sees it without Live location (Last seen), and his 10-minute positions.
final List<LivePin> dayPins = [
  LivePin(staffId: 'pankaj', name: 'Pankaj', phone: '9811100002', at: _ago(6), lat: 27.2003, lng: 78.0121, checkedIn: true, placeName: 'Torrent office, Sanjay Place'),
];
final List<TrailPoint> dayTrail = [
  for (var i = 0; i < 6; i++) TrailPoint(at: at(8, 50).add(Duration(minutes: i * 10)), lat: 27.1967 + i * 0.0007, lng: 78.0079 + i * 0.0008),
];

/// A controller with Build 16 out and this app at Build 15.
UpdateController dayUpdate({UpdateStep step = UpdateStep.ready}) {
  final c = UpdateController(installed: '15', device: false);
  c.state.value = UpdateState(
    step: step,
    checkedAt: _ago(1),
    release: LatestRelease(
      build: 16,
      commit: 'a7ad80a',
      publishedAt: _ago(50),
      notes: 'Build 16, from commit a7ad80a.',
      files: const [
        ReleaseFile(name: androidAsset, url: 'https://github.com/shravanships2/ark/releases/download/test-latest/arka-android.apk', size: 52428800),
        ReleaseFile(name: windowsAsset, url: 'https://github.com/shravanships2/ark/releases/download/test-latest/arka-windows.zip', size: 31457280),
      ],
    ),
  );
  return c;
}

/// The day's providers: the feed, both sides of Needs attention, last seen and a day of stops, the outbox.
List<Override> dayOverrides({List<OutboxItem> waiting = const [], UpdateController? update}) => [
      todayFeedProvider(null).overrideWith((ref) async => dayFeed),
      homeAttentionProvider.overrideWith((ref) async => dayLeadAttention),
      homeJobAttentionProvider.overrideWith((ref) async => dayJobAttention),
      teamLastSeenProvider.overrideWith((ref) async => dayLastSeen),
      locationDayProvider((staffId: 'pankaj', day: '2026-10-30')).overrideWith((ref) async => dayStops),
      livePinsProvider.overrideWith((ref) async => dayPins),
      trailPointsProvider((staffId: 'pankaj', day: '2026-10-30')).overrideWith((ref) async => dayTrail),
      outboxWaitingProvider.overrideWithValue(waiting),
      if (update != null) updateControllerProvider.overrideWithValue(update),
    ];
