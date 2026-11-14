// Fixed demo values for the Jobs screenshots: the 16 jobs of the Jobs and Board boards with their
// stages, steps, owners and money, and the full job pages the Job, Stage, Installation, Collect,
// CancelJob, Dispatch and SerialScanner boards draw. Nothing reaches the database.
import 'package:arka/modules/attendance/attendance_models.dart';
import 'package:arka/modules/jobs/jobs_models.dart';
import 'package:arka/modules/jobs/jobs_repository.dart';
import 'package:arka/modules/my_day/my_day_time.dart';
import 'package:arka/modules/outside/outside_models.dart';
import 'package:arka/modules/outside/outside_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fakes.dart';

// ----- people, as the jobs module reads them (staff with their role keys)

StaffInfo _staff(String id, String name, List<String> roleKeys, List<String> roleNames) =>
    StaffInfo(id: id, name: name, active: true, roleKeys: roleKeys.toSet(), roleNames: roleNames);

final Map<String, StaffInfo> demoJobStaff = {
  'shravan': _staff('shravan', 'Shravan', ['owner', 'manager'], ['Owner', 'Manager']),
  'anjali': _staff('anjali', 'Anjali', ['telecaller'], ['Telecaller']),
  'aryan': _staff('aryan', 'Aryan', ['sales_exec'], ['Sales executive']),
  'gaurav': _staff('gaurav', 'Gaurav', ['sales_exec'], ['Sales executive']),
  'akansha': _staff('akansha', 'Akansha', ['doc_coordinator'], ['Document coordinator']),
  'pankaj': _staff('pankaj', 'Pankaj', ['inventory'], ['Inventory manager']),
  'saurav': _staff('saurav', 'Saurav', ['installation_lead'], ['Installation lead']),
  'ravi': _staff('ravi', 'Ravi', ['installer'], ['Installer']),
  'mohan': _staff('mohan', 'Mohan', ['installer'], ['Installer']),
};

const Staff demoAkansha = Staff(id: 'akansha', name: 'Akansha', tracked: true);
const Staff demoPankaj = Staff(id: 'pankaj', name: 'Pankaj', tracked: true);
const Staff demoSaurav = Staff(id: 'saurav', name: 'Saurav', tracked: true);

const Set<String> demoDocRights = {'customers.edit', 'jobs.all', 'documents.view'};
const Set<String> demoInventoryRights = {'jobs.assigned', 'stock.manage', 'expenses.add'};
const Set<String> demoInstallerRights = {'jobs.assigned', 'site_checks.do'};

// ----- the recipe, as the migration seeds it (20261102090000_crm_and_jobs.sql and the 1 Nov fix)

RecipeStep _r(String key, String stage, int position, String kind, String title, String role, {bool optional = false, int days = 1, String applies = 'all', List<String> skip = const []}) =>
    RecipeStep(key: key, stage: stage, position: position, kind: kind, title: title, roleKey: role, optional: optional, dueDays: days);

final List<RecipeStep> _recipeList = [
  _r('token', 'booking', 1, 'do', 'Token with receipt photo', 'sales_exec', days: 0),
  _r('scan_documents', 'booking', 2, 'do', 'Scan Aadhaar, PAN, bill and passbook', 'sales_exec'),
  _r('updates_number', 'booking', 3, 'ask', 'The customer saves our updates number', 'sales_exec', days: 0),
  _r('verify_documents', 'booking', 4, 'do', 'Documents verified by the document coordinator', 'doc_coordinator', days: 2),
  _r('portal_register', 'registration', 1, 'do', 'Register on PM Surya Ghar', 'doc_coordinator'),
  _r('agreement_made', 'registration', 2, 'do', 'Agreement made', 'doc_coordinator'),
  _r('agreement_stamped', 'registration', 3, 'do', 'Agreement stamped at Torrent or DVVNL', 'inventory', days: 2),
  _r('agreement_sent', 'registration', 4, 'do', 'Stamped agreement uploaded on the portal', 'doc_coordinator'),
  _r('feasibility_report', 'registration', 5, 'do', 'Feasibility report with the survey photos (bank quotation on loan jobs)', 'doc_coordinator'),
  _r('agreement_approved', 'registration', 6, 'do', 'Approve the agreement from the consumer login, with the customer\'s one-time code', 'doc_coordinator'),
  _r('discom_feasibility', 'discom_approval', 1, 'check', 'Feasibility approval from Torrent or DVVNL', 'doc_coordinator', days: 15),
  _r('discom_fixes', 'discom_approval', 2, 'do', 'Fix tasks if needed, such as a name change or load enhancement', 'doc_coordinator', optional: true),
  _r('cash_before_dispatch', 'payment', 1, 'ask', '50% before dispatch', 'sales_exec', days: 0, applies: 'own_funds'),
  _r('loan_sanctioned', 'payment', 2, 'check', 'The loan sanctioned and checked by the bank', 'sales_exec', days: 7, applies: 'bank_loan'),
  _r('loan_balance', 'payment', 3, 'ask', 'The customer\'s balance, if any', 'sales_exec', days: 0, applies: 'bank_loan', optional: true),
  _r('dispatch', 'installation', 1, 'do', 'Dispatch list ticked, with a loading photo', 'inventory'),
  _r('serials', 'installation', 2, 'do', 'Scan panel and inverter serials', 'installation_lead'),
  _r('install', 'installation', 3, 'do', 'Install, after photos and stickers', 'installation_lead', days: 2),
  _r('install_check', 'installation', 4, 'do', 'Checked by the inventory manager', 'inventory'),
  _r('install_approve', 'installation', 5, 'do', 'Approved by the manager or owner', 'manager'),
  _r('wcr_signed', 'installation', 6, 'do', 'WCR signed', 'installation_lead', days: 0, applies: 'bank_loan'),
  _r('dcr_number', 'net_meter', 1, 'do', 'DCR certificate number', 'doc_coordinator', skip: ['give_it_up']),
  _r('portal_upload', 'net_meter', 2, 'do', 'Upload the installation on the portal', 'doc_coordinator'),
  _r('dvvnl_file', 'net_meter', 3, 'do', 'DVVNL: the file by hand (Torrent gets it automatically)', 'inventory', days: 2, applies: 'dvvnl'),
  _r('estimate_paid', 'net_meter', 4, 'do', 'Estimate paid', 'inventory', days: 2),
  _r('net_meter', 'net_meter', 5, 'check', 'Inspection and net meter', 'inventory', days: 15),
  _r('switch_on', 'solar_on', 1, 'do', 'Switch on after the DISCOM survey', 'inventory'),
  _r('handover', 'solar_on', 2, 'do', 'Handover, the customer signs', 'installation_lead'),
  _r('cash_last_15', 'solar_on', 3, 'ask', 'The last 15% if still due', 'sales_exec', days: 0, applies: 'own_funds', optional: true),
  _r('jcr_submitted', 'subsidy', 1, 'do', 'JCR submitted', 'doc_coordinator', days: 2, skip: ['give_it_up', 'commercial']),
  _r('central_subsidy', 'subsidy', 2, 'check', 'Central subsidy credited', 'doc_coordinator', days: 45, skip: ['give_it_up', 'commercial']),
  _r('state_subsidy', 'subsidy', 3, 'check', 'UP subsidy credited', 'doc_coordinator', days: 90, skip: ['give_it_up', 'commercial']),
  _r('closure', 'service', 1, 'do', 'Closure: money and the first bill checked', 'inventory', days: 45),
];

/// Which jobs a recipe step applies to (the migration's applies_to and skip_for, kept here by key).
const Map<String, String> _applies = {
  'cash_before_dispatch': 'own_funds',
  'cash_last_15': 'own_funds',
  'loan_sanctioned': 'bank_loan',
  'loan_balance': 'bank_loan',
  'wcr_signed': 'bank_loan',
  'dvvnl_file': 'dvvnl',
};
const Set<String> _subsidyOnly = {'jcr_submitted', 'central_subsidy', 'state_subsidy'};

final Map<String, RecipeStep> demoRecipe = {for (final r in _recipeList) r.key: r};

const List<String> _stages = ['booking', 'registration', 'discom_approval', 'payment', 'installation', 'net_meter', 'solar_on', 'subsidy', 'service'];

int _stagePos(String stage) => _stages.indexOf(stage) + 1;

/// A moment n office days before the demo clock, at a time of day.
DateTime ago(int days, [int hour = 10, int minute = 0]) => OfficeTime.daysLater(demoNow, -days, hour, minute);

/// A moment n office days after the demo clock.
DateTime later(int days, [int hour = 10, int minute = 0]) => OfficeTime.daysLater(demoNow, days, hour, minute);

String _iso(DateTime t) => t.toUtc().toIso8601String();

String _date(DateTime t) => OfficeTime.isoDay(OfficeTime.dayOf(t));

// ----- jobs

JobRow demoJob({
  required String id,
  required int seq,
  required String name,
  required num kw,
  required String discom,
  required String payWay,
  required String stage,
  required DateTime since,
  required String sales,
  String area = 'Dayal Bagh',
  String segment = 'residential',
  String state = 'active',
  int stepsOpen = 1,
  num? price,
  num? paid,
  DateTime? booked,
  String? netMeterNo,
  int? portalAge,
  List<String> phones = const ['9837010001'],
}) =>
    JobRow.fromMap({
      'id': id,
      'job_no': 'STG_2026_0${seq < 10 ? '0$seq' : seq}',
      'lead_id': 'lead_$id',
      'customer_id': 'cust_$id',
      'segment': segment,
      'variant': 'standard',
      'pay_way': payWay,
      'discom': discom,
      'system_kw': kw,
      'system_type': 'on_grid',
      'stage': stage,
      'stage_since': _iso(since),
      'state': state,
      'net_meter_no': netMeterNo,
      'tracking_code': 'a1b2c3$id',
      'booked_by': sales,
      'booked_at': _iso(booked ?? since),
      'customer_name': name,
      'customer_phones': phones,
      'customer_area': area,
      'sales_executive_name': demoJobStaff[sales]?.name,
      'stage_label': stage,
      'steps_open': stepsOpen,
      'portal_age_days': portalAge,
      'price': price,
      'paid_by_customer': paid,
    });

/// A done step: who, when, and what it recorded.
class Done {
  const Done(this.by, this.at, {this.value, this.proof, this.note});

  final String by;
  final DateTime at;
  final String? value;
  final String? proof;
  final String? note;
}

/// The owner of a recipe step on a job.
String _ownerOf(RecipeStep r, String sales) => switch (r.roleKey) {
      'sales_exec' => sales,
      'doc_coordinator' => 'akansha',
      'inventory' => 'pankaj',
      'installation_lead' => 'saurav',
      'manager' => 'shravan',
      _ => 'shravan',
    };

bool _onJob(RecipeStep r, JobRow job) {
  final applies = _applies[r.key];
  if (applies == 'own_funds' && job.isLoan) return false;
  if (applies == 'bank_loan' && !job.isLoan) return false;
  if (applies == 'dvvnl' && job.discom != 'DVVNL') return false;
  if (_subsidyOnly.contains(r.key) && (job.isCommercial || job.givesUpSubsidy)) return false;
  return true;
}

/// Every step of a job: stages before the current one done (by their owners, when the stage was
/// left), the current stage's steps done where [done] says so, the rest to do. [left] gives the day
/// each earlier stage was left; [check] the check date of an open Check step.
List<JobStep> demoSteps(
  JobRow job, {
  Map<String, Done> done = const {},
  Map<String, DateTime> left = const {},
  Map<String, DateTime> check = const {},
  Map<String, String> skipped = const {},
  bool onlyCurrent = false,
}) {
  final here = _stagePos(job.stage);
  final out = <JobStep>[];
  for (final r in _recipeList) {
    if (!_onJob(r, job)) continue;
    final pos = _stagePos(r.stage);
    if (onlyCurrent && r.stage != job.stage) continue;
    final owner = _ownerOf(r, job.bookedBy ?? 'aryan');
    final id = '${job.id}_${r.key}';
    if (pos < here) {
      final at = left[r.stage] ?? job.stageSince;
      out.add(JobStep(id: id, jobId: job.id, recipeKey: r.key, stage: r.stage, position: r.position, kind: r.kind, title: r.title, optional: r.optional, status: r.optional ? 'skipped' : 'done', ownerId: owner, doneBy: r.optional ? null : owner, doneAt: r.optional ? null : at, note: r.optional ? 'Not needed' : null));
      continue;
    }
    final d = done[r.key];
    final skip = skipped[r.key];
    out.add(JobStep(
      id: id,
      jobId: job.id,
      recipeKey: r.key,
      stage: r.stage,
      position: r.position,
      kind: r.kind,
      title: r.title,
      optional: r.optional,
      status: d != null ? 'done' : (skip != null ? 'skipped' : 'todo'),
      ownerId: owner,
      nextCheckOn: r.kind == 'check' && d == null ? check[r.key] : null,
      value: d?.value,
      proofPath: d?.proof,
      note: d?.note ?? skip,
      doneBy: d?.by,
      doneAt: d?.at,
    ));
  }
  return out;
}

PaymentStep _pay(String id, String jobId, int position, String kind, String label, num due, {String payer = 'customer', String? dueStage, bool isDue = false, DateTime? collectAt, String? collector, String? reason, num paid = 0, num verified = 0, String status = 'not_due'}) =>
    PaymentStep.fromMap({
      'id': id,
      'job_id': jobId,
      'position': position,
      'kind': kind,
      'label': label,
      'payer': payer,
      'amount_due': due,
      'due_stage': dueStage,
      'is_due': isDue,
      'collect_at': collectAt == null ? null : _iso(collectAt),
      'collector_id': collector,
      'promised_reason': reason,
      'on_hold': false,
      'amount_paid': paid,
      'amount_verified': verified,
      'status': status,
    });

// ----- the 16 running jobs of the Jobs board, at Friday 30 October

final JobRow geeta = demoJob(id: 'geeta', seq: 52, name: 'Geeta Devi', kw: 2, discom: 'DVVNL', payWay: 'bank_loan', stage: 'booking', since: ago(3, 11, 0), sales: 'aryan', area: 'Kamla Nagar', price: 120000, paid: 5000);
final JobRow vinod = demoJob(id: 'vinod', seq: 38, name: 'Vinod Rathore', kw: 4, discom: 'DVVNL', payWay: 'own_funds', stage: 'net_meter', since: ago(5, 10, 0), sales: 'gaurav', area: 'Sikandra', price: 240000, paid: 204000, portalAge: 34);
final JobRow rekha = demoJob(id: 'rekha', seq: 42, name: 'Rekha Mathur', kw: 3, discom: 'Torrent Power', payWay: 'own_funds', stage: 'installation', since: ago(3, 9, 0), sales: 'gaurav', area: 'Balkeshwar', price: 185000, paid: 157250, portalAge: 26);
final JobRow sudha = demoJob(id: 'sudha', seq: 21, name: 'Sudha Kapoor', kw: 3, discom: 'Torrent Power', payWay: 'bank_loan', stage: 'subsidy', since: ago(52, 10, 0), sales: 'gaurav', area: 'Shahganj', price: 185000, paid: 6000, portalAge: 92);
final JobRow naveen = demoJob(id: 'naveen', seq: 44, name: 'Naveen Goel', kw: 3, discom: 'DVVNL', payWay: 'bank_loan', stage: 'discom_approval', since: ago(19, 10, 0), sales: 'gaurav', area: 'Shahganj', state: 'cancel_asked', price: 180000, paid: 5000, booked: ago(29, 11, 0), portalAge: 24);
final JobRow asha = demoJob(id: 'asha', seq: 36, name: 'Asha Bhatnagar', kw: 5, discom: 'DVVNL', payWay: 'own_funds', stage: 'net_meter', since: ago(18, 10, 0), sales: 'gaurav', area: 'Kamla Nagar', price: 290000, paid: 246500, portalAge: 40);
final JobRow anil = demoJob(id: 'anil', seq: 51, name: 'Anil Bansal', kw: 3, discom: 'Torrent Power', payWay: 'own_funds', stage: 'registration', since: ago(1, 16, 0), sales: 'aryan', area: 'Sikandra', price: 170000, paid: 55000, booked: ago(4, 11, 30), portalAge: 1);
final JobRow harish = demoJob(id: 'harish', seq: 48, name: 'Harish Pal', kw: 4, discom: 'Torrent Power', payWay: 'own_funds', stage: 'booking', since: ago(16, 10, 0), sales: 'aryan', area: 'Dayal Bagh', price: 230000, paid: 5000);
final JobRow shiv = demoJob(id: 'shiv', seq: 40, name: 'Shiv Shakti Flour Mill', kw: 15, discom: 'DVVNL', payWay: 'own_funds', stage: 'payment', since: ago(4, 10, 0), sales: 'gaurav', area: 'Sikandra', segment: 'commercial', price: 750000, paid: 262500, portalAge: 20);
final JobRow prakash = demoJob(id: 'prakash', seq: 46, name: 'Prakash Mehra', kw: 5, discom: 'DVVNL', payWay: 'own_funds', stage: 'discom_approval', since: ago(9, 10, 0), sales: 'gaurav', area: 'Balkeshwar', price: 290000, paid: 101500, portalAge: 9);
final JobRow kavita = demoJob(id: 'kavita', seq: 45, name: 'Kavita Rawat', kw: 3, discom: 'Torrent Power', payWay: 'bank_loan', stage: 'net_meter', since: ago(6, 10, 0), sales: 'aryan', area: 'Shastripuram', price: 185000, paid: 6000, booked: ago(28, 11, 0), portalAge: 22);
final JobRow shalini = demoJob(id: 'shalini', seq: 50, name: 'Shalini Bhatia', kw: 3, discom: 'Torrent Power', payWay: 'bank_loan', stage: 'payment', since: ago(6, 10, 0), sales: 'aryan', area: 'Kamla Nagar', price: 185000, paid: 6000, portalAge: 12);
final JobRow omPrakash = demoJob(id: 'om', seq: 25, name: 'Om Prakash Sisodia', kw: 2, discom: 'DVVNL', payWay: 'own_funds', stage: 'subsidy', since: ago(30, 10, 0), sales: 'aryan', area: 'Kalindi Vihar', price: 120000, paid: 120000, portalAge: 70);
final JobRow rohit = demoJob(id: 'rohit', seq: 47, name: 'Rohit Khandelwal', kw: 5, discom: 'Torrent Power', payWay: 'own_funds', stage: 'installation', since: ago(0, 9, 0), sales: 'gaurav', area: 'Dayal Bagh', price: 250000, paid: 212500, portalAge: 14);
final JobRow suresh = demoJob(id: 'suresh', seq: 49, name: 'Suresh Chandra', kw: 2, discom: 'Torrent Power', payWay: 'bank_loan', stage: 'installation', since: ago(0, 9, 0), sales: 'aryan', area: 'Bodla', price: 125000, paid: 7000, portalAge: 13);
final JobRow dinesh = demoJob(id: 'dinesh', seq: 39, name: 'Dinesh Maheshwari', kw: 3, discom: 'Torrent Power', payWay: 'own_funds', stage: 'solar_on', since: ago(1, 10, 0), sales: 'aryan', area: 'Kamla Nagar', price: 185000, paid: 157250, portalAge: 30);

/// The current stage's steps of each job, as the list reads them.
final Map<String, List<JobStep>> _stageSteps = {
  'geeta': demoSteps(geeta, onlyCurrent: true, done: {'token': Done('aryan', ago(3, 11, 0)), 'scan_documents': Done('aryan', ago(3, 11, 0)), 'updates_number': Done('aryan', ago(3, 11, 0))}),
  'vinod': demoSteps(vinod, onlyCurrent: true, done: {'dcr_number': Done('akansha', ago(5, 10, 0), value: '1234567890123401'), 'portal_upload': Done('akansha', ago(5, 10, 0))}),
  'rekha': demoSteps(rekha, onlyCurrent: true, done: {'dispatch': Done('pankaj', ago(3, 9, 0)), 'serials': Done('saurav', ago(3, 9, 30))}),
  'sudha': demoSteps(sudha, onlyCurrent: true, done: {'jcr_submitted': Done('akansha', ago(52, 10, 0))}, check: {'central_subsidy': OfficeTime.dayOf(ago(7))}),
  'naveen': demoSteps(naveen, onlyCurrent: true, check: {'discom_feasibility': OfficeTime.dayOf(ago(4))}),
  'asha': demoSteps(asha, onlyCurrent: true, done: {'dcr_number': Done('akansha', ago(18, 10, 0), value: '1234567890123402'), 'portal_upload': Done('akansha', ago(18, 10, 0)), 'dvvnl_file': Done('pankaj', ago(18, 10, 0)), 'estimate_paid': Done('pankaj', ago(18, 10, 0))}, check: {'net_meter': OfficeTime.dayOf(ago(3))}),
  'anil': demoSteps(anil, onlyCurrent: true, done: {
    'portal_register': Done('akansha', ago(1, 10, 20), value: 'PMSG/UP/2026/100051', note: 'application number saved'),
    'agreement_made': Done('akansha', ago(1, 11, 0)),
    'agreement_stamped': Done('pankaj', ago(1, 14, 0)),
    'agreement_sent': Done('akansha', ago(1, 15, 30)),
    'feasibility_report': Done('akansha', ago(1, 16, 0), note: "photos from Aryan's survey"),
  }),
  'harish': demoSteps(harish, onlyCurrent: true, done: {'token': Done('aryan', ago(16)), 'scan_documents': Done('aryan', ago(15)), 'verify_documents': Done('akansha', ago(14))}),
  'shiv': demoSteps(shiv, onlyCurrent: true),
  'prakash': demoSteps(prakash, onlyCurrent: true, check: {'discom_feasibility': OfficeTime.dayOf(later(6))}),
  'kavita': demoSteps(kavita, onlyCurrent: true, done: {
    'dcr_number': Done('akansha', ago(8, 10, 0), value: '1234567890123456'),
    'portal_upload': Done('akansha', ago(8, 11, 0)),
    'estimate_paid': Done('pankaj', ago(6, 10, 0), proof: 'jobs/STG_2026_045/STG_2026_045_estimate_paid.jpg'),
  }, check: {'net_meter': OfficeTime.dayOf(later(3))}),
  'shalini': demoSteps(shalini, onlyCurrent: true, check: {'loan_sanctioned': OfficeTime.dayOf(later(1))}),
  'om': demoSteps(omPrakash, onlyCurrent: true, done: {'jcr_submitted': Done('akansha', ago(30)), 'central_subsidy': Done('akansha', ago(2))}, check: {'state_subsidy': OfficeTime.dayOf(later(60))}),
  'rohit': demoSteps(rohit, onlyCurrent: true),
  'suresh': demoSteps(suresh, onlyCurrent: true, done: {'dispatch': Done('pankaj', ago(0, 9, 10), proof: 'jobs/STG_2026_049/STG_2026_049_dispatch.jpg', note: '13 items: Solar panels, 545 W DCR × 4; Inverter, 2 kW on-grid × 1; Mounting structure, GI 1 set; DC cable 4 sq mm, red and black 40 m; AC cable 15 m; ACDB 1; DCDB 1; Earthing kit 3; Lightning arrester 1; MC4 connector pairs 4; Lugs, ties and tape 1 lot; Conduit pipe 20 m; Logo stickers 1 set'), 'serials': Done('saurav', ago(0, 9, 25), note: '4 panels: W580TP2610004461, W580TP2610004462, W580TP2610004463, W580TP2610004464; inverter: GW5K2610007712')}),
  'dinesh': demoSteps(dinesh, onlyCurrent: true, done: {'switch_on': Done('pankaj', ago(0, 9, 0))}),
};

/// The payment due now on each job, for those who see money, and the one that comes next.
final Map<String, PaymentStep> _dueNow = {
  'anil': _pay('anil_p2', 'anil', 2, 'booking', 'At booking', 54500, dueStage: 'booking', isDue: true, collectAt: later(3, 18, 0), collector: 'aryan', paid: 50000, status: 'collection_set'),
  'harish': _pay('harish_p2', 'harish', 2, 'booking', 'At booking', 75500, dueStage: 'booking', isDue: true, collector: 'aryan', status: 'due'),
  'shiv': _pay('shiv_p2', 'shiv', 2, 'before_dispatch', 'Before dispatch', 375000, dueStage: 'payment', isDue: true, collectAt: later(3, 11, 0), collector: 'gaurav', reason: 'after the festival', status: 'promised'),
  'kavita': _pay('kavita_p3', 'kavita', 3, 'bank_first', 'Bank payment', 179000, payer: 'bank', dueStage: 'installation', isDue: true, status: 'due'),
  'suresh': _pay('suresh_p3', 'suresh', 3, 'bank_first', 'Bank payment', 118000, payer: 'bank', dueStage: 'installation', isDue: true, status: 'due'),
};

final Map<String, PaymentStep> _dueNext = {
  'rekha': _pay('rekha_p4', 'rekha', 4, 'after_installation', 'After installation', 27750, dueStage: 'solar_on'),
  'prakash': _pay('prakash_p3', 'prakash', 3, 'before_dispatch', 'Before dispatch', 145000, dueStage: 'payment'),
  'shalini': _pay('shalini_p3', 'shalini', 3, 'bank_first', 'Bank payment', 179000, payer: 'bank', dueStage: 'installation'),
  'rohit': _pay('rohit_p4', 'rohit', 4, 'after_installation', 'After installation', 37500, dueStage: 'solar_on'),
  'dinesh': _pay('dinesh_p4', 'dinesh', 4, 'after_installation', 'After installation', 27750, dueStage: 'solar_on'),
  'vinod': _pay('vinod_p4', 'vinod', 4, 'after_installation', 'After installation', 36000, dueStage: 'solar_on'),
  'asha': _pay('asha_p4', 'asha', 4, 'after_installation', 'After installation', 43500, dueStage: 'solar_on'),
  'geeta': _pay('geeta_p3', 'geeta', 3, 'bank_first', 'Bank payment', 110000, payer: 'bank', dueStage: 'installation'),
};

const Map<String, ({String? bank, String? step})> _loans = {
  'geeta': (bank: 'SBI', step: 'pre_check'),
  'sudha': (bank: 'SBI', step: 'done'),
  'naveen': (bank: 'SBI', step: 'jan_samarth'),
  'kavita': (bank: 'SBI', step: 'wcr_bank_visit'),
  'shalini': (bank: 'SBI', step: 'sanction'),
  'suresh': (bank: 'SBI', step: 'wcr_bank_visit'),
};

final List<JobRow> demoJobRows = [geeta, vinod, rekha, sudha, naveen, asha, anil, harish, shiv, prakash, kavita, shalini, omPrakash, rohit, suresh, dinesh];

/// The list as the owner sees it: every job with its money.
List<JobListItem> demoJobItems({bool money = true}) => [
      for (final j in demoJobRows)
        JobsRepository.buildItem(
          money ? j : JobRow.fromMap({...jobMap(j), 'price': null, 'paid_by_customer': null}),
          _stageSteps[j.id] ?? const [],
          demoRecipe,
          now: demoNow,
          due: money ? _dueNow[j.id] : null,
          next: money ? _dueNext[j.id] : null,
          loan: _loans[j.id],
        ),
    ];

/// The list as Aryan sees it: the jobs he won, with their money.
List<JobListItem> demoJobItemsFor(String sales) => [for (final i in demoJobItems()) if (i.job.bookedBy == sales) i];

/// The map a row was made from, to change a field.
Map<String, dynamic> jobMap(JobRow j) => {
      'id': j.id,
      'job_no': j.jobNo,
      'lead_id': j.leadId,
      'customer_id': j.customerId,
      'segment': j.segment,
      'variant': j.variant,
      'pay_way': j.payWay,
      'discom': j.discom,
      'system_kw': j.systemKw,
      'system_type': j.systemType,
      'stage': j.stage,
      'stage_since': _iso(j.stageSince),
      'state': j.state,
      'net_meter_no': j.netMeterNo,
      'tracking_code': j.trackingCode,
      'booked_by': j.bookedBy,
      'booked_at': _iso(j.bookedAt),
      'customer_name': j.customerName,
      'customer_phones': j.customerPhones,
      'customer_area': j.customerArea,
      'sales_executive_name': j.salesExecutiveName,
      'stage_label': j.stageLabel,
      'steps_open': j.stepsOpen,
      'portal_age_days': j.portalAgeDays,
      'price': j.price,
      'paid_by_customer': j.paidByCustomer,
    };

// ----- the job pages

StageVisit _visit(String stage, DateTime entered, {DateTime? left, String by = 'akansha'}) => StageVisit(stage: stage, enteredAt: entered, enteredBy: by, leftAt: left);

JobPerson _person(String staff, String role, DateTime at) => JobPerson(staffId: staff, role: role, addedAt: at, addedBy: 'shravan');

JobDocument _doc(String jobId, String kind, String label, String status, {bool required = true, String folder = 'documents', DateTime? at, String by = 'aryan', String verifier = 'akansha'}) =>
    JobDocument(
      id: '${jobId}_$kind',
      kind: kind,
      label: label,
      folder: folder,
      required: required,
      status: status,
      filePath: status == 'missing' ? null : 'jobs/${jobId.toUpperCase()}/$kind.pdf',
      receivedBy: status == 'missing' ? null : by,
      receivedAt: status == 'missing' ? null : at,
      verifiedBy: status == 'verified' ? verifier : null,
      verifiedAt: status == 'verified' ? at : null,
    );

Collection _col(String id, String jobId, int receipt, String stepId, num amount, String mode, DateTime at, String by, {String state = 'verified', String? chequeNo, String? bank, DateTime? chequeDate, String? reference, String? heldBy}) =>
    Collection.fromMap({
      'id': id,
      'receipt_no': receipt,
      'job_id': jobId,
      'step_id': stepId,
      'payer': 'customer',
      'amount': amount,
      'mode': mode,
      'reference': reference,
      'receipt_path': mode == 'cash' ? 'jobs/$jobId/receipt_$receipt.jpg' : null,
      'cheque_no': chequeNo,
      'cheque_bank': bank,
      'cheque_date': chequeDate == null ? null : _date(chequeDate),
      'cheque_photo_path': chequeNo == null ? null : 'jobs/$jobId/cheque_$chequeNo.jpg',
      'state': state,
      'held_by': heldBy,
      'state_at': _iso(at),
      'collected_by': by,
      'collected_at': _iso(at),
    });

TimelineLine _line(int id, DateTime at, String kind, String summary, {String? by, String? note}) => TimelineLine(id: id, at: at, kind: kind, summary: summary, byStaff: by, note: note);

/// Kavita Rawat, STG-2026-045: the Job and JobWin boards. 3 kW on-grid, SBI loan, Shastripuram,
/// Torrent Power; at 6 Net meter, day 6 of 15; the loan at WCR and bank visit.
final JobDetail demoKavita = JobDetail(
  job: kavita,
  steps: demoSteps(
    kavita,
    left: {'booking': ago(28, 15, 0), 'registration': ago(22, 15, 0), 'discom_approval': ago(18, 12, 0), 'payment': ago(14, 12, 0), 'installation': ago(10, 16, 0)},
    done: {
      'dcr_number': Done('akansha', ago(8, 10, 0), value: '1234567890123456'),
      'portal_upload': Done('akansha', ago(8, 11, 0)),
      'estimate_paid': Done('pankaj', ago(6, 10, 0), proof: 'jobs/STG_2026_045/STG_2026_045_estimate_paid.jpg'),
    },
    check: {'net_meter': OfficeTime.dayOf(later(3))},
  ),
  history: [
    _visit('booking', ago(28, 11, 0), left: ago(22, 15, 0), by: 'aryan'),
    _visit('registration', ago(22, 15, 0), left: ago(18, 12, 0)),
    _visit('discom_approval', ago(18, 12, 0), left: ago(14, 12, 0)),
    _visit('payment', ago(14, 12, 0), left: ago(10, 16, 0)),
    _visit('installation', ago(10, 16, 0), left: ago(6, 10, 0), by: 'saurav'),
    _visit('net_meter', ago(6, 10, 0), by: 'pankaj'),
  ],
  people: [
    _person('aryan', 'sales_executive', ago(28, 11, 0)),
    _person('aryan', 'bank', ago(28, 11, 0)),
    _person('anjali', 'telecaller', ago(28, 11, 0)),
    _person('akansha', 'documents', ago(27, 10, 0)),
    _person('akansha', 'discom', ago(22, 10, 0)),
    _person('saurav', 'installation_lead', ago(10, 9, 0)),
    _person('pankaj', 'checker', ago(9, 10, 0)),
    _person('pankaj', 'discom', ago(8, 10, 0)),
    _person('shravan', 'approver', ago(9, 16, 0)),
  ],
  documents: [
    _doc('kavita', 'aadhaar_front', 'Aadhaar front', 'verified', at: ago(27, 10, 0)),
    _doc('kavita', 'aadhaar_back', 'Aadhaar back', 'verified', at: ago(27, 10, 0)),
    _doc('kavita', 'pan', 'PAN', 'verified', at: ago(27, 10, 0)),
    _doc('kavita', 'bill', 'Electricity bill', 'verified', at: ago(27, 10, 0)),
    _doc('kavita', 'passbook', 'Passbook or cancelled cheque', 'verified', at: ago(27, 10, 0)),
    _doc('kavita', 'photo', 'Photo', 'verified', at: ago(27, 10, 0)),
    _doc('kavita', 'ownership_proof', 'Ownership proof or NOC', 'verified', at: ago(27, 10, 0)),
    _doc('kavita', 'sanction_letter', 'Sanction letter', 'verified', folder: 'bank', at: ago(14, 12, 0)),
    _doc('kavita', 'wcr', 'WCR', 'received', folder: 'bank', at: ago(8, 12, 0), by: 'saurav'),
  ],
  payments: [
    _pay('kavita_p1', 'kavita', 1, 'token', 'Token', 5000, dueStage: 'booking', isDue: true, paid: 5000, verified: 5000, status: 'verified'),
    _pay('kavita_p2', 'kavita', 2, 'balance', 'Balance above the loan', 1000, dueStage: 'payment', isDue: true, paid: 1000, verified: 1000, status: 'verified'),
    _pay('kavita_p3', 'kavita', 3, 'bank_first', 'Bank payment', 179000, payer: 'bank', dueStage: 'installation', isDue: true, status: 'due'),
  ],
  collections: [
    _col('kavita_c2', 'kavita', 18, 'kavita_p2', 1000, 'upi', ago(14, 12, 0), 'aryan', reference: 'UPI629301'),
    _col('kavita_c1', 'kavita', 9, 'kavita_p1', 5000, 'upi', ago(28, 11, 0), 'aryan', reference: 'UPI618842'),
  ],
  loan: Loan.fromMap({
    'job_id': 'kavita',
    'step': 'wcr_bank_visit',
    'bank': 'SBI',
    'branch': 'Sanjay Place',
    'officer_name': 'R. K. Verma',
    'officer_phone': '9837099001',
    'pre_check': {'cibil': 742, 'age': 41},
    'e_token': 'JS26-77812',
    'sanction_amount': 179000,
    'loan_account_no': '40012345678',
    'sanctioned_on': _date(ago(14)),
    'bank_checked_on': _date(ago(2)),
    'wcr_sent_on': _date(ago(8)),
    'bank_visit_asked_on': _date(ago(6)),
    'next_check_on': _date(later(1)),
    'updated_by': 'aryan',
    'updated_at': _iso(ago(2, 17, 0)),
  }),
  cancellations: const [],
  tickets: const [],
  timeline: [
    _line(9, ago(6, 10, 5), 'step', 'Estimate paid at Torrent, receipt photo saved', by: 'pankaj'),
    _line(8, ago(6, 10, 0), 'stage', 'Moved to 6 Net meter', by: 'shravan'),
    _line(7, ago(8, 11, 0), 'step', 'Installation uploaded on the portal', by: 'akansha'),
    _line(6, ago(8, 10, 0), 'step', 'DCR certificate number saved', by: 'akansha'),
    _line(5, ago(9, 16, 0), 'step', 'Installation approved', by: 'shravan'),
    _line(4, ago(9, 10, 0), 'step', 'Installation checked: all good', by: 'pankaj', note: 'Earthing 3.2 ohm, stickers on.'),
    _line(3, ago(10, 16, 0), 'step', 'Installed 3.24 kW, after photos saved', by: 'saurav'),
    _line(2, ago(10, 9, 30), 'step', 'Serials scanned: 6 panels and the inverter', by: 'saurav'),
    _line(1, ago(10, 9, 0), 'step', 'Dispatch list ticked, 13 items, loading photo saved', by: 'pankaj'),
  ],
);

/// Anil Bansal, STG-2026-051: the Stage board (2 Registration, 5 of 6 done) and the Collect board.
final JobDetail demoAnil = JobDetail(
  job: anil,
  steps: demoSteps(
    anil,
    left: {'booking': ago(1, 16, 0)},
    done: {
      'portal_register': Done('akansha', ago(1, 10, 20), value: 'PMSG/UP/2026/100051', note: 'application number saved'),
      'agreement_made': Done('akansha', ago(1, 11, 0)),
      'agreement_stamped': Done('pankaj', ago(1, 14, 0)),
      'agreement_sent': Done('akansha', ago(1, 15, 30)),
      'feasibility_report': Done('akansha', ago(1, 16, 0), note: "photos from Aryan's survey"),
    },
  ),
  history: [_visit('booking', ago(4, 11, 30), left: ago(1, 16, 0), by: 'aryan'), _visit('registration', ago(1, 16, 0))],
  people: [_person('aryan', 'sales_executive', ago(4, 11, 30)), _person('anjali', 'telecaller', ago(4, 11, 30)), _person('akansha', 'documents', ago(3, 10, 0))],
  documents: [
    _doc('anil', 'aadhaar_front', 'Aadhaar front', 'verified', at: ago(3, 10, 0)),
    _doc('anil', 'aadhaar_back', 'Aadhaar back', 'verified', at: ago(3, 10, 0)),
    _doc('anil', 'pan', 'PAN', 'verified', at: ago(3, 10, 0)),
    _doc('anil', 'bill', 'Electricity bill', 'verified', at: ago(3, 10, 0)),
    _doc('anil', 'passbook', 'Passbook or cancelled cheque', 'verified', at: ago(3, 10, 0)),
    _doc('anil', 'photo', 'Photo', 'verified', at: ago(3, 10, 0)),
    _doc('anil', 'ownership_proof', 'Ownership proof or NOC', 'verified', at: ago(3, 10, 0)),
  ],
  payments: [
    _pay('anil_p1', 'anil', 1, 'token', 'Token', 5000, dueStage: 'booking', isDue: true, paid: 5000, verified: 5000, status: 'verified'),
    _pay('anil_p2', 'anil', 2, 'booking', 'At booking', 54500, dueStage: 'booking', isDue: true, collectAt: ago(0, 11, 30), collector: 'aryan', status: 'collection_set'),
    _pay('anil_p3', 'anil', 3, 'before_dispatch', 'Before dispatch', 85000, dueStage: 'payment'),
    _pay('anil_p4', 'anil', 4, 'after_installation', 'After installation', 25500, dueStage: 'solar_on'),
  ],
  collections: [_col('anil_c1', 'anil', 21, 'anil_p1', 5000, 'upi', ago(4, 11, 30), 'aryan', reference: 'UPI641120')],
  loan: null,
  cancellations: const [],
  tickets: const [],
  timeline: [
    _line(4, ago(1, 16, 0), 'step', 'Feasibility report with the survey photos', by: 'akansha'),
    _line(3, ago(1, 15, 30), 'step', 'Stamped agreement uploaded on the portal', by: 'akansha'),
    _line(2, ago(1, 14, 0), 'step', 'Agreement stamped at Torrent', by: 'pankaj'),
    _line(1, ago(1, 10, 20), 'step', 'Registered on PM Surya Ghar, PMSG/UP/2026/100051', by: 'akansha'),
  ],
);

/// Suresh Chandra, STG-2026-049: the Installation board. 2 kW, SBI loan, Bodla; dispatched and
/// scanned this morning, Saurav's team of 3 installing today.
final JobDetail demoSuresh = JobDetail(
  job: suresh,
  steps: demoSteps(
    suresh,
    left: {'booking': ago(13, 15, 0), 'registration': ago(10, 15, 0), 'discom_approval': ago(4, 12, 0), 'payment': ago(0, 9, 0)},
    done: {
      'dispatch': Done('pankaj', ago(0, 9, 10), proof: 'jobs/STG_2026_049/STG_2026_049_dispatch.jpg', note: '13 items: Solar panels, 545 W DCR × 4; Inverter, 2 kW on-grid × 1; Mounting structure, GI 1 set; DC cable 4 sq mm, red and black 40 m; AC cable 15 m; ACDB 1; DCDB 1; Earthing kit 3; Lightning arrester 1; MC4 connector pairs 4; Lugs, ties and tape 1 lot; Conduit pipe 20 m; Logo stickers 1 set'),
      'serials': Done('saurav', ago(0, 9, 25), note: '4 panels: W580TP2610004461, W580TP2610004462, W580TP2610004463, W580TP2610004464; inverter: GW5K2610007712'),
    },
  ),
  history: [
    _visit('booking', ago(16, 11, 0), left: ago(13, 15, 0), by: 'aryan'),
    _visit('registration', ago(13, 15, 0), left: ago(10, 15, 0)),
    _visit('discom_approval', ago(10, 15, 0), left: ago(4, 12, 0)),
    _visit('payment', ago(4, 12, 0), left: ago(0, 9, 0)),
    _visit('installation', ago(0, 9, 0), by: 'pankaj'),
  ],
  people: [
    _person('aryan', 'sales_executive', ago(16, 11, 0)),
    _person('akansha', 'documents', ago(15, 10, 0)),
    _person('saurav', 'installation_lead', ago(1, 17, 0)),
    _person('ravi', 'installer', ago(1, 17, 0)),
    _person('mohan', 'installer', ago(1, 17, 0)),
    _person('pankaj', 'discom', ago(10, 10, 0)),
  ],
  documents: const [],
  payments: [
    _pay('suresh_p1', 'suresh', 1, 'token', 'Token', 5000, dueStage: 'booking', isDue: true, paid: 5000, verified: 5000, status: 'verified'),
    _pay('suresh_p2', 'suresh', 2, 'balance', 'Balance above the loan', 2000, dueStage: 'payment', isDue: true, paid: 2000, verified: 2000, status: 'verified'),
    _pay('suresh_p3', 'suresh', 3, 'bank_first', 'Bank payment', 118000, payer: 'bank', dueStage: 'installation', isDue: true, status: 'due'),
  ],
  collections: const [],
  loan: Loan.fromMap({
    'job_id': 'suresh',
    'step': 'wcr_bank_visit',
    'bank': 'SBI',
    'branch': 'Bodla',
    'pre_check': {'cibil': 710, 'age': 52},
    'sanction_amount': 118000,
    'loan_account_no': '40012345699',
    'sanctioned_on': _date(ago(4)),
    'bank_checked_on': _date(ago(4)),
    'updated_by': 'aryan',
    'updated_at': _iso(ago(4, 15, 0)),
  }),
  cancellations: const [],
  tickets: const [],
  timeline: [
    _line(2, ago(0, 9, 25), 'step', 'Serials scanned: 4 panels and the inverter', by: 'saurav'),
    _line(1, ago(0, 9, 10), 'step', 'Dispatch list ticked, 13 items, loading photo saved', by: 'pankaj'),
  ],
);

/// Naveen Goel, STG-2026-044: the CancelJob board. Gaurav flagged it today at 11:20, loan rejected.
final JobDetail demoNaveen = JobDetail(
  job: naveen,
  steps: demoSteps(naveen, left: {'booking': ago(25, 15, 0), 'registration': ago(19, 10, 0)}, check: {'discom_feasibility': OfficeTime.dayOf(ago(4))}),
  history: [
    _visit('booking', ago(29, 11, 0), left: ago(25, 15, 0), by: 'gaurav'),
    _visit('registration', ago(25, 15, 0), left: ago(19, 10, 0)),
    _visit('discom_approval', ago(19, 10, 0)),
  ],
  people: [_person('gaurav', 'sales_executive', ago(29, 11, 0)), _person('akansha', 'documents', ago(28, 10, 0))],
  documents: const [],
  payments: [
    _pay('naveen_p1', 'naveen', 1, 'token', 'Token', 5000, dueStage: 'booking', isDue: true, paid: 5000, verified: 5000, status: 'verified'),
    _pay('naveen_p2', 'naveen', 2, 'bank_first', 'Bank payment', 175000, payer: 'bank', dueStage: 'installation'),
  ],
  collections: [_col('naveen_c1', 'naveen', 5, 'naveen_p1', 5000, 'upi', ago(29, 11, 0), 'gaurav', reference: 'UPI602211')],
  loan: Loan.fromMap({'job_id': 'naveen', 'step': 'jan_samarth', 'bank': 'SBI', 'branch': 'Shahganj', 'pre_check': {'cibil': 612, 'age': 47}, 'updated_by': 'gaurav', 'updated_at': _iso(ago(20))}),
  cancellations: [
    Cancellation(
      id: 'naveen_x1',
      reason: 'Loan rejected',
      stageReached: 'discom_approval',
      askedBy: 'gaurav',
      askedAt: ago(0, 11, 20),
      status: 'asked',
      note: 'SBI turned down the loan on his income papers. He does not want to pay in cash.',
    ),
  ],
  tickets: const [],
  timeline: [_line(1, ago(0, 11, 20), 'cancel', 'Customer wants to cancel: loan rejected', by: 'gaurav', note: 'SBI turned down the loan on his income papers. He does not want to pay in cash.')],
);

/// Rohit Khandelwal, STG-2026-047: the Dispatch and SerialScanner boards. 5 kW, Torrent, own funds;
/// packing today, Saurav's team.
final JobDetail demoRohit = JobDetail(
  job: rohit,
  steps: demoSteps(rohit, left: {'booking': ago(13, 15, 0), 'registration': ago(11, 15, 0), 'discom_approval': ago(5, 12, 0), 'payment': ago(0, 9, 0)}),
  history: [
    _visit('booking', ago(14, 11, 0), left: ago(13, 15, 0), by: 'gaurav'),
    _visit('registration', ago(13, 15, 0), left: ago(11, 15, 0)),
    _visit('discom_approval', ago(11, 15, 0), left: ago(5, 12, 0)),
    _visit('payment', ago(5, 12, 0), left: ago(0, 9, 0)),
    _visit('installation', ago(0, 9, 0), by: 'pankaj'),
  ],
  people: [_person('gaurav', 'sales_executive', ago(14, 11, 0)), _person('akansha', 'documents', ago(13, 10, 0)), _person('saurav', 'installation_lead', ago(1, 17, 0))],
  documents: const [],
  payments: [
    _pay('rohit_p1', 'rohit', 1, 'token', 'Token', 10000, dueStage: 'booking', isDue: true, paid: 10000, verified: 10000, status: 'verified'),
    _pay('rohit_p2', 'rohit', 2, 'booking', 'At booking', 77500, dueStage: 'booking', isDue: true, paid: 77500, verified: 77500, status: 'verified'),
    _pay('rohit_p3', 'rohit', 3, 'before_dispatch', 'Before dispatch', 125000, dueStage: 'payment', isDue: true, paid: 125000, verified: 125000, status: 'verified'),
    _pay('rohit_p4', 'rohit', 4, 'after_installation', 'After installation', 37500, dueStage: 'solar_on'),
  ],
  collections: const [],
  loan: null,
  cancellations: const [],
  tickets: const [],
  timeline: const [],
);

/// The kit Rohit's quote was made for: 9 panels of 545 W DCR, a 5 kW on-grid inverter, GI structure.
const KitLine demoRohitKit = KitLine(panelCount: 9, panelWatt: '545', panelBrand: 'Waaree', panelDcr: true, inverterKw: 5, inverterType: 'on_grid_string', inverterBrand: 'Growatt', structureMaterial: 'gi', systemType: 'on_grid');

/// Rohit's dispatch list as the board draws it: 10 of 13 packed; panels, conduit and stickers left.
DispatchList demoRohitDispatch() {
  var list = DispatchList.start(rohit, demoRohitKit);
  for (final key in ['inverter', 'structure', 'dc_cable', 'ac_cable', 'acdb', 'dcdb', 'earthing', 'arrester', 'mc4', 'lugs']) {
    list = list.toggle(key);
  }
  return list;
}

/// Rohit's serials as the scanner board draws them: 7 of 9 panels, one typed, one blocked (a repeat).
/// The dispatch board has the inverter scanned already ([inverter]).
SerialsState demoRohitSerials({bool inverter = false}) {
  var s = const SerialsState(entries: [], panelsWanted: 9);
  for (final (i, serial) in ['W580TP2610004461', 'W580TP2610004462', 'W580TP2610004463', 'W580TP2610004465'].indexed) {
    s = s.add(serial, what: 'panel', at: ago(0, 10, 55 + i), by: 'Saurav');
  }
  s = s.add('W580TP2610004463', what: 'panel', at: ago(0, 11, 0), by: 'Saurav');
  s = s.add('W580TP2610004466', what: 'panel', at: ago(0, 11, 1), by: 'Saurav', typed: true);
  s = s.add('W580TP2610004470', what: 'panel', at: ago(0, 11, 2), by: 'Saurav');
  s = s.add('W580TP2610004471', what: 'panel', at: ago(0, 11, 2), by: 'Saurav');
  if (inverter) s = s.add('GW5K2610007718', what: 'inverter', at: ago(0, 11, 3), by: 'Saurav');
  return s;
}

// ----- the overrides

/// Everything the Jobs screens read, replaced by the demo values: the list ([items], the owner's by
/// default), the job pages above, the stage words, the recipe, the team and Settings. The dispatch
/// picture has Rohit's inverter scanned ([inverterScanned]); the scanner's picture does not yet.
List<Override> demoJobsOverrides({List<JobListItem>? items, bool inverterScanned = false}) => [
      jobListProvider.overrideWith((ref) async => items ?? demoJobItems()),
      jobStageNamesProvider.overrideWith((ref) async => StageNames.fallback),
      jobRecipeProvider.overrideWith((ref) async => demoRecipe),
      jobStaffProvider.overrideWith((ref) async => demoJobStaff),
      jobSettingsProvider.overrideWith((ref) async => const OpsSettings()),
      jobDetailProvider('kavita').overrideWith((ref) async => demoKavita),
      jobDetailProvider('anil').overrideWith((ref) async => demoAnil),
      jobDetailProvider('suresh').overrideWith((ref) async => demoSuresh),
      jobDetailProvider('naveen').overrideWith((ref) async => demoNaveen),
      jobDetailProvider('rohit').overrideWith((ref) async => demoRohit),
      jobKitProvider('lead_rohit').overrideWith((ref) async => demoRohitKit),
      dispatchListProvider('rohit').overrideWith((ref) => demoRohitDispatch()),
      serialsProvider('rohit').overrideWith((ref) => demoRohitSerials(inverter: inverterScanned)),
    ];

// ----- Build 15: the job process of 12 and 13 Nov (docs/testing-notes.md). Shalini Bhatia's loan job at
// Payment: the JanSamarth application, the bank file of 12 documents and its submission done, the bank's
// approval a wait on the branch, and a small issue the branch raised; Vinod Rathore's DVVNL job at Net meter
// with the file of 10 documents being put together; the team; outside work with a trip; Add a running job.

Map<String, dynamic> _b15Field(String key, String label, String type, {bool required = true, List<Map<String, dynamic>>? items}) => {
      'key': key,
      'label': label,
      'type': type,
      'required': required,
      'min': type == 'photo' ? 1 : null,
      'unit': null,
      'options': null,
      'pattern': null,
      'locked': false,
      if (items != null) 'items': items,
    };

Map<String, dynamic> _b15Item(String key, String label, [String? kind]) => {'key': key, 'label': label, 'document_kind': kind};

final List<Map<String, dynamic>> b15BankFileItems = [
  _b15Item('digital_approval_letter', 'Digital approval letter (JanSamarth)', 'digital_approval_letter'),
  _b15Item('quotation', 'Quotation', 'quotation'),
  _b15Item('aadhaar', 'Aadhaar', 'aadhaar_front'),
  _b15Item('pan', 'PAN', 'pan'),
  _b15Item('bill', 'Electricity bill', 'bill'),
  _b15Item('empanelment_letter', 'Empanelment letter', 'empanelment_letter'),
  _b15Item('e_token', 'E-token (PM Surya Ghar portal)', 'e_token'),
  _b15Item('acknowledgement_letter', 'Acknowledgement letter', 'acknowledgement_letter'),
  _b15Item('feasibility_report', 'Feasibility report', 'feasibility_report'),
  _b15Item('pre_photo', 'Pre-photo of the site', 'pre_photo'),
  _b15Item('feasibility_approval', 'Approval of feasibility', 'feasibility_approval'),
  _b15Item('margin_receipt', "Receipt of the customer's own share", 'margin_receipt'),
];

final List<Map<String, dynamic>> b15DvvnlFileItems = [
  _b15Item('jcr', 'JCR', 'jcr'),
  _b15Item('e_token', 'E-token', 'e_token'),
  _b15Item('feasibility_letter', 'Feasibility letter', 'feasibility_approval'),
  _b15Item('agreement', 'Agreement', 'agreement'),
  _b15Item('aadhaar', 'Aadhaar', 'aadhaar_front'),
  _b15Item('empanelment_letter', 'Empanelment letter', 'empanelment_letter'),
  _b15Item('dcr', 'DCR certificate', 'dcr_certificate'),
  _b15Item('acknowledgement_letter', 'Acknowledgement letter', 'acknowledgement_letter'),
  _b15Item('post_photo', 'Post photo of the site', 'post_photo'),
  _b15Item('bill', 'Electricity bill', 'bill'),
];

final List<Map<String, dynamic>> _b15UploadProof = [
  _b15Field('uploaded', 'Uploaded from both logins', 'checklist', items: [
    _b15Item('vendor_login', 'From the vendor login'),
    _b15Item('consumer_login', "From the consumer login (the customer's one-time code)"),
  ]),
];

/// One step of a Build 15 job, as the database sends it.
JobStep _b15Step(JobRow j, String key, String stage, int position, String kind, String title, String owner,
        {String status = 'todo',
        DateTime? doneAt,
        String? doneBy,
        String? note,
        String? value,
        List<Map<String, dynamic>> proof = const [],
        Map<String, dynamic> values = const {},
        String? waitingOn,
        DateTime? waitSince,
        int? waitDays,
        DateTime? nextCheckOn,
        bool optional = false}) =>
    JobStep.fromMap({
      'id': '${j.id}_$key',
      'job_id': j.id,
      'recipe_key': key,
      'stage': stage,
      'position': position,
      'kind': kind,
      'title': title,
      'optional': optional,
      'status': status,
      'owner_id': owner,
      'value': value,
      'note': note,
      'done_by': status == 'done' ? (doneBy ?? owner) : null,
      'done_at': doneAt == null ? null : _iso(doneAt),
      'proof': proof,
      'values': values,
      'waiting_on': waitingOn,
      'wait_since': waitSince == null ? null : _iso(waitSince),
      'wait_days': waitDays,
      'next_check_on': nextCheckOn == null ? null : _date(nextCheckOn),
    });

JobTask _b15Task(String stepId, String title, String owner, DateTime due, {String kind = 'job_step'}) => JobTask.fromMap({
      'id': 'task_$stepId',
      'kind': kind,
      'title': title,
      'status': 'open',
      'ref_table': 'job_steps',
      'ref_id': stepId,
      'owner_id': owner,
      'due_at': _iso(due),
    });

/// The steps of a Torrent loan job at Payment, as the Build 15 recipe lays them out.
List<JobStep> _b15ShaliniSteps() {
  final j = shalini;
  JobStep done(String key, String stage, int pos, String kind, String title, String owner, DateTime at, {String? by, String? note, String? value, List<Map<String, dynamic>> proof = const [], Map<String, dynamic> values = const {}}) =>
      _b15Step(j, key, stage, pos, kind, title, owner, status: 'done', doneAt: at, doneBy: by, note: note, value: value, proof: proof, values: values);
  JobStep todo(String key, String stage, int pos, String kind, String title, String owner, {bool optional = false, List<Map<String, dynamic>> proof = const []}) =>
      _b15Step(j, key, stage, pos, kind, title, owner, optional: optional, proof: proof);
  return [
    done('token', 'booking', 20, 'do', 'Booking amount with receipt photo', 'aryan', ago(30, 11, 0), value: '5000'),
    done('scan_documents', 'booking', 30, 'do', 'Scan Aadhaar, PAN, bill and passbook', 'aryan', ago(30, 12, 0)),
    done('updates_number', 'booking', 40, 'ask', 'The customer saves our updates number', 'aryan', ago(30, 12, 10)),
    done('verify_documents', 'booking', 50, 'do', 'Documents verified by the document coordinator', 'akansha', ago(29, 15, 0)),
    done('portal_register', 'registration', 10, 'do', 'Register on PM Surya Ghar', 'akansha', ago(28, 11, 0), value: 'PMSG/UP/2026/100071'),
    done('agreement_made', 'registration', 40, 'do', 'Agreement made', 'akansha', ago(27, 12, 0)),
    done('agreement_stamped', 'registration', 50, 'do', 'Agreement stamped at Torrent or DVVNL', 'pankaj', ago(25, 13, 0)),
    done('agreement_sent', 'registration', 60, 'do', 'Stamped agreement uploaded on the portal', 'akansha', ago(25, 16, 0)),
    done('feasibility_report', 'registration', 70, 'do', 'Feasibility report with the survey photos (bank quotation on loan jobs)', 'akansha', ago(27, 15, 0)),
    done('agreement_approved', 'registration', 80, 'do', "Approve the agreement from the consumer login, with the customer's one-time code", 'akansha', ago(24, 11, 0)),
    done('discom_feasibility', 'discom_approval', 10, 'check', 'Feasibility approval from Torrent or DVVNL', 'akansha', ago(12, 11, 0), note: 'Approved on the portal'),
    done('jansamarth_apply', 'payment', 20, 'do', 'Loan application made on JanSamarth', 'akansha', ago(27, 16, 0)),
    done('bank_file', 'payment', 30, 'do', 'Bank file made and printed', 'akansha', ago(11, 12, 0),
        proof: [_b15Field('documents', 'The 12 documents of the bank file, each present', 'checklist', items: b15BankFileItems)],
        values: {'documents': [for (final i in b15BankFileItems) i['key']]}),
    done('bank_file_submitted', 'payment', 40, 'do', 'Bank file submitted at the bank', 'gaurav', ago(9, 12, 30), by: 'gaurav'),
    _b15Step(j, 'loan_sanctioned', 'payment', 50, 'check', 'Loan approved by the bank', 'aryan',
        waitingOn: 'SBI, Kamla Nagar (Mr. Bhardwaj, 9837030001)', waitSince: ago(9, 12, 30), waitDays: 30, nextCheckOn: later(1)),
    todo('loan_balance', 'payment', 60, 'ask', 'The margin money, if any', 'aryan', optional: true),
    todo('dispatch', 'installation', 10, 'do', 'Dispatch list ticked, with a loading photo', 'pankaj'),
    todo('serials', 'installation', 20, 'do', 'Scan panel and inverter serials', 'saurav'),
    todo('install', 'installation', 30, 'do', 'Install, after photos and stickers', 'saurav'),
    todo('install_check', 'installation', 40, 'do', 'Checked by the inventory manager', 'pankaj'),
    todo('install_approve', 'installation', 50, 'do', 'Approved by the manager or owner', 'shravan'),
    todo('wcr_signed', 'installation', 60, 'do', 'WCR signed', 'saurav'),
    todo('dcr_number', 'net_meter', 10, 'do', 'DCR certificate number', 'akansha'),
    todo('portal_upload', 'net_meter', 20, 'do', 'Installation details uploaded on the portal', 'akansha', proof: _b15UploadProof),
    todo('torrent_survey', 'net_meter', 30, 'check', 'Torrent survey', 'pankaj'),
    todo('estimate_paid', 'net_meter', 70, 'do', 'Estimate paid at the DISCOM', 'pankaj'),
    todo('net_meter', 'net_meter', 80, 'check', 'Net meter fitted by Torrent', 'pankaj'),
    todo('wcr_bank', 'net_meter', 90, 'do', 'WCR file submitted at the bank', 'aryan'),
    todo('switch_on', 'solar_on', 10, 'do', 'Plant switched on', 'pankaj'),
    todo('jcr_made', 'solar_on', 20, 'do', 'JCR made', 'akansha'),
    todo('jcr_submitted', 'solar_on', 30, 'do', 'JCR submitted to Torrent', 'pankaj'),
    todo('handover', 'solar_on', 50, 'do', 'Handover: warranty cards and remaining papers', 'pankaj'),
    todo('referral_ask', 'solar_on', 60, 'ask', 'Ask for referrals', 'aryan', optional: true),
    todo('subsidy_redeem', 'subsidy', 10, 'check', 'Subsidy redeemed on the portal', 'akansha'),
    todo('central_subsidy', 'subsidy', 30, 'check', 'Central subsidy (CFA) credited', 'akansha'),
    todo('state_subsidy', 'subsidy', 40, 'check', 'UP state subsidy credited', 'akansha'),
    todo('closure', 'service', 10, 'do', 'Closure: money and the first bill checked', 'pankaj'),
  ];
}

final JobDetail b15Shalini = JobDetail(
  job: shalini,
  steps: _b15ShaliniSteps(),
  history: [
    _visit('booking', ago(30, 11, 0), left: ago(28, 10, 0), by: 'aryan'),
    _visit('registration', ago(28, 10, 0), left: ago(24, 12, 0)),
    _visit('discom_approval', ago(24, 12, 0), left: ago(12, 11, 0)),
    _visit('payment', ago(12, 11, 0)),
  ],
  people: [
    _person('aryan', 'sales_executive', ago(30, 11, 0)),
    _person('anjali', 'telecaller', ago(30, 11, 0)),
    _person('akansha', 'documents', ago(29, 15, 0)),
    _person('pankaj', 'discom', ago(25, 13, 0)),
    _person('gaurav', 'bank', ago(9, 12, 30)),
  ],
  documents: [
    _doc('shalini', 'aadhaar_front', 'Aadhaar front', 'verified', at: ago(29, 15, 0)),
    _doc('shalini', 'pan', 'PAN', 'verified', at: ago(29, 15, 0)),
    _doc('shalini', 'bill', 'Electricity bill', 'verified', at: ago(29, 15, 0)),
    _doc('shalini', 'passbook', 'Passbook or cancelled cheque', 'verified', at: ago(29, 15, 0)),
    _doc('shalini', 'digital_approval_letter', 'Digital approval letter', 'received', folder: 'bank', at: ago(27, 17, 0), by: 'akansha'),
    _doc('shalini', 'feasibility_approval', 'Approval of feasibility', 'received', folder: 'bank', at: ago(12, 11, 0), by: 'akansha'),
  ],
  payments: [
    _pay('shalini_p1', 'shalini', 1, 'token', 'Booking amount', 5000, dueStage: 'booking', isDue: true, paid: 5000, verified: 5000, status: 'verified'),
    _pay('shalini_p2', 'shalini', 2, 'balance', 'Margin money before dispatch', 13500, dueStage: 'payment', isDue: true, paid: 1000, verified: 1000, status: 'due'),
    _pay('shalini_p3', 'shalini', 3, 'bank_first', 'Loan disbursement 1', 116550, payer: 'bank', dueStage: 'installation'),
    _pay('shalini_p4', 'shalini', 4, 'bank_last', 'Loan disbursement 2', 49950, payer: 'bank', dueStage: 'installation'),
  ],
  collections: [
    _col('shalini_c2', 'shalini', 31, 'shalini_p2', 1000, 'upi', ago(12, 12, 0), 'aryan', reference: 'UPI630112'),
    _col('shalini_c1', 'shalini', 22, 'shalini_p1', 5000, 'upi', ago(30, 11, 0), 'aryan', reference: 'UPI618990'),
  ],
  loan: Loan.fromMap({
    'job_id': 'shalini',
    'step': 'sanction',
    'bank': 'SBI',
    'branch': 'Kamla Nagar',
    'officer_name': 'Mr. Bhardwaj',
    'officer_phone': '9837030001',
    'pre_check': {'cibil': 742, 'age': 38},
    'e_token': 'JS26-80114',
    'next_check_on': _date(later(1)),
    'updated_by': 'aryan',
    'updated_at': _iso(ago(2, 17, 0)),
  }),
  cancellations: const [],
  tickets: const [],
  timeline: [
    _line(6, ago(2, 17, 0), 'wait', 'Loan approved by the bank: still waiting on SBI, Kamla Nagar, checked by Aryan; next check tomorrow', by: 'aryan',
        note: 'Manager on leave till Monday'),
    _line(5, ago(2, 17, 5), 'issue', 'Bank query: co-applicant needed on "Loan approved by the bank", raised by Aryan, with Aryan', by: 'aryan',
        note: 'The branch wants the son added as co-applicant; the file keeps moving'),
    _line(4, ago(9, 12, 30), 'wait', 'Loan approved by the bank: waiting on SBI, Kamla Nagar (Mr. Bhardwaj, 9837030001), first check in 7 days', by: 'gaurav'),
    _line(3, ago(9, 12, 30), 'step', 'Bank file submitted at the bank: done by Gaurav', by: 'gaurav'),
    _line(2, ago(10, 9, 0), 'given', '"Bank file submitted at the bank" given to Gaurav by Akansha: already going there', by: 'akansha'),
    _line(1, ago(11, 12, 0), 'step', 'Bank file made and printed: done by Akansha, 12 of 12 documents', by: 'akansha'),
  ],
  issues: [
    JobIssue.fromMap({
      'id': 'shalini_i1',
      'job_id': 'shalini',
      'step_id': 'shalini_loan_sanctioned',
      'source': 'bank',
      'type': 'co_applicant',
      'note': 'The branch wants the son added as co-applicant; the file keeps moving',
      'raised_by': 'aryan',
      'raised_at': _iso(ago(2, 17, 5)),
      'fixer_id': 'aryan',
      'due_on': _date(later(1)),
      'holds_step': false,
      'status': 'open',
    }),
  ],
  tasks: [
    _b15Task('shalini_loan_sanctioned', 'Loan approved by the bank: STG_2026_050, Shalini Bhatia', 'aryan', later(1, 11, 0), kind: 'check'),
    _b15Task('shalini_loan_balance', 'The margin money, if any: STG_2026_050, Shalini Bhatia', 'aryan', ago(12, 11, 0)),
  ],
);

final List<TeamRow> b15ShaliniTeam = [
  for (final r in [
    ['booking', 'Booking', 'sales_exec', 'aryan', 'Aryan', 'job'],
    ['booking', 'Booking', 'doc_coordinator', 'akansha', 'Akansha', 'rule'],
    ['registration', 'Registration', 'doc_coordinator', 'akansha', 'Akansha', 'rule'],
    ['registration', 'Registration', 'inventory', 'pankaj', 'Pankaj', 'rule'],
    ['discom_approval', 'DISCOM approval', 'doc_coordinator', 'akansha', 'Akansha', 'rule'],
    ['payment', 'Payment', 'doc_coordinator', 'akansha', 'Akansha', 'rule'],
    ['payment', 'Payment', 'sales_exec', 'aryan', 'Aryan', 'job'],
    ['installation', 'Installation', 'inventory', 'pankaj', 'Pankaj', 'rule'],
    ['installation', 'Installation', 'installation_lead', 'saurav', 'Saurav', 'rule'],
    ['installation', 'Installation', 'manager', 'shravan', 'Shravan', 'ceo'],
    ['net_meter', 'Net meter', 'doc_coordinator', 'akansha', 'Akansha', 'rule'],
    ['net_meter', 'Net meter', 'inventory', 'pankaj', 'Pankaj', 'rule'],
    ['net_meter', 'Net meter', 'sales_exec', 'aryan', 'Aryan', 'job'],
    ['solar_on', 'Solar ON', 'inventory', 'pankaj', 'Pankaj', 'rule'],
    ['solar_on', 'Solar ON', 'doc_coordinator', 'akansha', 'Akansha', 'rule'],
    ['subsidy', 'Subsidy', 'doc_coordinator', 'akansha', 'Akansha', 'rule'],
    ['service', 'Service', 'inventory', 'pankaj', 'Pankaj', 'rule'],
  ])
    TeamRow.fromMap({'stage': r[0], 'stage_name': r[1], 'role_key': r[2], 'staff_id': r[3], 'staff_name': r[4], 'source': r[5]}),
];

/// Vinod Rathore's DVVNL job at Net meter: the DCR number and the upload from both logins done; the DVVNL
/// file being put together (7 of its 10 documents ticked), then the JE's signature and the submission.
List<JobStep> _b15VinodSteps() {
  final j = vinod;
  final earlier = [
    for (final s in demoSteps(vinod, left: {'booking': ago(26, 15, 0), 'registration': ago(20, 15, 0), 'discom_approval': ago(14, 12, 0), 'payment': ago(11, 12, 0), 'installation': ago(5, 10, 0)}))
      if (const ['booking', 'registration', 'discom_approval', 'payment', 'installation'].contains(s.stage)) s,
  ];
  return [
    ...earlier,
    _b15Step(j, 'dcr_number', 'net_meter', 10, 'do', 'DCR certificate number', 'akansha', status: 'done', doneAt: ago(4, 11, 0), value: '2026000002811450'),
    _b15Step(j, 'portal_upload', 'net_meter', 20, 'do', 'Installation details uploaded on the portal', 'akansha', status: 'done', doneAt: ago(3, 12, 0),
        proof: _b15UploadProof, values: {'uploaded': ['vendor_login', 'consumer_login']}),
    _b15Step(j, 'dvvnl_file', 'net_meter', 40, 'do', 'DVVNL file made and handed over', 'akansha',
        proof: [
          _b15Field('subdivision', 'The customer\'s DVVNL subdivision, where the JE signs (ask the customer)', 'text'),
          _b15Field('documents', 'The 10 documents of the DVVNL file, each present', 'checklist', items: b15DvvnlFileItems),
        ]),
    _b15Step(j, 'dvvnl_file_signed', 'net_meter', 50, 'do', 'DVVNL file signed by the JE at the subdivision', 'pankaj'),
    _b15Step(j, 'dvvnl_file_submitted', 'net_meter', 60, 'do', 'Signed file submitted at DVVNL Kamla Nagar', 'pankaj'),
    _b15Step(j, 'switch_on', 'solar_on', 10, 'do', 'Plant switched on', 'pankaj'),
    _b15Step(j, 'cash_last_15', 'solar_on', 40, 'ask', 'Last 15% received', 'gaurav'),
    _b15Step(j, 'handover', 'solar_on', 50, 'do', 'Handover: warranty cards and remaining papers', 'pankaj'),
    _b15Step(j, 'subsidy_redeem_dvvnl', 'subsidy', 20, 'check', 'Subsidy redeemed on the portal', 'akansha'),
    _b15Step(j, 'central_subsidy', 'subsidy', 30, 'check', 'Central subsidy (CFA) credited', 'akansha'),
    _b15Step(j, 'state_subsidy', 'subsidy', 40, 'check', 'UP state subsidy credited', 'akansha'),
    _b15Step(j, 'closure', 'service', 10, 'do', 'Closure: money and the first bill checked', 'pankaj'),
  ];
}

final JobDetail b15Vinod = JobDetail(
  job: vinod,
  steps: _b15VinodSteps(),
  history: [
    _visit('booking', ago(30, 11, 0), left: ago(26, 15, 0), by: 'gaurav'),
    _visit('registration', ago(26, 15, 0), left: ago(20, 15, 0)),
    _visit('discom_approval', ago(20, 15, 0), left: ago(14, 12, 0)),
    _visit('payment', ago(14, 12, 0), left: ago(11, 12, 0)),
    _visit('installation', ago(11, 12, 0), left: ago(5, 10, 0), by: 'saurav'),
    _visit('net_meter', ago(5, 10, 0), by: 'akansha'),
  ],
  people: [
    _person('gaurav', 'sales_executive', ago(30, 11, 0)),
    _person('akansha', 'documents', ago(29, 15, 0)),
    _person('pankaj', 'discom', ago(20, 13, 0)),
    _person('saurav', 'installation_lead', ago(11, 9, 0)),
  ],
  documents: [
    _doc('vinod', 'aadhaar_front', 'Aadhaar front', 'verified', at: ago(29, 15, 0)),
    _doc('vinod', 'bill', 'Electricity bill', 'verified', at: ago(29, 15, 0)),
    _doc('vinod', 'agreement', 'Agreement', 'received', at: ago(20, 15, 0), by: 'akansha'),
    _doc('vinod', 'feasibility_approval', 'Feasibility letter', 'received', at: ago(14, 12, 0), by: 'akansha'),
    _doc('vinod', 'dcr_certificate', 'DCR certificate', 'received', at: ago(4, 11, 0), by: 'akansha'),
  ],
  payments: const [],
  collections: const [],
  loan: null,
  cancellations: const [],
  tickets: const [],
  timeline: const [],
  tasks: [
    _b15Task('vinod_dvvnl_file', 'DVVNL file made and handed over: STG_2026_038, Vinod Rathore', 'akansha', later(0, 18, 0)),
  ],
);

OutsideTask _out(String id, String jobId, String jobNo, String customer, String stepTitle, String place, String placeName, String owner,
        String ownerName, DateTime due, int waiting, {String? carry, String? trip}) =>
    OutsideTask.fromMap({
      'task_id': id,
      'job_id': jobId,
      'job_no': jobNo,
      'customer': customer,
      'step_id': '${jobId}_$id',
      'step_title': stepTitle,
      'place_key': place,
      'place_name': placeName,
      'carry': carry,
      'due_at': _iso(due),
      'waiting_days': waiting,
      'owner_id': owner,
      'owner_name': ownerName,
      'trip_id': trip,
    });

final List<OutsideTask> b15Outside = [
  _out('t1', 'anil', 'STG_2026_051', 'Anil Bansal', 'Agreement stamped at Torrent or DVVNL', 'torrent_office', 'Torrent office', 'pankaj', 'Pankaj',
      later(0, 12, 0), 1, carry: 'The agreement', trip: 'trip1'),
  _out('t2', 'kavita', 'STG_2026_045', 'Kavita Rawat', 'Torrent survey', 'torrent_office', 'Torrent office', 'pankaj', 'Pankaj', later(1, 11, 0), 6,
      carry: 'Application PMSG/UP/2026/100045', trip: 'trip1'),
  _out('t3', 'harish', 'STG_2026_048', 'Harish Pal', 'Name correction at the DISCOM', 'torrent_office', 'Torrent office', 'pankaj', 'Pankaj',
      later(3, 11, 0), 3, carry: 'The application and the fee'),
  _out('t4', 'vinod', 'STG_2026_038', 'Vinod Rathore', 'DVVNL file signed by the JE at the subdivision', 'dvvnl_sub:Shahganj',
      'DVVNL Shahganj subdivision', 'pankaj', 'Pankaj', later(2, 11, 0), 0, carry: 'The DVVNL file'),
  _out('t5', 'asha', 'STG_2026_036', 'Asha Bhatnagar', 'Signed file submitted at DVVNL Kamla Nagar', 'dvvnl_division',
      'DVVNL division office, Kamla Nagar', 'pankaj', 'Pankaj', later(1, 12, 0), 2, carry: 'The DVVNL file signed by the JE'),
  _out('t6', 'shalini', 'STG_2026_050', 'Shalini Bhatia', 'Loan approved by the bank', 'bank:SBI|Kamla Nagar', 'SBI, Kamla Nagar', 'aryan', 'Aryan',
      later(1, 11, 0), 9),
  _out('t7', 'sudha', 'STG_2026_021', 'Sudha Kapoor', 'WCR file submitted at the bank', 'bank:SBI|Kamla Nagar', 'SBI, Kamla Nagar', 'aryan', 'Aryan',
      later(2, 11, 0), 1, carry: 'The WCR file'),
  _out('t8', 'om', 'STG_2026_025', 'Om Prakash Sisodia', 'Subsidy redeemed on the portal', 'pm_portal', 'PM Surya Ghar portal', 'akansha', 'Akansha',
      later(0, 11, 0), 8),
  _out('t9', 'naveen', 'STG_2026_044', 'Naveen Goel', 'Loan application made on JanSamarth', 'jansamarth', 'JanSamarth portal', 'akansha', 'Akansha',
      later(0, 16, 0), 0),
];

final List<Trip> b15Trips = [
  Trip.fromMap({
    'id': 'trip1',
    'staff_id': 'pankaj',
    'place_key': 'torrent_office',
    'place_name': 'Torrent office',
    'day': _date(later(1)),
    'status': 'planned',
    'created_by': 'pankaj',
    'created_at': _iso(ago(0, 9, 0)),
    'trip_tasks': [
      {'task_id': 't1'},
      {'task_id': 't2'},
    ],
  }),
];

final List<OpenLead> b15OpenLeads = [
  OpenLead.fromMap({'id': 'lead_r1', 'name': 'Ramvir Singh Chauhan', 'phones': ['9837041188'], 'area': 'Shahganj', 'discom': 'Torrent Power', 'pay_way': 'own_funds', 'stage': 'quote_sent', 'suggested_kw': 4}),
  OpenLead.fromMap({'id': 'lead_r2', 'name': 'Meena Agarwal', 'phones': ['9837052210'], 'area': 'Kamla Nagar', 'discom': 'Torrent Power', 'pay_way': 'bank_loan', 'stage': 'survey_done', 'loan_bank': 'SBI', 'suggested_kw': 3}),
  OpenLead.fromMap({'id': 'lead_r3', 'name': 'Devendra Pal', 'phones': ['9837063345'], 'area': 'Etmadpur', 'discom': 'DVVNL', 'pay_way': 'own_funds', 'stage': 'contacted', 'suggested_kw': 5}),
];

/// The Build 15 screens' data: the two jobs, the team, outside work, the trip and the leads to start a job from.
List<Override> b15Overrides() => [
      ...demoJobsOverrides(),
      jobDetailProvider('shalini').overrideWith((ref) async => b15Shalini),
      jobDetailProvider('vinod').overrideWith((ref) async => b15Vinod),
      jobTeamProvider('shalini').overrideWith((ref) async => b15ShaliniTeam),
      jobTeamProvider('vinod').overrideWith((ref) async => const <TeamRow>[]),
      outsideWorkProvider(null).overrideWith((ref) async => b15Outside),
      for (final who in ['pankaj', 'aryan', 'akansha', 'shravan'])
        outsideWorkProvider(who).overrideWith((ref) async => [for (final t in b15Outside) if (t.ownerId == who) t]),
      tripsProvider.overrideWith((ref) async => b15Trips),
      for (final t in b15Outside)
        outsideAlongProvider(t.taskId).overrideWith((ref) async => [for (final o in b15Outside) if (o.placeKey == t.placeKey && o.taskId != t.taskId) o]),
      openLeadsProvider.overrideWith((ref) async => b15OpenLeads),
    ];
