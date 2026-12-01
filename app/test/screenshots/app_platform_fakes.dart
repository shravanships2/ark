// Build 15, app-platform: the demo values for the new roles (the CEO, the Founder, the Operations manager), the
// attendance requests, office hours and holidays, places, the Drive test, the checklist field and the customers.
// Names are prefixed `platform` so they never meet another part's fakes. Times are office times as instants
// (`at` from fakes.dart), so the pictures read the same on any machine.
import 'package:arka/core/clock.dart';
import 'package:arka/modules/attendance/attendance_models.dart';
import 'package:arka/modules/attendance/attendance_repository.dart';
import 'package:arka/modules/attendance/attendance_requests.dart';
import 'package:arka/modules/customers/customers_models.dart';
import 'package:arka/modules/customers/customers_repository.dart';
import 'package:arka/modules/my_day/my_day_time.dart';
import 'package:arka/modules/people/people_repository.dart';
import 'package:arka/modules/settings/drive.dart';
import 'package:arka/modules/settings/office_hours.dart';
import 'package:arka/modules/settings/places.dart';
import 'package:arka/modules/settings/proof_rules.dart';
import 'package:arka/modules/settings/settings_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fakes.dart';

// ----- people and roles after the Build 15 migrations

/// Sonveer, the Founder: sees everything, read only, and approves attendance. Not tracked.
const Staff platformSonveer = Staff(id: 'sonveer', name: 'Sonveer', tracked: false);

/// Mukesh, the Operations manager (joining).
const Staff platformMukesh = Staff(id: 'mukesh', name: 'Mukesh', tracked: true);

/// The Founder's rights (the base migration).
const Set<String> platformFounderRights = {'view.all', 'attendance.view_all', 'attendance.approve'};

/// The Operations manager's rights (docs/build-15.md 4.1): the jobs, the money and the approvals; no leads.
const Set<String> platformOpsRights = {
  'jobs.all', 'jobs.reopen', 'jobs.loans', 'loans.files', 'documents.view', 'customers.edit', 'money.all', 'money.view',
  'money.refund', 'attendance.view_all', 'attendance.approve', 'tasks.give',
};

/// The CEO's rights: the owner role of Build 14 with Give tasks and plan trips.
const Set<String> platformCeoRights = {
  'people.manage', 'settings.edit', 'attendance.view_all', 'attendance.approve', 'customers.edit', 'leads.all', 'leads.assign',
  'jobs.all', 'jobs.cancel', 'jobs.reopen', 'money.all', 'money.refund', 'discount.unlimited', 'tasks.give', 'tasks.watch',
};

/// The catalogue with the two new rights: View everything (Team and Settings) and Give tasks and plan trips (Jobs).
final List<RightInfo> platformRights = [
  ...demoRights14,
  const RightInfo(key: 'tasks.give', area: 'jobs', position: 8, label: 'Give tasks and plan trips', detail: 'Give an outside task of a job to another person, and put other people\'s tasks on a trip'),
  const RightInfo(
    key: 'view.all',
    area: 'team',
    position: 6,
    label: 'View everything (read only)',
    detail: 'Every lead, job, task, payment, document and attendance record, with no button that changes anything',
  ),
];

/// The roles with the names Bharat uses: CEO (owner), Founder (new), Operations manager (manager).
const List<Role> platformRoles = [
  Role(id: 'r-owner', key: 'owner', name: 'CEO', isSystem: true, position: 1, rights: [
    'people.manage', 'settings.edit', 'attendance.view_all', 'attendance.approve', 'customers.edit', 'leads.all', 'leads.assign',
    'jobs.all', 'jobs.cancel', 'jobs.reopen', 'tasks.give', 'money.all', 'money.refund', 'discount.unlimited',
  ]),
  Role(id: 'r-founder', key: 'founder', name: 'Founder', isSystem: false, position: 2, rights: ['view.all', 'attendance.view_all', 'attendance.approve']),
  Role(id: 'r-manager', key: 'manager', name: 'Operations manager', isSystem: true, position: 3, rights: [
    'customers.edit', 'jobs.all', 'jobs.loans', 'loans.files', 'documents.view', 'jobs.reopen', 'tasks.give', 'money.all', 'money.view',
    'money.refund', 'attendance.view_all', 'attendance.approve',
  ]),
  Role(id: 'r-telecaller', key: 'telecaller', name: 'Telecaller', isSystem: false, position: 4,
      rights: ['attendance.view_all', 'customers.edit', 'leads.assign', 'leads.new', 'quotes.make']),
  Role(id: 'r-sales', key: 'sales_exec', name: 'Sales executive', isSystem: true, position: 5,
      rights: ['customers.edit', 'leads.assigned', 'quotes.make', 'money.collect']),
  Role(id: 'r-doc', key: 'doc_coordinator', name: 'Document coordinator', isSystem: false, position: 6,
      rights: ['customers.edit', 'jobs.all', 'documents.view', 'tasks.give']),
  Role(id: 'r-inventory', key: 'inventory', name: 'Inventory manager', isSystem: false, position: 7, rights: []),
  Role(id: 'r-install', key: 'installation_lead', name: 'Installation lead', isSystem: true, position: 8, rights: ['site_checks.do']),
  Role(id: 'r-installer', key: 'installer', name: 'Installer', isSystem: false, position: 9, rights: ['site_checks.do']),
  Role(id: 'r-bank', key: 'bank_coordinator', name: 'Bank coordinator', isSystem: false, position: 10, rights: ['jobs.loans', 'loans.files']),
];

Person _person(String id, String name, String phone, String roleId, {bool tracked = true, bool login = true, bool away = false, String? backup}) {
  final role = platformRoles.firstWhere((r) => r.id == roleId);
  return Person(
    id: id,
    name: name,
    phone: phone,
    roles: [role.name],
    roleIds: [role.id],
    roleKeys: [role.key],
    tracked: tracked,
    active: true,
    hasLogin: login,
    awayPreapproved: away,
    backupId: backup,
  );
}

/// The team of 13 Nov: Shravan has the CEO login only; Sonveer and Mukesh are added by the CEO.
final List<Person> platformPeople = [
  _person('shravan', 'Shravan', '9837012345', 'r-owner', tracked: false),
  _person('sonveer', 'Sonveer', '9837090123', 'r-founder', tracked: false),
  _person('mukesh', 'Mukesh', '9837091234', 'r-manager'),
  _person('anjali', 'Anjali', '9837023456', 'r-telecaller', backup: 'gaurav'),
  _person('aryan', 'Aryan', '9837034567', 'r-sales', backup: 'gaurav'),
  _person('gaurav', 'Gaurav', '9837045678', 'r-sales', backup: 'aryan'),
  _person('akansha', 'Akansha', '9837056789', 'r-doc'),
  _person('pankaj', 'Pankaj', '9837067890', 'r-inventory', login: false),
  _person('saurav', 'Saurav', '9837078901', 'r-install', away: true),
  _person('vishal', 'Vishal', '9837092345', 'r-installer', away: true),
];

// ----- attendance

/// Today's team (the Operations manager sees everyone's attendance).
final List<TeamDay> platformTeam = [
  TeamDay(name: 'Akansha', day: _att(10, 24, 'Office, Sanjay Place', late: 120)),
  TeamDay(name: 'Anjali', day: _att(9, 48, 'Office, Sanjay Place')),
  TeamDay(name: 'Aryan', day: _att(9, 4, 'Office, Sanjay Place')),
  TeamDay(name: 'Gaurav', day: _att(9, 52, 'Away, Shahganj, 3.1 km from the office', away: true, status: 'pending')),
  TeamDay(name: 'Mukesh', day: _att(9, 40, 'Office, Sanjay Place')),
  const TeamDay(name: 'Pankaj', day: null, staffId: 'pankaj'),
  TeamDay(name: 'Saurav', day: _att(8, 55, 'Away, Sikandra, 6.2 km from the office', away: true, status: 'approved')),
  TeamDay(name: 'Vishal', day: _att(9, 1, 'Away, Sikandra, 6.2 km from the office', away: true, status: 'approved')),
];

AttendanceDay _att(int h, int m, String place, {bool away = false, String? status, int late = 0}) => AttendanceDay(
      checkInAt: at(h, m),
      place: place,
      away: away,
      awayStatus: status,
      lateCountedMinutes: late,
      excused: false,
      checkOutAt: null,
      autoCheckOut: false,
    );

AttendanceRequest _req(String id, String staff, String kind, DateTime day, String reason, DateTime sent,
        {String? atTime, String? place, String status = 'pending', String? by, DateTime? decided}) =>
    AttendanceRequest(
      id: id,
      staffId: staff,
      kind: kind,
      day: day,
      reason: reason,
      status: status,
      createdAt: sent,
      atTime: atTime,
      place: place,
      decidedBy: by,
      decidedAt: decided,
    );

/// Three requests waiting (one of them Mukesh's own) and three decided this week.
final AttendanceRequests platformRequests = AttendanceRequests(
  waiting: [
    _req('q1', 'mukesh', 'late', DateTime.utc(2026, 10, 30), 'Torrent office first, for two estimates', at(8, 55), atTime: '11:30:00'),
    _req('q2', 'gaurav', 'away', DateTime.utc(2026, 10, 31), 'Survey at 10:15 in Lohamandi, on the way from my house',
        OfficeTime.daysLater(demoNow, -1, 18, 41), place: 'Lohamandi'),
    _req('q3', 'anjali', 'early_leave', DateTime.utc(2026, 11, 2), 'Family function', at(9, 12), atTime: '17:00:00'),
  ],
  decided: [
    _req('d1', 'saurav', 'early_leave', DateTime.utc(2026, 10, 29), 'Personal work', OfficeTime.daysLater(demoNow, -1, 11, 2),
        atTime: '17:30:00', status: 'approved', by: 'shravan', decided: OfficeTime.daysLater(demoNow, -1, 13, 20)),
    _req('d2', 'akansha', 'late', DateTime.utc(2026, 10, 28), 'Papers at the Torrent office on the way', OfficeTime.daysLater(demoNow, -2, 9, 40),
        status: 'approved', by: 'sonveer', decided: OfficeTime.daysLater(demoNow, -2, 10, 30)),
    _req('d3', 'aryan', 'away', DateTime.utc(2026, 10, 27), 'Working from home', OfficeTime.daysLater(demoNow, -3, 9, 50),
        place: 'Home, Kamla Nagar', status: 'declined', by: 'mukesh', decided: OfficeTime.daysLater(demoNow, -3, 10, 5)),
  ],
);

// ----- office hours, holidays, the limits

/// `settings.attendance` as the starting data seeds it, with the office pin.
const Map<String, dynamic> platformAttendance = {
  'timezone': 'Asia/Kolkata',
  'office_start': '10:00',
  'office_end': '19:00',
  'grace_minutes': 10,
  'late_counts_minutes': 120,
  'notice_after_late_days': 3,
  'alert_after_late_days': 5,
  'weekly_off': [0],
  'office': {'name': 'Office, Sanjay Place', 'lat': 27.1993, 'lng': 78.0055, 'radius_m': 150},
};

/// The holidays: two passed this year, four ahead (Diwali falls on a Sunday).
final List<Holiday> platformHolidays = [
  Holiday(day: DateTime.utc(2026, 10, 2), name: 'Gandhi Jayanti'),
  Holiday(day: DateTime.utc(2026, 10, 20), name: 'Dussehra'),
  Holiday(day: DateTime.utc(2026, 11, 8), name: 'Diwali'),
  Holiday(day: DateTime.utc(2026, 11, 9), name: 'Govardhan Puja'),
  Holiday(day: DateTime.utc(2026, 12, 25), name: 'Christmas'),
  Holiday(day: DateTime.utc(2027, 1, 26), name: 'Republic Day'),
];

/// `settings.crm` with the two new limits (note 27): a quote and a technical check, one working day each.
final Map<String, dynamic> platformCrm = {
  ...demoCrm14,
  'sla': {'first_call_minutes': 30, 'attempt_overdue_minutes': 120, 'outcome_missing_minutes': 30, 'quote_late_minutes': 540, 'check_late_minutes': 540},
};

// ----- places and the Drive test

const List<Place> platformPlaces = [
  Place(id: 'p1', kind: 'office', name: 'ST Green office, Sanjay Place', lat: 27.19930, lng: 78.00550, radiusM: 150),
  Place(id: 'p2', kind: 'discom', name: 'Torrent Power office', lat: 27.20114, lng: 78.00987, radiusM: 150),
  Place(id: 'p3', kind: 'bank', name: 'SBI, Sanjay Place branch', lat: 27.19811, lng: 78.00420, radiusM: 100),
  Place(id: 'p4', kind: 'bank', name: 'Bank of Baroda, Kamla Nagar branch', lat: 27.21562, lng: 78.02310, radiusM: 100),
  Place(id: 'p5', kind: 'other', name: 'Store, Lohamandi', lat: 27.18890, lng: 77.99710, radiusM: 100),
];

const DriveStatus platformDriveReady = DriveStatus(ready: true, account: 'developerstgreen@gmail.com', folder: 'Arka test uploads');
const DriveStatus platformDriveNotSet = DriveStatus(ready: false, missing: ['GOOGLE_REFRESH_TOKEN', 'DRIVE_FOLDER_ID']);

final DriveTest platformDriveTest = DriveTest(
  link: 'https://drive.google.com/file/d/1aB2cD3eF4gH5iJ6kL7mN8oP9qR/view',
  name: 'arka-drive-test-2026-10-30.txt',
  at: OfficeTime.at(demoDay, 9, 38),
);

// ----- the checklist field: the DVVNL file (12 Nov) and one item

const ProofField platformDvvnlFile = ProofField(
  key: 'dvvnl_file',
  label: 'Papers in the DVVNL file',
  type: 'checklist',
  items: [
    ChecklistItem(key: 'jcr', label: 'JCR', documentKind: 'jcr'),
    ChecklistItem(key: 'e_token', label: 'E-token', documentKind: 'e_token'),
    ChecklistItem(key: 'feasibility_letter', label: 'Feasibility letter', documentKind: 'feasibility_approval'),
    ChecklistItem(key: 'agreement', label: 'Agreement', documentKind: 'agreement'),
    ChecklistItem(key: 'aadhaar', label: 'Aadhaar', documentKind: 'aadhaar_front'),
    ChecklistItem(key: 'empanelment_letter', label: 'Empanelment letter', documentKind: 'empanelment_letter'),
    ChecklistItem(key: 'dcr', label: 'DCR', documentKind: 'dcr_certificate'),
    ChecklistItem(key: 'acknowledgement_letter', label: 'Acknowledgement letter', documentKind: 'acknowledgement_letter'),
    ChecklistItem(key: 'post_photo', label: 'Post photo', documentKind: 'post_photo'),
    ChecklistItem(key: 'electricity_bill', label: 'Electricity bill', documentKind: 'bill'),
  ],
);

// ----- customers

CustomerRow _customer(String id, String name, String phone, String area, String discom, String pay, String jobNo, String stage, String stageName,
        {double due = 0, int referred = 0, int tickets = 0, int wonDay = 1, int wonMonth = 10, int activeDay = 29, String? consumer}) =>
    CustomerRow(
      leadId: id,
      name: name,
      phone: phone,
      area: area,
      discom: discom,
      consumerNo: consumer,
      payWay: pay,
      jobId: 'job-$id',
      jobNo: jobNo,
      stage: stage,
      stageName: stageName,
      state: 'active',
      jobs: 1,
      moneyDue: due,
      wonAt: DateTime.utc(2026, wonMonth, wonDay, 6, 30),
      lastActivityAt: DateTime.utc(2026, 10, activeDay, 8, 0),
      referredLeads: referred,
      openTickets: tickets,
    );

final List<CustomerRow> platformCustomers = [
  _customer('c1', 'Rajendra Prasad Bhatt', '9837010015', 'Kamla Nagar', 'Torrent Power', 'bank_loan', 'STG_2026_043', 'net_meter', 'Net meter',
      referred: 2, tickets: 1, wonDay: 12, wonMonth: 9, activeDay: 30, consumer: '2100458812'),
  _customer('c2', 'Geeta Devi', '9837010021', 'Sikandra', 'DVVNL', 'own_funds', 'STG_2026_052', 'installation', 'Installation', due: 45000, wonDay: 6, activeDay: 29),
  _customer('c3', 'Anil Bansal', '9837010032', 'Sikandra', 'Torrent Power', 'own_funds', 'STG_2026_061', 'registration', 'Registration', due: 4500, wonDay: 14, activeDay: 28),
  _customer('c4', 'Harish Pal', '9837010043', 'Dayal Bagh', 'Torrent Power', 'own_funds', 'STG_2026_018', 'service', 'Service', referred: 1, tickets: 1, wonDay: 21, wonMonth: 6, activeDay: 27),
  _customer('c5', 'Kavita Rawat', '9837010054', 'Shahganj', 'DVVNL', 'bank_loan', 'STG_2026_064', 'booking', 'Booking', wonDay: 28, activeDay: 30),
  _customer('c6', 'Suresh Chandra', '9837010065', 'Sikandra', 'Torrent Power', 'own_funds', 'STG_2026_031', 'solar_on', 'Solar ON', due: 18750, wonDay: 2, wonMonth: 8, activeDay: 26),
  _customer('c7', 'Meena Agarwal', '9837010076', 'Balkeshwar', 'DVVNL', 'own_funds', 'STG_2026_024', 'subsidy', 'Subsidy', wonDay: 9, wonMonth: 7, activeDay: 22),
];

/// Rajendra Prasad Bhatt's page: a loan job at Net meter, the documents, the money with the bank's first part,
/// an open complaint and two referrals (one won).
final CustomerPage platformCustomerPage = CustomerPage(
  leadId: 'c1',
  row: platformCustomers.first,
  lead: const {
    'id': 'c1',
    'customer_id': 'cust1',
    'name': 'Rajendra Prasad Bhatt',
    'phones': ['9837010015'],
    'second_contact_name': 'Neha Bhatt',
    'second_contact_phone': '9837010016',
    'address': '14/2 Gailana Road',
    'area': 'Kamla Nagar',
    'landmark': 'the Shiv temple',
    'lat': 27.2153,
    'lng': 78.0213,
    'discom': 'Torrent Power',
    'consumer_no': '2100458812',
    'name_on_bill': 'Rajendra Prasad Bhatt',
    'sanctioned_kw': 3,
    'phase': 'single',
    'connection_type': 'Domestic',
    'monthly_units': 420,
    'monthly_bill': 3100,
    'pay_way': 'bank_loan',
    'loan_bank': 'SBI',
  },
  customer: const {'id': 'cust1', 'name': 'Rajendra Prasad Bhatt', 'phones': ['9837010015'], 'sanctioned_kw': 3, 'phase': 'single', 'category': 'Domestic'},
  jobs: [
    CustomerJob(
      id: 'job-c1',
      jobNo: 'STG_2026_043',
      customerId: 'cust1',
      stage: 'net_meter',
      stageLabel: 'Net meter',
      systemKw: 3,
      installedKw: 3.24,
      payWay: 'bank_loan',
      discom: 'Torrent Power',
      bookedAt: DateTime.utc(2026, 9, 12, 6, 30),
      stageSince: DateTime.utc(2026, 10, 26, 6, 0),
      nextStepTitle: 'Torrent survey',
    ),
  ],
  documents: const [
    CustomerDocument(id: 'd1', jobId: 'job-c1', kind: 'aadhaar_front', label: 'Aadhaar front', status: 'verified', required: true),
    CustomerDocument(id: 'd2', jobId: 'job-c1', kind: 'aadhaar_back', label: 'Aadhaar back', status: 'verified', required: true),
    CustomerDocument(id: 'd3', jobId: 'job-c1', kind: 'pan', label: 'PAN', status: 'verified', required: true),
    CustomerDocument(id: 'd4', jobId: 'job-c1', kind: 'bill', label: 'Electricity bill', status: 'verified', required: true),
    CustomerDocument(id: 'd5', jobId: 'job-c1', kind: 'passbook', label: 'Passbook', status: 'received', required: true),
    CustomerDocument(id: 'd6', jobId: 'job-c1', kind: 'agreement', label: 'Agreement', status: 'verified'),
    CustomerDocument(id: 'd7', jobId: 'job-c1', kind: 'dcr_certificate', label: 'DCR certificate', status: 'received'),
    CustomerDocument(id: 'd8', jobId: 'job-c1', kind: 'wcr', label: 'WCR', status: 'missing'),
  ],
  documentsShown: true,
  money: const [CustomerMoney(jobId: 'job-c1', planned: 41500, received: 41500, bankPlanned: 166000, bankReceived: 116200)],
  moneyShown: true,
  tickets: [
    CustomerTicket(
      id: 't14',
      ticketNo: 14,
      jobId: 'job-c1',
      kind: 'complaint',
      category: 'app_offline',
      description: 'The inverter app shows offline since Tuesday',
      openedAt: OfficeTime.daysLater(demoNow, -2, 12, 10),
      dueAt: OfficeTime.daysLater(demoNow, 0, 19, 0),
      ownerId: 'saurav',
    ),
  ],
  referrals: [
    CustomerReferral(leadId: 'l-ref1', name: 'Vinod Sharma', area: 'Kamla Nagar', stage: 'quote_sent', createdAt: DateTime.utc(2026, 10, 20, 5, 0)),
    CustomerReferral(leadId: 'l-ref2', name: 'Ritu Agrawal', area: 'Kamla Nagar', stage: 'won', status: 'won', createdAt: DateTime.utc(2026, 10, 2, 5, 0)),
  ],
  referredCount: 2,
  referredWon: 1,
);

// ----- the overrides

/// The Drive page's status, for a test that needs another than [platformDriveReady].
Override driveStatusProviderOverride(DriveStatus status) => driveStatusProvider.overrideWith((ref) async => status);

/// demoOverrides14 with the Build 15 team, roles and rights, and this part's pages (Shravan, CEO, by default).
List<Override> platformOverrides({Staff me = demoShravan, Set<String>? rights}) => [
      ...demoOverrides14(me: me, rights: rights ?? platformCeoRights),
      clockProvider.overrideWithValue(() => demoNow),
      peopleProvider.overrideWith((ref) async => platformPeople),
      rolesProvider.overrideWith((ref) async => platformRoles),
      rightsCatalogueProvider.overrideWith((ref) async => platformRights),
      personRightsProvider.overrideWith((ref) async => const {'anjali': {'leads.watch', 'tasks.watch'}}),
      myPersonProvider.overrideWith((ref) async => platformPeople.where((p) => p.id == me.id).firstOrNull),
      teamTodayProvider.overrideWith((ref) async => platformTeam),
      attendanceRequestsProvider.overrideWith((ref) async => platformRequests),
      settingValueProvider('attendance').overrideWith((ref) async => platformAttendance),
      settingValueProvider('crm').overrideWith((ref) async => platformCrm),
      holidaysProvider.overrideWith((ref) async => platformHolidays),
      placesProvider.overrideWith((ref) async => platformPlaces),
      driveStatusProvider.overrideWith((ref) async => platformDriveReady),
      customerListProvider.overrideWith((ref) async => platformCustomers),
      customerPageProvider('c1').overrideWith((ref) async => platformCustomerPage),
    ];
