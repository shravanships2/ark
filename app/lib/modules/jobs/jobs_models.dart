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

Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const <String, dynamic>{};

/// A timestamptz or a date column, whichever the row holds: a plain yyyy-mm-dd reads as that office
/// date, anything longer as the moment.
DateTime? readMomentOrDate(Object? v) => v is String && v.length == 10 ? readDate(v) : readMoment(v);

// ------------------------------------------------------------------ step proof (job_steps.proof)

/// One line of a checklist field (the DVVNL file, the bank file): a document ticked present when the
/// file is put together, with the document kind Arka keeps for it when it has one.
class ChecklistItem {
  const ChecklistItem({required this.key, required this.label, this.documentKind});

  factory ChecklistItem.fromMap(Map<String, dynamic> m) => ChecklistItem(
        key: _textOr(m['key'], ''),
        label: _textOr(m['label'], wordFor(const {}, _text(m['key']))),
        documentKind: _text(m['document_kind']),
      );

  static List<ChecklistItem> listOf(Object? v) => v is List
      ? [
          for (final x in v)
            if (x is Map && x['key'] is String && (x['key'] as String).isNotEmpty) ChecklistItem.fromMap(Map<String, dynamic>.from(x)),
        ]
      : const [];

  final String key;
  final String label;

  /// `jcr`, `e_token`, `aadhaar_front`...: the job's document of this kind, when Arka has it.
  final String? documentKind;
}

/// The ticked items of a checklist value: the list of their keys.
List<String> checkedKeys(Object? v) => v is List ? [for (final x in v) if (x is String && x.isNotEmpty) x] : const [];

/// One proof field of a step: what its owner gives when the step is done (a photo, a number with its
/// unit, a text with its pattern, a date, a choice, yes or no, a checklist). The list comes from the
/// recipe and is copied onto each step; `locked` fields are the ones Arka's own rules need.
class ProofField {
  const ProofField({
    required this.key,
    required this.label,
    required this.type,
    this.required = false,
    this.min = 1,
    this.unit,
    this.options = const [],
    this.pattern,
    this.locked = false,
    this.items = const [],
  });

  factory ProofField.fromMap(Map<String, dynamic> m) => ProofField(
        key: _textOr(m['key'], ''),
        label: _textOr(m['label'], wordFor(const {}, _text(m['key']))),
        type: _textOr(m['type'], 'text'),
        required: _bool(m['required']),
        min: math.max(1, _int(m['min']) ?? 1),
        unit: _text(m['unit']),
        options: _texts(m['options']),
        pattern: _text(m['pattern']),
        locked: _bool(m['locked']),
        items: ChecklistItem.listOf(m['items']),
      );

  /// The fields of a stored proof list, in order; entries without a key are left out.
  static List<ProofField> listOf(Object? v) => v is List
      ? [
          for (final x in v)
            if (x is Map && x['key'] is String && (x['key'] as String).isNotEmpty) ProofField.fromMap(Map<String, dynamic>.from(x)),
        ]
      : const [];

  final String key;
  final String label;

  /// `photo` `number` `text` `date` `choice` `yesno`.
  final String type;
  final bool required;

  /// The number of photos a required photo field needs.
  final int min;

  /// What a number counts: ₹, kW, units.
  final String? unit;
  final List<String> options;

  /// A regular expression a text must match.
  final String? pattern;
  final bool locked;

  /// A checklist's lines, in order.
  final List<ChecklistItem> items;

  bool get isPhoto => type == 'photo';

  /// A list of documents ticked present (its value is the list of ticked keys).
  bool get isChecklist => type == 'checklist';

  /// Typed into a form row (the rest are chips, photos or a checklist).
  bool get isTyped => type == 'number' || type == 'text' || type == 'date';
}

/// The keys of a step's checklist fields: their values are lists of ticked keys, not photos.
Set<String> checklistKeys(List<ProofField> proof) => {for (final f in proof) if (f.isChecklist) f.key};

/// The key of the extra photos any step takes (job_steps.values.extra_photos).
const extraPhotosKey = 'extra_photos';

/// The photos in a stored value: a list of photo objects (or plain paths, from older rows).
int photoCountOf(Object? v) => v is List ? v.where((x) => (x is Map && x['path'] is String) || (x is String && x.isNotEmpty)).length : 0;

/// The paths of the photos in a stored value.
List<String> photoPathsOf(Object? v) => v is List
    ? [
        for (final x in v)
          if (x is Map && x['path'] is String && (x['path'] as String).isNotEmpty) x['path'] as String else if (x is String && x.isNotEmpty) x,
      ]
    : const [];

bool _blank(Object? v) => v == null || (v is String && v.trim().isEmpty) || (v is List && v.isEmpty);

/// "16 digits" for the patterns people meet (a number of a set length), else null.
String? patternWords(String pattern) {
  final exact = RegExp(r'^\^(?:\[0-9\]|\\d)\{(\d+)\}\$$').firstMatch(pattern);
  if (exact != null) return '${exact.group(1)} digits';
  final range = RegExp(r'^\^(?:\[0-9\]|\\d)\{(\d+),(\d+)\}\$$').firstMatch(pattern);
  if (range != null) return '${range.group(1)} to ${range.group(2)} digits';
  return null;
}

/// What is wrong with one proof value: [missing] when a required one is not given (the words then name
/// the thing: "the receipt photo"), else the words of the problem. Null when it is fine.
({bool missing, String words})? proofIssue(ProofField f, Object? v) {
  final name = lowerFirst(f.label);
  switch (f.type) {
    case 'photo':
      final n = photoCountOf(v);
      final want = f.required ? f.min : 0;
      if (n >= want) return null;
      if (n == 0) return (missing: true, words: want <= 1 ? 'the $name' : 'at least $want $name');
      return (missing: false, words: 'Needs at least $want $name, $n so far');
    case 'number':
      if (_blank(v)) return f.required ? (missing: true, words: 'the $name') : null;
      final x = v is num ? v : double.tryParse('$v'.replaceAll(',', '').replaceAll('₹', '').trim());
      return x == null ? (missing: false, words: 'Type the $name as a number') : null;
    case 'date':
      if (_blank(v)) return f.required ? (missing: true, words: 'the $name') : null;
      return readDate(v) == null ? (missing: false, words: 'Pick the $name from the calendar') : null;
    case 'choice':
      if (_blank(v)) return f.required ? (missing: true, words: 'the $name') : null;
      return f.options.isNotEmpty && !f.options.contains(v) ? (missing: false, words: 'Pick one of the choices for the $name') : null;
    case 'yesno':
      if (v is bool) return null;
      return f.required ? (missing: true, words: 'a yes or no for the $name') : null;
    case 'checklist':
      // required means every line ticked
      if (!f.required || f.items.isEmpty) return null;
      final ticked = checkedKeys(v).toSet();
      final left = [for (final i in f.items) if (!ticked.contains(i.key)) i];
      if (left.isEmpty) return null;
      final the = name.startsWith('the ') ? name : 'the $name';
      if (ticked.isEmpty) return (missing: true, words: 'every item of $the ticked');
      if (left.length > 3) return (missing: true, words: '${left.length} more items of $the ticked');
      return (missing: true, words: '${joinAnd([for (final i in left) i.label])} ticked on $the');
  }
  // text
  if (_blank(v)) return f.required ? (missing: true, words: 'the $name') : null;
  final p = f.pattern;
  if (p == null || p.isEmpty) return null;
  RegExp? re;
  try {
    re = RegExp(p);
  } catch (_) {
    return null; // a pattern the phone cannot read: the database checks it
  }
  if (re.hasMatch('$v'.trim())) return null;
  final shape = patternWords(p);
  return (missing: false, words: shape == null ? 'The $name is not in the right form' : 'The $name has $shape');
}

/// Everything still wrong with a step's proof, in one or two plain sentences ("Needs the receipt photo
/// and the date paid."); null when the step can be saved.
String? proofWords(List<ProofField> fields, Map<String, Object?> values) {
  final missing = <String>[];
  final other = <String>[];
  for (final f in fields) {
    final issue = proofIssue(f, values[f.key]);
    if (issue == null) continue;
    (issue.missing ? missing : other).add(issue.words);
  }
  if (missing.isEmpty && other.isEmpty) return null;
  return [if (missing.isNotEmpty) 'Needs ${joinAnd(missing)}.', for (final o in other) '$o.'].join(' ');
}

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
    this.proof = const [],
    this.values = const {},
    this.undoUntil,
    this.waitingOn,
    this.waitSince,
    this.waitDays,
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
        proof: ProofField.listOf(m['proof']),
        values: _map(m['values']),
        undoUntil: readMoment(m['undo_until']),
        waitingOn: _text(m['waiting_on']),
        waitSince: readMomentOrDate(m['wait_since']),
        waitDays: _int(m['wait_days']),
      );

  JobStep copyWith({
    String? status,
    String? doneBy,
    DateTime? doneAt,
    List<ProofField>? proof,
    Map<String, dynamic>? values,
    String? note,
    DateTime? undoUntil,
    String? stage,
    String? ownerId,
    DateTime? nextCheckOn,
    String? waitingOn,
    DateTime? waitSince,
    int? waitDays,
  }) =>
      JobStep(
        id: id,
        jobId: jobId,
        recipeKey: recipeKey,
        stage: stage ?? this.stage,
        position: position,
        kind: kind,
        title: title,
        optional: optional,
        status: status ?? this.status,
        ownerId: ownerId ?? this.ownerId,
        nextCheckOn: nextCheckOn ?? this.nextCheckOn,
        value: value,
        proofPath: proofPath,
        note: note ?? this.note,
        doneBy: doneBy ?? this.doneBy,
        doneAt: doneAt ?? this.doneAt,
        proof: proof ?? this.proof,
        values: values ?? this.values,
        undoUntil: undoUntil ?? this.undoUntil,
        waitingOn: waitingOn ?? this.waitingOn,
        waitSince: waitSince ?? this.waitSince,
        waitDays: waitDays ?? this.waitDays,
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

  /// The proof fields the step asks for when it is done, and what was given (photos as lists of
  /// stored photos, `extra_photos` for more on any step).
  final List<ProofField> proof;
  final Map<String, dynamic> values;

  /// Until when the person who did it may still undo it (the database allows 30 seconds).
  final DateTime? undoUntil;

  /// A wait outside (note 41): who we wait on (the office or branch, with the officer where known),
  /// since when, and the expected days. The next check date is [nextCheckOn].
  final String? waitingOn;
  final DateTime? waitSince;
  final int? waitDays;

  bool get isTodo => status == 'todo';
  bool get isDone => status == 'done';
  bool get isSkipped => status == 'skipped';

  /// The database does these itself: the booking amount at Won, the scan when every document is in,
  /// and the verification when every document is verified (SCHEMA.md, Things to know 9).
  bool get doneByItself => const {'token', 'scan_documents', 'verify_documents'}.contains(recipeKey);

  /// The payment milestones: the database clears them as soon as their dues are paid (the receipts
  /// ledger), so nobody ticks them.
  bool get clearsByLedger => paymentMilestones.contains(recipeKey);

  /// Steps without a Done button for anyone.
  bool get noButton => doneByItself || clearsByLedger;

  /// Extra photos added on this step.
  List<String> get extraPhotos => photoPathsOf(values[extraPhotosKey]);
}

/// The payment steps of the stages that clear themselves from the receipts.
const paymentMilestones = {'cash_before_dispatch', 'loan_balance', 'cash_last_15'};

/// A step's defaults from the recipe (Settings): its kind and normal days, and for a conditional step
/// its condition and the stage from which it can be done.
class RecipeStep {
  const RecipeStep({
    required this.key,
    required this.stage,
    required this.position,
    required this.kind,
    required this.title,
    required this.roleKey,
    required this.optional,
    required this.dueDays,
    this.condition,
    this.startStage,
    this.proof = const [],
    this.afterKeys = const [],
    this.place,
    this.waitDays,
    this.appliesTo = 'all',
  });

  factory RecipeStep.fromMap(Map<String, dynamic> m) => RecipeStep(
        key: m['key'] as String,
        stage: _textOr(m['stage'], ''),
        position: _int(m['position']) ?? 0,
        kind: _textOr(m['kind'], 'do'),
        title: _textOr(m['title'], ''),
        roleKey: _textOr(m['role_key'], ''),
        optional: _bool(m['optional']),
        dueDays: _int(m['due_days']) ?? 1,
        condition: _text(m['condition']),
        startStage: _text(m['start_stage']),
        proof: ProofField.listOf(m['proof']),
        afterKeys: _texts(m['after_keys']),
        place: _text(m['place']),
        waitDays: _int(m['wait_days']),
        appliesTo: _textOr(m['applies_to'], 'all'),
      );

  final String key;
  final String stage;
  final int position;
  final String kind;
  final String title;
  final String roleKey;
  final bool optional;
  final int dueDays;

  /// `name_mismatch` or `load_short`: a step added when its condition holds (or by hand).
  final String? condition;

  /// The stage from which the step can be done (its own stage when null).
  final String? startStage;
  final List<ProofField> proof;

  /// The steps it starts after (Build 15): it starts when each of them is done or not on the job; its
  /// task is made then and its days count from then.
  final List<String> afterKeys;

  /// Where it is done outside the office: `torrent_office`, `dvvnl_office`, `bank`, `pm_portal`,
  /// `jansamarth`; null at the office or the site.
  final String? place;

  /// A check step's first check, in days after its wait starts.
  final int? waitDays;

  /// `all`, `own_funds`, `bank_loan`, `dvvnl`, `torrent`, `no_survey`, `off`.
  final String appliesTo;

  bool get conditional => condition != null && condition!.isNotEmpty;

  /// A step of the loan's own work: at the bank or on JanSamarth, or one only loan jobs have.
  bool get loanWork => place == 'bank' || place == 'jansamarth' || appliesTo == 'bank_loan';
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

/// One step of the payment plan: the booking amount, the cash plan or the loan split.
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
    this.kind = 'milestone',
    this.payerName,
    this.reverses,
    this.reversedBy,
    this.reverseReason,
    this.lat,
    this.lng,
  });

  factory Collection.fromMap(Map<String, dynamic> m) => Collection(
        id: m['id'] as String,
        receiptNo: _int(m['receipt_no']) ?? 0,
        jobId: _textOr(m['job_id'], ''),
        stepId: _textOr(m['step_id'], ''),
        kind: _textOr(m['kind'], 'milestone'),
        payerName: _text(m['payer_name']),
        reverses: _text(m['reverses']),
        reversedBy: _text(m['reversed_by']),
        reverseReason: _text(m['reverse_reason']),
        lat: _num(m['lat']),
        lng: _num(m['lng']),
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

  /// The due it was given for; empty when none (the oldest open dues take it).
  final String stepId;

  /// `customer`, `bank` or `other` ([payerName] says who).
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

  /// What it is for: `booking` `advance` `margin` `loan_disbursement` `milestone` `variation` `refund`.
  final String kind;
  final String? payerName;

  /// A reversing row names the receipt it reverses; the reversed receipt names its reversal.
  final String? reverses;
  final String? reversedBy;
  final String? reverseReason;
  final double? lat;
  final double? lng;

  /// A cheque or a demand draft: it counts once it is cleared.
  bool get isCheque => mode == 'cheque' || mode == 'demand_draft';

  bool get isReversal => reverses != null;
  bool get isReversed => reversedBy != null;
  bool get isRefund => kind == 'refund';
  bool get hasStep => stepId.isNotEmpty;

  /// The photos kept with it: the receipt, the cheque, the deposit slip.
  List<String> get photos => [for (final p in [receiptPath, chequePhotoPath, depositSlipPath]) if (p != null && p.isNotEmpty) p];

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
  const TimelineLine({required this.id, required this.at, required this.kind, required this.summary, this.byStaff, this.note, this.detail = const {}});

  factory TimelineLine.fromMap(Map<String, dynamic> m) => TimelineLine(
        id: _int(m['id']) ?? 0,
        at: readMoment(m['at']) ?? DateTime.now().toUtc(),
        kind: _textOr(m['kind'], ''),
        summary: _textOr(m['summary'], ''),
        byStaff: _text(m['by_staff']),
        note: _text(m['note']),
        detail: _map(m['detail']),
      );

  final int id;
  final DateTime at;
  final String kind;
  final String summary;
  final String? byStaff;
  final String? note;

  /// The facts behind the line; a `step` line has `step_id`, `recipe_key`, `action` (`done`
  /// `skipped` `reopened` `added`), `values` and `reason`.
  final Map<String, dynamic> detail;
}

/// One event in a step's history, from its `step` timeline lines.
class StepEvent {
  const StepEvent({required this.action, required this.at, this.by, this.values = const {}, this.reason, this.summary = ''});

  /// `done`, `skipped`, `reopened` or `added`.
  final String action;
  final DateTime at;
  final String? by;
  final Map<String, dynamic> values;
  final String? reason;
  final String summary;
}

/// The history of one step, oldest first: every done, skip, reopen and add from the timeline. A step
/// done before its lines carried the facts gets its done from the step itself.
List<StepEvent> stepHistory(JobStep s, List<TimelineLine> lines) {
  final out = <StepEvent>[];
  for (final l in lines) {
    if (l.kind != 'step' || l.detail['step_id'] != s.id) continue;
    final reason = l.detail['reason'];
    out.add(StepEvent(
      action: _textOr(l.detail['action'], 'done'),
      at: l.at,
      by: l.byStaff,
      values: _map(l.detail['values']),
      reason: reason is String && reason.trim().isNotEmpty ? reason.trim() : l.note,
      summary: l.summary,
    ));
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  if (!s.isTodo && s.doneAt != null && !out.any((e) => e.action == 'done' || e.action == 'skipped')) {
    out.add(StepEvent(action: s.isDone ? 'done' : 'skipped', at: s.doneAt!, by: s.doneBy, values: s.values, reason: s.isSkipped ? s.note : null));
    out.sort((a, b) => a.at.compareTo(b.at));
  }
  return out;
}

/// The job's money as the database counts it (the job_money view): what is planned, what came in and
/// counts, what is due now, the credit and what was paid back. Null without money rights.
class JobMoney {
  const JobMoney({this.planned = 0, this.received = 0, this.dueNow = 0, this.credit = 0, this.refunded = 0, this.bankPlanned = 0, this.bankReceived = 0});

  factory JobMoney.fromMap(Map<String, dynamic> m) => JobMoney(
        planned: _num(m['planned']) ?? 0,
        received: _num(m['received']) ?? 0,
        dueNow: _num(m['due_now']) ?? 0,
        credit: _num(m['credit']) ?? 0,
        refunded: _num(m['refunded']) ?? 0,
        bankPlanned: _num(m['bank_planned']) ?? 0,
        bankReceived: _num(m['bank_received']) ?? 0,
      );

  final double planned;
  final double received;
  final double dueNow;
  final double credit;
  final double refunded;
  final double bankPlanned;
  final double bankReceived;
}

/// The company's details for receipts (settings.company). Empty fields stay off the receipt.
class CompanyDetails {
  const CompanyDetails({this.name = '', this.address = '', this.phone = '', this.email = '', this.gstin = ''});

  factory CompanyDetails.fromMap(Map<String, dynamic> m) => CompanyDetails(
        name: _textOr(m['name'], '').trim(),
        address: _textOr(m['address'], '').trim(),
        phone: _textOr(m['phone'], '').trim(),
        email: _textOr(m['email'], '').trim(),
        gstin: _textOr(m['gstin'], '').trim(),
      );

  final String name;
  final String address;
  final String phone;
  final String email;
  final String gstin;
}

/// A problem found at the bank, the DISCOM or the portal (note 42): what is wrong, who fixes it and by
/// when; while it is open and holds its step, the step cannot be done (issue_open).
class JobIssue {
  const JobIssue({
    required this.id,
    required this.jobId,
    required this.source,
    required this.type,
    required this.raisedAt,
    required this.status,
    this.stepId,
    this.note,
    this.photos = const [],
    this.raisedBy,
    this.fixerId,
    this.dueOn,
    this.holdsStep = true,
    this.resolvedBy,
    this.resolvedAt,
    this.resolutionNote,
    this.resolutionPhotos = const [],
  });

  factory JobIssue.fromMap(Map<String, dynamic> m) => JobIssue(
        id: m['id'] as String,
        jobId: _textOr(m['job_id'], ''),
        stepId: _text(m['step_id']),
        source: _textOr(m['source'], 'ours'),
        type: _textOr(m['type'], 'other'),
        note: _text(m['note']),
        photos: photoPathsOf(m['photos']),
        raisedBy: _text(m['raised_by']),
        raisedAt: readMoment(m['raised_at']) ?? DateTime.now().toUtc(),
        fixerId: _text(m['fixer_id']),
        dueOn: readDate(m['due_on']),
        holdsStep: _bool(m['holds_step'], true),
        status: _textOr(m['status'], 'open'),
        resolvedBy: _text(m['resolved_by']),
        resolvedAt: readMoment(m['resolved_at']),
        resolutionNote: _text(m['resolution_note']),
        resolutionPhotos: photoPathsOf(m['resolution_photos']),
      );

  final String id;
  final String jobId;
  final String? stepId;

  /// `bank` `discom` `portal` `customer` `ours`.
  final String source;

  /// `document_missing` `document_wrong` `eligibility` `co_applicant` `lower_amount` `connection_dues` `other`.
  final String type;
  final String? note;
  final List<String> photos;
  final String? raisedBy;
  final DateTime raisedAt;
  final String? fixerId;
  final DateTime? dueOn;
  final bool holdsStep;
  final String status;
  final String? resolvedBy;
  final DateTime? resolvedAt;
  final String? resolutionNote;
  final List<String> resolutionPhotos;

  bool get isOpen => !const {'resolved', 'cancelled', 'closed', 'done'}.contains(status);
  bool get isResolved => status == 'resolved' || (resolvedAt != null && status != 'cancelled');
  bool get isCancelled => status == 'cancelled';

  /// Open and holding its step: the step shows On hold and cannot be done.
  bool get holds => isOpen && holdsStep;
}

/// An open task on the job (tasks by job_id): what the step's owner has on My Day, and what Give to
/// moves (task_give).
class JobTask {
  const JobTask({required this.id, required this.kind, required this.title, required this.status, this.refTable, this.refId, this.ownerId, this.dueAt});

  factory JobTask.fromMap(Map<String, dynamic> m) => JobTask(
        id: m['id'] as String,
        kind: _textOr(m['kind'], 'job_step'),
        title: _textOr(m['title'], ''),
        status: _textOr(m['status'], 'open'),
        refTable: _text(m['ref_table']),
        refId: _text(m['ref_id']),
        ownerId: _text(m['owner_id']),
        dueAt: readMoment(m['due_at']),
      );

  final String id;
  final String kind;
  final String title;
  final String status;
  final String? refTable;
  final String? refId;
  final String? ownerId;
  final DateTime? dueAt;

  bool get isOpen => status == 'open';
}

/// One line of the job's team (job_team): who has a role's work at each stage, ahead of time (note 29).
/// [source] is `job` (set on this job), `rule` (the role's person) or `ceo` (nobody holds the role).
class TeamRow {
  const TeamRow({required this.stage, required this.stageName, required this.roleKey, required this.source, this.staffId, this.staffName});

  factory TeamRow.fromMap(Map<String, dynamic> m) => TeamRow(
        stage: _textOr(m['stage'], ''),
        stageName: _textOr(m['stage_name'], wordFor(const {}, _text(m['stage']))),
        roleKey: _textOr(m['role_key'], ''),
        staffId: _text(m['staff_id']),
        staffName: _text(m['staff_name']),
        source: _textOr(m['source'], 'rule'),
      );

  final String stage;
  final String stageName;
  final String roleKey;
  final String? staffId;
  final String? staffName;
  final String source;
}

List<Map<String, dynamic>> _rowsOf(Object? v) => v is List ? [for (final r in v) if (r is Map) Map<String, dynamic>.from(r)] : <Map<String, dynamic>>[];

Map<String, dynamic>? _rowOf(Object? v) => v is Map ? Map<String, dynamic>.from(v) : null;

int _docOrder(String kind) {
  final i = documentKinds.indexOf(kind);
  return i < 0 ? documentKinds.length : i;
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
    this.money,
    this.issues = const [],
    this.tasks = const [],
    this.savedAt,
  });

  /// The job page from its rows as the database sends them, by read: `job`, `steps`, `history`,
  /// `people`, `documents`, `payments`, `collections`, `loan`, `cancellations`, `tickets`, `timeline`,
  /// `money`, `issues`, `tasks`. The same map is kept on the phone for the page offline ([savedAt]).
  static JobDetail? fromRaw(Map<String, dynamic> raw, {DateTime? savedAt}) {
    final job = _rowOf(raw['job']);
    if (job == null) return null;
    final loan = _rowOf(raw['loan']);
    final money = _rowOf(raw['money']);
    final docs = [for (final r in _rowsOf(raw['documents'])) JobDocument.fromMap(r)]..sort((a, b) => _docOrder(a.kind).compareTo(_docOrder(b.kind)));
    final issues = [for (final r in _rowsOf(raw['issues'])) JobIssue.fromMap(r)]..sort((a, b) => b.raisedAt.compareTo(a.raisedAt));
    return JobDetail(
      job: JobRow.fromMap(job),
      steps: [for (final r in _rowsOf(raw['steps'])) JobStep.fromMap(r)],
      history: [for (final r in _rowsOf(raw['history'])) StageVisit.fromMap(r)],
      people: [for (final r in _rowsOf(raw['people'])) JobPerson.fromMap(r)],
      documents: docs,
      payments: [for (final r in _rowsOf(raw['payments'])) PaymentStep.fromMap(r)],
      collections: [for (final r in _rowsOf(raw['collections'])) Collection.fromMap(r)],
      loan: loan == null ? null : Loan.fromMap(loan),
      cancellations: [for (final r in _rowsOf(raw['cancellations'])) Cancellation.fromMap(r)],
      tickets: [for (final r in _rowsOf(raw['tickets'])) ServiceTicket.fromMap(r)],
      timeline: [for (final r in _rowsOf(raw['timeline'])) TimelineLine.fromMap(r)],
      money: money == null ? null : JobMoney.fromMap(money),
      issues: issues,
      tasks: [for (final r in _rowsOf(raw['tasks'])) JobTask.fromMap(r)],
      savedAt: savedAt,
    );
  }

  JobDetail copyWith({
    JobRow? job,
    List<JobStep>? steps,
    List<PaymentStep>? payments,
    List<Collection>? collections,
    List<TimelineLine>? timeline,
    JobMoney? money,
    List<JobPerson>? people,
    List<JobDocument>? documents,
    Loan? loan,
    List<JobIssue>? issues,
    List<JobTask>? tasks,
    DateTime? savedAt,
  }) =>
      JobDetail(
        job: job ?? this.job,
        steps: steps ?? this.steps,
        history: history,
        people: people ?? this.people,
        documents: documents ?? this.documents,
        payments: payments ?? this.payments,
        collections: collections ?? this.collections,
        loan: loan ?? this.loan,
        cancellations: cancellations,
        tickets: tickets,
        timeline: timeline ?? this.timeline,
        money: money ?? this.money,
        issues: issues ?? this.issues,
        tasks: tasks ?? this.tasks,
        savedAt: savedAt ?? this.savedAt,
      );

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

  /// The job_money view's row, for those who see the job's money.
  final JobMoney? money;

  /// The issues raised on the job, newest first (note 42).
  final List<JobIssue> issues;

  /// The job's open tasks: whose each step is now, and what Give to moves.
  final List<JobTask> tasks;

  /// When the page comes from the copy kept on this phone (no network), the time it was saved.
  final DateTime? savedAt;

  /// The open issues of a step, the holding ones first.
  List<JobIssue> issuesOf(String stepId) => [for (final i in issues) if (i.isOpen && i.stepId == stepId) i]..sort((a, b) => (b.holds ? 1 : 0).compareTo(a.holds ? 1 : 0));

  /// The open issue that holds a step, when there is one.
  JobIssue? holdOf(String stepId) {
    for (final i in issues) {
      if (i.holds && i.stepId == stepId) return i;
    }
    return null;
  }

  /// The open task of a step (its job_step or check task), when the person may see it.
  JobTask? taskOf(String stepId) {
    JobTask? best;
    for (final t in tasks) {
      if (!t.isOpen || t.refId != stepId) continue;
      if (t.refTable != null && t.refTable != 'job_steps') continue;
      if (best == null || (t.kind == 'check' && best.kind != 'check')) best = t;
    }
    return best;
  }

  /// The job's document of a kind that is in Arka (received or verified).
  JobDocument? documentOf(String? kind) {
    if (kind == null || kind.isEmpty) return null;
    for (final d in documents) {
      if (d.kind == kind && (d.status == 'received' || d.status == 'verified')) return d;
    }
    return null;
  }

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

/// The step the job waits for: the first required open step of its stage that has started (its
/// [started] test: the steps it comes after are done), else the first required open one, else the
/// first open one.
JobStep? waitingStep(List<JobStep> stageSteps, {bool Function(JobStep s)? started}) {
  final open = [for (final s in stageSteps) if (s.isTodo) s]..sort((a, b) => a.position.compareTo(b.position));
  if (started != null) {
    for (final s in open) {
      if (!s.optional && started(s)) return s;
    }
  }
  for (final s in open) {
    if (!s.optional) return s;
  }
  return open.isEmpty ? null : open.first;
}

/// Whether a step has started (Build 15, `after_keys`): each step it comes after is done, or not on
/// the job, or not needed on it.
bool afterMet(List<String> afterKeys, List<JobStep> jobSteps) {
  for (final k in afterKeys) {
    for (final x in jobSteps) {
      if (x.recipeKey == k && x.isTodo) return false;
    }
  }
  return true;
}

/// The steps a step comes after that are still to do, in order.
List<JobStep> afterOpen(List<String> afterKeys, List<JobStep> jobSteps) => [
      for (final k in afterKeys)
        for (final x in jobSteps)
          if (x.recipeKey == k && x.isTodo) x,
    ];

/// Steps that are ours to do but wait on the customer for one thing (the one-time code for the
/// agreement): they show as waiting on the customer, with the words that say so.
bool stepNeedsCustomer(JobStep s) => s.recipeKey == 'agreement_approved';

/// The moment a Do step falls due: its days after the step before it was done (or the stage started).
/// A step that comes after others ([afterKeys]) counts from the last of them done, wherever they are.
DateTime stepDueAt(JobStep s, List<JobStep> stageSteps, DateTime stageSince, int? usualDays, {List<String> afterKeys = const [], List<JobStep> allSteps = const []}) {
  DateTime from = stageSince;
  if (afterKeys.isNotEmpty) {
    DateTime? last;
    for (final x in [...stageSteps, ...allSteps]) {
      if (afterKeys.contains(x.recipeKey) && x.doneAt != null && (last == null || x.doneAt!.isAfter(last))) last = x.doneAt;
    }
    if (last != null) return last.add(Duration(days: usualDays ?? 1));
  }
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
  List<String> afterKeys = const [],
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
      // a wait of its own (Build 15) counts from when it started, with its expected days
      final usual = waiting.waitDays ?? usualDays ?? 15;
      final from = waiting.waitSince == null ? started : Ist.dayOf(waiting.waitSince!);
      final checkOn = waiting.nextCheckOn ?? from.add(Duration(days: usual));
      final over = Ist.daysBetween(checkOn, today);
      if (over > 0) return JobStatus(JobHealth.outside, '${dayCount(over)} over the usual $usual');
      return JobStatus(JobHealth.waiting, 'Day ${Ist.daysBetween(from, today)}, usually $usual');
    default:
      final due = stepDueAt(waiting, stageSteps, job.stageSince, usualDays, afterKeys: afterKeys);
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
