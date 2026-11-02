import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_repository.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';

typedef _Rows = List<Map<String, dynamic>>;

_Rows _rows(Object? v) => v is List ? [for (final r in v) if (r is Map) Map<String, dynamic>.from(r)] : <Map<String, dynamic>>[];

Map<String, dynamic>? _row(Object? v) => v is Map ? Map<String, dynamic>.from(v) : null;

/// Everything the Jobs screens ask of the database. Lists are read from tables and the job_list view
/// (row security returns only what the person may see); every change is one of the public functions in
/// supabase/SCHEMA.md, which check the rights and use the server's clock.
class JobsRepository {
  JobsRepository(this._db);

  final SupabaseClient _db;

  // ---------------------------------------------------------------- reads

  Future<StageNames> stageNames() async {
    final rows = await _db.from('stage_names').select('pipeline, key, label, position').inFilter('pipeline', ['job', 'loan']);
    return StageNames.fromRows(_rows(rows));
  }

  Future<Map<String, RecipeStep>> recipe() async {
    final rows = await _db.from('job_step_recipe').select('key, stage, position, kind, title, role_key, optional, due_days, condition, start_stage, proof');
    return {for (final r in _rows(rows)) r['key'] as String: RecipeStep.fromMap(r)};
  }

  /// The whole team with their roles, for names on the screens and the pickers.
  Future<Map<String, StaffInfo>> staff() async {
    final rows = await _db.from('staff').select('id, name, active, staff_roles(roles(key, name))').order('name', ascending: true);
    return {for (final r in _rows(rows)) r['id'] as String: StaffInfo.fromMap(r)};
  }

  Future<OpsSettings> settings() async {
    final value = await _setting('operations');
    return value == null ? const OpsSettings() : OpsSettings.fromMap(value);
  }

  Future<Map<String, dynamic>?> _setting(String key) async {
    final row = await _db.from('settings').select('value').eq('key', key).maybeSingle();
    final value = row?['value'];
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }

  /// The company's details for receipts (settings.company); empty fields stay off the receipt.
  Future<CompanyDetails> company() async {
    final value = await _setting('company');
    return value == null ? const CompanyDetails() : CompanyDetails.fromMap(value);
  }

  /// The WhatsApp texts from Settings (settings.crm.whatsapp), by key: referral_ask and the rest.
  Future<Map<String, String>> whatsappTexts() async {
    final crm = await _setting('crm');
    final texts = crm?['whatsapp'];
    if (texts is! Map) return const {};
    return {for (final e in texts.entries) if (e.key is String && e.value is String) e.key as String: e.value as String};
  }

  /// Every `step` line of a job, oldest first, with its facts: the history of each step.
  Future<List<TimelineLine>> stepLines(String jobId) async {
    final rows = await _db
        .from('timeline')
        .select('id, at, by_staff, kind, summary, note, detail')
        .eq('job_id', jobId)
        .eq('kind', 'step')
        .order('at', ascending: true)
        .order('id', ascending: true);
    return [for (final r in _rows(rows)) TimelineLine.fromMap(r)];
  }

  /// The Jobs list: every job the person sees, the steps of each job's own stage (one small read per
  /// stage, so later stages' steps never load), the loan's bank on loan jobs, and for those who see
  /// money the payments now due and the one that comes next.
  Future<List<JobListItem>> list(Map<String, RecipeStep> recipe) async {
    final jobs = [for (final r in _rows(await _db.from('job_list').select())) JobRow.fromMap(r)];
    final atStage = <String, List<String>>{};
    for (final j in jobs) {
      if (!j.isCancelled) atStage.putIfAbsent(j.stage, () => []).add(j.id);
    }
    final loanJobs = [for (final j in jobs) if (j.isLoan) j.id];
    // Read together: the payments first (or nothing, without money rights), the loans, then one read
    // per stage.
    final reads = await Future.wait<_Rows>([
      if (jobs.any((j) => j.seesMoney))
        _db.from('payment_steps').select().inFilter('status', ['not_due', 'due', 'collection_set', 'promised']).order('position', ascending: true)
      else
        Future<_Rows>.value(<Map<String, dynamic>>[]),
      if (loanJobs.isNotEmpty) _db.from('loans').select('job_id, bank, step').inFilter('job_id', loanJobs) else Future<_Rows>.value(<Map<String, dynamic>>[]),
      for (final e in atStage.entries)
        _db.from('job_steps').select().eq('stage', e.key).inFilter('job_id', e.value).order('position', ascending: true),
    ]);

    final stepsByJob = <String, List<JobStep>>{};
    for (final list in reads.skip(2)) {
      for (final r in _rows(list)) {
        final s = JobStep.fromMap(r);
        stepsByJob.putIfAbsent(s.jobId, () => []).add(s);
      }
    }
    final dueByJob = <String, PaymentStep>{};
    final nextByJob = <String, PaymentStep>{};
    for (final r in _rows(reads[0])) {
      final p = PaymentStep.fromMap(r);
      if (p.paidInFull) continue;
      if (p.isDue) {
        final had = dueByJob[p.jobId];
        if (had == null || p.position < had.position) dueByJob[p.jobId] = p;
      } else {
        final had = nextByJob[p.jobId];
        if (had == null || p.position < had.position) nextByJob[p.jobId] = p;
      }
    }
    final loanByJob = <String, ({String? bank, String? step})>{};
    for (final r in _rows(reads[1])) {
      loanByJob[r['job_id'] as String] = (bank: r['bank'] is String ? r['bank'] as String : null, step: r['step'] is String ? r['step'] as String : null);
    }
    return [for (final j in jobs) buildItem(j, stepsByJob[j.id] ?? const <JobStep>[], recipe, now: DateTime.now().toUtc(), due: dueByJob[j.id], next: nextByJob[j.id], loan: loanByJob[j.id])];
  }

  /// One list row from its rows: what the job waits for and its status at [now].
  static JobListItem buildItem(
    JobRow j,
    List<JobStep> steps,
    Map<String, RecipeStep> recipe, {
    required DateTime now,
    PaymentStep? due,
    PaymentStep? next,
    ({String? bank, String? step})? loan,
  }) {
    final waiting = waitingStep(steps);
    final usual = recipe[waiting?.recipeKey]?.dueDays;
    return JobListItem(
      job: j,
      stageSteps: steps,
      waiting: waiting,
      moneyDue: due,
      nextMoney: next,
      loanBank: loan?.bank,
      loanStep: loan?.step,
      usualDays: usual,
      status: jobStatus(job: j, waiting: waiting, usualDays: usual, now: now, stageSteps: steps, promised: due),
    );
  }

  /// The job page: the job and everything on it, read together. Null when the job is not the person's
  /// to see (or no longer there).
  Future<JobDetail?> detail(String id) async {
    final reads = await Future.wait<Object?>([
      _db.from('job_list').select().eq('id', id).maybeSingle(),
      _db.from('job_steps').select().eq('job_id', id).order('position', ascending: true),
      _db.from('job_stage_history').select().eq('job_id', id).order('entered_at', ascending: true),
      _db.from('job_people').select().eq('job_id', id).order('added_at', ascending: true),
      _db.from('documents').select().eq('job_id', id),
      _db.from('payment_steps').select().eq('job_id', id).order('position', ascending: true),
      _db.from('collections').select().eq('job_id', id).order('collected_at', ascending: false),
      _db.from('loans').select().eq('job_id', id).maybeSingle(),
      _db.from('job_cancellations').select().eq('job_id', id).order('asked_at', ascending: false),
      _db.from('service_tickets').select().eq('job_id', id).order('opened_at', ascending: false),
      _db.from('timeline').select('id, at, by_staff, kind, summary, note, detail').eq('job_id', id).order('at', ascending: false).order('id', ascending: false).limit(40),
      _money(id),
    ]);
    final job = _row(reads[0]);
    if (job == null) return null;
    final loan = _row(reads[7]);
    final money = _row(reads[11]);
    final docs = [for (final r in _rows(reads[4])) JobDocument.fromMap(r)];
    docs.sort((a, b) => _docOrder(a.kind).compareTo(_docOrder(b.kind)));
    return JobDetail(
      job: JobRow.fromMap(job),
      steps: [for (final r in _rows(reads[1])) JobStep.fromMap(r)],
      history: [for (final r in _rows(reads[2])) StageVisit.fromMap(r)],
      people: [for (final r in _rows(reads[3])) JobPerson.fromMap(r)],
      documents: docs,
      payments: [for (final r in _rows(reads[5])) PaymentStep.fromMap(r)],
      collections: [for (final r in _rows(reads[6])) Collection.fromMap(r)],
      loan: loan == null ? null : Loan.fromMap(loan),
      cancellations: [for (final r in _rows(reads[8])) Cancellation.fromMap(r)],
      tickets: [for (final r in _rows(reads[9])) ServiceTicket.fromMap(r)],
      timeline: [for (final r in _rows(reads[10])) TimelineLine.fromMap(r)],
      money: money == null ? null : JobMoney.fromMap(money),
    );
  }

  /// The job_money view's row; null without money rights (row security), or when the view cannot be read.
  Future<Map<String, dynamic>?> _money(String jobId) async {
    try {
      return _row(await _db.from('job_money').select().eq('job_id', jobId).maybeSingle());
    } catch (_) {
      return null;
    }
  }

  /// The kit the quote was made for: the lead's active requirement line, when the person may read it
  /// (the installation team cannot: the dispatch list then names the items without the counts).
  Future<KitLine?> kit(String leadId) async {
    if (leadId.isEmpty) return null;
    try {
      final rows = await _db
          .from('requirement_lines')
          .select('panel_count, panel_watt, panel_brand, panel_dcr, inverter_kw, inverter_type, inverter_brand, structure_material, system_type, battery_kwh')
          .eq('lead_id', leadId)
          .eq('active', true)
          .order('updated_at', ascending: false)
          .limit(1);
      final list = _rows(rows);
      return list.isEmpty ? null : KitLine.fromMap(list.first);
    } catch (_) {
      return null;
    }
  }

  static int _docOrder(String kind) {
    final i = documentKinds.indexOf(kind);
    return i < 0 ? documentKinds.length : i;
  }

  // ---------------------------------------------------------------- job steps and stages

  /// A step done with its proof: [values] by proof field key (photos as lists of stored photos,
  /// `extra_photos` for more). The database checks every required field (proof_missing).
  Future<void> stepDone(String stepId, {String? note, Map<String, dynamic>? values}) async {
    await _db.rpc('job_step_done', params: {
      'p_step': stepId,
      'p_note': _clean(note),
      'p_values': values ?? const <String, dynamic>{},
    });
  }

  /// Takes back a Done within its seconds (undo_expired after; undo_blocked when the job changed since).
  Future<void> stepUndo(String stepId) async {
    await _db.rpc('job_step_undo', params: {'p_step': stepId});
  }

  /// Back to to do, with the reason; its values move into the history.
  Future<void> stepReopen(String stepId, String reason) async {
    await _db.rpc('job_step_reopen', params: {'p_step': stepId, 'p_reason': reason.trim()});
  }

  /// A conditional step added by hand (Name correction, Load enhancement), with the reason.
  Future<void> stepAdd(String jobId, String key, String reason) async {
    await _db.rpc('job_step_add', params: {'p_job': jobId, 'p_key': key, 'p_reason': reason.trim()});
  }

  /// When [step] is the last required step of the stage now, the stage closes after it (job_next_stage).
  static bool closesStage(JobDetail d, JobStep step) =>
      step.stage == d.job.stage && d.job.stage != 'service' && !d.currentSteps.any((s) => s.isTodo && !s.optional && s.id != step.id);

  /// The stage closes by itself after its last required step. Returns true when the job moved on;
  /// false when it stays (another step was added meanwhile, or Service is the last stage).
  Future<bool> moveOnAfter(String jobId) async {
    try {
      await nextStage(jobId);
      return true;
    } on PostgrestException catch (e) {
      if (e.message.contains('steps_open') || e.message.contains('last_stage')) return false;
      rethrow;
    }
  }

  /// The owner or the manager closes the stage from the top: the steps left are ticked in order, each
  /// with its proof (from [values], by step id), then the job moves on.
  Future<void> closeStage(JobDetail d, {Map<String, Map<String, dynamic>> values = const {}, String? note}) async {
    final left = [for (final s in d.currentSteps) if (s.isTodo && !s.optional && !s.noButton) s]..sort((a, b) => a.position.compareTo(b.position));
    for (final s in left) {
      await stepDone(s.id, values: values[s.id], note: note);
    }
    await nextStage(d.job.id, note: note);
  }

  Future<void> stepSkip(String stepId, String reason) async {
    await _db.rpc('job_step_skip', params: {'p_step': stepId, 'p_reason': reason.trim()});
  }

  Future<void> nextStage(String jobId, {String? note}) async {
    await _db.rpc('job_next_stage', params: {'p_job': jobId, 'p_note': _clean(note)});
  }

  Future<void> addPerson(String jobId, String staffId, String role) async {
    await _db.rpc('job_add_person', params: {'p_job': jobId, 'p_staff': staffId, 'p_role': role});
  }

  // ---------------------------------------------------------------- documents

  /// received (with its file), verified, or rejected (with the reason).
  Future<void> markDocument(String jobId, String kind, String status, {String? filePath, String? reason}) async {
    await _db.rpc('document_mark', params: {
      'p_job': jobId,
      'p_kind': kind,
      'p_status': status,
      'p_file_path': _clean(filePath),
      'p_reason': _clean(reason),
    });
  }

  // ---------------------------------------------------------------- money

  /// The date, time and collector of a payment; with a reason it is a promise or a slip.
  Future<void> schedulePayment(String stepId, DateTime collectAt, {String? collectorId, String? reason}) async {
    await _db.rpc('payment_schedule', params: {
      'p_step': stepId,
      'p_collect_at': collectAt.toUtc().toIso8601String(),
      'p_collector': collectorId,
      'p_reason': _clean(reason),
    });
  }

  /// Any amount received, with what it is for ([kind]: booking, advance, margin, loan_disbursement,
  /// milestone, variation), who paid and how; [stepId] is the due it is for (else the oldest open dues
  /// take it). Returns the receipt the database made.
  Future<Collection?> recordReceipt(String jobId, double amount, String mode, String kind,
      {String payer = 'customer', Map<String, dynamic> details = const {}, String? stepId}) async {
    final row = await _db.rpc('receipt_record', params: {
      'p_job': jobId,
      'p_amount': amount,
      'p_mode': mode,
      'p_kind': kind,
      'p_payer': payer,
      'p_details': _details(details),
      'p_step': stepId,
    });
    final made = _row(row);
    return made == null || made['id'] is! String ? null : Collection.fromMap(made);
  }

  static Map<String, dynamic> _details(Map<String, dynamic> details) => {
        for (final e in details.entries)
          if (e.value != null && !(e.value is String && (e.value as String).trim().isEmpty)) e.key: e.value is String ? (e.value as String).trim() : e.value,
      };

  /// No edits, only reversals: a reversing row, and the receipt marked (money.all).
  Future<void> reverseReceipt(String collectionId, String reason) async {
    await _db.rpc('receipt_reverse', params: {'p_collection': collectionId, 'p_reason': reason.trim()});
  }

  /// Extra work the customer agreed to, as a due at [dueStage] (money.all).
  Future<void> addVariation(String jobId, double amount, String reason, String dueStage) async {
    await _db.rpc('payment_variation_add', params: {'p_job': jobId, 'p_amount': amount, 'p_reason': reason.trim(), 'p_due_stage': dueStage});
  }

  /// Pays credit back to the customer (money.refund; refund_over_credit above the credit).
  Future<void> refundCredit(String jobId, double amount, String mode, String reference, String reason) async {
    await _db.rpc('receipt_refund', params: {'p_job': jobId, 'p_amount': amount, 'p_mode': mode, 'p_reference': reference.trim(), 'p_reason': reason.trim()});
  }

  /// Hand to hand, forward only: at_office, deposited (bank, date and slip), cleared or bounced.
  Future<void> moveCheque(String collectionId, String to, {Map<String, dynamic> details = const {}}) async {
    await _db.rpc('cheque_move', params: {'p_collection': collectionId, 'p_to': to, 'p_details': details});
  }

  Future<void> verifyCollection(String collectionId) async {
    await _db.rpc('collection_verify', params: {'p_collection': collectionId});
  }

  /// Saves loan fields; with [stepDone] the track moves on.
  Future<void> saveLoan(String jobId, Map<String, dynamic> data, {bool stepDone = false, String? note}) async {
    await _db.rpc('loan_save', params: {'p_job': jobId, 'p_data': data, 'p_step_done': stepDone, 'p_note': _clean(note)});
  }

  // ---------------------------------------------------------------- cancelling

  Future<void> askCancel(String jobId, String reason, {String? note}) async {
    await _db.rpc('job_ask_cancel', params: {'p_job': jobId, 'p_reason': reason.trim(), 'p_note': _clean(note)});
  }

  Future<void> decideCancel(String jobId,
      {required bool cancel, double? refundAmount, String? refundHow, DateTime? refundPaidOn, String? note}) async {
    await _db.rpc('job_decide_cancel', params: {
      'p_job': jobId,
      'p_cancel': cancel,
      'p_refund_amount': refundAmount,
      'p_refund_how': _clean(refundHow),
      'p_refund_paid_on': refundPaidOn == null ? null : Ist.dateParam(refundPaidOn),
      'p_note': _clean(note),
    });
  }

  Future<void> refundPaid(String jobId, String how, DateTime paidOn) async {
    await _db.rpc('job_refund_paid', params: {'p_job': jobId, 'p_how': how.trim(), 'p_paid_on': Ist.dateParam(paidOn)});
  }

  // ---------------------------------------------------------------- service

  Future<void> openTicket(String jobId,
      {required String kind, required String description, String? category, String source = 'call', String? ownerId}) async {
    await _db.rpc('ticket_open', params: {
      'p_job': jobId,
      'p_kind': kind,
      'p_description': description.trim(),
      'p_category': category,
      'p_source': source,
      'p_owner': ownerId,
    });
  }

  Future<void> closeTicket(String ticketId, {required String resolution, bool? customerConfirmed, int? rating, String? inverterReading}) async {
    await _db.rpc('ticket_close', params: {
      'p_ticket': ticketId,
      'p_resolution': resolution.trim(),
      'p_customer_confirmed': customerConfirmed,
      'p_rating': rating,
      'p_inverter_reading': _clean(inverterReading),
    });
  }

  static String? _clean(String? v) {
    final t = v?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  // ---------------------------------------------------------------- plain words for the database's codes

  static const _words = {
    'not_staff': 'That person is not an active member of the team, or this login is not linked yet.',
    'not_allowed': 'Your role cannot do this on this job. Ask the office.',
    'not_found': 'This is no longer there. Refresh and try again.',
    'invalid_value': 'One of the choices is not on the list. Check and try again.',
    'job_not_active': 'This job is cancelled, so nothing more is done on it.',
    'step_not_open': 'This step is already done or skipped.',
    'step_not_now': 'This step belongs to another stage. It opens when the job gets there.',
    'value_required': 'This needs its value, and its photo where one is asked for.',
    'dcr_number_invalid': 'The DCR certificate number has 16 digits.',
    'locked': 'The installation upload waits until the customer approves the agreement on the portal.',
    'capacity_mismatch': 'The installed kW is outside the allowed range of the applied kW. Check the count of panels or ask the office.',
    'proof_required': 'This step needs its photo.',
    'payment_not_verified': 'The before-dispatch payment is not verified yet. Shravan verifies it against the bank.',
    'loan_not_sanctioned': 'The loan has not passed its sanction step yet.',
    'steps_open': 'Required steps of this stage are still open.',
    'last_stage': 'Service is the last stage.',
    'file_required': 'Add the file name of the scan.',
    'document_missing': 'Mark it received first. Only a received document is verified or rejected.',
    'payment_done': 'This payment is already paid in full.',
    'amount_required': 'Type an amount more than ₹0.',
    'receipt_required': 'Cash needs the receipt photo.',
    'cheque_details_required': 'A cheque needs its number, the bank, the date on it and a photo.',
    'reference_required': 'UPI and bank transfers need the reference number.',
    'cheque_not_there': 'The cheque has already moved past that point.',
    'deposit_details_required': 'A deposit needs the bank, the date and a photo of the slip.',
    'not_to_verify': 'Only collected cash, UPI or bank money is verified.',
    'not_a_loan_job': 'This job has no bank loan.',
    'loan_done': 'The loan track is already complete.',
    'registration_first': 'Bank work starts after the PM Surya Ghar registration.',
    'sanction_details_required': 'The sanction needs its amount, the loan account number and the date the bank checked it.',
    'bank_payments_open': 'Both bank payments must be verified first.',
    'cancel_already_asked': 'A cancel request already waits for the owner.',
    'cancel_not_asked': 'Nobody has asked to cancel this job.',
    'refund_over_paid': 'The refund is more than the customer paid.',
    'no_refund_due': 'No refund waits to be paid.',
    'description_required': 'Say what the problem is.',
    'ticket_not_open': 'This ticket is already closed.',
    'resolution_required': 'Say what was done.',
    'reason_required': 'Give the reason.',
    'date_in_past': 'That day or time has passed. Pick a later one.',
    'date_required': 'Pick a later date.',
    'note_required': 'Write a note.',
    'task_not_open': 'This task is already done.',
    // Won's codes, so a longer code is never read as a shorter one inside it (bank_amount_required).
    'bank_amount_required': 'A loan job needs the bank amount, up to the price.',
    'token_required': 'An own-funds job needs a booking amount.',
    'price_required': 'The price must be more than ₹0.',
    // Build 14: step proof, undo, reopen, added steps and the receipts ledger
    'proof_missing': 'This step needs its proof: the photos and values marked Required.',
    'undo_expired': 'Too late to undo: its 30 seconds have passed. Reopen the step with a reason instead.',
    'undo_blocked': 'Something else changed on this job since, so this Done cannot be undone. Reopen the step with a reason instead.',
    'already_on_job': 'This step is already on the job.',
    'locked_field': 'Arka\'s own rules need this field, so it cannot be taken out or made looser.',
    'done_by_ledger': 'This payment step clears by itself when its dues are paid. Record the money as a receipt on the Money page.',
    'payment_due': 'The payments due before dispatch are not in yet. Dispatch opens once they are received.',
    'already_reversed': 'This receipt is already reversed.',
    'refund_over_credit': 'The refund is more than the credit on this job.',
  };

  static final _codes = _words.keys.toList()..sort((a, b) => b.length.compareTo(a.length));

  /// The database answers with short codes; these are the words people see. [special] gives other
  /// words for a code on one screen.
  static String explain(Object error, [Map<String, String> special = const {}]) {
    final text = error is PostgrestException ? error.message : error.toString();
    final exact = text.trim();
    // proof_missing names the field: its key as the detail, its label as the hint
    if (error is PostgrestException && text.contains('proof_missing') && !special.containsKey('proof_missing')) {
      final hint = error.hint;
      if (hint != null && hint.trim().isNotEmpty) return 'Needs the ${lowerFirst(hint.trim())}.';
    }
    if (special.containsKey(exact)) return special[exact]!;
    if (_words.containsKey(exact)) return _words[exact]!;
    for (final code in _codes) {
      if (text.contains(code)) return special[code] ?? _words[code]!;
    }
    if (error is PostgrestException && (error.code == '42501' || text.contains('permission denied'))) {
      return 'Your login cannot change this.';
    }
    return 'That did not go through. Check the network and try again.';
  }
}

final jobsRepositoryProvider = Provider<JobsRepository>((ref) => JobsRepository(Supabase.instance.client));

/// The stage words and order. They are part of the rules, so they load once per login.
final jobStageNamesProvider = FutureProvider<StageNames>((ref) async {
  await ref.watch(meProvider.future);
  return ref.watch(jobsRepositoryProvider).stageNames();
});

final jobRecipeProvider = FutureProvider<Map<String, RecipeStep>>((ref) async {
  await ref.watch(meProvider.future);
  return ref.watch(jobsRepositoryProvider).recipe();
});

final jobStaffProvider = FutureProvider<Map<String, StaffInfo>>((ref) async {
  watchLive(ref, {'staff', 'staff_roles'});
  await ref.watch(meProvider.future);
  return ref.watch(jobsRepositoryProvider).staff();
});

final jobSettingsProvider = FutureProvider<OpsSettings>((ref) async {
  watchLive(ref, {'settings'}, where: (c) => c['key'] == 'operations');
  await ref.watch(meProvider.future);
  return ref.watch(jobsRepositoryProvider).settings();
});

/// The company's details for receipts (settings.company).
final jobCompanyProvider = FutureProvider<CompanyDetails>((ref) async {
  watchLive(ref, {'settings'}, where: (c) => c['key'] == 'company');
  await ref.watch(meProvider.future);
  return ref.watch(jobsRepositoryProvider).company();
});

/// The WhatsApp texts from Settings (settings.crm.whatsapp): the referral ask and the others.
final jobWhatsappTextsProvider = FutureProvider<Map<String, String>>((ref) async {
  watchLive(ref, {'settings'}, where: (c) => c['key'] == 'crm');
  await ref.watch(meProvider.future);
  return ref.watch(jobsRepositoryProvider).whatsappTexts();
});

/// The tables a job page shows, for its live updates.
const jobLiveTables = {'jobs', 'job_steps', 'payment_steps', 'collections', 'documents', 'loans', 'tasks', 'timeline'};

/// The Jobs list. It reloads each time the list opens again, after every action on a job, and when a
/// job, a step, a payment or a loan changes on any phone or PC.
final jobListProvider = FutureProvider.autoDispose<List<JobListItem>>((ref) async {
  watchLive(ref, {'jobs', 'job_steps', 'payment_steps', 'collections', 'loans'});
  await ref.watch(meProvider.future);
  Map<String, RecipeStep> recipe;
  try {
    recipe = await ref.watch(jobRecipeProvider.future);
  } catch (_) {
    recipe = const {}; // the list still shows; the usual days fall back to the defaults
  }
  return ref.watch(jobsRepositoryProvider).list(recipe);
});

/// One job page, by job id, live: it reloads when the job, its steps, payments, receipts, documents,
/// loan, tasks or timeline change on any phone or PC.
final jobDetailProvider = FutureProvider.autoDispose.family<JobDetail?, String>((ref, id) async {
  watchLive(ref, jobLiveTables, where: (c) => c['job_id'] == id || (c.table == 'jobs' && c['id'] == id));
  await ref.watch(meProvider.future);
  return ref.watch(jobsRepositoryProvider).detail(id);
});

/// Every step line of a job (the history of each step), by job id, live.
final jobStepLinesProvider = FutureProvider.autoDispose.family<List<TimelineLine>, String>((ref, id) async {
  watchLive(ref, {'timeline', 'job_steps'}, where: (c) => c['job_id'] == id);
  await ref.watch(meProvider.future);
  return ref.watch(jobsRepositoryProvider).stepLines(id);
});

/// After an action: the job page, its step history and the list read again.
void reloadJob(ProviderContainer container, String jobId) {
  container.invalidate(jobDetailProvider(jobId));
  container.invalidate(jobStepLinesProvider(jobId));
  container.invalidate(jobListProvider);
}

/// The kit from the quote, by lead id, for the dispatch list.
final jobKitProvider = FutureProvider.autoDispose.family<KitLine?, String>((ref, leadId) async {
  await ref.watch(meProvider.future);
  return ref.watch(jobsRepositoryProvider).kit(leadId);
});

/// The dispatch list being packed on a job, by job id; null until the page starts it from the kit.
/// It stays while the app runs, so leaving the page and coming back keeps the ticks.
final dispatchListProvider = StateProvider.family<DispatchList?, String>((ref, jobId) => null);

/// The serials entered on a job, by job id.
final serialsProvider = StateProvider.family<SerialsState?, String>((ref, jobId) => null);
