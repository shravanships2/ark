import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';

/// One job as the signed-in person sees it: the rows, the names, and who may do what. The buttons follow
/// the same rules as the database functions (SCHEMA.md "Who"), so people only see what they can do; the
/// database still decides and its refusals show in plain words.
class JobContext {
  const JobContext({
    required this.detail,
    required this.repo,
    required this.meId,
    required this.rights,
    required this.staff,
    required this.names,
    required this.recipe,
    required this.settings,
  });

  /// Built from the providers, for a screen that shows [detail].
  factory JobContext.watch(WidgetRef ref, JobDetail detail) => JobContext(
        detail: detail,
        repo: ref.watch(jobsRepositoryProvider),
        meId: ref.watch(meProvider).valueOrNull?.id,
        rights: ref.watch(myRightsProvider).valueOrNull ?? const <String>{},
        staff: ref.watch(jobStaffProvider).valueOrNull ?? const <String, StaffInfo>{},
        names: ref.watch(jobStageNamesProvider).valueOrNull ?? StageNames.fallback,
        recipe: ref.watch(jobRecipeProvider).valueOrNull ?? const <String, RecipeStep>{},
        settings: ref.watch(jobSettingsProvider).valueOrNull ?? const OpsSettings(),
      );

  final JobDetail detail;
  final JobsRepository repo;
  final String? meId;
  final Set<String> rights;
  final Map<String, StaffInfo> staff;
  final StageNames names;
  final Map<String, RecipeStep> recipe;
  final OpsSettings settings;

  JobRow get job => detail.job;
  bool can(String right) => rights.contains(right);

  /// A cancelled job refuses every action (job_not_active).
  bool get active => !job.isCancelled;

  /// The office: jobs.all (owner, manager, document coordinator).
  bool get office => can('jobs.all');

  Set<String> get myRoles => staff[meId]?.roleKeys ?? const <String>{};

  String name(String? staffId) => staffId == null || staffId.isEmpty ? 'nobody yet' : staff[staffId]?.name ?? 'someone';

  bool get isSalesExec => detail.hasPerson(meId, 'sales_executive');

  // ---------------------------------------------------------------- steps and stages

  /// job_step_done: the step's owner or jobs.all, on a step of the job's own stage. The three steps the
  /// database does itself have no button.
  bool canDoStep(JobStep s) {
    if (!active || !s.isTodo || s.stage != job.stage || s.doneByItself) return false;
    // The final installation approval is the manager's or the owner's, whoever owns the step.
    if (s.recipeKey == 'install_approve' && !(myRoles.contains('owner') || myRoles.contains('manager'))) return false;
    return office || (meId != null && s.ownerId == meId);
  }

  /// job_step_skip: jobs.all.
  bool canSkipStep(JobStep s) => active && office && s.isTodo;

  /// job_next_stage: jobs.all, or the owner of a step in this stage.
  bool get canMoveOn => active && (office || detail.steps.any((s) => s.stage == job.stage && meId != null && s.ownerId == meId));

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

  /// payment_collect: money.all, the collector, the job's sales executive (money.collect), or jobs.loans
  /// for the bank's payments.
  bool canCollect(PaymentStep p) =>
      active &&
      p.waiting &&
      _moneyRight &&
      (can('money.all') ||
          (meId != null && p.collectorId == meId) ||
          (can('money.collect') && isSalesExec) ||
          (p.fromBank && can('jobs.loans')));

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
  bool canVerify(Collection c) => c.state == 'collected' && can('money.all');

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
