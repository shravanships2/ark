// Fixed demo values for the screenshot tests, so a screen renders the same picture every time and
// nothing reaches the database. The names are the ones on the design boards (Aryan, Shravan, Anjali,
// Akansha, Gaurav, Pankaj, Saurav) and the places are Agra areas. Use demoOverrides() for a screen
// that reads the signed-in person, attendance, My Day, People or the Needs attention count, and
// add the overrides your own module needs after it.
import 'package:arka/app/shell.dart';
import 'package:arka/core/clock.dart';
import 'package:arka/modules/attendance/attendance_models.dart';
import 'package:arka/modules/attendance/attendance_repository.dart';
import 'package:arka/modules/attendance/attendance_rules.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/leads_repository.dart';
import 'package:arka/modules/my_day/my_day_models.dart';
import 'package:arka/modules/my_day/my_day_repository.dart';
import 'package:arka/modules/my_day/my_day_time.dart';
import 'package:arka/modules/people/people_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Friday 30 October 2026, 9:41 am office time (the boards' clock), as an instant.
final DateTime demoNow = DateTime.utc(2026, 10, 30, 4, 11);

/// The office day of [demoNow], for OfficeTime.at.
final DateTime demoDay = OfficeTime.dayOf(demoNow);

/// A time of that day in office time.
DateTime at(int hour, int minute) => OfficeTime.at(demoDay, hour, minute);

/// The same wall-clock time as a local DateTime, the way attendance rows come back (toLocal).
DateTime local(int hour, int minute) => DateTime(2026, 10, 30, hour, minute);

// ----- people

const Staff demoAryan = Staff(id: 'aryan', name: 'Aryan', tracked: true);
const Staff demoShravan = Staff(id: 'shravan', name: 'Shravan', tracked: false);

const Set<String> demoExecutiveRights = {'customers.edit', 'leads.assigned', 'quotes.make', 'money.collect'};
const Set<String> demoOwnerRights = {
  'people.manage', 'settings.edit', 'attendance.view_all', 'attendance.approve', 'customers.edit', 'leads.all',
  'leads.assign', 'team.follow', 'jobs.all', 'jobs.cancel', 'money.all', 'money.refund', 'discount.unlimited',
};

const List<Person> demoPeople = [
  Person(id: 'shravan', name: 'Shravan', phone: '9837012345', roles: ['Owner', 'Manager'], tracked: false, active: true, hasLogin: true),
  Person(id: 'anjali', name: 'Anjali', phone: '9837023456', roles: ['Telecaller'], tracked: true, active: true, hasLogin: true),
  Person(id: 'aryan', name: 'Aryan', phone: '9837034567', roles: ['Sales executive'], tracked: true, active: true, hasLogin: true),
  Person(id: 'gaurav', name: 'Gaurav', phone: '9837045678', roles: ['Sales executive'], tracked: true, active: true, hasLogin: true),
  Person(id: 'akansha', name: 'Akansha', phone: '9837056789', roles: ['Document coordinator'], tracked: true, active: true, hasLogin: true),
  Person(id: 'pankaj', name: 'Pankaj', phone: '9837067890', roles: ['Inventory manager'], tracked: true, active: true, hasLogin: false),
  Person(id: 'saurav', name: 'Saurav', phone: '9837078901', roles: ['Installation lead'], tracked: true, active: true, hasLogin: true),
];

Person demoPerson(String id) => demoPeople.firstWhere((p) => p.id == id);

// ----- attendance

/// Checked in at 9:04 at the office, still in.
final AttendanceDay demoToday = AttendanceDay(
  checkInAt: local(9, 4),
  place: 'selfie at the office',
  away: false,
  awayStatus: null,
  lateCountedMinutes: 0,
  excused: false,
  checkOutAt: null,
  autoCheckOut: false,
);

AttendanceDay _day(int h, int m, {String? place, bool away = false, String? awayStatus, int late = 0, DateTime? out}) => AttendanceDay(
      checkInAt: local(h, m),
      place: place,
      away: away,
      awayStatus: awayStatus,
      lateCountedMinutes: late,
      excused: false,
      checkOutAt: out,
      autoCheckOut: false,
    );

final List<TeamDay> demoTeam = [
  TeamDay(name: 'Akansha', day: _day(10, 14, place: 'at the office', late: 120)),
  TeamDay(name: 'Anjali', day: _day(9, 52, place: 'at the office')),
  TeamDay(name: 'Aryan', day: _day(9, 4, place: 'at the office')),
  TeamDay(name: 'Gaurav', day: _day(9, 52, place: 'from home, Shahganj', away: true, awayStatus: 'pending')),
  const TeamDay(name: 'Pankaj', day: null),
  TeamDay(name: 'Saurav', day: _day(8, 40, place: 'at a site, Lohamandi', away: true, awayStatus: 'approved')),
];

const MonthSummary demoMonth = MonthSummary(present: 26, lateDays: 1, lateMinutes: 120);

const List<PasswordRequest> demoPasswordRequests = [PasswordRequest(staffId: 'pankaj', name: 'Pankaj')];

// ----- My Day: a sales executive's Friday, 10 to do (3 visits, 4 calls, 2 quotes, 1 collection), 1 late

DayTask _task(
  String id,
  String kind,
  String group,
  String title,
  DateTime due, {
  String? reason,
  String? leadId,
  String? leadName,
  String? area,
  int? dots,
  String? jobId,
  String? customer,
  String status = 'open',
  DateTime? doneAt,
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
      leadId: leadId,
      leadName: leadName,
      leadArea: area,
      dots: dots,
      jobId: jobId,
      customerName: customer,
      doneAt: doneAt,
      sortOrder: sort,
    );

final List<DayTask> demoTasks = [
  _task('t1', 'call_before_visit', 'calls', 'Call before you leave', at(10, 0), reason: 'tried 9:35, no answer', leadId: 'l1', leadName: 'Rakesh Sharma', area: 'Kamla Nagar', dots: 4, sort: 1),
  _task('t2', 'visit', 'visits', 'Site survey, Rakesh Sharma', at(10, 30), reason: '3 kW need', leadId: 'l1', leadName: 'Rakesh Sharma', area: 'Kamla Nagar', dots: 4, sort: 2),
  _task('t3', 'first_call', 'calls', 'First call, Komal Sinha', at(11, 15), reason: 'came in from the website', leadId: 'l2', leadName: 'Komal Sinha', area: 'Dayal Bagh', dots: 1, sort: 3),
  _task('t4', 'follow_up', 'calls', 'Follow-up, Sunita Gupta', at(12, 0), reason: 'day 3 after the quote', leadId: 'l3', leadName: 'Sunita Gupta', area: 'Sikandra', dots: 5, sort: 4),
  _task('t5', 'visit', 'visits', 'Site survey, Meena Saxena', at(13, 0), leadId: 'l4', leadName: 'Meena Saxena', area: 'Dayal Bagh', dots: 3, sort: 5),
  _task('t6', 'visit', 'visits', 'Site survey, Sanjay Mittal', at(16, 30), reason: 'he wants Sat 11:00 am', leadId: 'l5', leadName: 'Sanjay Mittal', area: 'Shahganj', dots: 3, sort: 6),
  _task('t7', 'collection', 'money', 'Collect the booking balance, Anil Bansal', at(18, 0), reason: 'Rs 4,500 by cash or cheque', jobId: 'j1', customer: 'Anil Bansal', sort: 7),
  _task('t8', 'call_back', 'calls', 'Call back Anita Verma', at(18, 0), reason: 'she asked for 6:00 pm', leadId: 'l6', leadName: 'Anita Verma', area: 'Kamla Nagar', dots: 2, sort: 8),
  _task('t9', 'quote', 'quotes', 'Quote for Sunita Gupta', at(19, 0), reason: '3 kW on-grid with the loan', leadId: 'l3', leadName: 'Sunita Gupta', area: 'Sikandra', dots: 5, sort: 9),
  _task('t10', 'quote', 'quotes', 'the quote for Arvind Singhal', OfficeTime.daysLater(demoNow, -1, 19, 0), reason: 'after the survey', leadId: 'l7', leadName: 'Arvind Singhal', area: 'Balkeshwar', dots: 3, sort: 10),
];

final MyDayData demoMyDay = MyDayData(
  tasks: demoTasks,
  jobs: const {'j1': JobFacts(id: 'j1', jobNo: 'STG-2026-041', customerName: 'Anil Bansal', area: 'Sikandra', stageLabel: '2 Registration')},
  names: const {'aryan': 'Aryan', 'anjali': 'Anjali', 'shravan': 'Shravan', 'gaurav': 'Gaurav'},
);

/// Four leads Aryan won in October, for the ladder on Home.
final List<LeadRow> demoWon = [
  for (final (i, name, day) in [(1, 'Geeta Devi', 6), (2, 'Anil Bansal', 14), (3, 'Harish Pal', 21), (4, 'Kavita Rawat', 28)])
    LeadRow.fromMap({
      'id': 'won$i',
      'name': name,
      'status': 'won',
      'stage': 'won',
      'owner_id': 'aryan',
      'won_at': DateTime.utc(2026, 10, day, 6, 30).toIso8601String(),
    }),
];

/// Shravan's day: nothing of his own on My Day beyond what the office sends him.
const MyDayData demoOwnerMyDay = MyDayData(tasks: [], names: {'shravan': 'Shravan'});

// ----- the overrides

/// Everything a screen may read from the database, replaced by the demo values: the clock, the
/// signed-in person (Aryan, a sales executive, unless you pass [me]), their rights, today's
/// check-in, the streak, the month, My Day, People, the team and the password requests.
List<Override> demoOverrides({
  Staff me = demoAryan,
  Set<String>? rights,
  AttendanceDay? today = _todayDefault,
  int streak = 15,
  MyDayData? myDay,
  List<TeamDay>? team,
  List<PasswordRequest>? requests,
  MonthSummary month = demoMonth,
  int? attention = 5,
}) {
  final isOwner = me.id == demoShravan.id;
  final day = today == _todayDefault ? (me.tracked ? demoToday : null) : today;
  return [
    clockProvider.overrideWithValue(() => demoNow),
    meProvider.overrideWith((ref) async => me),
    myRightsProvider.overrideWith((ref) async => rights ?? (isOwner ? demoOwnerRights : demoExecutiveRights)),
    rulesProvider.overrideWith((ref) async => const AttendanceRules()),
    todayProvider.overrideWith((ref) async => day),
    streakProvider.overrideWith((ref) async => streak),
    monthProvider.overrideWith((ref) async => month),
    myDayProvider.overrideWith((ref) async => myDay ?? (isOwner ? demoOwnerMyDay : demoMyDay)),
    peopleProvider.overrideWith((ref) async => demoPeople),
    myPersonProvider.overrideWith((ref) async => demoPeople.where((p) => p.id == me.id).firstOrNull),
    teamTodayProvider.overrideWith((ref) async => team ?? demoTeam),
    passwordRequestsProvider.overrideWith((ref) async => requests ?? (isOwner ? demoPasswordRequests : const <PasswordRequest>[])),
    leadListProvider('won').overrideWith((ref) async => demoWon),
    attentionCountProvider.overrideWithValue(attention),
  ];
}

/// Marks "use the default" for [demoOverrides]'s today, so null can mean "not checked in".
const AttendanceDay _todayDefault = AttendanceDay(
  checkInAt: null,
  place: null,
  away: false,
  awayStatus: null,
  lateCountedMinutes: -1,
  excused: false,
  checkOutAt: null,
  autoCheckOut: false,
);
