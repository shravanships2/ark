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
import 'package:arka/modules/attendance/leave.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/leads_repository.dart';
import 'package:arka/modules/my_day/my_day_models.dart';
import 'package:arka/modules/my_day/my_day_repository.dart';
import 'package:arka/modules/my_day/my_day_time.dart';
import 'package:arka/modules/attendance/attendance_place.dart';
import 'package:arka/modules/people/people_repository.dart';
import 'package:arka/modules/settings/proof_rules.dart';
import 'package:arka/modules/settings/settings_repository.dart';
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
  Person(id: 'shravan', name: 'Shravan', phone: '9837012345', roles: ['CEO'], roleIds: ['r-owner'], roleKeys: ['owner'], tracked: false, active: true, hasLogin: true),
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
  Role(id: 'r-owner', key: 'owner', name: 'CEO', isSystem: true, position: 1, rights: [
    'people.manage', 'settings.edit', 'attendance.view_all', 'attendance.approve', 'customers.edit', 'leads.all',
    'leads.assign', 'team.follow', 'jobs.all', 'jobs.cancel', 'money.all', 'money.refund', 'discount.unlimited',
  ]),
  Role(id: 'r-manager', key: 'manager', name: 'Operations manager', isSystem: true, position: 2,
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

/// The job stages, Booking to Service.
const List<JobStage> demoStages = [
  JobStage(key: 'booking', label: 'Booking', position: 1),
  JobStage(key: 'registration', label: 'Registration', position: 2),
  JobStage(key: 'discom_approval', label: 'DISCOM approval', position: 3),
  JobStage(key: 'payment', label: 'Payment', position: 4),
  JobStage(key: 'installation', label: 'Installation', position: 5),
  JobStage(key: 'net_meter', label: 'Net meter', position: 6),
  JobStage(key: 'solar_on', label: 'Solar ON', position: 7),
  JobStage(key: 'subsidy', label: 'Subsidy', position: 8),
  JobStage(key: 'service', label: 'Service', position: 9),
];

RecipeStepInfo _step(String key, String stage, int pos, String title, String role,
    {String kind = 'do', int days = 1, bool optional = false, String applies = 'all', String? staff}) {
  final s = demoStages.firstWhere((x) => x.key == stage);
  return RecipeStepInfo(
    key: key,
    stage: stage,
    stageName: s.label,
    stagePosition: s.position,
    position: pos,
    title: title,
    roleKey: role,
    staffId: staff,
    optional: optional,
    dueDays: days,
    appliesTo: applies,
    kind: kind,
  );
}

/// The job recipe as the database holds it on 2 Nov (after the 1 Nov registration order).
final List<RecipeStepInfo> demoRecipe = [
  _step('site_survey', 'booking', 0, 'Site survey (the token came on an estimate)', 'sales_exec', days: 2, applies: 'no_survey'),
  _step('token', 'booking', 1, 'Token with receipt photo', 'sales_exec', days: 0),
  _step('scan_documents', 'booking', 2, 'Scan Aadhaar, PAN, bill and passbook', 'sales_exec'),
  _step('updates_number', 'booking', 3, 'The customer saves our updates number', 'sales_exec', kind: 'ask', days: 0),
  _step('verify_documents', 'booking', 4, 'Documents verified by the document coordinator', 'doc_coordinator', days: 2),
  _step('portal_register', 'registration', 1, 'Register on PM Surya Ghar', 'doc_coordinator'),
  _step('agreement_made', 'registration', 2, 'Agreement made', 'doc_coordinator'),
  _step('agreement_stamped', 'registration', 3, 'Agreement stamped at Torrent or DVVNL', 'inventory', days: 2),
  _step('agreement_sent', 'registration', 4, 'Stamped agreement uploaded on the portal', 'doc_coordinator'),
  _step('feasibility_report', 'registration', 5, 'Feasibility report with the survey photos (bank quotation on loan jobs)', 'doc_coordinator'),
  _step('agreement_approved', 'registration', 6, 'Approve the agreement from the consumer login, with the customer\'s one-time code', 'doc_coordinator'),
  _step('discom_feasibility', 'discom_approval', 1, 'Feasibility approval from Torrent or DVVNL', 'doc_coordinator', kind: 'check', days: 15),
  _step('discom_fixes', 'discom_approval', 2, 'Fix tasks if needed, such as a name change or load enhancement', 'doc_coordinator', optional: true),
  _step('cash_before_dispatch', 'payment', 1, '50% before dispatch', 'sales_exec', kind: 'ask', days: 0, applies: 'own_funds'),
  _step('loan_sanctioned', 'payment', 2, 'The loan sanctioned and checked by the bank', 'sales_exec', kind: 'check', days: 7, applies: 'bank_loan'),
  _step('loan_balance', 'payment', 3, 'The customer\'s balance, if any', 'sales_exec', kind: 'ask', days: 0, optional: true, applies: 'bank_loan'),
  _step('dispatch', 'installation', 1, 'Dispatch list ticked, with a loading photo', 'inventory'),
  _step('serials', 'installation', 2, 'Scan panel and inverter serials', 'installation_lead'),
  _step('install', 'installation', 3, 'Install, after photos and stickers', 'installation_lead', days: 2),
  _step('install_check', 'installation', 4, 'Checked by the inventory manager', 'inventory'),
  _step('install_approve', 'installation', 5, 'Approved by the manager or owner', 'manager'),
  _step('wcr_signed', 'installation', 6, 'WCR signed', 'installation_lead', days: 0, applies: 'bank_loan'),
  _step('dcr_number', 'net_meter', 1, 'DCR certificate number', 'doc_coordinator'),
  _step('portal_upload', 'net_meter', 2, 'Upload the installation on the portal', 'doc_coordinator'),
  _step('dvvnl_file', 'net_meter', 3, 'DVVNL: the file by hand (Torrent gets it automatically)', 'inventory', days: 2, applies: 'dvvnl'),
  _step('estimate_paid', 'net_meter', 4, 'Estimate paid', 'inventory', days: 2),
  _step('net_meter', 'net_meter', 5, 'Inspection and net meter', 'inventory', kind: 'check', days: 15),
  _step('switch_on', 'solar_on', 1, 'Switch on after the DISCOM survey', 'inventory'),
  _step('handover', 'solar_on', 2, 'Handover, the customer signs', 'installation_lead'),
  _step('cash_last_15', 'solar_on', 3, 'The last 15% if still due', 'sales_exec', kind: 'ask', days: 0, optional: true, applies: 'own_funds'),
  _step('jcr_submitted', 'subsidy', 1, 'JCR submitted', 'doc_coordinator', days: 2),
  _step('central_subsidy', 'subsidy', 2, 'Central subsidy credited', 'doc_coordinator', kind: 'check', days: 45),
  _step('state_subsidy', 'subsidy', 3, 'UP subsidy credited', 'doc_coordinator', kind: 'check', days: 90),
  _step('closure', 'service', 1, 'Closure: money and the first bill checked', 'inventory', days: 45),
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

/// Build 20: Pankaj is on leave today (Fri 30 Oct, put by the Operations manager); Gaurav asks for Mon 2 Nov and Tue 3 Nov.
final List<Leave> demoLeaves = [
  Leave(id: 'lv-gaurav', staffId: 'gaurav', fromDay: DateTime.utc(2026, 11, 2), toDay: DateTime.utc(2026, 11, 3), part: 'full', reason: 'family', status: 'pending', note: "Sister's wedding"),
  Leave(id: 'lv-pankaj', staffId: 'pankaj', fromDay: DateTime.utc(2026, 10, 30), toDay: DateTime.utc(2026, 10, 31), part: 'full', reason: 'sick', status: 'approved'),
];

final List<LeaveAhead> demoLeavesAhead = [
  LeaveAhead(staffId: 'pankaj', fromDay: DateTime.utc(2026, 10, 30), toDay: DateTime.utc(2026, 10, 31), part: 'full'),
];

final List<TeamDay> demoTeam = [
  TeamDay(name: 'Akansha', day: _day(10, 14, place: 'at the office', late: 120)),
  TeamDay(name: 'Anjali', day: _day(9, 52, place: 'at the office')),
  TeamDay(name: 'Aryan', day: _day(9, 4, place: 'at the office')),
  TeamDay(name: 'Gaurav', day: _day(9, 52, place: 'from home, Shahganj', away: true, awayStatus: 'pending')),
  const TeamDay(name: 'Pankaj', day: null, staffId: 'pankaj'),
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
  String? ref,
}) =>
    DayTask(
      id: id,
      refId: ref,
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
  _task('t2', 'visit', 'visits', 'Site survey, Rakesh Sharma', at(10, 30), reason: '3 kW need', leadId: 'l1', leadName: 'Rakesh Sharma', area: 'Kamla Nagar', dots: 4, sort: 2, ref: 'b1'),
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
  // Build 16: the 10:30 visit's booking, so Home and My Day show it through its steps
  visits: {
    'b1': VisitBooking.fromMap({
      'id': 'b1',
      'lead_id': 'l1',
      'day': demoNow.toIso8601String().substring(0, 10),
      'slot': 'morning',
      'visit_at': at(10, 30).toUtc().toIso8601String(),
      'status': 'pencilled',
      'leads': {'name': 'Rakesh Sharma', 'area': 'Kamla Nagar'},
    }),
  },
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
    // the day's screens read the person and the rights through the phone's copy; the same values here
    dayMeProvider.overrideWith((ref) async => me),
    dayRightsProvider.overrideWith((ref) async => rights ?? (isOwner ? demoOwnerRights : demoExecutiveRights)),
    rulesProvider.overrideWith((ref) async => const AttendanceRules()),
    todayProvider.overrideWith((ref) async => day),
    streakProvider.overrideWith((ref) async => streak),
    monthProvider.overrideWith((ref) async => month),
    myDayProvider.overrideWith((ref) async => myDay ?? (isOwner ? demoOwnerMyDay : demoMyDay)),
    peopleProvider.overrideWith((ref) async => demoPeople),
    rolesProvider.overrideWith((ref) async => demoRoles),
    rightsCatalogueProvider.overrideWith((ref) async => demoRights),
    recipeStepsProvider.overrideWith((ref) async => demoRecipe),
    jobStagesProvider.overrideWith((ref) async => demoStages),
    staffPhotosProvider.overrideWith((ref) async => StaffPhotos.none),
    myPersonProvider.overrideWith((ref) async => demoPeople.where((p) => p.id == me.id).firstOrNull),
    teamTodayProvider.overrideWith((ref) async => team ?? demoTeam),
    passwordRequestsProvider.overrideWith((ref) async => requests ?? (isOwner ? demoPasswordRequests : const <PasswordRequest>[])),
    leadListProvider('won').overrideWith((ref) async => demoWon),
    attentionCountProvider.overrideWithValue(attention),
    leavesProvider.overrideWith((ref) async => demoLeaves),
    leavesAheadProvider.overrideWith((ref) async => demoLeavesAhead),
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

// ----- Build 14, settings-people: rights with their scope and the owner's locks, the rights given to one
// person, leave cover, an archived person, the step proof, and the settings pages' values

/// Anjali, the telecaller, signed in.
const Staff demoAnjali = Staff(id: 'anjali', name: 'Anjali', tracked: true);

/// Anjali's rights after the Build 14 migration: New leads through the Telecaller role, and the two rights
/// given to her alone (Watch the sales team's leads, and tasks).
const Set<String> demoTelecallerRights14 = {
  'attendance.view_all', 'customers.edit', 'leads.assign', 'leads.new', 'quotes.make', 'leads.watch', 'tasks.watch',
};

/// The rights after the Build 14 migration: leads.new for the Telecaller role, two person rights in place of
/// leads.sales_team and team.follow, jobs.reopen, and the five the owner role always keeps.
const List<RightInfo> demoRights14 = [
  RightInfo(key: 'leads.all', area: 'leads', position: 1, label: 'Every lead', detail: 'See and work every lead', ownerLocked: true),
  RightInfo(key: 'leads.new', area: 'leads', position: 2, label: 'New leads', detail: 'Every new and unassigned lead comes to you first, and you give it to an executive'),
  RightInfo(
    key: 'leads.watch',
    area: 'leads',
    position: 3,
    label: 'Watch the sales team\'s leads',
    detail: 'Every lead of the people who work leads, read only, with Remind, Help when asked and Give to someone else',
    scope: 'person',
  ),
  RightInfo(key: 'leads.assigned', area: 'leads', position: 4, label: 'Their own leads', detail: 'Work the leads given to them'),
  RightInfo(key: 'leads.assign', area: 'leads', position: 5, label: 'Give leads', detail: 'Give a lead to an executive'),
  RightInfo(key: 'quotes.make', area: 'leads', position: 6, label: 'Quotes', detail: 'Make quote tasks and quotes'),
  RightInfo(key: 'discount.unlimited', area: 'leads', position: 7, label: 'Any discount', detail: 'No discount limit on a quote'),
  RightInfo(key: 'customers.edit', area: 'leads', position: 8, label: 'Customers', detail: 'Add and edit customers'),
  RightInfo(key: 'jobs.all', area: 'jobs', position: 1, label: 'Every job', detail: 'See and work every job', ownerLocked: true),
  RightInfo(key: 'jobs.loans', area: 'jobs', position: 2, label: 'Loan jobs', detail: 'Every bank loan job, with its loan track'),
  RightInfo(key: 'loans.files', area: 'jobs', position: 3, label: 'Loan files', detail: 'The bank folder on loan jobs'),
  RightInfo(key: 'documents.view', area: 'jobs', position: 4, label: 'ID and bank documents', detail: 'See and check the customer\'s Aadhaar, PAN, bill and passbook'),
  RightInfo(key: 'site_checks.do', area: 'jobs', position: 5, label: 'Technical site checks', detail: 'Can be booked for a technical check and records its result'),
  RightInfo(key: 'jobs.cancel', area: 'jobs', position: 6, label: 'Cancel a booked job', detail: 'Decide a cancel request and the refund'),
  RightInfo(key: 'jobs.reopen', area: 'jobs', position: 7, label: 'Reopen any step', detail: 'Take back a step done by mistake, at any stage, with a reason'),
  RightInfo(key: 'money.all', area: 'money', position: 1, label: 'All money', detail: 'Every payment; verify money and record the bank\'s money', ownerLocked: true),
  RightInfo(key: 'money.view', area: 'money', position: 2, label: 'See money', detail: 'See the money on every job'),
  RightInfo(key: 'money.collect', area: 'money', position: 3, label: 'Collect payments', detail: 'Collect on their own jobs'),
  RightInfo(key: 'money.refund', area: 'money', position: 4, label: 'Refunds', detail: 'Mark a refund paid'),
  RightInfo(key: 'people.manage', area: 'team', position: 1, label: 'People and roles', detail: 'Add people, make logins, give and change roles', ownerLocked: true),
  RightInfo(key: 'settings.edit', area: 'team', position: 2, label: 'Settings', detail: 'Change Settings', ownerLocked: true),
  RightInfo(
    key: 'tasks.watch',
    area: 'team',
    position: 3,
    label: 'Watch the sales team\'s tasks',
    detail: 'Their tasks from leads and from jobs, their day and their end of day report',
    scope: 'person',
  ),
  RightInfo(key: 'attendance.view_all', area: 'team', position: 4, label: 'Everyone\'s attendance', detail: 'See everyone\'s check-ins and requests'),
  RightInfo(key: 'attendance.approve', area: 'team', position: 5, label: 'Approve attendance', detail: 'Approve requests, excuse a day, adjust hours'),
];

/// The roles after the Build 14 migration: the Telecaller takes New leads, and nobody holds the old two.
const List<Role> demoRoles14 = [
  Role(id: 'r-owner', key: 'owner', name: 'CEO', isSystem: true, position: 1, rights: [
    'people.manage', 'settings.edit', 'attendance.view_all', 'attendance.approve', 'customers.edit', 'leads.all',
    'leads.assign', 'jobs.all', 'jobs.cancel', 'jobs.reopen', 'money.all', 'money.refund', 'discount.unlimited',
  ]),
  Role(id: 'r-manager', key: 'manager', name: 'Operations manager', isSystem: true, position: 2,
      rights: ['attendance.view_all', 'customers.edit', 'leads.all', 'leads.assign', 'jobs.all', 'jobs.reopen', 'money.view']),
  Role(id: 'r-telecaller', key: 'telecaller', name: 'Telecaller', isSystem: false, position: 3,
      rights: ['attendance.view_all', 'customers.edit', 'leads.assign', 'leads.new', 'quotes.make']),
  Role(id: 'r-sales', key: 'sales_exec', name: 'Sales executive', isSystem: true, position: 4,
      rights: ['customers.edit', 'leads.assigned', 'quotes.make', 'money.collect']),
  Role(id: 'r-doc', key: 'doc_coordinator', name: 'Document coordinator', isSystem: false, position: 5,
      rights: ['customers.edit', 'jobs.all', 'documents.view']),
  Role(id: 'r-inventory', key: 'inventory', name: 'Inventory manager', isSystem: false, position: 6, rights: []),
  Role(id: 'r-install', key: 'installation_lead', name: 'Installation lead', isSystem: true, position: 7, rights: ['site_checks.do']),
  Role(id: 'r-installer', key: 'installer', name: 'Installer', isSystem: false, position: 8, rights: ['site_checks.do']),
  Role(id: 'r-bank', key: 'bank_coordinator', name: 'Bank coordinator', isSystem: false, position: 9, rights: ['jobs.loans', 'loans.files']),
];

/// The rights given to one person alone, as staff_rights holds them after the migration: Anjali keeps today's
/// view (both on); Shravan followed the team through the manager role, so he watches the tasks.
const Map<String, Set<String>> demoPersonRights = {
  'anjali': {'leads.watch', 'tasks.watch'},
  'shravan': {'tasks.watch'},
};

/// The team with the backups for leave cover (Aryan and Gaurav cover each other, Gaurav covers Anjali), and
/// Deepak, an installer Shravan archived on 20 October.
final List<Person> demoPeople14 = [
  for (final p in demoPeople)
    Person(
      id: p.id,
      name: p.name,
      phone: p.phone,
      roles: p.roles,
      roleIds: p.roleIds,
      roleKeys: p.roleKeys,
      tracked: p.tracked,
      active: p.active,
      hasLogin: p.hasLogin,
      awayPreapproved: p.awayPreapproved,
      backupId: const {'aryan': 'gaurav', 'gaurav': 'aryan', 'anjali': 'gaurav'}[p.id],
    ),
  Person(
    id: 'deepak',
    name: 'Deepak',
    phone: '9837089012',
    roles: const ['Installer'],
    roleIds: const ['r-installer'],
    roleKeys: const ['installer'],
    tracked: true,
    active: false,
    hasLogin: true,
    archivedAt: DateTime(2026, 10, 20, 12, 30),
    archivedBy: 'shravan',
  ),
];

Person demoPerson14(String id) => demoPeople14.firstWhere((p) => p.id == id);

/// `settings.crm` after the Build 14 migration, with the WhatsApp messages written out (one not yet).
final Map<String, dynamic> demoCrm14 = {
  'first_call_minutes': 5,
  'follow_up_time': '11:00',
  'default_telecaller': 'anjali',
  'quote_valid_days': 15,
  'calls': {'min_talk_seconds': 20, 'redial_minutes': 15, 'settle_time': '20:30'},
  'cadences': {
    'speed_to_lead': {
      'retry_hours': [1, 3],
      'days': [1, 3, 7],
      'nurture_days': 30,
      'rounds': 2,
    },
    'qualification': {
      'days': [2, 5, 10],
    },
    'visit_confirmation': {'minutes_before': 60, 'retry_minutes': 10},
    'proposal': {
      'days': [1, 3, 7, 15],
    },
    'nurture': {'whatsapp_days_before': 2},
  },
  'limits': {'attempts_per_day': 3, 'min_gap_minutes': 60, 'whatsapp_quiet_from': '21:00', 'whatsapp_quiet_to': '08:00'},
  'sla': {'first_call_minutes': 30, 'attempt_overdue_minutes': 120, 'outcome_missing_minutes': 30},
  'whatsapp': {
    'intro': 'Hello {name}, this is {staff} from {company}. Thank you for asking about rooftop solar under PM Surya Ghar. When is a good time to call you?',
    'bill_ask': 'Hello {name}, please send a photo of your latest electricity bill. It tells us the right size of system for your home. {staff}, {company}',
    'documents_list':
        'Hello {name}, for your solar application please keep these ready: Aadhaar card, PAN card, the latest electricity bill, the bank passbook or a cancelled cheque, and access to the roof. {staff}, {company}',
    'visit_confirm': 'Hello {name}, your site visit is confirmed for {visit}. {staff} from {company} will call you before coming.',
    'quote_follow_up':
        'Hello {name}, did you get a chance to look at quote {quote_no}? It is valid until {valid_until}. Happy to answer any question. {staff}, {company}',
    'nurture': 'Hello {name}, {staff} from {company} here. You had asked us to get back to you about rooftop solar. Is this a good time to talk?',
    'referral_ask': '',
  },
};

/// `settings.company` with only what is known; the rest stays empty rather than made up.
const Map<String, dynamic> demoCompany14 = {'name': 'ST Green Energy', 'address': 'Sanjay Place, Agra', 'phone': '', 'email': '', 'gstin': ''};

/// The office rules with the office pin set at Sanjay Place, 150 m around it.
const AttendanceRules demoRulesWithPin = AttendanceRules(office: OfficePin(lat: 27.19930, lng: 78.00550, radiusM: 150, name: 'Office, Sanjay Place'));

/// Install's proof: the installed kW is locked (the capacity check needs it); the after photos and the
/// inverter serial are the new default proof.
const List<ProofField> demoInstallProof = [
  ProofField(key: 'installed_kw', label: 'Installed kW', type: 'number', unit: 'kW', locked: true),
  ProofField(key: 'after_photos', label: 'After photos: panels, inverter, earthing, ACDB and DCDB', type: 'photo', min: 5),
  ProofField(key: 'inverter_serial', label: 'Inverter serial', type: 'text'),
];

/// Estimate paid's proof (note 16): the receipt photo, the estimate number, the amount and the date paid.
const List<ProofField> demoEstimateProof = [
  ProofField(key: 'receipt_photo', label: 'Receipt photo', type: 'photo', min: 1),
  ProofField(key: 'estimate_no', label: 'Estimate number', type: 'text'),
  ProofField(key: 'amount', label: 'Amount', type: 'number', unit: '₹'),
  ProofField(key: 'paid_on', label: 'Date paid', type: 'date'),
];

/// Install and Estimate paid with their proof, and one of the team's own steps (an Ask, no proof yet).
final RecipeStepInfo demoInstallStep = demoRecipe.firstWhere((s) => s.key == 'install').copyWith(proof: demoInstallProof);
final RecipeStepInfo demoEstimateStep = demoRecipe.firstWhere((s) => s.key == 'estimate_paid').copyWith(proof: demoEstimateProof);
const RecipeStepInfo demoCustomStep = RecipeStepInfo(
  key: 'custom_call_the_customer_about_the_agreement',
  stage: 'registration',
  stageName: 'Registration',
  stagePosition: 2,
  position: 7,
  title: 'Call the customer about the agreement',
  roleKey: 'telecaller',
  staffId: null,
  optional: false,
  dueDays: 1,
  appliesTo: 'all',
  kind: 'ask',
  custom: true,
);

/// demoOverrides with the Build 14 people, roles, rights and settings (Shravan by default).
List<Override> demoOverrides14({Staff me = demoShravan, Set<String>? rights}) => [
      ...demoOverrides(me: me, rights: rights),
      peopleProvider.overrideWith((ref) async => demoPeople14),
      rolesProvider.overrideWith((ref) async => demoRoles14),
      rightsCatalogueProvider.overrideWith((ref) async => demoRights14),
      personRightsProvider.overrideWith((ref) async => demoPersonRights),
      recipeStepsProvider.overrideWith((ref) async => [
            for (final s in demoRecipe)
              if (s.key == 'install')
                demoInstallStep
              else if (s.key == 'estimate_paid')
                demoEstimateStep
              else
                s,
          ]),
      rulesProvider.overrideWith((ref) async => demoRulesWithPin),
      settingValueProvider('crm').overrideWith((ref) async => demoCrm14),
      settingValueProvider('company').overrideWith((ref) async => demoCompany14),
      openWorkProvider('aryan').overrideWith((ref) async => (leads: 12, tasks: 30)),
      myPersonProvider.overrideWith((ref) async => demoPeople14.where((p) => p.id == me.id).firstOrNull),
    ];
