import 'dart:math' as math;

import 'jobs_format.dart';

// Rows as the database sends them (supabase/SCHEMA.md). Numbers may come as numbers or text, times as
// UTC text, dates as yyyy-mm-dd; the readers below accept both and never throw on a missing column.

String? _text(Object? v) => v is String ? v : null;
String _textOr(Object? v, String fallback) => v is String ? v : fallback;
bool _bool(Object? v, [bool fallback = false]) => v is bool ? v : fallback;
double? _num(Object? v) => v is num ? v.toDouble() : v is String ? double.tryParse(v) : null;
int? _int(Object? v) => v is num ? v.toInt() : v is String ? int.tryParse(v) : null;

/// A timestamptz: the moment, in UTC.
DateTime? readMoment(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

/// A date column: the office date at midnight (UTC-held, so it never shifts a day).
DateTime? readDate(Object? v) {
  if (v is! String) return null;
  final d = DateTime.tryParse(v);
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}

List<String> _texts(Object? v) => v is List ? [for (final x in v) if (x is String) x] : const [];

/// One row of the job_list view: the job, its customer, and the counts the list needs.
class JobRow {
  const JobRow({
    required this.id,
    required this.jobNo,
    required this.leadId,
    required this.customerId,
    required this.segment,
    required this.variant,
    required this.payWay,
    required this.stage,
    required this.stageSince,
    required this.state,
    required this.customerName,
    required this.customerPhones,
    required this.stepsOpen,
    required this.bookedAt,
    this.discom,
    this.systemKw,
    this.systemType,
    this.installedKw,
    this.portalAppNo,
    this.portalRegisteredOn,
    this.discomApprovedOn,
    this.dcrCertNo,
    this.netMeterNo,
    this.solarOnAt,
    this.handoverAt,
    this.centralSubsidyOn,
    this.stateSubsidyOn,
    this.secondContactName,
    this.secondContactPhone,
    this.bookedBy,
    this.customerArea,
    this.salesExecutiveName,
    this.stageLabel,
    this.nextStepTitle,
    this.portalAgeDays,
    this.price,
    this.paidByCustomer,
    this.trackingCode = '',
  });

  factory JobRow.fromMap(Map<String, dynamic> m) => JobRow(
        id: m['id'] as String,
        jobNo: _textOr(m['job_no'], ''),
        leadId: _textOr(m['lead_id'], ''),
        customerId: _textOr(m['customer_id'], ''),
        segment: _textOr(m['segment'], 'residential'),
        variant: _textOr(m['variant'], 'standard'),
        payWay: _textOr(m['pay_way'], 'own_funds'),
        stage: _textOr(m['stage'], 'booking'),
        stageSince: readMoment(m['stage_since']) ?? DateTime.now().toUtc(),
        state: _textOr(m['state'], 'active'),
        customerName: _textOr(m['customer_name'], 'Customer'),
        customerPhones: _texts(m['customer_phones']),
        stepsOpen: _int(m['steps_open']) ?? 0,
        bookedAt: readMoment(m['booked_at']) ?? DateTime.now().toUtc(),
        discom: _text(m['discom']),
        systemKw: _num(m['system_kw']),
        systemType: _text(m['system_type']),
        installedKw: _num(m['installed_kw']),
        portalAppNo: _text(m['portal_app_no']),
        portalRegisteredOn: readDate(m['portal_registered_on']),
        discomApprovedOn: readDate(m['discom_approved_on']),
        dcrCertNo: _text(m['dcr_cert_no']),
        netMeterNo: _text(m['net_meter_no']),
        solarOnAt: readMoment(m['solar_on_at']),
        handoverAt: readMoment(m['handover_at']),
        centralSubsidyOn: readDate(m['central_subsidy_on']),
        stateSubsidyOn: readDate(m['state_subsidy_on']),
        secondContactName: _text(m['second_contact_name']),
        secondContactPhone: _text(m['second_contact_phone']),
        bookedBy: _text(m['booked_by']),
        customerArea: _text(m['customer_area']),
        salesExecutiveName: _text(m['sales_executive_name']),
        stageLabel: _text(m['stage_label']),
        nextStepTitle: _text(m['next_step_title']),
        portalAgeDays: _int(m['portal_age_days']),
        price: _num(m['price']),
        paidByCustomer: _num(m['paid_by_customer']),
        trackingCode: _textOr(m['tracking_code'], ''),
      );

  final String id;
  final String jobNo;
  final String leadId;
  final String customerId;
  final String segment;
  final String variant;
  final String payWay;
  final String stage;
  final DateTime stageSince;
  final String state;
  final String customerName;
  final List<String> customerPhones;
  final int stepsOpen;
  final DateTime bookedAt;
  final String? discom;
  final double? systemKw;
  final String? systemType;
  final double? installedKw;
  final String? portalAppNo;
  final DateTime? portalRegisteredOn;
  final DateTime? discomApprovedOn;
  final String? dcrCertNo;
  final String? netMeterNo;
  final DateTime? solarOnAt;
  final DateTime? handoverAt;
  final DateTime? centralSubsidyOn;
  final DateTime? stateSubsidyOn;
  final String? secondContactName;
  final String? secondContactPhone;
  final String? bookedBy;
  final String? customerArea;
  final String? salesExecutiveName;
  final String? stageLabel;
  final String? nextStepTitle;
  final int? portalAgeDays;

  /// The payment plan's total; null for anyone without money rights.
  final double? price;
  final double? paidByCustomer;

  /// The customer's page link code.
  final String trackingCode;

  bool get isLoan => payWay == 'bank_loan';
  bool get isCancelled => state == 'cancelled';
  bool get cancelAsked => state == 'cancel_asked';
  bool get isCommercial => segment == 'commercial';
  bool get givesUpSubsidy => variant == 'give_it_up';
  bool get seesMoney => price != null;

  /// "3 kW on-grid".
  String get systemWords {
    final type = systemType == null ? '' : ' ${wordFor(systemTypeWords, systemType)}';
    return '${kw(systemKw)}$type';
  }

  /// "3 kW · Torrent · loan", the short line under a name.
  String get shortLine => [
        kw(systemKw),
        if (discom != null) discomShort(discom),
        if (isCommercial) 'commercial' else wordFor(payWayWords, payWay),
      ].join(' · ');

  /// "STG-2026-045".
  String get jobNoText => jobNoWords(jobNo);
}

/// One step of a job stage: Do, Check or Ask, with one owner.
class JobStep {
  const JobStep({
    required this.id,
    required this.jobId,
    required this.recipeKey,
    required this.stage,
    required this.position,
    required this.kind,
    required this.title,
    required this.optional,
    required this.status,
    this.ownerId,
    this.nextCheckOn,
    this.value,
    this.proofPath,
    this.note,
    this.doneBy,
    this.doneAt,
  });

  factory JobStep.fromMap(Map<String, dynamic> m) => JobStep(
        id: m['id'] as String,
        jobId: _textOr(m['job_id'], ''),
        recipeKey: _textOr(m['recipe_key'], ''),
        stage: _textOr(m['stage'], ''),
        position: _int(m['position']) ?? 0,
        kind: _textOr(m['kind'], 'do'),
        title: _textOr(m['title'], 'Step'),
        optional: _bool(m['optional']),
        status: _textOr(m['status'], 'todo'),
        ownerId: _text(m['owner_id']),
        nextCheckOn: readDate(m['next_check_on']),
        value: _text(m['value']),
        proofPath: _text(m['proof_path']),
        note: _text(m['note']),
        doneBy: _text(m['done_by']),
        doneAt: readMoment(m['done_at']),
      );

  final String id;
  final String jobId;
  final String recipeKey;
  final String stage;
  final int position;
  final String kind;
  final String title;
  final bool optional;
  final String status;
  final String? ownerId;
  final DateTime? nextCheckOn;
  final String? value;
  final String? proofPath;
  final String? note;
  final String? doneBy;
  final DateTime? doneAt;

  bool get isTodo => status == 'todo';
  bool get isDone => status == 'done';
  bool get isSkipped => status == 'skipped';

  /// The database does these itself: the token at Won, the scan when every document is in, and the
  /// verification when every document is verified (SCHEMA.md, Things to know 9).
  bool get doneByItself => const {'token', 'scan_documents', 'verify_documents'}.contains(recipeKey);
}

/// A step's defaults from the recipe (Settings): its kind and normal days.
class RecipeStep {
  const RecipeStep({required this.key, required this.stage, required this.position, required this.kind, required this.title, required this.roleKey, required this.optional, required this.dueDays});

  factory RecipeStep.fromMap(Map<String, dynamic> m) => RecipeStep(
        key: m['key'] as String,
        stage: _textOr(m['stage'], ''),
        position: _int(m['position']) ?? 0,
        kind: _textOr(m['kind'], 'do'),
        title: _textOr(m['title'], ''),
        roleKey: _textOr(m['role_key'], ''),
        optional: _bool(m['optional']),
        dueDays: _int(m['due_days']) ?? 1,
      );

  final String key;
  final String stage;
  final int position;
  final String kind;
  final String title;
  final String roleKey;
  final bool optional;
  final int dueDays;
}

/// The words and order of the job stages and the loan steps (stage_names).
class StageNames {
  const StageNames(this.rows);

  factory StageNames.fromRows(List<Map<String, dynamic>> rows) {
    final out = <({String pipeline, String key, String label, int position})>[
      for (final r in rows)
        (pipeline: _textOr(r['pipeline'], ''), key: _textOr(r['key'], ''), label: _textOr(r['label'], ''), position: _int(r['position']) ?? 0),
    ];
    return out.any((r) => r.pipeline == 'job') ? StageNames(out) : fallback;
  }

  /// The same words as the database, for the moment before they load.
  static const fallback = StageNames([
    (pipeline: 'job', key: 'booking', label: 'Booking', position: 1),
    (pipeline: 'job', key: 'registration', label: 'Registration', position: 2),
    (pipeline: 'job', key: 'discom_approval', label: 'DISCOM approval', position: 3),
    (pipeline: 'job', key: 'payment', label: 'Payment', position: 4),
    (pipeline: 'job', key: 'installation', label: 'Installation', position: 5),
    (pipeline: 'job', key: 'net_meter', label: 'Net meter', position: 6),
    (pipeline: 'job', key: 'solar_on', label: 'Solar ON', position: 7),
    (pipeline: 'job', key: 'subsidy', label: 'Subsidy', position: 8),
    (pipeline: 'job', key: 'service', label: 'Service', position: 9),
    (pipeline: 'loan', key: 'pre_check', label: 'Pre-check', position: 1),
    (pipeline: 'loan', key: 'jan_samarth', label: 'Apply on Jan Samarth', position: 2),
    (pipeline: 'loan', key: 'branch_visit', label: 'Branch visit', position: 3),
    (pipeline: 'loan', key: 'sanction', label: 'Sanction and bank check', position: 4),
    (pipeline: 'loan', key: 'wcr_bank_visit', label: 'WCR and bank visit', position: 5),
    (pipeline: 'loan', key: 'bank_payments', label: 'Bank payments', position: 6),
    (pipeline: 'loan', key: 'done', label: 'Loan complete', position: 7),
  ]);

  final List<({String pipeline, String key, String label, int position})> rows;

  List<({String key, String label, int position})> _of(String pipeline) {
    final list = [for (final r in rows) if (r.pipeline == pipeline) (key: r.key, label: r.label, position: r.position)];
    list.sort((a, b) => a.position.compareTo(b.position));
    return list;
  }

  List<({String key, String label, int position})> get jobStages => _of('job');
  List<({String key, String label, int position})> get loanSteps => _of('loan');

  String label(String pipeline, String key) {
    for (final r in rows) {
      if (r.pipeline == pipeline && r.key == key) return r.label;
    }
    return wordFor(const {}, key);
  }

  int position(String pipeline, String key) {
    for (final r in rows) {
      if (r.pipeline == pipeline && r.key == key) return r.position;
    }
    return 0;
  }

  String stage(String key) => label('job', key);

  /// "6 Net meter".
  String numbered(String key) => '${position('job', key)} ${stage(key)}';

  int get stageCount => jobStages.length;
}

/// A member of the team, with the keys of their roles (for who may do what, and the pickers).
class StaffInfo {
  const StaffInfo({required this.id, required this.name, required this.active, required this.roleKeys, required this.roleNames});

  factory StaffInfo.fromMap(Map<String, dynamic> m) {
    final keys = <String>{};
    final names = <String>[];
    final links = m['staff_roles'];
    if (links is List) {
      for (final link in links) {
        final role = link is Map ? link['roles'] : null;
        if (role is Map) {
          if (role['key'] is String) keys.add(role['key'] as String);
          if (role['name'] is String) names.add(role['name'] as String);
        }
      }
    }
    return StaffInfo(id: m['id'] as String, name: _textOr(m['name'], 'Someone'), active: _bool(m['active'], true), roleKeys: keys, roleNames: names);
  }

  final String id;
  final String name;
  final bool active;
  final Set<String> roleKeys;
  final List<String> roleNames;
}

/// The numbers from Settings (operations) the screens show.
class OpsSettings {
  const OpsSettings({this.capacityTolerancePercent = 10, this.portalAgeAmberDays = 45, this.portalAgeRedDays = 60});

  factory OpsSettings.fromMap(Map<String, dynamic> m) => OpsSettings(
        capacityTolerancePercent: _num(m['capacity_tolerance_percent']) ?? 10,
        portalAgeAmberDays: _int(m['portal_age_amber_days']) ?? 45,
        portalAgeRedDays: _int(m['portal_age_red_days']) ?? 60,
      );

  final double capacityTolerancePercent;
  final int portalAgeAmberDays;
  final int portalAgeRedDays;
}

/// When the job entered and left a stage.
class StageVisit {
  const StageVisit({required this.stage, required this.enteredAt, this.enteredBy, this.leftAt, this.note});

  factory StageVisit.fromMap(Map<String, dynamic> m) => StageVisit(
        stage: _textOr(m['stage'], ''),
        enteredAt: readMoment(m['entered_at']) ?? DateTime.now().toUtc(),
        enteredBy: _text(m['entered_by']),
        leftAt: readMoment(m['left_at']),
        note: _text(m['note']),
      );

  final String stage;
  final DateTime enteredAt;
  final String? enteredBy;
  final DateTime? leftAt;
  final String? note;
}

/// Someone on the job and what they did.
class JobPerson {
  const JobPerson({required this.staffId, required this.role, required this.addedAt, this.addedBy});

  factory JobPerson.fromMap(Map<String, dynamic> m) => JobPerson(
        staffId: _textOr(m['staff_id'], ''),
        role: _textOr(m['role'], ''),
        addedAt: readMoment(m['added_at']) ?? DateTime.now().toUtc(),
        addedBy: _text(m['added_by']),
      );

  final String staffId;
  final String role;
  final DateTime addedAt;
  final String? addedBy;
}

/// One line of the documents checklist.
class JobDocument {
  const JobDocument({
    required this.id,
    required this.kind,
    required this.label,
    required this.folder,
    required this.required,
    required this.status,
    this.rejectReason,
    this.filePath,
    this.receivedBy,
    this.receivedAt,
    this.verifiedBy,
    this.verifiedAt,
  });

  factory JobDocument.fromMap(Map<String, dynamic> m) => JobDocument(
        id: m['id'] as String,
        kind: _textOr(m['kind'], ''),
        label: _textOr(m['label'], wordFor(documentKindWords, _text(m['kind']))),
        folder: _textOr(m['folder'], 'documents'),
        required: _bool(m['required'], true),
        status: _textOr(m['status'], 'missing'),
        rejectReason: _text(m['reject_reason']),
        filePath: _text(m['file_path']),
        receivedBy: _text(m['received_by']),
        receivedAt: readMoment(m['received_at']),
        verifiedBy: _text(m['verified_by']),
        verifiedAt: readMoment(m['verified_at']),
      );

  final String id;
  final String kind;
  final String label;
  final String folder;
  final bool required;
  final String status;
  final String? rejectReason;
  final String? filePath;
  final String? receivedBy;
  final DateTime? receivedAt;
  final String? verifiedBy;
  final DateTime? verifiedAt;

  bool get inBankFolder => folder == 'bank';
}

/// One step of the payment plan: token, cash plan or loan split.
class PaymentStep {
  const PaymentStep({
    required this.id,
    required this.jobId,
    required this.position,
    required this.kind,
    required this.label,
    required this.payer,
    required this.amountDue,
    required this.isDue,
    required this.onHold,
    required this.amountPaid,
    required this.amountVerified,
    required this.status,
    this.dueStage,
    this.collectAt,
    this.collectorId,
    this.promisedReason,
    this.holdReason,
  });

  factory PaymentStep.fromMap(Map<String, dynamic> m) => PaymentStep(
        id: m['id'] as String,
        jobId: _textOr(m['job_id'], ''),
        position: _int(m['position']) ?? 0,
        kind: _textOr(m['kind'], ''),
        label: _textOr(m['label'], 'Payment'),
        payer: _textOr(m['payer'], 'customer'),
        amountDue: _num(m['amount_due']) ?? 0,
        isDue: _bool(m['is_due']),
        onHold: _bool(m['on_hold']),
        amountPaid: _num(m['amount_paid']) ?? 0,
        amountVerified: _num(m['amount_verified']) ?? 0,
        status: _textOr(m['status'], 'not_due'),
        dueStage: _text(m['due_stage']),
        collectAt: readMoment(m['collect_at']),
        collectorId: _text(m['collector_id']),
        promisedReason: _text(m['promised_reason']),
        holdReason: _text(m['hold_reason']),
      );

  final String id;
  final String jobId;
  final int position;
  final String kind;
  final String label;
  final String payer;
  final double amountDue;
  final bool isDue;
  final bool onHold;
  final double amountPaid;
  final double amountVerified;
  final String status;
  final String? dueStage;
  final DateTime? collectAt;
  final String? collectorId;
  final String? promisedReason;
  final String? holdReason;

  bool get fromBank => payer == 'bank';

  /// What is still to come on this step.
  double get balance => math.max(0.0, amountDue - amountPaid);

  bool get paidInFull => amountPaid >= amountDue;

  /// Due, not fully paid: the money people chase.
  bool get waiting => isDue && !paidInFull;
}

/// Money that came in, and where each cheque is.
class Collection {
  const Collection({
    required this.id,
    required this.receiptNo,
    required this.jobId,
    required this.stepId,
    required this.payer,
    required this.amount,
    required this.mode,
    required this.state,
    required this.stateAt,
    required this.collectedBy,
    required this.collectedAt,
    this.reference,
    this.receiptPath,
    this.chequeNo,
    this.chequeBank,
    this.chequeDate,
    this.chequePhotoPath,
    this.heldBy,
    this.depositBank,
    this.depositOn,
    this.depositSlipPath,
    this.verifiedBy,
    this.verifiedAt,
    this.note,
  });

  factory Collection.fromMap(Map<String, dynamic> m) => Collection(
        id: m['id'] as String,
        receiptNo: _int(m['receipt_no']) ?? 0,
        jobId: _textOr(m['job_id'], ''),
        stepId: _textOr(m['step_id'], ''),
        payer: _textOr(m['payer'], 'customer'),
        amount: _num(m['amount']) ?? 0,
        mode: _textOr(m['mode'], 'cash'),
        state: _textOr(m['state'], 'collected'),
        stateAt: readMoment(m['state_at']) ?? DateTime.now().toUtc(),
        collectedBy: _textOr(m['collected_by'], ''),
        collectedAt: readMoment(m['collected_at']) ?? DateTime.now().toUtc(),
        reference: _text(m['reference']),
        receiptPath: _text(m['receipt_path']),
        chequeNo: _text(m['cheque_no']),
        chequeBank: _text(m['cheque_bank']),
        chequeDate: readDate(m['cheque_date']),
        chequePhotoPath: _text(m['cheque_photo_path']),
        heldBy: _text(m['held_by']),
        depositBank: _text(m['deposit_bank']),
        depositOn: readDate(m['deposit_on']),
        depositSlipPath: _text(m['deposit_slip_path']),
        verifiedBy: _text(m['verified_by']),
        verifiedAt: readMoment(m['verified_at']),
        note: _text(m['note']),
      );

  final String id;
  final int receiptNo;
  final String jobId;
  final String stepId;
  final String payer;
  final double amount;
  final String mode;
  final String state;
  final DateTime stateAt;
  final String collectedBy;
  final DateTime collectedAt;
  final String? reference;
  final String? receiptPath;
  final String? chequeNo;
  final String? chequeBank;
  final DateTime? chequeDate;
  final String? chequePhotoPath;
  final String? heldBy;
  final String? depositBank;
  final DateTime? depositOn;
  final String? depositSlipPath;
  final String? verifiedBy;
  final DateTime? verifiedAt;
  final String? note;

  bool get isCheque => mode == 'cheque';

  /// A cheque that is still on its way: in hand, at the office or deposited.
  bool get clearing => const {'with_executive', 'at_office', 'deposited'}.contains(state);

  bool get settled => state == 'cleared' || state == 'verified';

  /// The cheque's next places, forward only (cheque_move).
  List<String> get nextPlaces {
    if (!isCheque) return const [];
    switch (state) {
      case 'with_executive':
        return const ['at_office', 'deposited', 'cleared', 'bounced'];
      case 'at_office':
        return const ['deposited', 'cleared', 'bounced'];
      case 'deposited':
        return const ['cleared', 'bounced'];
    }
    return const [];
  }
}

/// The loan track on a loan job.
class Loan {
  const Loan({
    required this.jobId,
    required this.step,
    required this.preCheck,
    this.bank,
    this.branch,
    this.officerName,
    this.officerPhone,
    this.eToken,
    this.sanctionAmount,
    this.loanAccountNo,
    this.sanctionedOn,
    this.bankCheckedOn,
    this.wcrSentOn,
    this.bankVisitAskedOn,
    this.nextCheckOn,
    this.updatedBy,
    this.updatedAt,
  });

  factory Loan.fromMap(Map<String, dynamic> m) => Loan(
        jobId: _textOr(m['job_id'], ''),
        step: _textOr(m['step'], 'pre_check'),
        preCheck: m['pre_check'] is Map ? Map<String, dynamic>.from(m['pre_check'] as Map) : const {},
        bank: _text(m['bank']),
        branch: _text(m['branch']),
        officerName: _text(m['officer_name']),
        officerPhone: _text(m['officer_phone']),
        eToken: _text(m['e_token']),
        sanctionAmount: _num(m['sanction_amount']),
        loanAccountNo: _text(m['loan_account_no']),
        sanctionedOn: readDate(m['sanctioned_on']),
        bankCheckedOn: readDate(m['bank_checked_on']),
        wcrSentOn: readDate(m['wcr_sent_on']),
        bankVisitAskedOn: readDate(m['bank_visit_asked_on']),
        nextCheckOn: readDate(m['next_check_on']),
        updatedBy: _text(m['updated_by']),
        updatedAt: readMoment(m['updated_at']),
      );

  final String jobId;
  final String step;
  final Map<String, dynamic> preCheck;
  final String? bank;
  final String? branch;
  final String? officerName;
  final String? officerPhone;
  final String? eToken;
  final double? sanctionAmount;
  final String? loanAccountNo;
  final DateTime? sanctionedOn;
  final DateTime? bankCheckedOn;
  final DateTime? wcrSentOn;
  final DateTime? bankVisitAskedOn;
  final DateTime? nextCheckOn;
  final String? updatedBy;
  final DateTime? updatedAt;

  bool get done => step == 'done';

  /// "SBI Sanjay Place".
  String get bankWords => [if (bank != null) bank!, if (branch != null) branch!].join(' ');
}

/// A cancel request and the owner's decision.
class Cancellation {
  const Cancellation({
    required this.id,
    required this.reason,
    required this.stageReached,
    required this.askedBy,
    required this.askedAt,
    required this.status,
    this.note,
    this.decidedBy,
    this.decidedAt,
    this.decisionNote,
    this.paidAmount,
    this.refundAmount,
    this.refundHow,
    this.refundPaidOn,
    this.keptAmount,
  });

  factory Cancellation.fromMap(Map<String, dynamic> m) => Cancellation(
        id: m['id'] as String,
        reason: _textOr(m['reason'], ''),
        stageReached: _textOr(m['stage_reached'], ''),
        askedBy: _textOr(m['asked_by'], ''),
        askedAt: readMoment(m['asked_at']) ?? DateTime.now().toUtc(),
        status: _textOr(m['status'], 'asked'),
        note: _text(m['note']),
        decidedBy: _text(m['decided_by']),
        decidedAt: readMoment(m['decided_at']),
        decisionNote: _text(m['decision_note']),
        paidAmount: _num(m['paid_amount']),
        refundAmount: _num(m['refund_amount']),
        refundHow: _text(m['refund_how']),
        refundPaidOn: readDate(m['refund_paid_on']),
        keptAmount: _num(m['kept_amount']),
      );

  final String id;
  final String reason;
  final String stageReached;
  final String askedBy;
  final DateTime askedAt;
  final String status;
  final String? note;
  final String? decidedBy;
  final DateTime? decidedAt;
  final String? decisionNote;
  final double? paidAmount;
  final double? refundAmount;
  final String? refundHow;
  final DateTime? refundPaidOn;
  final double? keptAmount;

  bool get refundDue => (refundAmount ?? 0) > 0 && refundPaidOn == null;
}

/// A complaint, AMC visit, portal complaint, inspection defect or first bill check.
class ServiceTicket {
  const ServiceTicket({
    required this.id,
    required this.ticketNo,
    required this.kind,
    required this.source,
    required this.description,
    required this.ownerId,
    required this.status,
    required this.dueAt,
    required this.openedBy,
    required this.openedAt,
    this.category,
    this.replyBy,
    this.closedBy,
    this.closedAt,
    this.resolution,
    this.customerConfirmed,
    this.rating,
    this.inverterReading,
  });

  factory ServiceTicket.fromMap(Map<String, dynamic> m) => ServiceTicket(
        id: m['id'] as String,
        ticketNo: _int(m['ticket_no']) ?? 0,
        kind: _textOr(m['kind'], 'complaint'),
        source: _textOr(m['source'], 'call'),
        description: _textOr(m['description'], ''),
        ownerId: _textOr(m['owner_id'], ''),
        status: _textOr(m['status'], 'open'),
        dueAt: readMoment(m['due_at']) ?? DateTime.now().toUtc(),
        openedBy: _textOr(m['opened_by'], ''),
        openedAt: readMoment(m['opened_at']) ?? DateTime.now().toUtc(),
        category: _text(m['category']),
        replyBy: readMoment(m['reply_by']),
        closedBy: _text(m['closed_by']),
        closedAt: readMoment(m['closed_at']),
        resolution: _text(m['resolution']),
        customerConfirmed: m['customer_confirmed'] is bool ? m['customer_confirmed'] as bool : null,
        rating: _int(m['rating']),
        inverterReading: _text(m['inverter_reading']),
      );

  final String id;
  final int ticketNo;
  final String kind;
  final String source;
  final String description;
  final String ownerId;
  final String status;
  final DateTime dueAt;
  final String openedBy;
  final DateTime openedAt;
  final String? category;
  final DateTime? replyBy;
  final String? closedBy;
  final DateTime? closedAt;
  final String? resolution;
  final bool? customerConfirmed;
  final int? rating;
  final String? inverterReading;

  bool get isOpen => status == 'open';
}

/// One line of the job's activity.
class TimelineLine {
  const TimelineLine({required this.id, required this.at, required this.kind, required this.summary, this.byStaff, this.note});

  factory TimelineLine.fromMap(Map<String, dynamic> m) => TimelineLine(
        id: _int(m['id']) ?? 0,
        at: readMoment(m['at']) ?? DateTime.now().toUtc(),
        kind: _textOr(m['kind'], ''),
        summary: _textOr(m['summary'], ''),
        byStaff: _text(m['by_staff']),
        note: _text(m['note']),
      );

  final int id;
  final DateTime at;
  final String kind;
  final String summary;
  final String? byStaff;
  final String? note;
}

/// Everything the job page shows. Lists the person may not see come back empty (row security).
class JobDetail {
  const JobDetail({
    required this.job,
    required this.steps,
    required this.history,
    required this.people,
    required this.documents,
    required this.payments,
    required this.collections,
    required this.loan,
    required this.cancellations,
    required this.tickets,
    required this.timeline,
  });

  final JobRow job;
  final List<JobStep> steps;
  final List<StageVisit> history;
  final List<JobPerson> people;
  final List<JobDocument> documents;
  final List<PaymentStep> payments;
  final List<Collection> collections;
  final Loan? loan;
  final List<Cancellation> cancellations;
  final List<ServiceTicket> tickets;
  final List<TimelineLine> timeline;

  List<JobStep> stepsOf(String stage) {
    final list = [for (final s in steps) if (s.stage == stage) s];
    list.sort((a, b) => a.position.compareTo(b.position));
    return list;
  }

  List<JobStep> get currentSteps => stepsOf(job.stage);

  /// The stage the job moves to next: the first later stage with steps on this job (Subsidy is
  /// skipped on commercial and Give It Up jobs). Null at Service.
  String? nextStage(StageNames names) {
    final here = names.position('job', job.stage);
    String? best;
    var bestPos = 1 << 20;
    for (final s in steps) {
      final p = names.position('job', s.stage);
      if (p > here && p < bestPos) {
        best = s.stage;
        bestPos = p;
      }
    }
    return best;
  }

  StageVisit? lastVisit(String stage) {
    StageVisit? out;
    for (final v in history) {
      if (v.stage == stage && (out == null || v.enteredAt.isAfter(out.enteredAt))) out = v;
    }
    return out;
  }

  Cancellation? get askedCancel {
    for (final c in cancellations) {
      if (c.status == 'asked') return c;
    }
    return null;
  }

  Cancellation? get decidedCancel {
    for (final c in cancellations) {
      if (c.status == 'cancelled') return c;
    }
    return null;
  }

  bool hasPerson(String? staffId, String role) => staffId != null && people.any((p) => p.staffId == staffId && p.role == role);

  List<PaymentStep> get customerSteps => [for (final p in payments) if (!p.fromBank) p];
  List<PaymentStep> get bankSteps => [for (final p in payments) if (p.fromBank) p];

  double get customerTotal => customerSteps.fold(0.0, (sum, p) => sum + p.amountDue);
  double get customerPaid => customerSteps.fold(0.0, (sum, p) => sum + p.amountPaid);
  double get bankTotal => bankSteps.fold(0.0, (sum, p) => sum + p.amountDue);

  /// The bank's money not yet verified, while the material is already out (Money at risk, Module 4).
  double get bankAtRisk {
    final dispatched = steps.any((s) => s.recipeKey == 'dispatch' && s.isDone);
    if (!dispatched) return 0;
    return bankSteps.fold(0.0, (sum, p) => sum + math.max(0.0, p.amountDue - p.amountVerified));
  }
}

// ------------------------------------------------------------------ what each job waits for

/// The five status colours of Module 2, always with words, plus three states of the job itself.
/// The order is the list's order: what needs action first.
enum JobHealth { late, ready, outside, customer, waiting, onTrack, service, cancelled }

class JobStatus {
  const JobStatus(this.health, this.words);

  final JobHealth health;
  final String words;
}

/// The step the job waits for: the first required open step of its stage, else the first open one.
JobStep? waitingStep(List<JobStep> stageSteps) {
  final open = [for (final s in stageSteps) if (s.isTodo) s]..sort((a, b) => a.position.compareTo(b.position));
  for (final s in open) {
    if (!s.optional) return s;
  }
  return open.isEmpty ? null : open.first;
}

/// Steps that are ours to do but wait on the customer for one thing (the one-time code for the
/// agreement): they show as waiting on the customer, with the words that say so.
bool stepNeedsCustomer(JobStep s) => s.recipeKey == 'agreement_approved';

/// The moment a Do step falls due: its days after the step before it was done (or the stage started).
DateTime stepDueAt(JobStep s, List<JobStep> stageSteps, DateTime stageSince, int? usualDays) {
  DateTime from = stageSince;
  for (final x in stageSteps) {
    if (x.position < s.position && x.doneAt != null && x.doneAt!.isAfter(from)) from = x.doneAt!;
  }
  return from.add(Duration(days: usualDays ?? 1));
}

/// Where the job stands, worked out from the step it waits for. A Do step is ours and is late after its
/// days from the stage start (the same due time as its task); a Check step waits on a DISCOM, bank or the
/// portal and is over its usual time after its check date; an Ask step waits on the customer.
/// [customerName] gives the one-time code step its words ("Needs Anil's code").
JobStatus jobStatus({
  required JobRow job,
  required JobStep? waiting,
  required int? usualDays,
  required DateTime now,
  List<JobStep> stageSteps = const [],
  PaymentStep? promised,
}) {
  if (job.isCancelled) return const JobStatus(JobHealth.cancelled, 'Cancelled');
  if (job.stepsOpen == 0 && waiting == null) {
    return job.stage == 'service'
        ? const JobStatus(JobHealth.service, 'In service')
        : const JobStatus(JobHealth.ready, 'Ready for the next stage');
  }
  if (waiting == null) return const JobStatus(JobHealth.onTrack, 'On track');
  final today = Ist.dayOf(now);
  final started = Ist.dayOf(job.stageSince);
  if (stepNeedsCustomer(waiting)) {
    return JobStatus(JobHealth.customer, 'Needs ${possessive(job.customerName)} code');
  }
  switch (waiting.kind) {
    case 'ask':
      if (promised != null && promised.status == 'promised' && promised.collectAt != null) {
        return JobStatus(JobHealth.customer, 'Promised ${_promisedWords(promised.collectAt!, now)}');
      }
      return const JobStatus(JobHealth.customer, 'Waiting on the customer');
    case 'check':
      final usual = usualDays ?? 15;
      final checkOn = waiting.nextCheckOn ?? started.add(Duration(days: usual));
      final over = Ist.daysBetween(checkOn, today);
      if (over > 0) return JobStatus(JobHealth.outside, '${dayCount(over)} over the usual $usual');
      return JobStatus(JobHealth.waiting, 'Day ${Ist.daysBetween(started, today)}, usually $usual');
    default:
      final due = stepDueAt(waiting, stageSteps, job.stageSince, usualDays);
      if (now.isAfter(due)) {
        final behind = math.max(1, Ist.daysBetween(Ist.dayOf(due), today));
        return JobStatus(JobHealth.late, 'We are ${dayCount(behind)} late');
      }
      return const JobStatus(JobHealth.onTrack, 'On track');
  }
}

/// "Mon 2 Nov, 11 am": the date a customer promised.
String _promisedWords(DateTime at, DateTime now) {
  final wall = Ist.of(at);
  final day = dayWords(wall, now: now);
  final time = clockWords(at).replaceAll(':00', '');
  return '$day, $time';
}

/// One row of the Jobs list: the job, its stage's steps, what it waits for and on whom, and money due.
class JobListItem {
  const JobListItem({
    required this.job,
    required this.stageSteps,
    required this.status,
    this.waiting,
    this.moneyDue,
    this.nextMoney,
    this.loanBank,
    this.loanStep,
    this.usualDays,
  });

  final JobRow job;
  final List<JobStep> stageSteps;
  final JobStatus status;
  final JobStep? waiting;

  /// The waiting step's normal days from the recipe (Settings).
  final int? usualDays;

  /// The first payment due and not paid, for those who see money.
  final PaymentStep? moneyDue;

  /// The next payment that is not due yet (what comes after), for those who see money.
  final PaymentStep? nextMoney;

  /// The bank on a loan job, when the loan track is the person's to see.
  final String? loanBank;
  final String? loanStep;

  int get stepsDone => stageSteps.where((s) => !s.isTodo).length;

  /// Whole office days the job has been in this stage.
  int daysHere(DateTime now) => Ist.daysBetween(Ist.dayOf(job.stageSince), Ist.dayOf(now));
}

// ------------------------------------------------------------------ money, as payments_refresh counts it

/// What each step will have paid after [paidTotal] in all from this payer, filled in step order: less than
/// agreed leaves the balance on the step, more moves on to the next one (the database's own rule, shown
/// before saving so the executive sees the account after this payment).
List<double> paidInOrder(List<double> dues, double paidTotal) {
  var before = 0.0;
  final out = <double>[];
  for (final due in dues) {
    out.add(math.min(due, math.max(0.0, paidTotal - before)));
    before += due;
  }
  return out;
}

// ------------------------------------------------------------------ the kit, the dispatch list and the serials

/// The kit the quote was made for (requirement_lines): what goes on the dispatch list from the quote.
class KitLine {
  const KitLine({this.panelCount, this.panelWatt, this.panelBrand, this.panelDcr, this.inverterKw, this.inverterType, this.inverterBrand, this.structureMaterial, this.systemType, this.batteryKwh});

  factory KitLine.fromMap(Map<String, dynamic> m) => KitLine(
        panelCount: _int(m['panel_count']),
        panelWatt: _text(m['panel_watt']),
        panelBrand: _text(m['panel_brand']),
        panelDcr: m['panel_dcr'] is bool ? m['panel_dcr'] as bool : null,
        inverterKw: _num(m['inverter_kw']),
        inverterType: _text(m['inverter_type']),
        inverterBrand: _text(m['inverter_brand']),
        structureMaterial: _text(m['structure_material']),
        systemType: _text(m['system_type']),
        batteryKwh: _num(m['battery_kwh']),
      );

  final int? panelCount;
  final String? panelWatt;
  final String? panelBrand;
  final bool? panelDcr;
  final double? inverterKw;
  final String? inverterType;
  final String? inverterBrand;
  final String? structureMaterial;
  final String? systemType;
  final double? batteryKwh;

  bool get hybrid => systemType == 'hybrid' || (batteryKwh ?? 0) > 0;
}

/// One line of the dispatch list: from the quote (the kit) or the standard list, with a quantity in
/// words ("× 9", "40 m", "1 set") and whether it is packed.
class DispatchItem {
  const DispatchItem({required this.key, required this.title, required this.quantity, this.line, this.fromQuote = false, this.packed = false, this.serials = false});

  final String key;
  final String title;
  final String quantity;
  final String? line;
  final bool fromQuote;
  final bool packed;

  /// The item's serials are scanned on the serial page (panels, the inverter).
  final bool serials;

  DispatchItem copyWith({String? quantity, String? line, bool? packed}) =>
      DispatchItem(key: key, title: title, quantity: quantity ?? this.quantity, line: line ?? this.line, fromQuote: fromQuote, packed: packed ?? this.packed, serials: serials);
}

/// The standard items every job's dispatch list starts with (Module 3); Settings edits the list later.
const List<DispatchItem> standardDispatchItems = [
  DispatchItem(key: 'dc_cable', title: 'DC cable 4 sq mm, red and black', quantity: '40 m'),
  DispatchItem(key: 'ac_cable', title: 'AC cable', quantity: '15 m'),
  DispatchItem(key: 'acdb', title: 'ACDB', quantity: '1'),
  DispatchItem(key: 'dcdb', title: 'DCDB', quantity: '1'),
  DispatchItem(key: 'earthing', title: 'Earthing kit', quantity: '3', line: 'Electrode, backfill, cable'),
  DispatchItem(key: 'arrester', title: 'Lightning arrester', quantity: '1'),
  DispatchItem(key: 'mc4', title: 'MC4 connector pairs', quantity: '4'),
  DispatchItem(key: 'lugs', title: 'Lugs, ties and tape', quantity: '1 lot'),
  DispatchItem(key: 'conduit', title: 'Conduit pipe', quantity: '20 m'),
  DispatchItem(key: 'stickers', title: 'Logo stickers', quantity: '1 set', line: 'MNRE sizes, a set per job'),
];

/// The dispatch list of one job as it is being packed. It lives in the app until the Dispatch step is
/// done; the step's note then keeps what went to the customer.
class DispatchList {
  const DispatchList({required this.items, this.vehiclePhoto});

  final List<DispatchItem> items;
  final String? vehiclePhoto;

  /// The kit from the quote (or, without the quote's line, the panels and inverter by name only)
  /// then the standard items.
  factory DispatchList.start(JobRow job, KitLine? kit) {
    final count = kit?.panelCount;
    final watt = kit?.panelWatt;
    final dcr = kit?.panelDcr == true;
    final inverterKw = kit?.inverterKw;
    final inverterType = wordFor(systemTypeWords, kit?.systemType ?? job.systemType);
    final material = kit?.structureMaterial;
    final panels = DispatchItem(
      key: 'panels',
      title: watt == null ? 'Solar panels' : 'Solar panels, $watt W${dcr ? ' DCR' : ''}',
      quantity: count == null ? 'as quoted' : '× $count',
      line: 'Serials scanned at dispatch',
      fromQuote: true,
      serials: true,
    );
    final inverter = DispatchItem(
      key: 'inverter',
      title: inverterKw == null ? 'Inverter' : 'Inverter, ${plainNumber(inverterKw)} kW $inverterType'.trim(),
      quantity: '× 1',
      line: 'Serial scanned at dispatch',
      fromQuote: true,
      serials: true,
    );
    final structure = DispatchItem(
      key: 'structure',
      title: material == null ? 'Mounting structure' : 'Mounting structure, ${material.toUpperCase()}',
      quantity: '1 set',
      line: count == null ? 'For the panels' : 'For $count panels',
      fromQuote: true,
    );
    return DispatchList(items: [
      panels,
      inverter,
      structure,
      if (kit != null && kit.hybrid) const DispatchItem(key: 'battery', title: 'Battery', quantity: '1 set', fromQuote: true),
      ...standardDispatchItems,
    ]);
  }

  int get packedCount => items.where((i) => i.packed).length;
  int get total => items.length;
  List<DispatchItem> get left => [for (final i in items) if (!i.packed) i];
  bool get complete => left.isEmpty && vehiclePhoto != null;

  DispatchList copyWith({List<DispatchItem>? items, String? vehiclePhoto}) => DispatchList(items: items ?? this.items, vehiclePhoto: vehiclePhoto ?? this.vehiclePhoto);

  DispatchList toggle(String key) => copyWith(items: [for (final i in items) if (i.key == key) i.copyWith(packed: !i.packed) else i]);

  DispatchList withItem(DispatchItem item) => copyWith(items: [...items, item]);

  DispatchList quantity(String key, String quantity) => copyWith(items: [for (final i in items) if (i.key == key) i.copyWith(quantity: quantity) else i]);

  /// What went to the customer, for the step's note: "13 items: Solar panels, 545 W DCR × 9; ...".
  String get summary => '$total items: ${[for (final i in items) '${i.title} ${i.quantity}'].join('; ')}';
}

/// One serial typed or scanned on a job.
class SerialEntry {
  const SerialEntry({required this.serial, required this.what, required this.at, required this.by, this.typed = false, this.blocked});

  final String serial;

  /// panel or inverter.
  final String what;
  final DateTime at;
  final String by;
  final bool typed;

  /// Why it does not count: already on this job, or not a serial.
  final String? blocked;

  bool get counts => blocked == null;
}

/// The serials of one job as they come in, kept in the app until the Serials step is done; the step's
/// note then keeps them all.
class SerialsState {
  const SerialsState({required this.entries, this.panelsWanted, this.labelsPhoto});

  final List<SerialEntry> entries;
  final int? panelsWanted;
  final String? labelsPhoto;

  List<SerialEntry> get panels => [for (final e in entries) if (e.what == 'panel' && e.counts) e];
  List<SerialEntry> get inverters => [for (final e in entries) if (e.what == 'inverter' && e.counts) e];

  bool get panelsDone => panelsWanted != null && panels.length >= panelsWanted!;
  bool get inverterDone => inverters.isNotEmpty;

  SerialsState copyWith({List<SerialEntry>? entries, int? panelsWanted, String? labelsPhoto}) =>
      SerialsState(entries: entries ?? this.entries, panelsWanted: panelsWanted ?? this.panelsWanted, labelsPhoto: labelsPhoto ?? this.labelsPhoto);

  /// Checks a serial and adds it, newest first: blocked when it is already on this job or does not
  /// look like a serial (at least 8 letters and digits).
  SerialsState add(String raw, {required String what, required DateTime at, required String by, bool typed = false}) {
    final serial = raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
    String? blocked;
    if (!RegExp(r'^[A-Z0-9-]{8,}$').hasMatch(serial)) {
      blocked = 'Not a serial: letters and digits, at least 8';
    } else if (entries.any((e) => e.serial == serial && e.counts)) {
      blocked = 'Blocked: already scanned on this job';
    }
    return copyWith(entries: [SerialEntry(serial: serial, what: what, at: at, by: by, typed: typed, blocked: blocked), ...entries]);
  }

  /// The serials for the step's note: "9 panels: ...; inverter: ...".
  String get summary => [
        '${panels.length} panels: ${[for (final e in panels.reversed) e.serial].join(', ')}',
        if (inverters.isNotEmpty) 'inverter: ${[for (final e in inverters.reversed) e.serial].join(', ')}',
      ].join('; ');
}
