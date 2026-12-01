// What My Day reads from the database, as plain Dart (no Flutter), so the tests can check the parsing.

/// One row of my_day: a task with its lead or job, as the database marks and orders it.
class DayTask {
  const DayTask({
    required this.id,
    required this.kind,
    required this.filterGroup,
    required this.title,
    required this.dueAt,
    this.reason,
    this.status = 'open',
    this.section,
    this.isLate = false,
    this.paused = false,
    this.isHelper = false,
    this.leadId,
    this.leadName,
    this.leadArea,
    this.dots,
    this.payWay,
    this.jobId,
    this.jobNo,
    this.customerName,
    this.refTable,
    this.refId,
    this.ownerId,
    this.outcome,
    this.doneAt,
    this.sortOrder = 0,
    this.action,
    this.attempt,
    this.cadence,
    this.cadenceStep,
    this.cadenceOf,
    this.tries = 0,
    this.coverFor,
    this.canOpen = true,
    this.source,
    this.dueFirst,
    this.waitsOn,
  });

  factory DayTask.fromMap(Map<String, dynamic> m) => DayTask(
        id: m['task_id'] as String,
        kind: m['kind'] as String,
        // a visit feedback is a call (Build 20); the database's generated group predates it
        filterGroup: m['kind'] == 'visit_feedback' ? 'calls' : m['filter_group'] as String? ?? 'other',
        title: words(m['title']) ?? '',
        reason: words(m['reason']),
        dueAt: DateTime.parse(m['due_at'] as String),
        status: m['status'] as String? ?? 'open',
        section: m['section'] as String?,
        isLate: m['is_late'] as bool? ?? false,
        paused: m['paused'] as bool? ?? false,
        isHelper: m['is_helper'] as bool? ?? false,
        leadId: m['lead_id'] as String?,
        leadName: words(m['lead_name']),
        leadArea: words(m['lead_area']),
        dots: (m['dots'] as num?)?.toInt(),
        payWay: m['pay_way'] as String?,
        jobId: m['job_id'] as String?,
        jobNo: words(m['job_no']),
        customerName: words(m['customer_name']),
        refTable: m['ref_table'] as String?,
        refId: m['ref_id'] as String?,
        ownerId: m['owner_id'] as String?,
        outcome: words(m['outcome']),
        doneAt: timeOrNull(m['done_at']),
        sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
        // Build 14 (docs/build-14.md, 4.2: my_day); a Build 13 database leaves them out
        action: m['action'] as String?,
        attempt: (m['attempt'] as num?)?.toInt(),
        cadence: m['cadence'] as String?,
        cadenceStep: (m['cadence_step'] as num?)?.toInt(),
        cadenceOf: (m['cadence_of'] as num?)?.toInt(),
        tries: (m['tries'] as num?)?.toInt() ?? 0,
        coverFor: m['cover_for'] as String?,
        canOpen: m['can_open'] as bool? ?? true,
        source: m['source'] as String?,
        // Build 18: added by the repository from the task rows (my_day leaves them out)
        dueFirst: timeOrNull(m['due_first']),
        waitsOn: m['waits_on'] as String?,
      );

  final String id;
  final String kind;

  /// Build 18 (solution, section 21): the day it was due (late counts from it, whatever day it shows), and
  /// the quote or technical check it waits on (then it is not late).
  final DateTime? dueFirst;
  final String? waitsOn;

  /// The day late counts from: the first due day when a move pushed it on.
  DateTime get dueDay => dueFirst != null && dueFirst!.isBefore(dueAt) ? dueFirst! : dueAt;

  /// calls, visits, quotes, money or other: the My Day filters.
  final String filterGroup;
  final String title;
  final String? reason;
  final DateTime dueAt;
  final String status;

  /// The section the database gave (help, late, today, tomorrow, done). The screen works its own out from
  /// the clock, so a task turns late while the list is open; see my_day_sections.dart.
  final String? section;
  final bool isLate;

  /// A call on a lead whose owner asked for help: the helper is trying, so his calls wait.
  final bool paused;

  /// On My Day as a helper, not the owner.
  final bool isHelper;
  final String? leadId;
  final String? leadName;
  final String? leadArea;
  final int? dots;
  final String? payWay;
  final String? jobId;
  final String? jobNo;
  final String? customerName;
  final String? refTable;
  final String? refId;
  final String? ownerId;
  final String? outcome;
  final DateTime? doneAt;
  final int sortOrder;

  /// What the person does: `call`, `whatsapp`, `site_visit`, `office_meeting`, `quote` or `other` (lead
  /// tasks); null on job tasks and on a Build 13 database, where the kind says it.
  final String? action;

  /// The cadence step this task is (the database's attempt), its cadence and how many steps it has.
  final int? attempt;
  final String? cadence;
  final int? cadenceStep;
  final int? cadenceOf;

  /// Unanswered tries counted from the call log.
  final int tries;

  /// The person whose task you cover today (leave cover); null for your own.
  final String? coverFor;

  /// False for a job task whose job you cannot open (a watcher sees it as one line).
  final bool canOpen;

  /// `lead` or `job`.
  final String? source;

  bool get isOpen => status == 'open';
  bool get isDone => status == 'done';

  /// The customer this is about: the lead's name, or the job's customer.
  String? get name => leadName ?? customerName;

  /// A task of a job (after Won), not of a lead.
  bool get isJob => source == 'job' || (source == null && jobId != null);

  /// What the person does, from the action, or from the kind where there is none.
  String get doing => action ?? actionOfKind(kind);
}

/// The action of a task kind, for rows from a database without the action column and for job tasks.
String actionOfKind(String kind) => switch (kind) {
      'first_call' || 'understand_call' || 'follow_up' || 'call_back' || 'call_before_visit' || 'visit_feedback' => 'call',
      'whatsapp' => 'whatsapp',
      'visit' || 'assign_visit' || 'site_check' => 'site_visit',
      'meeting' => 'office_meeting',
      'quote' => 'quote',
      _ => 'other',
    };

/// A help request (Ask Anjali to help).
class HelpAsk {
  const HelpAsk({
    required this.id,
    required this.fromStaff,
    required this.toStaff,
    required this.message,
    required this.createdAt,
    this.leadId,
    this.jobId,
    this.asks = const [],
    this.status = 'open',
    this.outcome,
    this.outcomeNote,
    this.taskId,
    this.closedBy,
    this.closedAt,
  });

  factory HelpAsk.fromMap(Map<String, dynamic> m) => HelpAsk(
        id: m['id'] as String,
        leadId: m['lead_id'] as String?,
        jobId: m['job_id'] as String?,
        fromStaff: m['from_staff'] as String,
        toStaff: m['to_staff'] as String,
        message: words(m['message']) ?? '',
        asks: textList(m['asks']),
        status: m['status'] as String? ?? 'open',
        outcome: m['outcome'] as String?,
        outcomeNote: words(m['outcome_note']),
        taskId: m['task_id'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        closedBy: m['closed_by'] as String?,
        closedAt: timeOrNull(m['closed_at']),
      );

  final String id;
  final String? leadId;
  final String? jobId;
  final String fromStaff;
  final String toStaff;
  final String message;
  final List<String> asks;
  final String status;
  final String? outcome;
  final String? outcomeNote;
  final String? taskId;
  final DateTime createdAt;
  final String? closedBy;
  final DateTime? closedAt;

  bool get isOpen => status == 'open';
}

/// A technical site check by the installation team.
class SiteCheck {
  const SiteCheck({
    required this.id,
    required this.leadId,
    required this.askedBy,
    required this.askedAt,
    required this.installerId,
    required this.checkAt,
    this.bookingId,
    this.what = const [],
    this.note,
    this.photos = const [],
    this.status = 'asked',
    this.result,
    this.changes,
    this.resultNote,
    this.resultPhotos = const [],
    this.reachedAt,
    this.doneAt,
    this.leftAt,
    this.reachedDistanceM,
    this.form = const {},
  });

  factory SiteCheck.fromMap(Map<String, dynamic> m) => SiteCheck(
        id: m['id'] as String,
        leadId: m['lead_id'] as String,
        bookingId: m['booking_id'] as String?,
        askedBy: m['asked_by'] as String,
        askedAt: DateTime.parse(m['asked_at'] as String),
        installerId: m['installer_id'] as String,
        checkAt: DateTime.parse(m['check_at'] as String),
        what: textList(m['what']),
        note: words(m['note']),
        photos: textList(m['photos']),
        status: m['status'] as String? ?? 'asked',
        result: m['result'] as String?,
        changes: words(m['changes']),
        resultNote: words(m['result_note']),
        resultPhotos: textList(m['result_photos']),
        reachedAt: timeOrNull(m['reached_at']),
        doneAt: timeOrNull(m['done_at']),
        leftAt: timeOrNull(m['left_at']),
        reachedDistanceM: m['reached_distance_m'] is num ? (m['reached_distance_m'] as num).toInt() : null,
        form: m['form'] is Map ? Map<String, dynamic>.from(m['form'] as Map) : const {},
      );

  /// Build 16 (Step 2 D): on the way, how far from the pin at Reached, and the guided form.
  final DateTime? leftAt;
  final int? reachedDistanceM;
  final Map<String, dynamic> form;

  final String id;
  final String leadId;
  final String? bookingId;
  final String askedBy;
  final DateTime askedAt;
  final String installerId;
  final DateTime checkAt;
  final List<String> what;
  final String? note;
  final List<String> photos;

  /// asked, done or cancelled. Couldn't check keeps it asked, with a new time.
  final String status;
  final String? result;
  final String? changes;
  final String? resultNote;
  final List<String> resultPhotos;
  final DateTime? reachedAt;
  final DateTime? doneAt;

  bool get isOpen => status == 'asked';
}

/// The lead as the installer may see it for a check: who, where, and the connection. No history, no quotes.
class SiteLead {
  const SiteLead({
    required this.id,
    required this.name,
    this.phones = const [],
    this.secondContactName,
    this.secondContactPhone,
    this.address,
    this.area,
    this.lat,
    this.lng,
    this.payWay,
    this.suggestedKw,
    this.roofType,
    this.floors,
    this.discom,
    this.phase,
    this.sanctionedKw,
    this.dots,
    this.ownerId,
  });

  factory SiteLead.fromMap(Map<String, dynamic> m) => SiteLead(
        id: m['id'] as String,
        name: words(m['name']) ?? '',
        phones: textList(m['phones']),
        secondContactName: words(m['second_contact_name']),
        secondContactPhone: words(m['second_contact_phone']),
        address: words(m['address']),
        area: words(m['area']),
        lat: numOrNull(m['lat']),
        lng: numOrNull(m['lng']),
        payWay: m['pay_way'] as String?,
        suggestedKw: numOrNull(m['suggested_kw']),
        roofType: m['roof_type'] as String?,
        floors: numOrNull(m['floors'])?.toInt(),
        discom: words(m['discom']),
        phase: m['phase'] as String?,
        sanctionedKw: numOrNull(m['sanctioned_kw']),
        dots: numOrNull(m['dots'])?.toInt(),
        ownerId: m['owner_id'] as String?,
      );

  final String id;
  final String name;
  final List<String> phones;
  final String? secondContactName;
  final String? secondContactPhone;
  final String? address;
  final String? area;
  final double? lat;
  final double? lng;
  final String? payWay;
  final double? suggestedKw;
  final String? roofType;
  final int? floors;
  final String? discom;
  final String? phase;
  final double? sanctionedKw;
  final int? dots;
  final String? ownerId;
}

/// What the sales executive measured at the survey, for the installer's eye.
class SurveyFacts {
  const SurveyFacts({
    this.doneAt,
    this.roofLengthFt,
    this.roofWidthFt,
    this.shadowFreeSqft,
    this.floors,
    this.buildingHeightFt,
    this.parapetHeightFt,
    this.roofObjects = const [],
    this.recommendedKw,
    this.panelCount,
    this.structure,
    this.inverterSpot,
    this.cableRouteM,
    this.earthingSpot,
    this.stairs,
    this.liftingPath,
    this.notes,
  });

  factory SurveyFacts.fromMap(Map<String, dynamic> m) {
    final objects = <String>[];
    final raw = m['roof_objects'];
    if (raw is List) {
      for (final o in raw) {
        if (o is Map) {
          final what = words(o['object']);
          final spot = words(o['spot']);
          if (what != null) objects.add(spot == null ? what : '$what, $spot');
        }
      }
    }
    return SurveyFacts(
      doneAt: timeOrNull(m['done_at']),
      roofLengthFt: numOrNull(m['roof_length_ft']),
      roofWidthFt: numOrNull(m['roof_width_ft']),
      shadowFreeSqft: numOrNull(m['shadow_free_sqft']),
      floors: numOrNull(m['floors'])?.toInt(),
      buildingHeightFt: numOrNull(m['building_height_ft']),
      parapetHeightFt: numOrNull(m['parapet_height_ft']),
      roofObjects: objects,
      recommendedKw: numOrNull(m['recommended_kw']),
      panelCount: numOrNull(m['panel_count'])?.toInt(),
      structure: words(m['structure']),
      inverterSpot: words(m['inverter_spot']),
      cableRouteM: numOrNull(m['cable_route_m']),
      earthingSpot: words(m['earthing_spot']),
      stairs: words(m['stairs']),
      liftingPath: words(m['lifting_path']),
      notes: words(m['notes']),
    );
  }

  final DateTime? doneAt;
  final double? roofLengthFt;
  final double? roofWidthFt;
  final double? shadowFreeSqft;
  final int? floors;
  final double? buildingHeightFt;
  final double? parapetHeightFt;
  final List<String> roofObjects;
  final double? recommendedKw;
  final int? panelCount;
  final String? structure;
  final String? inverterSpot;
  final double? cableRouteM;
  final String? earthingSpot;
  final String? stairs;
  final String? liftingPath;
  final String? notes;

  /// The measurements in a few short lines, the ones that were filled in.
  List<String> get lines => [
        if (roofLengthFt != null && roofWidthFt != null) 'Roof ${number(roofLengthFt!)} x ${number(roofWidthFt!)} ft',
        if (shadowFreeSqft != null) '${number(shadowFreeSqft!)} sq ft without shadow',
        if (floors != null) floors == 1 ? '1 floor' : '$floors floors',
        if (buildingHeightFt != null) 'Building ${number(buildingHeightFt!)} ft high',
        if (parapetHeightFt != null) 'Parapet ${number(parapetHeightFt!)} ft',
        if (structure != null) 'Structure: $structure',
        if (recommendedKw != null) '${number(recommendedKw!)} kW${panelCount == null ? '' : ', $panelCount panels'} suggested',
        if (inverterSpot != null) 'Inverter: $inverterSpot',
        if (cableRouteM != null) 'Cable route ${number(cableRouteM!)} m',
        if (earthingSpot != null) 'Earthing: $earthingSpot',
        if (stairs != null) 'Stairs: $stairs',
        if (liftingPath != null) 'Lifting: $liftingPath',
        for (final o in roofObjects) 'On the roof: $o',
      ];
}

/// A job, as a My Day row needs it: its customer's area and its stage.
class JobFacts {
  const JobFacts({required this.id, this.jobNo, this.customerName, this.area, this.stageLabel});

  factory JobFacts.fromMap(Map<String, dynamic> m) => JobFacts(
        id: m['id'] as String,
        jobNo: words(m['job_no']),
        customerName: words(m['customer_name']),
        area: words(m['customer_area']),
        stageLabel: words(m['stage_label']),
      );

  final String id;
  final String? jobNo;
  final String? customerName;
  final String? area;
  final String? stageLabel;
}

/// One call on the lead's history: when, who, and how it went.
class CallLine {
  const CallLine({required this.at, this.byStaff, this.result, this.note});

  factory CallLine.fromMap(Map<String, dynamic> m) => CallLine(
        at: DateTime.parse(m['at'] as String),
        byStaff: m['by_staff'] as String?,
        result: m['result'] as String?,
        note: words(m['note']),
      );

  final DateTime at;
  final String? byStaff;
  final String? result;
  final String? note;
}

/// Someone who can take a lead (holds leads.assigned), for "give it to another executive".
class Executive {
  const Executive({required this.id, required this.name});

  final String id;
  final String name;
}

// ---------------------------------------------------------------- the words on screen

/// The kind of a task in a word or two, as the spec says it.
const Map<String, String> kindWords = {
  'first_call': 'First call',
  'understand_call': 'Call to understand',
  'follow_up': 'Follow-up',
  'call_back': 'Call back',
  'call_before_visit': 'Call before you leave',
  'visit': 'Visit',
  'assign_visit': 'Assign the visit',
  'quote': 'Quote',
  'help_request': 'Help request',
  'site_check': 'Technical check',
  'collection': 'Collect',
  'cheque_bounced': 'Cheque bounced',
  'job_step': 'Job step',
  'document': 'Document',
  'fix': 'Fix',
  'cancel_paperwork': 'Paperwork',
  'stock_return': 'Stock return',
  'refund': 'Refund',
  'service': 'Service',
  'whatsapp': 'WhatsApp',
  'meeting': 'Office meeting',
  'find_number': 'Find the number',
  // Build 15 (docs/build-15.md, 4.0): an issue to fix (note 42), an outside wait to check on its date
  // (note 41), a customer's message passed on from the status card
  'issue': 'Issue',
  'check': 'Check',
  'message': 'Message',
  'collect_booking': 'Collect the booking',
  // Build 20 (section 25): the office's call after a visit
  'visit_feedback': 'Visit feedback',
  'other': 'Task',
};

String kindWord(String kind) => kindWords[kind] ?? humanize(kind);

/// The My Day filters, in order.
const Map<String, String> groupWords = {
  'calls': 'Calls',
  'visits': 'Visits',
  'quotes': 'Quotes',
  'money': 'Money',
  'other': 'Other',
};

const Map<String, String> payWayWords = {
  'not_asked': 'Not asked yet',
  'own_funds': 'Own funds',
  'bank_loan': 'Bank loan',
  'not_decided': 'Not decided',
};

/// What the executive asks the helper to do.
const Map<String, String> askWords = {
  'try_office_number': 'Try from the office number',
  'remind_take_call': 'Remind them to take the call',
  'find_visit_time': 'Find a new visit time',
  'check_interest': 'Check if they are still interested',
  'other': 'Something else',
  // Build 19: Hand back, Try once (one round of calls; the lead stays the owner's)
  'try_once': 'Try once',
};

/// What the installer is asked to check.
const Map<String, String> checkWhatWords = {
  'roof_strength': 'Roof strength',
  'structure_height': 'Structure height',
  'shadow_area': 'Shadow and usable area',
  'cable_route': 'Cable route and inverter spot',
  'earthing': 'Earthing',
  'customer_request': "The customer's request",
  'other': 'Something else',
};

const Map<String, String> checkResultWords = {
  'feasible': 'Feasible',
  'feasible_with_changes': 'Feasible with changes',
  'not_feasible': 'Not feasible',
  'couldnt_check': "Couldn't check",
};

const Map<String, String> helpOutcomeWords = {
  'back_to_owner': 'Reached, back to the owner',
  'taken': 'Reached, kept by the helper',
  'reassigned': 'Reached, given to another executive',
  'later': 'Decides later',
  'lost': 'Not interested',
  'not_reachable': 'Not reachable',
  'done': 'Done',
};

const Map<String, String> callResultWords = {
  'talked': 'Connected',
  'no_answer': 'No answer',
  'busy': 'Busy',
  'switched_off': 'Switched off',
  'call_back': 'Asked to call back',
  'wrong_number': 'Wrong number',
};

const Map<String, String> roofWords = {'rcc': 'RCC roof', 'tin_shed': 'Tin shed', 'tiled': 'Tiled roof'};

/// A stored key in plain words: `feasible_with_changes` becomes "Feasible with changes".
String humanize(String key) {
  final s = key.replaceAll('_', ' ').trim();
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// 3, 3.5 or 3.25: no trailing zeros.
String number(double v) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  var s = v.toStringAsFixed(2);
  while (s.endsWith('0')) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

// ---------------------------------------------------------------- reading values

/// Trimmed text, or null for nothing or spaces.
String? words(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

DateTime? timeOrNull(Object? v) => v is String ? DateTime.parse(v) : null;

double? numOrNull(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

List<String> textList(Object? v) => v is List ? [for (final x in v) if (x is String && x.trim().isNotEmpty) x] : const [];
