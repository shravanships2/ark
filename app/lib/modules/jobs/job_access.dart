import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/offline.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_models.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart';
import 'job_outbox.dart';
import 'job_waits.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_words.dart';

/// One job as the signed-in person sees it: the rows, the names, and who may do what. The buttons follow
/// the database functions (SCHEMA.md "Who") and the owner's process decisions of 1 Nov: a step belongs
/// to one person, who ticks it with the proof it needs; nobody else ticks or skips someone's step; the
/// owner and the manager close a stage from the top. The database still decides, and its refusals show
/// in plain words.
class JobContext {
  const JobContext({
    required this.detail,
    required JobsRepository Function() repo,
    required this.meId,
    required this.rights,
    required this.staff,
    required this.names,
    required this.recipe,
    required this.settings,
    required this.now,
    this.outbox = const {},
  }) : _repo = repo;

  /// Built from the providers, for a screen that shows [detail]. The repository is read when an
  /// action runs, not while the page builds (a screenshot test has no database).
  factory JobContext.watch(WidgetRef ref, JobDetail detail, DateTime now) => JobContext(
        detail: detail,
        repo: () => ref.read(jobsRepositoryProvider),
        meId: ref.watch(meProvider).valueOrNull?.id,
        rights: ref.watch(myRightsProvider).valueOrNull ?? const <String>{},
        staff: ref.watch(jobStaffProvider).valueOrNull ?? const <String, StaffInfo>{},
        names: ref.watch(jobStageNamesProvider).valueOrNull ?? StageNames.fallback,
        recipe: ref.watch(jobRecipeProvider).valueOrNull ?? const <String, RecipeStep>{},
        settings: ref.watch(jobSettingsProvider).valueOrNull ?? const OpsSettings(),
        now: now,
        outbox: outboxByStep(ref.watch(jobOutboxItemsProvider), detail.job.id),
      );

  final JobDetail detail;
  final JobsRepository Function() _repo;
  final String? meId;
  final Set<String> rights;
  final Map<String, StaffInfo> staff;
  final StageNames names;
  final Map<String, RecipeStep> recipe;
  final OpsSettings settings;
  final DateTime now;

  /// The steps done on this phone with no network, waiting to send (or refused), by step id.
  final Map<String, OutboxItem> outbox;

  JobRow get job => detail.job;

  /// The database, for the sheets' actions.
  JobsRepository get repo => _repo();

  bool can(String right) => rights.contains(right);

  /// A cancelled job refuses every action (job_not_active).
  bool get active => !job.isCancelled;

  /// The person works this job, apart from View everything: every job, the loan jobs, someone on the
  /// job, a step, a task, an issue or a ticket of theirs, or the executive who booked it.
  bool get _worksThisJob {
    final me = meId;
    if (me == null) return false;
    if (can('jobs.all') || (job.isLoan && can('jobs.loans')) || job.bookedBy == me) return true;
    return detail.people.any((p) => p.staffId == me) ||
        detail.steps.any((s) => s.ownerId == me) ||
        detail.tasks.any((t) => t.ownerId == me) ||
        detail.issues.any((i) => i.fixerId == me || i.raisedBy == me) ||
        detail.tickets.any((t) => t.ownerId == me);
  }

  /// Sees this job only through View everything (read only, the Founder): every screen and record, and
  /// no button that changes anything.
  bool get readOnly => can('view.all') && !_worksThisJob;

  /// May change things on this job: not cancelled, and not only viewing it.
  bool get acts => active && !readOnly;

  /// The office: jobs.all (owner, manager, document coordinator).
  bool get office => can('jobs.all');

  Set<String> get myRoles => staff[meId]?.roleKeys ?? const <String>{};

  /// The owner or the manager: the two who close a stage from the top and see the money.
  bool get isBoss => office && (myRoles.contains('owner') || myRoles.contains('manager'));

  String name(String? staffId) => staffId == null || staffId.isEmpty ? 'nobody yet' : staff[staffId]?.name ?? 'someone';

  /// The first role of a person, in words: "document coordinator".
  String roleOf(String? staffId) {
    final keys = staff[staffId]?.roleKeys ?? const <String>{};
    for (final k in const ['owner', 'manager', 'doc_coordinator', 'inventory', 'installation_lead', 'installer', 'sales_exec', 'telecaller', 'bank_coordinator']) {
      if (keys.contains(k)) return roleWord(k);
    }
    return '';
  }

  static String roleWord(String key) => switch (key) {
        'owner' => 'owner',
        'manager' => 'manager',
        'doc_coordinator' => 'document coordinator',
        'inventory' => 'inventory manager',
        'installation_lead' => 'installation lead',
        'installer' => 'installer',
        'sales_exec' => 'sales executive',
        'telecaller' => 'telecaller',
        'bank_coordinator' => 'bank coordinator',
        _ => key.replaceAll('_', ' '),
      };

  bool get isSalesExec => detail.hasPerson(meId, 'sales_executive');

  /// The bank on a loan job, when the loan track is the person's to see.
  String? get bank => detail.loan?.bank;

  /// The sales executive's name, for the lines that mention the survey.
  String? get salesName => job.salesExecutiveName;

  /// The normal days of a step from the recipe; for a check, its wait's expected days.
  int? usualDays(JobStep? s) {
    if (s == null) return null;
    final r = recipe[s.recipeKey];
    return s.kind == 'check' ? (s.waitDays ?? r?.waitDays ?? r?.dueDays) : r?.dueDays;
  }

  // ---------------------------------------------------------------- steps and stages

  RecipeStep? recipeOf(JobStep s) => recipe[s.recipeKey];

  /// Where the step is done outside the office (the recipe's place), when it is.
  String? placeOf(JobStep s) => recipe[s.recipeKey]?.place;

  /// The steps a step comes after (the recipe's after_keys).
  List<String> afterKeysOf(JobStep s) => recipe[s.recipeKey]?.afterKeys ?? const [];

  /// The step has started: the steps it comes after are done, or not on this job.
  bool started(JobStep s) => afterMet(afterKeysOf(s), detail.steps);

  /// The steps it still waits for.
  List<JobStep> waitsFor(JobStep s) => afterOpen(afterKeysOf(s), detail.steps);

  /// The stage from which a step can be done: its recipe's start stage (the DISCOM corrections start at
  /// booking), else its own stage.
  String startStageOf(JobStep s) {
    final start = recipe[s.recipeKey]?.startStage;
    return start == null || start.isEmpty ? s.stage : start;
  }

  /// A step to do now: it has started (the steps it comes after are done) and the job has reached its
  /// start stage: every open step of the stage now, a DISCOM correction from booking on, a reopened
  /// step of a stage already passed. A step that comes after others also opens as soon as they are
  /// done, from a later stage (the subsidy redeem starts when the JCR is submitted).
  bool openNow(JobStep s) {
    if (!active || !s.isTodo || !started(s)) return false;
    if (names.position('job', startStageOf(s)) <= names.position('job', job.stage)) return true;
    final after = afterKeysOf(s);
    return after.isNotEmpty && detail.steps.any((x) => after.contains(x.recipeKey) && x.isDone);
  }

  /// When the step became the one to do: the last of the steps it comes after, else the step before it
  /// in its stage, else the day the job entered the stage. A check's wait counts from here when the
  /// database has no wait_since of its own.
  DateTime currentSince(JobStep s) {
    final after = afterKeysOf(s);
    DateTime? last;
    for (final x in detail.steps) {
      if (after.contains(x.recipeKey) && x.doneAt != null && (last == null || x.doneAt!.isAfter(last))) last = x.doneAt;
    }
    if (last != null) return last;
    var from = s.stage == job.stage ? job.stageSince : (detail.lastVisit(s.stage)?.enteredAt ?? job.stageSince);
    for (final x in detail.stepsOf(s.stage)) {
      if (x.position < s.position && x.doneAt != null && x.doneAt!.isAfter(from)) from = x.doneAt!;
    }
    return from;
  }

  /// Who a step's wait is on: the bank and branch, Torrent, DVVNL, the portal.
  String partyFor(JobStep s) {
    final place = placeOf(s);
    if (place == 'bank') {
      final words = detail.loan?.bankWords ?? '';
      return words.isEmpty ? 'the bank' : words;
    }
    if (place == 'pm_portal' || place == 'jansamarth') return 'the ${placeWords[place]}';
    if (place != null && placeWords.containsKey(place)) return placeWords[place]!;
    return partyOf(s, job, bank: bank);
  }

  /// A check step's wait: who, since when, the days of the expected, the next check.
  WaitInfo waitOfStep(JobStep s) => waitOf(s, now: now, fallbackSince: currentSince(s), party: partyFor(s), expected: usualDays(s));

  /// The document kinds the job has in Arka (received or verified): a checklist line of one of them
  /// says "In Arka".
  Set<String> get inArkaKinds => {for (final d in detail.documents) if (d.status == 'received' || d.status == 'verified') d.kind};

  /// A step whose Done waits on this phone (not refused): it shows "Waiting to send".
  bool sending(JobStep s) => outbox[s.id] != null && !outbox[s.id]!.refused;

  /// Open steps of other stages that can be done now: a DISCOM correction early, or a reopened step.
  List<JobStep> get stepsFromOtherStages {
    final list = [for (final s in detail.steps) if (s.stage != job.stage && openNow(s)) s];
    list.sort((a, b) {
      final p = names.position('job', a.stage).compareTo(names.position('job', b.stage));
      return p != 0 ? p : a.position.compareTo(b.position);
    });
    return list;
  }

  /// A step is ticked by its owner only, once the job has reached its start stage. The steps the
  /// database does itself (the booking amount, the documents, the payment milestones) have no button.
  bool canDoStep(JobStep s) {
    if (!acts || !openNow(s) || s.noButton) return false;
    // done on this phone already, waiting to send; or held by an open issue (issue_open)
    if (sending(s) || detail.holdOf(s.id) != null) return false;
    if (s.recipeKey == 'install_approve' && !(myRoles.contains('owner') || myRoles.contains('manager'))) return false;
    return meId != null && s.ownerId == meId;
  }

  /// job_step_reopen: back to to do with a reason. The person who did it, while the job is in that
  /// stage and no other step of the stage was done after it; anyone holding jobs.reopen at any stage.
  /// The steps the database does itself follow their documents and receipts, so they are not reopened.
  bool canReopen(JobStep s) => mayReopen(
        step: s,
        steps: detail.steps,
        jobStage: job.stage,
        meId: meId,
        reopenRight: can('jobs.reopen'),
        active: acts,
      );

  // ---------------------------------------------------------------- issues and Give to (notes 39, 42)

  /// Report an issue on a step still to do: whoever works the job.
  bool canRaiseIssue(JobStep s) => acts && s.isTodo && !s.noButton && meId != null;

  /// Resolved, with a note or a photo: its fixer, a giver, or the office.
  bool canResolve(JobIssue i) => acts && i.isOpen && meId != null && (i.fixerId == meId || office || can('tasks.give'));

  /// To someone else to fix: holders of Give tasks and plan trips.
  bool canGiveIssue(JobIssue i) => acts && i.isOpen && mayGive(rights);

  /// Raised by mistake: who raised it, or the office.
  bool canCancelIssue(JobIssue i) => acts && i.isOpen && meId != null && (i.raisedBy == meId || office);

  /// The open task of a step (what Give to moves).
  JobTask? taskOf(JobStep s) => detail.taskOf(s.id);

  /// Give to someone else: holders of Give tasks and plan trips, on a step still to do whose task they see.
  bool canGive(JobStep s) => acts && s.isTodo && mayGive(rights) && taskOf(s) != null;

  /// The scopes Give to offers for a step: this task, and the job's bank or DISCOM tasks.
  List<String> giveScopesOf(JobStep s) => giveScopes(placeOf(s));

  /// The installation lead is picked by the CEO or the Operations manager until the material goes out
  /// (note 29).
  bool get canPickLead {
    if (!acts || !isBoss) return false;
    final dispatched = detail.steps.any((s) => s.recipeKey == 'dispatch' && s.isDone);
    return !dispatched && names.position('job', job.stage) <= names.position('job', 'installation');
  }

  // ---------------------------------------------------------------- how a step shows

  /// How a step shows on the job and stage pages (and in the Windows rows): its check, the line under
  /// it, a tag, whether its owner's button shows, and whether the line is red. [open] is the step the
  /// stage waits for, or one of another stage that can be done now.
  StepView viewOf(JobStep s, {required bool open}) {
    final mine = canDoStep(s) && !locked(s);
    final waiting = outbox[s.id];
    final issues = detail.issuesOf(s.id);
    final hold = detail.holdOf(s.id);
    if (s.isTodo && waiting != null) {
      if (waiting.refused) {
        return StepView(
          check: ArkaCheckState.warn,
          line: 'Done on this phone, not sent: ${JobsRepository.explain(waiting.error ?? '')}',
          tag: 'Not sent',
          tagStatus: ArkaStatus.late,
          button: mine,
          red: true,
        );
      }
      return StepView(
        check: ArkaCheckState.part,
        line: 'Done on this phone ${momentWords(waiting.createdAt, now: now)}; it goes up when the network returns',
        tag: 'Waiting to send',
        tagStatus: ArkaStatus.wait,
      );
    }
    if (s.isTodo && hold != null) {
      final due = hold.dueOn == null ? '' : ' by ${dayIn(hold.dueOn!, now)}';
      return StepView(
        check: ArkaCheckState.warn,
        line: '${wordFor(issueTypeWords, hold.type)}: ${name(hold.fixerId)} fixes it$due',
        tag: 'On hold: issue open',
        tagStatus: ArkaStatus.late,
        red: issueLate(hold, now),
      );
    }
    final small = issues.isEmpty ? null : 'Issue open';
    if (s.isTodo && !started(s)) {
      final before = waitsFor(s);
      return StepView(
        check: ArkaCheckState.open,
        line: ['Starts after ${joinAnd([for (final b in before) b.title])}', if (s.ownerId != null) name(s.ownerId)].join(' · '),
        tag: small,
        tagStatus: ArkaStatus.cust,
      );
    }
    if (s.isTodo && s.kind == 'check' && open && openNow(s)) {
      final w = waitOfStep(s);
      return StepView(
        check: ArkaCheckState.part,
        line: [w.words(now), if (s.ownerId != null) name(s.ownerId)].join(' · '),
        tag: small ?? (w.over ? '${dayCount(w.days! - w.expected!)} over' : null),
        tagStatus: small != null ? ArkaStatus.cust : ArkaStatus.out,
        button: mine,
        red: w.over || (w.nextCheck != null && w.nextCheck!.isBefore(w.today)),
      );
    }
    return StepView(
      check: s.isDone ? ArkaCheckState.done : (open ? ArkaCheckState.part : ArkaCheckState.open),
      line: stepLine(s: s, staff: staff, now: now, current: true),
      tag: s.isTodo ? small : null,
      tagStatus: ArkaStatus.cust,
      button: open && mine,
    );
  }

  /// The conditional steps (Name correction, Load enhancement) this job does not have yet, that the
  /// person may add by hand (job_step_add): jobs.all, the job's sales executive, or a holder of the
  /// step's role.
  List<RecipeStep> get addableSteps {
    if (!acts) return const [];
    final have = {for (final s in detail.steps) s.recipeKey};
    final list = [
      for (final r in recipe.values)
        if (r.conditional && !have.contains(r.key) && (office || isSalesExec || myRoles.contains(r.roleKey))) r,
    ]..sort((a, b) => a.position.compareTo(b.position));
    return list;
  }

  /// Whose step it is, for the words when it is not yours.
  bool isMine(JobStep s) => meId != null && s.ownerId == meId;

  /// The owner or the manager closes the stage from the top (job_step_done on the steps left, then
  /// job_next_stage): one action, with only the proof the DISCOM or the bank will want later.
  /// Not while a payment milestone of the stage is open: it clears by itself once the money is in.
  bool get canCloseStage {
    if (!acts || !isBoss || job.stage == 'service') return false;
    final left = [for (final s in detail.currentSteps) if (s.isTodo && !s.optional) s];
    return left.any((s) => !s.noButton) && !left.any((s) => s.clearsByLedger);
  }

  /// job_step_skip: the owner or the manager, for a step this job does not need.
  bool canSkipStep(JobStep s) => acts && isBoss && s.isTodo && s.stage == job.stage;

  /// job_next_stage by hand, when every required step is done but the job did not move (jobs.all, or
  /// the owner of a step in this stage).
  bool get canMoveOn =>
      acts &&
      job.stage != 'service' &&
      !detail.currentSteps.any((s) => s.isTodo && !s.optional) &&
      (office || detail.steps.any((s) => s.stage == job.stage && meId != null && s.ownerId == meId));

  /// job_add_person: jobs.all; the installation lead adds installers.
  bool get canAddPerson => acts && (office || myRoles.contains('installation_lead'));

  /// The installation upload waits for the customer's agreement approval (locked).
  bool locked(JobStep s) =>
      s.recipeKey == 'portal_upload' && s.isTodo && !detail.steps.any((x) => x.recipeKey == 'agreement_approved' && x.isDone);

  // ---------------------------------------------------------------- documents

  /// Whoever works the job marks a document received.
  bool get canReceiveDocument => acts;

  /// Verified or rejected: documents.view, and loans.files for the Bank folder.
  bool canCheckDocument(JobDocument d) => acts && (can('documents.view') || (d.inBankFolder && can('loans.files')));

  // ---------------------------------------------------------------- money

  bool get _moneyRight => can('money.collect') || can('money.all') || can('jobs.loans');

  /// payment_collect: money.all, the collector, or the job's sales executive (money.collect); the
  /// bank's payments are recorded by money.all or jobs.loans.
  bool canCollect(PaymentStep p) {
    if (!acts || !p.waiting || !_moneyRight) return false;
    if (p.fromBank) return can('money.all') || can('jobs.loans');
    return can('money.all') || (meId != null && p.collectorId == meId) || (can('money.collect') && isSalesExec);
  }

  /// payment_schedule: money.all, the collector or the job's sales executive.
  bool canSchedule(PaymentStep p) =>
      acts && !p.paidInFull && _moneyRight && (can('money.all') || (meId != null && p.collectorId == meId) || isSalesExec);

  /// A new collector needs money.all.
  bool get canChangeCollector => can('money.all');

  /// cheque_move: at the office or deposited by money.all, jobs.all or whoever holds it; cleared or bounced
  /// by money.all only.
  bool canMoveCheque(Collection c, String to) =>
      !readOnly &&
      (to == 'cleared' || to == 'bounced' ? can('money.all') : can('money.all') || office || (meId != null && c.heldBy == meId));

  /// collection_verify: money.all, for collected cash, UPI or bank money.
  bool canVerify(Collection c) => !readOnly && c.state == 'collected' && can('money.all') && !c.isReversed && !c.isReversal;

  /// The job's money shows: the plan and the receipts come back (row security).
  bool get seesMoney => detail.payments.isNotEmpty || detail.money != null || job.seesMoney;

  /// receipt_record, as payment_collect: money.all, the job's sales executive (money.collect), a
  /// collector of one of its dues, or jobs.loans (the bank's money).
  bool get canRecordReceipt =>
      acts &&
      (can('money.all') || can('jobs.loans') || (can('money.collect') && isSalesExec) || (meId != null && detail.payments.any((p) => p.collectorId == meId)));

  /// The bank's money is recorded by money.all or jobs.loans.
  bool get canRecordBank => can('money.all') || can('jobs.loans');

  /// receipt_reverse: money.all; a receipt is reversed once, and a reversal never.
  bool canReverse(Collection c) => !readOnly && can('money.all') && !c.isReversed && !c.isReversal && !c.isRefund;

  /// payment_variation_add: money.all.
  bool get canAddVariation => acts && can('money.all');

  /// receipt_refund: money.refund, while there is credit to pay back.
  bool canRefund(double credit) => !readOnly && can('money.refund') && credit > 0;

  // ---------------------------------------------------------------- loan, cancelling, service

  /// loan_save: jobs.loans, jobs.all, or the job's sales executive.
  bool get canEditLoan =>
      acts && detail.loan != null && (can('jobs.loans') || office || (can('money.collect') && isSalesExec));

  /// job_ask_cancel: anyone who works the job, once.
  bool get canAskCancel => !readOnly && job.state == 'active';

  /// job_decide_cancel: jobs.cancel, the owner.
  bool get canDecideCancel => !readOnly && job.cancelAsked && can('jobs.cancel');

  /// job_refund_paid: money.refund, while a refund waits.
  bool get canMarkRefundPaid => !readOnly && job.isCancelled && can('money.refund') && (detail.decidedCancel?.refundDue ?? false);

  /// ticket_open: anyone who works the job; another owner needs jobs.all.
  bool get canOpenTicket => acts;

  /// ticket_close: its owner, or jobs.all.
  bool canCloseTicket(ServiceTicket t) => acts && t.isOpen && (office || (meId != null && t.ownerId == meId));
}

/// Who may reopen a step (job_step_reopen), as a rule of its own so it can be tested: the person who did
/// it while the job is in that stage and no other step of the stage was done after it, or anyone with
/// [reopenRight] (jobs.reopen) at any stage. Steps still to do, and the steps the database does itself,
/// are not reopened.
bool mayReopen({
  required JobStep step,
  required List<JobStep> steps,
  required String jobStage,
  required String? meId,
  required bool reopenRight,
  bool active = true,
}) {
  if (!active || step.isTodo || step.noButton) return false;
  if (reopenRight) return true;
  if (meId == null || step.doneBy != meId || step.stage != jobStage) return false;
  final at = step.doneAt;
  if (at == null) return true;
  return !steps.any((x) => x.id != step.id && x.stage == step.stage && x.isDone && x.doneAt != null && x.doneAt!.isAfter(at));
}

/// How a step shows (JobContext.viewOf): the round check, the line under its title, a tag (Waiting to
/// send, On hold: issue open, 2 days over), whether its owner's button shows, and whether the line is red.
class StepView {
  const StepView({required this.check, required this.line, this.tag, this.tagStatus = ArkaStatus.wait, this.button = false, this.red = false});

  final ArkaCheckState check;
  final String line;
  final String? tag;
  final ArkaStatus tagStatus;
  final bool button;
  final bool red;
}

/// One job as the signed-in person sees it, read once (not watched): for an action started from another
/// page (a trip's task, a row of Outside work). Null when the job is not the person's to see.
Future<JobContext?> loadJobContext(WidgetRef ref, String jobId, DateTime now) async {
  try {
    final detail = await ref.read(jobDetailProvider(jobId).future);
    if (detail == null) return null;
    final reads = await Future.wait<Object?>([
      ref.read(meProvider.future),
      ref.read(myRightsProvider.future),
      ref.read(jobStaffProvider.future),
      ref.read(jobStageNamesProvider.future),
      ref.read(jobRecipeProvider.future),
    ]);
    final me = reads[0] as Staff;
    return JobContext(
      detail: detail,
      repo: () => ref.read(jobsRepositoryProvider),
      meId: me.id,
      rights: reads[1] as Set<String>,
      staff: reads[2] as Map<String, StaffInfo>,
      names: reads[3] as StageNames,
      recipe: reads[4] as Map<String, RecipeStep>,
      settings: ref.read(jobSettingsProvider).valueOrNull ?? const OpsSettings(),
      now: now,
      outbox: outboxByStep(ref.read(jobOutboxItemsProvider), jobId),
    );
  } catch (_) {
    return null;
  }
}
