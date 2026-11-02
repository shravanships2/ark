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
  Person(id: 'shravan', name: 'Shravan', phone: '9837012345', roles: ['Owner', 'Manager'], roleIds: ['r-owner', 'r-manager'], roleKeys: ['owner', 'manager'], tracked: false, active: true, hasLogin: true),
  Person(id: 'anjali', name: 'Anjali', phone: '9837023456', roles: ['Telecaller'], roleIds: ['r-telecaller'], roleKeys: ['telecaller'], tracked: true, active: true, hasLogin: true),
  Person(id: 'aryan', name: 'Aryan', phone: '9837034567', roles: ['Sales executive'], roleIds: ['r-sales'], roleKeys: ['sales_exec'], tracked: true, active: true, hasLogin: true),
  Person(id: 'gaurav', name: 'Gaurav', phone: '9837045678', roles: ['Sales executive'], roleIds: ['r-sales'], roleKeys: ['sales_exec'], tracked: true, active: true, hasLogin: true),
  Person(id: 'akansha', name: 'Akansha', phone: '9837056789', roles: ['Document coordinator'], roleIds: ['r-doc'], roleKeys: ['doc_coordinator'], tracked: true, active: true, hasLogin: true),
  Person(id: 'pankaj', name: 'Pankaj', phone: '9837067890', roles: ['Inventory manager'], roleIds: ['r-inventory'], roleKeys: ['inventory'], tracked: true, active: true, hasLogin: false),
  Person(id: 'saurav', name: 'Saurav', phone: '9837078901', roles: ['Installation lead'], roleIds: ['r-install'], roleKeys: ['installation_lead'], tracked: true, active: true, hasLogin: true, awayPreapproved: true),
];

Person demoPerson(String id) => demoPeople.firstWhere((p) => p.id == id);

// ----- roles (the starting roles as the database holds them after the roles editor migration)

const List<Role> demoRoles = [
  Role(id: 'r-owner', key: 'owner', name: 'Owner', isSystem: true, position: 1, rights: [
    'people.manage', 'settings.edit', 'attendance.view_all', 'attendance.approve', 'customers.edit', 'leads.all',
    'leads.assign', 'team.follow', 'jobs.all', 'jobs.cancel', 'money.all', 'money.refund', 'discount.unlimited',
  ]),
  Role(id: 'r-manager', key: 'manager', name: 'Manager', isSystem: true, position: 2,
      rights: ['attendance.view_all', 'customers.edit', 'leads.all', 'leads.assign', 'team.follow', 'jobs.all', 'money.view']),
  Role(id: 'r-telecaller', key: 'telecaller', name: 'Telecaller', isSystem: false, position: 3,
      rights: ['attendance.view_all', 'customers.edit', 'leads.assign', 'leads.sales_team', 'team.follow', 'quotes.make']),
  Role(id: 'r-sales', key: 'sales_exec', name: 'Sales executive', isSystem: true, position: 4,
      rights: ['customers.edit', 'leads.assigned', 'quotes.make', 'money.collect']),
  Role(id: 'r-doc', key: 'doc_coordinator', name: 'Document coordinator', isSystem: false, position: 5,
      rights: ['customers.edit', 'jobs.all', 'documents.view']),
  Role(id: 'r-inventory', key: 'inventory', name: 'Inventory manager', isSystem: false, position: 6, rights: []),
  Role(id: 'r-install', key: 'installation_lead', name: 'Installation lead', isSystem: true, position: 7, rights: ['site_checks.do']),
  Role(id: 'r-installer', key: 'installer', name: 'Installer', isSystem: false, position: 8, rights: ['site_checks.do']),
  Role(id: 'r-bank', key: 'bank_coordinator', name: 'Bank coordinator', isSystem: false, position: 9, rights: ['jobs.loans', 'loans.files']),
];

Role demoRole(String id) => demoRoles.firstWhere((r) => r.id == id);

/// The ticks of the roles editor, as public.rights holds them.
const List<RightInfo> demoRights = [
  RightInfo(key: 'leads.all', area: 'leads', position: 1, label: 'Every lead', detail: 'See and work every lead'),
  RightInfo(key: 'leads.sales_team', area: 'leads', position: 2, label: 'The sales team\'s leads', detail: 'The unassigned leads and those of everyone who works leads'),
  RightInfo(key: 'leads.assigned', area: 'leads', position: 3, label: 'Their own leads', detail: 'Work the leads given to them'),
  RightInfo(key: 'leads.assign', area: 'leads', position: 4, label: 'Give leads', detail: 'Give a lead to an executive'),
  RightInfo(key: 'quotes.make', area: 'leads', position: 5, label: 'Quotes', detail: 'Make quote tasks and quotes'),
  RightInfo(key: 'discount.unlimited', area: 'leads', position: 6, label: 'Any discount', detail: 'No discount limit on a quote'),
  RightInfo(key: 'customers.edit', area: 'leads', position: 7, label: 'Customers', detail: 'Add and edit customers'),
  RightInfo(key: 'jobs.all', area: 'jobs', position: 1, label: 'Every job', detail: 'See and work every job'),
  RightInfo(key: 'jobs.loans', area: 'jobs', position: 2, label: 'Loan jobs', detail: 'Every bank loan job, with its loan track'),
  RightInfo(key: 'loans.files', area: 'jobs', position: 3, label: 'Loan files', detail: 'The bank folder on loan jobs'),
  RightInfo(key: 'documents.view', area: 'jobs', position: 4, label: 'ID and bank documents', detail: 'See and check the customer\'s Aadhaar, PAN, bill and passbook'),
  RightInfo(key: 'site_checks.do', area: 'jobs', position: 5, label: 'Technical site checks', detail: 'Can be booked for a technical check and records its result'),
  RightInfo(key: 'jobs.cancel', area: 'jobs', position: 6, label: 'Cancel a booked job', detail: 'Decide a cancel request and the refund'),
  RightInfo(key: 'money.all', area: 'money', position: 1, label: 'All money', detail: 'Every payment; verify money and record the bank\'s money'),
  RightInfo(key: 'money.view', area: 'money', position: 2, label: 'See money', detail: 'See the money on every job'),
  RightInfo(key: 'money.collect', area: 'money', position: 3, label: 'Collect payments', detail: 'Collect on their own jobs'),
  RightInfo(key: 'money.refund', area: 'money', position: 4, label: 'Refunds', detail: 'Mark a refund paid'),
  RightInfo(key: 'people.manage', area: 'team', position: 1, label: 'People and roles', detail: 'Add people, make logins, give and change roles'),
  RightInfo(key: 'settings.edit', area: 'team', position: 2, label: 'Settings', detail: 'Change Settings'),
  RightInfo(key: 'team.follow', area: 'team', position: 3, label: 'Follow the sales team', detail: 'Each executive\'s day and end of day report'),
  RightInfo(key: 'attendance.view_all', area: 'team', position: 4, label: 'Everyone\'s attendance', detail: 'See everyone\'s check-ins and requests'),
  RightInfo(key: 'attendance.approve', area: 'team', position: 5, label: 'Approve attendance', detail: 'Approve requests, excuse a day, adjust hours'),
];

RecipeStepInfo _step(String key, String stage, String stageName, int stagePos, int pos, String title, String role,
        {int days = 1, bool optional = false, String applies = 'all'}) =>
    RecipeStepInfo(
      key: key,
      stage: stage,
      stageName: stageName,
      stagePosition: stagePos,
      position: pos,
      title: title,
      roleKey: role,
      staffId: null,
      optional: optional,
      dueDays: days,
      appliesTo: applies,
    );

/// The job recipe's steps for the document coordinator and the inventory manager, as on 2 Nov.
final List<RecipeStepInfo> demoRecipe = [
  _step('verify_documents', 'booking', 'Booking', 1, 4, 'Documents verified by the document coordinator', 'doc_coordinator', days: 2),
  _step('portal_register', 'registration', 'Registration', 2, 1, 'Register on PM Surya Ghar', 'doc_coordinator'),
  _step('agreement_made', 'registration', 'Registration', 2, 2, 'Agreement made', 'doc_coordinator'),
  _step('agreement_stamped', 'registration', 'Registration', 2, 3, 'Agreement stamped at Torrent or DVVNL', 'inventory', days: 2),
  _step('agreement_sent', 'registration', 'Registration', 2, 4, 'Stamped agreement uploaded on the portal', 'doc_coordinator'),
  _step('feasibility_report', 'registration', 'Registration', 2, 5, 'Feasibility report with the survey photos (bank quotation on loan jobs)', 'doc_coordinator'),
  _step('agreement_approved', 'registration', 'Registration', 2, 6, 'Approve the agreement from the consumer login, with the customer\'s one-time code', 'doc_coordinator'),
  _step('discom_feasibility', 'discom_approval', 'DISCOM approval', 3, 1, 'Feasibility approval from Torrent or DVVNL', 'doc_coordinator', days: 15),
  _step('discom_fixes', 'discom_approval', 'DISCOM approval', 3, 2, 'Fix tasks if needed, such as a name change or load enhancement', 'doc_coordinator', optional: true),
  _step('dispatch', 'installation', 'Installation', 5, 1, 'Dispatch list ticked, with a loading photo', 'inventory'),
  _step('install_check', 'installation', 'Installation', 5, 4, 'Checked by the inventory manager', 'inventory'),
  _step('dvvnl_file', 'net_meter', 'Net meter', 6, 3, 'DVVNL: the file by hand (Torrent gets it automatically)', 'inventory', days: 2, applies: 'dvvnl'),
];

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
    rolesProvider.overrideWith((ref) async => demoRoles),
    rightsCatalogueProvider.overrideWith((ref) async => demoRights),
    recipeStepsProvider.overrideWith((ref) async => demoRecipe),
    staffPhotosProvider.overrideWith((ref) async => StaffPhotos.none),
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
