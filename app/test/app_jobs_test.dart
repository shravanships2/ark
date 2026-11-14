import 'dart:io';
import 'dart:typed_data';

import 'package:arka/core/data/offline.dart';
import 'package:arka/core/data/photos.dart';
import 'package:arka/core/ui/arka_ui.dart';
import 'package:arka/modules/jobs/job_access.dart';
import 'package:arka/modules/jobs/job_outbox.dart';
import 'package:arka/modules/jobs/job_proof.dart';
import 'package:arka/modules/jobs/job_sections.dart';
import 'package:arka/modules/jobs/job_team.dart';
import 'package:arka/modules/jobs/job_waits.dart';
import 'package:arka/modules/jobs/jobs_models.dart';
import 'package:arka/modules/jobs/jobs_repository.dart';
import 'package:arka/modules/jobs/jobs_words.dart';
import 'package:arka/modules/jobs/running_job.dart';
import 'package:arka/modules/outside/outside_models.dart';
import 'package:arka/modules/outside/outside_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Build 15, app-jobs: the checklist proof, the answers of a check, issues that hold a step, Give to and
// its scopes, the outside work grouped by place and the trips, the outbox's sender for a Done kept on
// the phone, a running job, read only for View everything, and the steps as the recipe lays them.

/// Friday 30 October 2026, 9:41 am in India.
final now = DateTime.utc(2026, 10, 30, 4, 11);

DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);

StaffInfo person(String id, String name, List<String> roles, {bool active = true}) => StaffInfo(id: id, name: name, active: active, roleKeys: roles.toSet(), roleNames: roles);

final staff = {
  'shravan': person('shravan', 'Shravan', ['owner']),
  'sonveer': person('sonveer', 'Sonveer', ['founder']),
  'mukesh': person('mukesh', 'Mukesh', ['manager']),
  'akansha': person('akansha', 'Akansha', ['doc_coordinator']),
  'aryan': person('aryan', 'Aryan', ['sales_exec']),
  'pankaj': person('pankaj', 'Pankaj', ['inventory']),
  'saurav': person('saurav', 'Saurav', ['installation_lead']),
  'vishal': person('vishal', 'Vishal', ['installer']),
  'old': person('old', 'Ramesh', ['installer'], active: false),
};

JobRow row({String stage = 'net_meter', String payWay = 'own_funds', String discom = 'Torrent Power'}) => JobRow.fromMap({
      'id': 'j1',
      'job_no': 'STG_2026_061',
      'lead_id': 'l1',
      'customer_id': 'c1',
      'segment': 'residential',
      'variant': 'standard',
      'pay_way': payWay,
      'discom': discom,
      'system_kw': 3,
      'stage': stage,
      'stage_since': '2026-10-24T04:30:00Z',
      'state': 'active',
      'customer_name': 'Meena Agarwal',
      'customer_phones': ['9837010061'],
      'steps_open': 2,
      'booked_by': 'aryan',
      'booked_at': '2026-09-20T05:00:00Z',
    });

JobStep step(
  String key, {
  String stage = 'net_meter',
  int pos = 1,
  String kind = 'do',
  String status = 'todo',
  String owner = 'pankaj',
  DateTime? doneAt,
  List<ProofField> proof = const [],
  DateTime? waitSince,
  int? waitDays,
  DateTime? nextCheck,
  String? waitingOn,
}) =>
    JobStep(
      id: key,
      jobId: 'j1',
      recipeKey: key,
      stage: stage,
      position: pos,
      kind: kind,
      title: key,
      optional: false,
      status: status,
      ownerId: owner,
      doneAt: doneAt,
      doneBy: doneAt == null ? null : owner,
      proof: proof,
      waitSince: waitSince,
      waitDays: waitDays,
      nextCheckOn: nextCheck,
      waitingOn: waitingOn,
    );

RecipeStep recipe(String key, String stage, int pos, {String kind = 'do', String role = 'inventory', List<String> after = const [], String? place, int? waitDays, String applies = 'all'}) =>
    RecipeStep(key: key, stage: stage, position: pos, kind: kind, title: key, roleKey: role, optional: false, dueDays: 2, afterKeys: after, place: place, waitDays: waitDays, appliesTo: applies);

JobDetail detail(
  List<JobStep> steps, {
  JobRow? job,
  List<JobIssue> issues = const [],
  List<JobTask> tasks = const [],
  List<JobDocument> documents = const [],
  List<JobPerson> people = const [],
  Loan? loan,
}) =>
    JobDetail(
      job: job ?? row(),
      steps: steps,
      history: const [],
      people: people,
      documents: documents,
      payments: const [],
      collections: const [],
      loan: loan,
      cancellations: const [],
      tickets: const [],
      timeline: const [],
      issues: issues,
      tasks: tasks,
    );

JobContext ctx(
  JobDetail d, {
  String me = 'pankaj',
  Set<String> rights = const {'jobs.assigned'},
  Map<String, RecipeStep> recipes = const {},
  Map<String, OutboxItem> outbox = const {},
}) =>
    JobContext(
      detail: d,
      repo: () => throw StateError('no database in a unit test'),
      meId: me,
      rights: rights,
      staff: staff,
      names: StageNames.fallback,
      recipe: recipes,
      settings: const OpsSettings(),
      now: now,
      outbox: outbox,
    );

JobIssue issue({String id = 'i1', String stepId = 'loan_status', bool holds = true, String status = 'open', String fixer = 'aryan', DateTime? dueOn, DateTime? raisedAt, DateTime? resolvedAt}) => JobIssue(
      id: id,
      jobId: 'j1',
      stepId: stepId,
      source: 'bank',
      type: 'document_missing',
      note: 'PAN copy not attested',
      raisedBy: 'aryan',
      raisedAt: raisedAt ?? now.subtract(const Duration(days: 2)),
      fixerId: fixer,
      dueOn: dueOn,
      holdsStep: holds,
      status: status,
      resolvedAt: resolvedAt,
    );

OutsideTask outside(String task, String place, {String job = 'j1', String customer = 'Meena Agarwal', String owner = 'pankaj', DateTime? due, int? waiting, Object? carry, String? trip, String? name}) =>
    OutsideTask.fromMap({
      'task_id': task,
      'job_id': job,
      'job_no': 'STG_2026_0${job.hashCode % 90 + 10}',
      'customer': customer,
      'step_id': 's_$task',
      'step_title': 'Task $task',
      'place_key': place,
      'place_name': name,
      'carry': carry,
      'due_at': due?.toIso8601String(),
      'waiting_days': waiting,
      'owner_id': owner,
      'owner_name': staff[owner]?.name,
      'trip_id': trip,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the checklist proof (the DVVNL file, the bank file)', () {
    final file = ProofField.fromMap({
      'key': 'file',
      'label': 'The DVVNL file',
      'type': 'checklist',
      'required': true,
      'items': [
        {'key': 'jcr', 'label': 'JCR', 'document_kind': 'jcr'},
        {'key': 'e_token', 'label': 'E-token', 'document_kind': 'e_token'},
        {'key': 'empanelment', 'label': 'Empanelment letter'},
        {'label': 'no key, left out'},
      ],
    });

    test('reads its lines in order, with the document kind Arka keeps for each', () {
      expect(file.isChecklist, isTrue);
      expect(file.isTyped, isFalse);
      expect([for (final i in file.items) i.key], ['jcr', 'e_token', 'empanelment']);
      expect(file.items.first.documentKind, 'jcr');
      expect(file.items.last.documentKind, isNull);
      expect(checklistKeys([file, const ProofField(key: 'photo', label: 'Photo', type: 'photo')]), {'file'});
    });

    test('required means every line ticked, and the sheet names what is left', () {
      expect(proofIssue(file, null), (missing: true, words: 'every item of the DVVNL file ticked'));
      expect(proofIssue(file, ['jcr']), (missing: true, words: 'E-token and Empanelment letter ticked on the DVVNL file'));
      expect(proofIssue(file, ['jcr', 'e_token', 'empanelment']), isNull);
      expect(proofWords([file], {'file': <String>[]}), 'Needs every item of the DVVNL file ticked.');
      const optional = ProofField(key: 'file', label: 'File', type: 'checklist', items: [ChecklistItem(key: 'a', label: 'A')]);
      expect(proofIssue(optional, null), isNull);
    });

    test('more than three lines left are counted', () {
      final bank = ProofField.fromMap({
        'key': 'bank_file',
        'label': 'Bank file',
        'type': 'checklist',
        'required': true,
        'items': [for (var i = 1; i <= 12; i++) {'key': 'd$i', 'label': 'Document $i'}],
      });
      expect(proofIssue(bank, ['d1', 'd2'])?.words, '10 more items of the bank file ticked');
    });

    test('the draft ticks and unticks, and sends the ticked keys in the recipe order', () {
      final draft = ProofDraft(jobId: 'j1', stepId: 'dvvnl_file', fields: [file]);
      draft.tick('file', 'empanelment');
      draft.tick('file', 'jcr');
      expect(draft.values()['file'], ['jcr', 'empanelment']);
      draft.tick('file', 'jcr');
      expect(draft.values()['file'], ['empanelment']);
      expect(draft.problem(), 'Needs JCR and E-token ticked on the DVVNL file.');
      draft.tick('file', 'jcr');
      draft.tick('file', 'e_token');
      expect(draft.problem(), isNull);
      expect(draft.filled(file), isTrue);
      draft.dispose();
    });

    test('a kept checklist reads as a count, and its keys are never read as photos', () {
      expect(proofValueWords(file, ['jcr', 'e_token', 'empanelment']), 'All 3 ticked');
      expect(proofValueWords(file, ['jcr']), '1 of 3 ticked');
      expect(valuePhotos({'file': ['jcr', 'e_token']}, skip: {'file'}), isEmpty);
      expect(checkedKeys(['jcr', '', 3, 'e_token']), ['jcr', 'e_token']);
    });

    test('"In Arka" comes from the documents the job has received or verified', () {
      JobDocument doc(String kind, String status) => JobDocument(id: kind, kind: kind, label: kind, folder: 'documents', required: true, status: status);
      final d = detail(const [], documents: [doc('jcr', 'received'), doc('e_token', 'missing'), doc('bill', 'verified'), doc('pan', 'rejected')]);
      expect(ctx(d).inArkaKinds, {'jcr', 'bill'});
      expect(d.documentOf('jcr')?.kind, 'jcr');
      expect(d.documentOf('e_token'), isNull);
      expect(d.documentOf(null), isNull);
    });
  });

  group('the answers of a check (note 41)', () {
    final survey = step('torrent_survey', kind: 'check', waitSince: day(2026, 10, 26), waitDays: 7, nextCheck: day(2026, 11, 2));
    final loanStatus = step('loan_status', stage: 'payment', kind: 'check', owner: 'aryan', waitSince: day(2026, 10, 21), waitDays: 7, nextCheck: day(2026, 10, 29));
    final recipes = {
      'torrent_survey': recipe('torrent_survey', 'net_meter', 3, kind: 'check', place: 'torrent_office', waitDays: 7),
      'loan_status': recipe('loan_status', 'payment', 1, kind: 'check', role: 'sales_exec', place: 'bank', waitDays: 7),
    };

    test('a check offers Still waiting, Issue and Done; the loan status also Rejected, in the bank\'s words', () {
      expect(checkAnswers(survey, recipes['torrent_survey']), [CheckAnswer.waiting, CheckAnswer.issue, CheckAnswer.done]);
      expect(checkAnswers(loanStatus, recipes['loan_status']), [CheckAnswer.waiting, CheckAnswer.issue, CheckAnswer.done, CheckAnswer.rejected]);
      expect(isLoanStatusCheck(step('loan_sanctioned', kind: 'check'), null), isTrue);
      expect(checkAnswerWords(CheckAnswer.waiting, loan: true), 'Pending');
      expect(checkAnswerWords(CheckAnswer.issue, loan: true), 'Bank asked for something');
      expect(checkAnswerWords(CheckAnswer.done, loan: true), 'Approved');
      expect(checkAnswerWords(CheckAnswer.waiting, loan: false), 'Still waiting');
    });

    test('the next date in one tap: in 3 days, in a week, never on a Sunday', () {
      final friday = nextCheckChoices(now);
      expect([for (final c in friday) c.label], ['In 3 days', 'In a week']);
      expect(friday.first.day, day(2026, 11, 2));
      expect(friday.last.day, day(2026, 11, 6));
      // from Thursday 29 Oct, 3 days is Sunday 1 Nov: the office is shut, so Monday
      expect(nextCheckChoices(DateTime.utc(2026, 10, 29, 6)).first.day, day(2026, 11, 2));
      expect(officeDay(day(2026, 11, 1)), day(2026, 11, 2));
    });

    test('Still waiting needs a later date, Rejected a reason, Issue the issue', () {
      expect(checkProblem(CheckAnswer.waiting, now: now), 'Pick the next check date: in 3 days, in a week, or a date.');
      expect(checkProblem(CheckAnswer.waiting, now: now, nextOn: day(2026, 10, 30)), 'The next check is tomorrow or later.');
      expect(checkProblem(CheckAnswer.waiting, now: now, nextOn: day(2026, 10, 31)), isNull);
      expect(checkProblem(CheckAnswer.rejected, now: now, note: '  '), 'Say why the bank rejected it.');
      expect(checkProblem(CheckAnswer.rejected, now: now, note: 'CIBIL 590'), isNull);
      expect(checkProblem(CheckAnswer.issue, now: now), 'Say what the issue is.');
      expect(checkProblem(CheckAnswer.done, now: now), isNull);
    });

    test('job_step_check gets the next date only on Still waiting, and the issue only on Issue', () {
      expect(checkParams('s1', CheckAnswer.waiting, note: ' Manager on leave ', nextOn: day(2026, 11, 2)), {
        'p_step': 's1',
        'p_answer': 'waiting',
        'p_note': 'Manager on leave',
        'p_next_on': '2026-11-02',
        'p_issue': null,
      });
      expect(checkParams('s1', CheckAnswer.done, nextOn: day(2026, 11, 2))['p_next_on'], isNull);
      const raised = IssueInput(source: 'bank', type: 'document_missing', note: ' PAN not attested ', fixerId: 'aryan');
      final p = checkParams('s1', CheckAnswer.issue, issue: raised);
      expect(p['p_answer'], 'issue');
      expect((p['p_issue'] as Map)['type'], 'document_missing');
      expect((p['p_issue'] as Map)['note'], 'PAN not attested');
      expect((p['p_issue'] as Map)['holds'], isTrue);
      expect(checkParams('s1', CheckAnswer.rejected, note: 'CIBIL 590')['p_issue'], isNull);
    });

    test('a wait says who, since when, the days of the expected and the next check; past its days it is red', () {
      final c = ctx(detail([loanStatus], job: row(stage: 'payment', payWay: 'bank_loan'), loan: Loan.fromMap({'job_id': 'j1', 'step': 'sanction', 'bank': 'SBI', 'branch': 'Sanjay Place'})), me: 'aryan', recipes: recipes);
      final w = c.waitOfStep(loanStatus);
      expect(w.party, 'SBI Sanjay Place');
      expect(w.days, 9);
      expect(w.expected, 7);
      expect(w.over, isTrue);
      expect(w.checkDue, isTrue);
      expect(w.words(now), 'Waiting on SBI Sanjay Place · day 9 of 7 · check was due yesterday');
      final view = c.viewOf(loanStatus, open: true);
      expect(view.red, isTrue);
      expect(view.tag, '2 days over');
      expect(view.button, isTrue);
    });

    test('the job\'s status counts a wait of its own from when it started', () {
      final status = jobStatus(job: row(), waiting: survey, usualDays: 15, now: now, stageSteps: [survey]);
      expect(status.words, 'Day 4, usually 7');
      expect(status.health, JobHealth.waiting);
    });
  });

  group('issues hold their step (note 42)', () {
    final loanStatus = step('loan_status', stage: 'payment', kind: 'check', owner: 'aryan', waitSince: day(2026, 10, 27), waitDays: 7, nextCheck: day(2026, 11, 3));

    test('an open issue holds its step; a small one, a resolved one and a cancelled one do not', () {
      expect(issue().holds, isTrue);
      expect(issue(holds: false).holds, isFalse);
      expect(issue(status: 'resolved').holds, isFalse);
      expect(issue(status: 'cancelled').isCancelled, isTrue);
      final read = JobIssue.fromMap({'id': 'i9', 'job_id': 'j1', 'step_id': 's', 'source': 'discom', 'type': 'connection_dues', 'raised_at': '2026-10-28T05:00:00Z', 'status': 'open'});
      expect(read.holdsStep, isTrue);
      expect(read.dueOn, isNull);
    });

    test('while it holds, the step shows On hold and its owner has no Done', () {
      final held = ctx(detail([loanStatus], issues: [issue(dueOn: day(2026, 11, 2))]), me: 'aryan');
      expect(held.detail.holdOf('loan_status')?.id, 'i1');
      expect(held.canDoStep(loanStatus), isFalse);
      final view = held.viewOf(loanStatus, open: true);
      expect(view.tag, 'On hold: issue open');
      expect(view.check, ArkaCheckState.warn);
      expect(view.line, 'Document missing: Aryan fixes it by Mon 2 Nov');
      final small = ctx(detail([loanStatus], issues: [issue(holds: false)]), me: 'aryan');
      expect(small.canDoStep(loanStatus), isTrue);
      expect(small.viewOf(loanStatus, open: true).tag, 'Issue open');
    });

    test('the fixer is proposed from the type, and changes with Give to', () {
      expect(proposedFixer(type: 'document_missing', stepOwner: 'pankaj', salesId: 'aryan', documentsId: 'akansha'), 'aryan');
      expect(proposedFixer(type: 'co_applicant', stepOwner: 'pankaj', salesId: 'aryan', documentsId: 'akansha'), 'aryan');
      expect(proposedFixer(type: 'document_wrong', stepOwner: 'pankaj', salesId: 'aryan', documentsId: 'akansha'), 'akansha');
      expect(proposedFixer(type: 'other', stepOwner: 'pankaj', salesId: 'aryan', documentsId: 'akansha'), 'pankaj');
      expect(proposedFixer(type: 'document_missing', stepOwner: 'pankaj'), 'pankaj');
    });

    test('an issue needs where it came from, what is wrong and a line', () {
      expect(const IssueInput(source: '', type: 'other', note: 'x').problem, 'Pick where it came from.');
      expect(const IssueInput(source: 'bank', type: '', note: 'x').problem, 'Pick what is wrong.');
      expect(const IssueInput(source: 'bank', type: 'eligibility', note: '  ').problem, 'Say in a line what is wrong.');
      expect(const IssueInput(source: 'portal', type: 'document_wrong', note: 'Wrong PAN uploaded').problem, isNull);
      expect(sourceFor('bank:SBI|Sanjay Place'), 'bank');
      expect(sourceFor('torrent_office'), 'discom');
      expect(sourceFor('jansamarth'), 'portal');
      expect(sourceFor(null), isNull);
    });

    test('its age, and how long it held the job once resolved', () {
      expect(issueAge(issue(), now), 'open 2 days');
      expect(issueAge(issue(raisedAt: now), now), 'open since today');
      expect(issueAge(issue(status: 'resolved', raisedAt: DateTime.utc(2026, 10, 20, 5), resolvedAt: DateTime.utc(2026, 10, 24, 5)), now), 'held it 4 days');
      expect(issueLate(issue(dueOn: day(2026, 10, 29)), now), isTrue);
      expect(issueLate(issue(dueOn: day(2026, 10, 30)), now), isFalse);
    });

    test('raise from a step for whoever works the job; resolve for the fixer, a giver or the office', () {
      final c = ctx(detail([loanStatus], issues: [issue()]), me: 'aryan', rights: const {'money.collect'});
      expect(c.canRaiseIssue(loanStatus), isTrue);
      expect(c.canResolve(c.detail.issues.first), isTrue);
      expect(c.canGiveIssue(c.detail.issues.first), isFalse);
      final pankaj = ctx(c.detail, me: 'pankaj');
      expect(pankaj.canResolve(c.detail.issues.first), isFalse);
      final akansha = ctx(c.detail, me: 'akansha', rights: const {'jobs.all', 'tasks.give'});
      expect(akansha.canGiveIssue(c.detail.issues.first), isTrue);
      expect(akansha.canCancelIssue(c.detail.issues.first), isTrue);
    });
  });

  group('Give to (note 39)', () {
    test('the scopes follow the place: only this task, or all the job\'s bank or DISCOM tasks', () {
      expect(giveScopes('bank'), ['task', 'job_bank']);
      expect(giveScopes('bank:SBI|Sanjay Place'), ['task', 'job_bank']);
      expect(giveScopes('torrent_office'), ['task', 'job_discom']);
      expect(giveScopes('dvvnl_office'), ['task', 'job_discom']);
      expect(giveScopes('pm_portal'), ['task']);
      expect(giveScopes(null), ['task']);
      expect(giveScopeWords.keys, ['task', 'job_bank', 'job_discom']);
      expect(giveReasonWords.keys, ['going_there', 'free_today', 'away', 'busy', 'knows_officer', 'other']);
    });

    test('only holders of "Give tasks and plan trips" give; the people offered leave out the owner, the Founder and the inactive', () {
      expect(mayGive({'tasks.give'}), isTrue);
      expect(mayGive({'jobs.all', 'view.all'}), isFalse);
      expect([for (final s in giveTargets(staff, owner: 'pankaj')) s.id], ['akansha', 'aryan', 'mukesh', 'saurav', 'shravan', 'vishal']);
    });

    test('Give to shows on a step whose task the giver sees', () {
      final survey = step('torrent_survey', kind: 'check');
      const task = JobTask(id: 't1', kind: 'check', title: 'Torrent survey', status: 'open', refTable: 'job_steps', refId: 'torrent_survey', ownerId: 'pankaj');
      final d = detail([survey], tasks: [task]);
      expect(ctx(d, me: 'akansha', rights: const {'jobs.all', 'tasks.give'}).canGive(survey), isTrue);
      expect(ctx(d, me: 'pankaj').canGive(survey), isFalse);
      expect(ctx(detail([survey]), me: 'akansha', rights: const {'jobs.all', 'tasks.give'}).canGive(survey), isFalse);
      expect(ctx(d, me: 'akansha', rights: const {'jobs.all', 'tasks.give'}, recipes: {'torrent_survey': recipe('torrent_survey', 'net_meter', 1, place: 'torrent_office')}).giveScopesOf(survey), ['task', 'job_discom']);
    });

    test('the step\'s task is its check or job step task, never an issue\'s', () {
      const issueTask = JobTask(id: 't2', kind: 'issue', title: 'Fix', status: 'open', refTable: 'issues', refId: 'i1', ownerId: 'aryan');
      const stepTask = JobTask(id: 't3', kind: 'job_step', title: 'Do it', status: 'open', refTable: 'job_steps', refId: 's1', ownerId: 'pankaj');
      const checkTask = JobTask(id: 't4', kind: 'check', title: 'Check', status: 'open', refTable: 'job_steps', refId: 's1', ownerId: 'pankaj');
      expect(detail(const [], tasks: [issueTask, stepTask]).taskOf('s1')?.id, 't3');
      expect(detail(const [], tasks: [stepTask, checkTask]).taskOf('s1')?.id, 't4');
      expect(detail(const [], tasks: [issueTask]).taskOf('i1'), isNull);
    });
  });

  group('outside work and trips (note 40)', () {
    test('a row reads its carry list from a text or a list, and a bank place in words', () {
      final a = outside('a', 'bank:SBI|Sanjay Place', carry: 'The bank file; ₹2,500 for the margin');
      expect(a.carry, ['The bank file', '₹2,500 for the margin']);
      expect(a.placeName, 'SBI, Sanjay Place');
      expect(a.kind, 'bank');
      expect(outside('b', 'torrent_office', carry: ['Stamped agreement']).carry, ['Stamped agreement']);
      expect(outside('c', 'pm_portal').placeName, 'PM Surya Ghar portal');
      expect(placeNameOf('bank:|'), 'The bank');
      expect(placeBase('bank:PNB|Kamla Nagar'), 'bank');
    });

    test('the DVVNL file goes to the customer\'s subdivision for the JE\'s sign, then to the division office at Kamla Nagar', () {
      expect(placeNameOf('dvvnl_sub:Shahganj'), 'DVVNL Shahganj subdivision');
      expect(placeNameOf('dvvnl_sub:'), 'DVVNL subdivision (ask the customer)');
      expect(placeNameOf('dvvnl_division'), 'DVVNL division office, Kamla Nagar');
      expect(placeBase('dvvnl_sub:Shahganj'), 'dvvnl_subdivision');
      expect(placeKind('dvvnl_sub:Shahganj'), 'discom');
      expect(placeKind('dvvnl_division'), 'discom');
      expect(placeParty('dvvnl_subdivision'), 'DVVNL');
    });

    test('grouped by place by itself: the DISCOM offices, each bank branch, then the portals; inside, the earliest do-by first', () {
      final tasks = [
        outside('p1', 'pm_portal', due: DateTime.utc(2026, 11, 2, 5)),
        outside('b1', 'bank:SBI|Sanjay Place', due: DateTime.utc(2026, 10, 30, 5)),
        outside('t1', 'torrent_office', due: DateTime.utc(2026, 11, 4, 5)),
        outside('b2', 'bank:PNB|Kamla Nagar'),
        outside('t2', 'torrent_office', due: DateTime.utc(2026, 10, 29, 5), waiting: 9),
        outside('t3', 'torrent_office', waiting: 3),
        outside('j1', 'jansamarth'),
        outside('d1', 'dvvnl_office'),
      ];
      final groups = groupByPlace(tasks);
      expect([for (final g in groups) g.key], ['torrent_office', 'dvvnl_office', 'bank:PNB|Kamla Nagar', 'bank:SBI|Sanjay Place', 'pm_portal', 'jansamarth']);
      expect([for (final t in groups.first.tasks) t.taskId], ['t2', 't1', 't3']);
      expect(groups.first.dueCount(now), 1);
      expect(groups.first.longestWait, 9);
      expect(groups.first.tasks.first.late(now), isTrue);
      expect(groups[3].tasks.first.dueBy(now), isTrue);
    });

    test('one carry list for a trip: each thing once per job', () {
      final lines = carryList([
        outside('a', 'torrent_office', job: 'j1', carry: ['Stamped agreement', 'Estimate ₹2,500']),
        outside('b', 'torrent_office', job: 'j1', carry: ['stamped agreement']),
        outside('c', 'torrent_office', job: 'j2', customer: 'Rakesh Yadav', carry: ['Stamped agreement']),
      ]);
      expect([for (final l in lines) '${l.customer}: ${l.item}'], ['Meena Agarwal: Stamped agreement', 'Meena Agarwal: Estimate ₹2,500', 'Rakesh Yadav: Stamped agreement']);
    });

    test('a trip goes to one place, today or later; other people\'s tasks go on it only for a giver, who gives them for the trip', () {
      final mine = outside('a', 'torrent_office');
      final hers = outside('b', 'torrent_office', owner: 'akansha');
      final elsewhere = outside('c', 'bank:SBI|Sanjay Place');
      final today = day(2026, 10, 30);
      TripPlan plan(List<OutsideTask> t, {DateTime? on}) => TripPlan(staffId: 'pankaj', placeKey: 'torrent_office', day: on ?? today, tasks: t);
      expect(plan(const []).problem(mayGive: false, today: today), 'Tick at least one task for the trip.');
      expect(plan([mine, elsewhere]).problem(mayGive: true, today: today), 'A trip goes to one place. Tick tasks of this place only.');
      expect(plan([mine], on: day(2026, 10, 29)).problem(mayGive: false, today: today), 'Pick today or a later day.');
      expect(plan([mine, hers]).problem(mayGive: false, today: today), startsWith('Only your own tasks go on your trip.'));
      expect(plan([mine, hers]).problem(mayGive: true, today: today), isNull);
      expect([for (final t in plan([mine, hers]).given) t.taskId], ['b']);
      expect(plan([mine]).problem(mayGive: false, today: today), isNull);
    });

    test('a trip with its tasks; what is not finished stays with its owner', () {
      final trip = Trip.fromMap({'id': 'tr1', 'staff_id': 'pankaj', 'place_key': 'torrent_office', 'day': '2026-10-30', 'status': 'open', 'trip_tasks': [{'task_id': 'a'}, {'task_id': 'b'}]});
      expect(trip.open, isTrue);
      expect(trip.taskIds, ['a', 'b']);
      expect(trip.placeName, 'Torrent office');
      expect(Trip.fromMap({'id': 'tr2', 'status': 'done'}).open, isFalse);
      final tasks = [
        TripTask.fromMap({'id': 'a', 'title': 'Agreement stamped', 'status': 'done', 'ref_table': 'job_steps', 'ref_id': 's1'}),
        TripTask.fromMap({'id': 'b', 'title': 'Estimate paid', 'status': 'open'}, row: outside('b', 'torrent_office')),
      ];
      expect(tasks.first.stepId, 's1');
      expect(tasks.last.stepId, 's_b');
      expect([for (final t in unfinished(tasks)) t.taskId], ['b']);
    });

    test('the way to Plan a trip, and who sees Outside work read only', () {
      expect(planTripPath(place: 'bank:SBI|Sanjay Place', task: 't1'), '/outside/plan?place=bank%3ASBI%7CSanjay+Place&task=t1');
      expect(planTripPath(), '/outside/plan');
      expect(outsideReadOnly({'view.all', 'attendance.view_all'}), isTrue);
      expect(outsideReadOnly({'view.all', 'tasks.give'}), isFalse);
      expect(outsideReadOnly({'view.all', 'jobs.all'}), isFalse);
      expect(outsideReadOnly({'jobs.assigned'}), isFalse);
      expect(seesEveryonesWork({'tasks.give'}), isTrue);
      expect(seesEveryonesWork({'view.all'}), isTrue);
      expect(seesEveryonesWork({'jobs.assigned'}), isFalse);
    });
  });

  group('a Done kept on the phone (note 47)', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('arka_outbox_'));
    tearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    OutboxItem item({String? file, Map<String, dynamic> values = const {'amount': 2500}}) => OutboxItem(
          id: 'o1',
          kind: jobStepDoneKind,
          payload: {
            'job_id': 'j1',
            'step_id': 'estimate_paid',
            'title': 'Estimate paid',
            'values': values,
            'photos': [
              {'field': 'receipt_photo', 'file': file, 'path': 'j1/steps/estimate_paid/receipt_photo-1.jpg', 'at': '2026-10-30T04:00:00.000Z', 'lat': 27.19, 'lng': 78.01},
            ],
            'note': 'Paid at the counter',
          },
          files: [if (file != null) file],
          createdAt: now,
        );

    test('the sender uploads the photos first, then sends the Done with them, then moves the stage on, and clears the files', () async {
      final f = File('${dir.path}/photo-0.jpg')..writeAsBytesSync(Uint8List.fromList([1, 2, 3]));
      final calls = <String>[];
      Map<String, dynamic>? sent;
      final sender = StepDoneSender(
        upload: (path, jpeg, {lat, lng}) async {
          calls.add('upload $path ${jpeg.length} $lat');
          return StoredPhoto(path: path, at: now, lat: lat, lng: lng);
        },
        done: (stepId, {note, values}) async {
          calls.add('done $stepId $note');
          sent = values;
        },
        moveOn: (jobId) async {
          calls.add('move $jobId');
          return true;
        },
      );
      await sender.send(item(file: f.path));
      expect(calls, ['upload j1/steps/estimate_paid/receipt_photo-1.jpg 3 27.19', 'done estimate_paid Paid at the counter', 'move j1']);
      expect(sent!['amount'], 2500);
      expect(sent!['receipt_photo'], [
        {'path': 'j1/steps/estimate_paid/receipt_photo-1.jpg', 'at': '2026-10-30T04:00:00.000Z', 'lat': 27.19, 'lng': 78.01},
      ]);
      expect(f.existsSync(), isFalse);
    });

    test('a photo that went up on an earlier try is taken as there', () async {
      final f = File('${dir.path}/photo-0.jpg')..writeAsBytesSync(Uint8List.fromList([1]));
      var done = false;
      final sender = StepDoneSender(
        upload: (path, jpeg, {lat, lng}) async => throw Exception('StorageException(message: The resource already exists, statusCode: 409)'),
        done: (stepId, {note, values}) async => done = true,
        moveOn: (jobId) async => false,
      );
      await sender.send(item(file: f.path));
      expect(done, isTrue);
    });

    test('with no network the Done keeps waiting; a refusal stops it with the reason', () async {
      final box = Outbox();
      box.register(jobStepDoneKind, (i) async => throw const SocketException('Network is unreachable'));
      await box.add(jobStepDoneKind, {'job_id': 'j1', 'step_id': 'estimate_paid'});
      await box.flush();
      expect(box.waiting.value, hasLength(1));
      expect(box.waiting.value.single.refused, isFalse);
      expect(box.waiting.value.single.attempts, greaterThanOrEqualTo(1));

      box.register(jobStepDoneKind, (i) async => throw PostgrestException(message: 'issue_open'));
      await box.flush();
      final refused = box.waiting.value.single;
      expect(refused.refused, isTrue);
      expect(JobsRepository.explain(refused.error!), 'An open issue holds this step. Once the issue is resolved, the step can be done.');
      expect(outboxByStep(box.waiting.value, 'j1').keys, ['estimate_paid']);
      expect(outboxByStep(box.waiting.value, 'j2'), isEmpty);
      await box.dismiss(refused.id);
      expect(box.waiting.value, isEmpty);
      box.dispose();
    });

    test('a photo no longer on the phone refuses the Done', () async {
      final sender = StepDoneSender(
        upload: (path, jpeg, {lat, lng}) async => StoredPhoto(path: path, at: now),
        done: (stepId, {note, values}) async {},
        moveOn: (jobId) async => true,
      );
      await expectLater(sender.send(item(file: '${dir.path}/gone.jpg')), throwsA(isA<StateError>()));
    });

    test('queued without a folder (a test), the Done keeps its values and where each photo goes', () async {
      final box = Outbox();
      final queued = await queueStepDone(
        box,
        jobId: 'j1',
        stepId: 'estimate_paid',
        title: 'Estimate paid',
        values: const {'amount': 2500},
        photos: [PhonePhoto(field: 'receipt_photo', bytes: Uint8List.fromList([9]), path: 'j1/steps/estimate_paid/receipt_photo-2.jpg', at: now)],
        note: '  ',
      );
      expect(queued.kind, jobStepDoneKind);
      expect(queued.payload['values'], {'amount': 2500});
      expect((queued.payload['photos'] as List).single['path'], 'j1/steps/estimate_paid/receipt_photo-2.jpg');
      expect(queued.payload.containsKey('note'), isFalse);
      box.dispose();
    });

    test('a step waiting to send shows it, and has no Done until it is sent', () {
      final estimate = step('estimate_paid');
      final waiting = OutboxItem(id: 'o1', kind: jobStepDoneKind, payload: const {'job_id': 'j1', 'step_id': 'estimate_paid'}, files: const [], createdAt: now);
      final c = ctx(detail([estimate]), outbox: {'estimate_paid': waiting});
      expect(c.sending(estimate), isTrue);
      expect(c.canDoStep(estimate), isFalse);
      expect(c.viewOf(estimate, open: true).tag, 'Waiting to send');
      final refused = ctx(detail([estimate]), outbox: {'estimate_paid': waiting.copyWith(error: 'PostgrestException(message: proof_missing)')});
      expect(refused.canDoStep(estimate), isTrue);
      expect(refused.viewOf(estimate, open: true).tag, 'Not sent');
    });
  });

  group('a running job (note 49)', () {
    final today = day(2026, 10, 30);

    test('it needs the lead, the stage, the price, the bank amount on a loan, the booking amount on own funds', () {
      const own = RunningWon(price: 185000, payWay: 'own_funds', token: 5000);
      expect(runningJobProblem(leadId: null, stage: 'net_meter', won: own, receipts: const [], today: today), 'Pick the customer from the open leads.');
      expect(runningJobProblem(leadId: 'l1', stage: null, won: own, receipts: const [], today: today), 'Pick the stage the job has reached.');
      expect(runningJobProblem(leadId: 'l1', stage: 'net_meter', won: const RunningWon(price: null, payWay: 'own_funds'), receipts: const [], today: today), 'The price must be more than ₹0.');
      expect(runningJobProblem(leadId: 'l1', stage: 'net_meter', won: const RunningWon(price: 185000, payWay: 'bank_loan', bankAmount: 200000), receipts: const [], today: today),
          'A loan job needs the bank amount, up to the price.');
      expect(runningJobProblem(leadId: 'l1', stage: 'net_meter', won: const RunningWon(price: 185000, payWay: 'own_funds'), receipts: const [], today: today),
          'An own-funds job needs the booking amount that was paid.');
      expect(runningJobProblem(leadId: 'l1', stage: 'net_meter', won: own, receipts: const [], today: today), isNull);
    });

    test('each receipt has its date, today or before, and its reference', () {
      final later = RunningReceipt(kind: 'advance', amount: 50000, mode: 'cash', receivedOn: day(2026, 10, 31));
      expect(later.problem(today), 'The day it was received is today or before.');
      expect(RunningReceipt(kind: 'advance', amount: 50000, mode: 'upi', receivedOn: day(2026, 9, 2)).problem(today), 'UPI and bank transfers need the reference number.');
      final advance = RunningReceipt(kind: 'advance', amount: 50000, mode: 'upi', receivedOn: day(2026, 9, 2), reference: ' UPI6301 ');
      expect(advance.problem(today), isNull);
      expect(advance.toParams(), {'amount': 50000.0, 'mode': 'upi', 'kind': 'advance', 'payer': 'customer', 'details': {'reference': 'UPI6301'}, 'received_on': '2026-09-02'});
      final bank = RunningReceipt(kind: 'loan_disbursement', amount: 125000, mode: 'cash', receivedOn: day(2026, 10, 12), reference: 'UTR88');
      expect(bank.toParams()['payer'], 'bank');
      expect(bank.toParams()['mode'], 'bank_transfer');
      expect(runningJobProblem(leadId: 'l1', stage: 'net_meter', won: const RunningWon(price: 100000, payWay: 'own_funds', token: 5000), receipts: [advance, advance], today: today),
          'The money received from the customer is more than the price. Check the amounts.');
    });

    test('the Won is sent as lead_mark_won takes it', () {
      expect(const RunningWon(price: 185000, payWay: 'own_funds', token: 5000, tokenMode: 'cash').toParams(),
          {'price': 185000.0, 'pay_way': 'own_funds', 'token': 5000.0, 'token_mode': 'cash', 'segment': 'residential', 'variant': 'standard'});
      expect(const RunningWon(price: 185000, payWay: 'bank_loan', bankAmount: 166500).toParams()['bank_amount'], 166500.0);
    });
  });

  group('read only for View everything', () {
    final survey = step('torrent_survey', kind: 'check');
    final d = detail([survey], tasks: const [JobTask(id: 't1', kind: 'check', title: 'Torrent survey', status: 'open', refTable: 'job_steps', refId: 'torrent_survey', ownerId: 'pankaj')]);

    test('the Founder sees the job and no button that changes anything', () {
      final c = ctx(d, me: 'sonveer', rights: const {'view.all', 'attendance.view_all', 'attendance.approve'});
      expect(c.readOnly, isTrue);
      expect(c.acts, isFalse);
      expect(c.canDoStep(survey), isFalse);
      expect(c.canRaiseIssue(survey), isFalse);
      expect(c.canGive(survey), isFalse);
      expect(c.canAskCancel, isFalse);
      expect(c.canRecordReceipt, isFalse);
      expect(c.canPickLead, isFalse);
      expect(c.canAddPerson, isFalse);
      expect(c.canOpenTicket, isFalse);
      expect(c.addableSteps, isEmpty);
      expect(c.viewOf(survey, open: true).button, isFalse);
    });

    test('View everything with a jobs right, or on a job of one\'s own, acts as usual', () {
      expect(ctx(d, me: 'shravan', rights: const {'view.all', 'jobs.all', 'tasks.give'}).readOnly, isFalse);
      expect(ctx(d, me: 'pankaj', rights: const {'view.all'}).readOnly, isFalse);
    });

    test('the installation lead is picked by the CEO or the Operations manager before dispatch', () {
      final job = detail([step('dispatch', stage: 'installation')], job: row(stage: 'payment'));
      expect(ctx(job, me: 'shravan', rights: const {'jobs.all'}).canPickLead, isTrue);
      expect(ctx(job, me: 'mukesh', rights: const {'jobs.all'}).canPickLead, isTrue);
      expect(ctx(job, me: 'akansha', rights: const {'jobs.all'}).canPickLead, isFalse);
      final out = detail([step('dispatch', stage: 'installation', status: 'done', doneAt: now)], job: row(stage: 'installation'));
      expect(ctx(out, me: 'shravan', rights: const {'jobs.all'}).canPickLead, isFalse);
    });
  });

  group('the steps as the recipe lays them', () {
    final recipes = {
      'portal_upload': recipe('portal_upload', 'net_meter', 2, role: 'doc_coordinator', place: 'pm_portal'),
      'torrent_survey': recipe('torrent_survey', 'net_meter', 3, kind: 'check', after: ['portal_upload'], place: 'torrent_office', waitDays: 7, applies: 'torrent'),
      'estimate_paid': recipe('estimate_paid', 'net_meter', 4, after: ['torrent_survey'], place: 'torrent_office'),
      'jcr_submitted': recipe('jcr_submitted', 'solar_on', 3, after: ['jcr_made'], place: 'torrent_office'),
      'subsidy_redeem': recipe('subsidy_redeem', 'subsidy', 1, kind: 'check', role: 'doc_coordinator', after: ['jcr_submitted'], place: 'pm_portal', waitDays: 7),
      'bank_file_submitted': recipe('bank_file_submitted', 'registration', 8, role: 'sales_exec', place: 'bank', applies: 'bank_loan'),
      'loan_application': recipe('loan_application', 'registration', 6, role: 'doc_coordinator', place: 'jansamarth', applies: 'bank_loan'),
    };

    test('a step starts when the steps it comes after are done, or not on the job', () {
      final upload = step('portal_upload', pos: 2, owner: 'akansha');
      final survey = step('torrent_survey', pos: 3, kind: 'check');
      final estimate = step('estimate_paid', pos: 4);
      expect(afterMet(const ['portal_upload'], [upload, survey]), isFalse);
      expect(afterOpen(const ['portal_upload'], [upload, survey]).single.id, 'portal_upload');
      expect(afterMet(const ['dvvnl_file'], [upload, survey]), isTrue);
      final c = ctx(detail([upload, survey, estimate]), recipes: recipes);
      expect(c.started(survey), isFalse);
      expect(c.openNow(estimate), isFalse);
      expect(waitingStep([upload, survey, estimate], started: c.started)?.id, 'portal_upload');
      final view = c.viewOf(estimate, open: false);
      expect(view.line, 'Starts after torrent_survey · Pankaj');
    });

    test('the subsidy redeem opens at Solar ON, as soon as the JCR is submitted', () {
      final jcr = step('jcr_submitted', stage: 'solar_on', pos: 3, status: 'done', doneAt: now.subtract(const Duration(days: 2)));
      final redeem = step('subsidy_redeem', stage: 'subsidy', kind: 'check', owner: 'akansha');
      final c = ctx(detail([jcr, redeem], job: row(stage: 'solar_on')), me: 'akansha', recipes: recipes);
      expect(c.openNow(redeem), isTrue);
      expect(c.stepsFromOtherStages.map((s) => s.id), ['subsidy_redeem']);
      expect(c.currentSince(redeem), jcr.doneAt);
    });

    test('the loan track is the loan\'s own steps, in the order of the stages', () {
      final c = ctx(
        detail([
          step('bank_file_submitted', stage: 'registration', pos: 8, owner: 'aryan'),
          step('portal_upload', pos: 2),
          step('loan_application', stage: 'registration', pos: 6, owner: 'akansha'),
        ], job: row(stage: 'registration', payWay: 'bank_loan')),
        recipes: recipes,
      );
      expect([for (final s in loanSteps(c)) s.id], ['loan_application', 'bank_file_submitted']);
      expect(hasLoanSteps(c), isTrue);
    });

    test('the team is each stage\'s person from the stage now on, and the lead the job\'s own pick', () {
      final c = ctx(
        detail(
          [step('dispatch', stage: 'installation'), step('install', stage: 'installation', pos: 3, owner: 'saurav'), step('closure', stage: 'service', owner: 'pankaj')],
          job: row(stage: 'installation'),
          people: [JobPerson(staffId: 'vishal', role: 'installation_lead', addedAt: now), JobPerson(staffId: 'saurav', role: 'installer', addedAt: now)],
        ),
        recipes: {'install': recipe('install', 'installation', 3, role: 'installation_lead'), 'dispatch': recipe('dispatch', 'installation', 1)},
      );
      final team = teamFromSteps(c);
      expect([for (final r in team) '${r.stage} ${r.staffId}'], ['installation pankaj', 'installation saurav', 'service pankaj']);
      expect([for (final st in teamByStage(c, team)) st.stage], ['installation', 'service']);
      expect(installationLead(c, team), 'vishal');
      expect(installersOf(c, 'vishal'), ['saurav']);
      expect(crewLine(c, 'vishal'), 'Installation lead · Saurav installs with him');
      expect(teamWords(c, const TeamRow(stage: 'payment', stageName: 'Payment', roleKey: 'bank_coordinator', staffId: 'shravan', staffName: 'Shravan', source: 'ceo')),
          'Shravan, as nobody holds the bank coordinator role');
      expect([for (final s in leadChoices(staff)) s.id], ['saurav', 'vishal']);
    });

    test('a check step\'s button says Check now', () {
      expect(stepButtonWords(step('torrent_survey', kind: 'check')), 'Check now');
      expect(stepButtonWords(step('estimate_paid')), 'Done');
    });

    test('the place of a wait in words', () {
      expect(placeParty('torrent_office'), 'Torrent');
      expect(placeParty('bank', bank: 'SBI'), 'SBI');
      expect(placeParty(null, discom: 'DVVNL'), 'DVVNL');
      expect(partyOf(step('x', kind: 'check'), row(), place: 'pm_portal'), 'The portal');
      expect(phraseOf('JCR submitted to Torrent'), 'JCR submitted to Torrent');
      expect(phraseOf('Agreement made'), 'agreement made');
    });

    test('the new codes have plain words', () {
      for (final code in ['issue_open', 'next_check_required', 'not_a_check_step', 'not_an_outside_task', 'trip_not_open', 'stage_unknown']) {
        expect(JobsRepository.explain(PostgrestException(message: code)), isNot('That did not go through. Check the network and try again.'), reason: code);
      }
    });
  });
}
