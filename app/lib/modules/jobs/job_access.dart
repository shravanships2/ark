import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';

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

  JobRow get job => detail.job;

  /// The database, for the sheets' actions.
  JobsRepository get repo => _repo();

  bool can(String right) => rights.contains(right);

  /// A cancelled job refuses every action (job_not_active).
  bool get active => !job.isCancelled;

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

  /// The normal days of a step from the recipe.
  int? usualDays(JobStep? s) => s == null ? null : recipe[s.recipeKey]?.dueDays;

  // ---------------------------------------------------------------- steps and stages

  /// The stage from which a step can be done: its recipe's start stage (the DISCOM corrections start at
  /// booking), else its own stage.
  String startStageOf(JobStep s) {
    final start = recipe[s.recipeKey]?.startStage;
    return start == null || start.isEmpty ? s.stage : start;
  }

  /// A step to do now: the job has reached its start stage. That is every open step of the stage now,
  /// a DISCOM correction from booking on, and a reopened step of a stage already passed.
  bool openNow(JobStep s) => active && s.isTodo && names.position('job', startStageOf(s)) <= names.position('job', job.stage);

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
    if (!openNow(s) || s.noButton) return false;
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
        active: active,
      );

  /// The conditional steps (Name correction, Load enhancement) this job does not have yet, that the
  /// person may add by hand (job_step_add): jobs.all, the job's sales executive, or a holder of the
  /// step's role.
  List<RecipeStep> get addableSteps {
    if (!active) return const [];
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
    if (!active || !isBoss || job.stage == 'service') return false;
    final left = [for (final s in detail.currentSteps) if (s.isTodo && !s.optional) s];
    return left.any((s) => !s.noButton) && !left.any((s) => s.clearsByLedger);
  }

  /// job_step_skip: the owner or the manager, for a step this job does not need.
  bool canSkipStep(JobStep s) => active && isBoss && s.isTodo && s.stage == job.stage;

  /// job_next_stage by hand, when every required step is done but the job did not move (jobs.all, or
  /// the owner of a step in this stage).
  bool get canMoveOn =>
      active &&
      job.stage != 'service' &&
      !detail.currentSteps.any((s) => s.isTodo && !s.optional) &&
      (office || detail.steps.any((s) => s.stage == job.stage && meId != null && s.ownerId == meId));

  /// job_add_person: jobs.all; the installation lead adds installers.
  bool get canAddPerson => active && (office || myRoles.contains('installation_lead'));

  /// The installation upload waits for the customer's agreement approval (locked).
  bool locked(JobStep s) =>
      s.recipeKey == 'portal_upload' && s.isTodo && !detail.steps.any((x) => x.recipeKey == 'agreement_approved' && x.isDone);

  // ---------------------------------------------------------------- documents

  /// Whoever sees the documents marks one received.
  bool get canReceiveDocument => active;

  /// Verified or rejected: documents.view, and loans.files for the Bank folder.
  bool canCheckDocument(JobDocument d) => active && (can('documents.view') || (d.inBankFolder && can('loans.files')));

  // ---------------------------------------------------------------- money

  bool get _moneyRight => can('money.collect') || can('money.all') || can('jobs.loans');

  /// payment_collect: money.all, the collector, or the job's sales executive (money.collect); the
  /// bank's payments are recorded by money.all or jobs.loans.
  bool canCollect(PaymentStep p) {
    if (!active || !p.waiting || !_moneyRight) return false;
    if (p.fromBank) return can('money.all') || can('jobs.loans');
    return can('money.all') || (meId != null && p.collectorId == meId) || (can('money.collect') && isSalesExec);
  }

  /// payment_schedule: money.all, the collector or the job's sales executive.
  bool canSchedule(PaymentStep p) =>
      active && !p.paidInFull && _moneyRight && (can('money.all') || (meId != null && p.collectorId == meId) || isSalesExec);

  /// A new collector needs money.all.
  bool get canChangeCollector => can('money.all');

  /// cheque_move: at the office or deposited by money.all, jobs.all or whoever holds it; cleared or bounced
  /// by money.all only.
  bool canMoveCheque(Collection c, String to) => to == 'cleared' || to == 'bounced'
      ? can('money.all')
      : can('money.all') || office || (meId != null && c.heldBy == meId);

  /// collection_verify: money.all, for collected cash, UPI or bank money.
  bool canVerify(Collection c) => c.state == 'collected' && can('money.all') && !c.isReversed && !c.isReversal;

  /// The job's money shows: the plan and the receipts come back (row security).
  bool get seesMoney => detail.payments.isNotEmpty || detail.money != null || job.seesMoney;

  /// receipt_record, as payment_collect: money.all, the job's sales executive (money.collect), a
  /// collector of one of its dues, or jobs.loans (the bank's money).
  bool get canRecordReceipt =>
      active &&
      (can('money.all') || can('jobs.loans') || (can('money.collect') && isSalesExec) || (meId != null && detail.payments.any((p) => p.collectorId == meId)));

  /// The bank's money is recorded by money.all or jobs.loans.
  bool get canRecordBank => can('money.all') || can('jobs.loans');

  /// receipt_reverse: money.all; a receipt is reversed once, and a reversal never.
  bool canReverse(Collection c) => can('money.all') && !c.isReversed && !c.isReversal && !c.isRefund;

  /// payment_variation_add: money.all.
  bool get canAddVariation => active && can('money.all');

  /// receipt_refund: money.refund, while there is credit to pay back.
  bool canRefund(double credit) => can('money.refund') && credit > 0;

  // ---------------------------------------------------------------- loan, cancelling, service

  /// loan_save: jobs.loans, jobs.all, or the job's sales executive.
  bool get canEditLoan =>
      active && detail.loan != null && (can('jobs.loans') || office || (can('money.collect') && isSalesExec));

  /// job_ask_cancel: anyone who sees the job, once.
  bool get canAskCancel => job.state == 'active';

  /// job_decide_cancel: jobs.cancel, the owner.
  bool get canDecideCancel => job.cancelAsked && can('jobs.cancel');

  /// job_refund_paid: money.refund, while a refund waits.
  bool get canMarkRefundPaid => job.isCancelled && can('money.refund') && (detail.decidedCancel?.refundDue ?? false);

  /// ticket_open: anyone who sees the job; another owner needs jobs.all.
  bool get canOpenTicket => active;

  /// ticket_close: its owner, or jobs.all.
  bool canCloseTicket(ServiceTicket t) => t.isOpen && (office || (meId != null && t.ownerId == meId));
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
