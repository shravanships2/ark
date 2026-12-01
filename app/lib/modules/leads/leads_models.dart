// The Leads module's rows, read from the database as PostgREST sends them (supabase/SCHEMA.md).
// Moments stay in UTC here; screens show them on the office clock (leads_time.dart).

DateTime? readMoment(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toUtc() : null;

/// A date column ("2026-11-05") as a plain day.
DateTime? readDay(Object? v) {
  if (v is! String || v.length < 10) return null;
  final d = DateTime.tryParse(v.substring(0, 10));
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

double? readNum(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);

int? readInt(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);

bool? readBool(Object? v) => v is bool ? v : null;

String? readText(Object? v) => v is String ? v : null;

List<String> readTexts(Object? v) => v is List ? [for (final x in v) if (x != null) x.toString()] : const [];

Map<String, dynamic> readMap(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// File paths from a stored list: plain paths, or photo objects with a `path` (photos.dart's StoredPhoto).
List<String> readPaths(Object? v) => v is List
    ? [
        for (final x in v)
          if (x is String && x.isNotEmpty)
            x
          else if (x is Map && x['path'] is String && (x['path'] as String).isNotEmpty)
            x['path'] as String,
      ]
    : const [];

/// A quote's number as people say it (note 31): "Q-0118", "Q-0118 A" when two choices go together,
/// "Q-0118 R2" once a sent one changes. Older quotes keep theirs ("R-118"); one with no number is
/// "Quote 2". The database may write the letter and the revision into the number itself or apart from
/// it: either way they show once, and [option] and [revision] given here win over what the number says.
String quoteNumber({String? no, String? option, int? revision, int version = 1}) {
  final raw = (no ?? '').trim();
  if (raw.isEmpty) return 'Quote $version';
  final words = raw.split(RegExp(r'\s+'));
  final root = <String>[words.first];
  String? letter;
  int? rev;
  for (final w in words.skip(1)) {
    final r = RegExp(r'^R(\d+)$').firstMatch(w);
    if (r != null) {
      rev = int.parse(r.group(1)!);
    } else if (RegExp(r'^[A-Z]$').hasMatch(w)) {
      letter = w;
    } else {
      root.add(w);
    }
  }
  final o = (option ?? '').trim().isNotEmpty ? option!.trim() : letter;
  final n = revision ?? rev;
  return [...root, if (o != null) o, if (n != null && n > 1) 'R$n'].join(' ');
}

T? firstOr<T>(Iterable<T> items, bool Function(T) test) {
  for (final x in items) {
    if (test(x)) return x;
  }
  return null;
}

/// A 10-digit Indian mobile number from whatever was typed (+91, spaces, a leading 0), the way the
/// database stores it; null when it is not one. Mirrors private.clean_phone.
String? cleanPhone(String typed) {
  var d = typed.replaceAll(RegExp(r'\D'), '');
  if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
  if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
  return RegExp(r'^[6-9][0-9]{9}$').hasMatch(d) ? d : null;
}

/// "98370 10001", easier to read out on a call.
String showPhone(String phone) => phone.length == 10 ? '${phone.substring(0, 5)} ${phone.substring(5)}' : phone;

/// A task title without the lead's own name, for a row that already shows it:
/// "First call: Rakesh Agarwal" is "First call", "Visit: Rakesh Agarwal, Kamla Nagar" is "Visit, Kamla Nagar".
String shortStep(String title, String name) {
  final n = name.trim();
  if (n.isEmpty) return title;
  var t = title.replaceAll(': $n', '');
  if (t.endsWith(' $n')) t = t.substring(0, t.length - n.length - 1);
  t = t.replaceAll(' $n ', ' ');
  return t.trim().isEmpty ? title : t.trim();
}

/// One lead, from the lead_list view (every leads column, owner_name, telecaller_name, stage_label,
/// help_open) or from a leads row returned by a function (without the names).
class LeadRow {
  const LeadRow({
    required this.id,
    required this.name,
    required this.phones,
    required this.source,
    required this.payWay,
    required this.stage,
    required this.status,
    required this.dots,
    required this.dotsAdds,
    required this.dotsTakes,
    required this.dotsGrey,
    required this.dotsWord,
    required this.helpOpen,
    required this.loanPrecheckDone,
    required this.formAnswers,
    this.customerId,
    this.secondContactName,
    this.secondContactPhone,
    this.address,
    this.area,
    this.campaign,
    this.ad,
    this.referrerName,
    this.ownHouse,
    this.nameOnBill,
    this.namesMatch,
    this.monthlyBill,
    this.monthlyUnits,
    this.discom,
    this.consumerNo,
    this.connectionType,
    this.sanctionedKw,
    this.phase,
    this.roofType,
    this.shadowFreeSqft,
    this.floors,
    this.loanBank,
    this.decider,
    this.decidesBy,
    this.wantedBy,
    this.wants,
    this.fit,
    this.suggestedKw,
    this.ownerId,
    this.ownerName,
    this.telecallerId,
    this.telecallerName,
    this.stageLabel,
    this.temperature,
    this.nextStep,
    this.nextStepAt,
    this.nextStepOwner,
    this.closeReason,
    this.competitor,
    this.competitorPrice,
    this.reviveOn,
    this.wonAt,
    this.createdAt,
    this.updatedAt,
    this.lat,
    this.lng,
    this.pinSource,
    this.pinText,
    this.pinSetBy,
    this.pinSetAt,
    this.pinConfirmedAt,
    this.quoteFileNo,
    this.code,
    this.worry,
    this.createdBy,
    this.nextTaskId,
    this.nextAction,
    this.nextKind,
    this.nextReason,
    this.nextIsLate = false,
    this.nextCadence,
    this.nextCadenceStep,
    this.nextCadenceOf,
    this.nextTries = 0,
    this.enquiries = 0,
    this.lastSource,
    this.lastActivityAt,
    this.visitId,
    this.visitAt,
    this.visitStatus,
    this.quoteNo,
    this.quoteValidUntil,
    this.access,
    this.billPhotoPath,
    this.missing,
    this.checkId,
    this.checkAt,
    this.checkOwnerName,
    this.checkLate = false,
    this.nextOwnerName,
    this.landmark,
    this.bestTime,
    this.hasRating = false,
    this.rating,
    this.ratingWhy = const [],
    this.ratingRisks = const [],
    this.ratingAsk = const [],
    this.lastTalkAt,
    this.hasFirstCall = false,
    this.firstCallAt,
    this.sizeWantedKw,
    this.systemType,
    this.structure,
    this.registry,
    this.billSameName,
    this.applicantOverAge,
    this.itr,
    this.precheck,
    this.decidesWhen,
    this.visitState,
    this.quoteBeforeVisit = false,
  });

  factory LeadRow.fromMap(Map<String, dynamic> m) {
    final why = readMap(m['dots_why']);
    final dots = readInt(m['dots']) ?? 0;
    return LeadRow(
      id: m['id'] as String,
      name: readText(m['name']) ?? '',
      phones: readTexts(m['phones']),
      source: readText(m['source']) ?? 'other',
      payWay: readText(m['pay_way']) ?? 'not_asked',
      stage: readText(m['stage']) ?? 'new',
      status: readText(m['status']) ?? 'open',
      dots: dots,
      dotsAdds: readTexts(why['adds']),
      dotsTakes: readTexts(why['takes']),
      dotsGrey: why['grey'] == true,
      dotsWord: readText(m['dots_word']) ?? dotsWordFor(dots),
      helpOpen: m['help_open'] == true,
      loanPrecheckDone: m['loan_precheck_done'] == true,
      formAnswers: readMap(m['form_answers']),
      customerId: readText(m['customer_id']),
      secondContactName: readText(m['second_contact_name']),
      secondContactPhone: readText(m['second_contact_phone']),
      address: readText(m['address']),
      area: readText(m['area']),
      campaign: readText(m['campaign']),
      ad: readText(m['ad']),
      referrerName: readText(m['referrer_name']),
      ownHouse: readBool(m['own_house']),
      nameOnBill: readText(m['name_on_bill']),
      namesMatch: readBool(m['names_match']),
      monthlyBill: readNum(m['monthly_bill']),
      monthlyUnits: readInt(m['monthly_units']),
      discom: readText(m['discom']),
      consumerNo: readText(m['consumer_no']),
      connectionType: readText(m['connection_type']),
      sanctionedKw: readNum(m['sanctioned_kw']),
      phase: readText(m['phase']),
      roofType: readText(m['roof_type']),
      shadowFreeSqft: readInt(m['shadow_free_sqft']),
      floors: readInt(m['floors']),
      loanBank: readText(m['loan_bank']),
      decider: readText(m['decider']),
      decidesBy: readDay(m['decides_by']),
      wantedBy: readDay(m['wanted_by']),
      wants: readText(m['wants']),
      fit: readText(m['fit']),
      suggestedKw: readNum(m['suggested_kw']),
      ownerId: readText(m['owner_id']),
      ownerName: readText(m['owner_name']),
      telecallerId: readText(m['telecaller_id']),
      telecallerName: readText(m['telecaller_name']),
      stageLabel: readText(m['stage_label']),
      temperature: readText(m['temperature']),
      nextStep: readText(m['next_step']),
      nextStepAt: readMoment(m['next_step_at']),
      nextStepOwner: readText(m['next_step_owner']),
      closeReason: readText(m['close_reason']),
      competitor: readText(m['competitor']),
      competitorPrice: readNum(m['competitor_price']),
      reviveOn: readDay(m['revive_on']),
      wonAt: readMoment(m['won_at']),
      createdAt: readMoment(m['created_at']),
      updatedAt: readMoment(m['updated_at']),
      lat: readNum(m['lat']),
      lng: readNum(m['lng']),
      pinSource: readText(m['pin_source']),
      pinText: readText(m['pin_text']),
      pinSetBy: readText(m['pin_set_by']),
      pinSetAt: readMoment(m['pin_set_at']),
      pinConfirmedAt: readMoment(m['pin_confirmed_at']),
      quoteFileNo: readText(m['quote_file_no']),
      code: readText(m['code']),
      worry: readText(m['worry']),
      createdBy: readText(m['created_by']),
      nextTaskId: readText(m['next_task_id']),
      nextAction: readText(m['next_action']),
      nextKind: readText(m['next_kind']),
      nextReason: readText(m['next_reason']),
      nextIsLate: m['next_is_late'] == true,
      nextCadence: readText(m['next_cadence']),
      nextCadenceStep: readInt(m['next_cadence_step']),
      nextCadenceOf: readInt(m['next_cadence_of']),
      nextTries: readInt(m['next_tries']) ?? 0,
      enquiries: readInt(m['enquiries']) ?? 0,
      lastSource: readText(m['last_source']),
      lastActivityAt: readMoment(m['last_activity_at']),
      visitId: readText(m['visit_id']),
      visitAt: readMoment(m['visit_at']),
      visitStatus: readText(m['visit_status']),
      quoteNo: readText(m['quote_no']),
      quoteValidUntil: readDay(m['quote_valid_until']),
      access: readText(m['access']),
      billPhotoPath: readText(m['bill_photo_path']),
      missing: m['missing'] is List ? readTexts(m['missing']) : null,
      checkId: readText(m['check_id']),
      checkAt: readMoment(m['check_at']),
      checkOwnerName: readText(m['check_owner_name']),
      checkLate: m['check_late'] == true,
      nextOwnerName: readText(m['next_owner_name']),
      landmark: readText(m['landmark']),
      bestTime: readText(m['best_time']),
      // Build 16 (D1): the rating; a database without it (before the Build 16 migration) leaves hasRating false
      hasRating: m.containsKey('rating'),
      rating: readText(m['rating']),
      ratingWhy: readTexts(readMap(m['rating_why'])['why']),
      ratingRisks: readTexts(readMap(m['rating_why'])['risks']),
      ratingAsk: readTexts(readMap(m['rating_why'])['ask']),
      lastTalkAt: readMoment(m['last_talk_at']),
      // Build 16 (D2): the first call form's answers; a database without them leaves hasFirstCall false
      hasFirstCall: m.containsKey('first_call_at'),
      firstCallAt: readMoment(m['first_call_at']),
      sizeWantedKw: readNum(m['size_wanted_kw']),
      systemType: readText(m['system_type']),
      structure: readText(m['structure']),
      registry: readText(m['registry']),
      billSameName: m['bill_same_name'] is bool ? m['bill_same_name'] as bool : null,
      applicantOverAge: m['applicant_over_age'] is bool ? m['applicant_over_age'] as bool : null,
      itr: m['itr'] is bool ? m['itr'] as bool : null,
      precheck: m['precheck'] is Map ? LoanPrecheck.fromMap(Map<String, dynamic>.from(m['precheck'] as Map)) : null,
      decidesWhen: readText(m['decides_when']),
      // Build 16 (E1): the visit's own answer, and a quote that went before it
      visitState: readText(m['visit_state']),
      quoteBeforeVisit: m['quote_before_visit'] == true,
    );
  }

  /// The words for the count, as the database's dots_word.
  static String dotsWordFor(int dots) => switch (dots) {
        5 => 'Very strong',
        4 => 'Strong',
        3 => 'Good',
        2 => 'Unsure',
        1 => 'Weak',
        _ => 'Cold',
      };

  final String id;
  final String name;
  final List<String> phones;
  final String source;
  final String payWay;
  final String stage;
  final String status;
  final int dots;
  final List<String> dotsAdds;
  final List<String> dotsTakes;
  final bool dotsGrey;
  final String dotsWord;
  final bool helpOpen;
  final bool loanPrecheckDone;
  final Map<String, dynamic> formAnswers;
  final String? customerId;
  final String? secondContactName;
  final String? secondContactPhone;
  final String? address;
  final String? area;
  final String? campaign;
  final String? ad;
  final String? referrerName;
  final bool? ownHouse;
  final String? nameOnBill;
  final bool? namesMatch;
  final double? monthlyBill;
  final int? monthlyUnits;
  final String? discom;
  final String? consumerNo;
  final String? connectionType;
  final double? sanctionedKw;
  final String? phase;
  final String? roofType;
  final int? shadowFreeSqft;
  final int? floors;
  final String? loanBank;
  final String? decider;
  final DateTime? decidesBy;
  final DateTime? wantedBy;
  final String? wants;
  final String? fit;
  final double? suggestedKw;
  final String? ownerId;
  final String? ownerName;
  final String? telecallerId;
  final String? telecallerName;
  final String? stageLabel;
  final String? temperature;
  final String? nextStep;
  final DateTime? nextStepAt;
  final String? nextStepOwner;
  final String? closeReason;
  final String? competitor;
  final double? competitorPrice;
  final DateTime? reviveOn;
  final DateTime? wonAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final double? lat;
  final double? lng;

  /// Build 16 (F3): where the pin came from (pasted, shared, typed, site), the text as pasted, who set it
  /// and when, and when it was confirmed at the site.
  final String? pinSource;
  final String? pinText;
  final String? pinSetBy;
  final DateTime? pinSetAt;
  final DateTime? pinConfirmedAt;

  /// Build 17: the customer's quote file, STG/Q/26-27/0124, given at the first save of an option.
  final String? quoteFileNo;

  /// The lead code, AG1042 (Build 20, note 151).
  final String? code;

  /// The customer's main worry, in the words of whoever asked ("How long the load enhancement takes").
  final String? worry;
  final String? createdBy;

  // Build 14, from lead_list: the next action, the enquiries, the visit and the quote, and the access.
  final String? nextTaskId;
  final String? nextAction;
  final String? nextKind;
  final String? nextReason;
  final bool nextIsLate;
  final String? nextCadence;
  final int? nextCadenceStep;
  final int? nextCadenceOf;
  final int nextTries;
  final int enquiries;
  final String? lastSource;
  final DateTime? lastActivityAt;
  final String? visitId;
  final DateTime? visitAt;
  final String? visitStatus;
  final String? quoteNo;
  final DateTime? quoteValidUntil;

  /// `full` (works the lead) or `watch` (reads it, with Remind and Give to someone else); null from a
  /// database before Build 14.
  final String? access;

  /// The electricity bill photo in the `lead-files` bucket.
  final String? billPhotoPath;

  // Build 15, from lead_list (docs/build-15.md, 4.3).

  /// The qualifying answers still empty (note 25), in the order a call asks them; null from a database
  /// before Build 15 (then the page works them out, missingAnswers).
  final List<String>? missing;

  /// The open technical check that runs beside the quote (note 26): its id, its time, whose it is and
  /// whether it is past its limit.
  final String? checkId;
  final DateTime? checkAt;
  final String? checkOwnerName;
  final bool checkLate;

  /// The name of whoever holds the next action (note 28).
  final String? nextOwnerName;

  /// Something near the house that helps find it ("Near the water tank"), and when the customer likes to
  /// be called ("After 6 pm").
  final String? landmark;
  final String? bestTime;

  /// Build 16 (D1, solution section 2): the lead rating, Hot, Warm or Cold (`hot`, `warm`, `cold`, `not_fit`), null
  /// for a lead nobody has talked to yet. [hasRating] is false on a database from before Build 16: the screens
  /// then show the lead score as before.
  final bool hasRating;
  final String? rating;

  /// The reasons in words, the risks (shown, never counted) and the keys still to ask while the fit is not known.
  final List<String> ratingWhy;
  final List<String> ratingRisks;
  final List<String> ratingAsk;

  /// The last real conversation: a Connected call, a meeting, a WhatsApp reply.
  final DateTime? lastTalkAt;

  /// Build 16 (D2, solution section 12): the first call form. [hasFirstCall] is false on a database from
  /// before Build 16; [firstCallAt] is null until the form ended a call.
  final bool hasFirstCall;
  final DateTime? firstCallAt;
  final double? sizeWantedKw;

  /// `on_grid`, `hybrid`, `off_grid`.
  final String? systemType;

  /// Only when mentioned: `hot_dip`, `zam`, `pre_galvanised`.
  final String? structure;

  /// The loan pre-check: `own_name`, `family_name`, `none`; the bill in the registry's name; at or over the
  /// age limit; files ITR (asked only with no registry); and Arka's result.
  final String? registry;
  final bool? billSameName;
  final bool? applicantOverAge;
  final bool? itr;
  final LoanPrecheck? precheck;

  /// What she tapped: `this_month`, `one_to_three_months`, `later`.
  final String? decidesWhen;

  /// Build 16 (E1, solution section 3): `not_booked`, `booked`, `done`, `not_there`; null before Build 16.
  final String? visitState;

  /// The latest quote out went before the visit was done.
  final bool quoteBeforeVisit;

  /// Whether the database sends Progress's facts (Build 16): the Progress card and the ring then.
  bool get hasProgress => visitState != null;

  /// Whether the first call form belongs to this lead's next Connected call: Build 16, an open lead, never
  /// done before.
  bool get wantsFirstCall => hasFirstCall && firstCallAt == null && isOpen;

  bool get isOpen => status == 'open';
  bool get isClosed => status == 'lost' || status == 'not_a_fit' || status == 'won';
  bool get isHot => temperature == 'hot';
  String? get mainPhone => phones.isEmpty ? null : phones.first;
  int get stagePosition => LeadRowStages.position(stage);

  /// Nurture (the database's `later`).
  bool get isNurture => status == 'later';

  /// Read only, with Remind and Give to someone else.
  bool get isWatched => access == 'watch';

  /// View everything (read only, docs/build-15.md section 2): no button that changes anything.
  bool get isViewOnly => access == 'view';

  /// "Ritu" for Ritu Agrawal: the customer as the team says the name on a call.
  String get firstName {
    final words = name.trim().split(RegExp(r'\s+'));
    return words.isEmpty || words.first.isEmpty ? name : words.first;
  }

  /// What the search box matches: the name, the area, the address and every phone number.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (leadCodeMatches(code, q)) return true;
    final digits = q.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 3 && digits.length == q.replaceAll(RegExp(r'[\s+-]'), '').length) {
      final phone = digits.length > 10 ? digits.substring(digits.length - 10) : digits;
      return phones.any((p) => p.contains(phone)) || (secondContactPhone ?? '').contains(phone);
    }
    return name.toLowerCase().contains(q) || (area ?? '').toLowerCase().contains(q) || (address ?? '').toLowerCase().contains(q);
  }
}

class LeadRowStages {
  static const order = ['new', 'contacted', 'survey_booked', 'survey_done', 'quote_sent', 'won'];
  static int position(String stage) => order.indexOf(stage) + 1;
}

/// One line of history on a lead or a job.
class TimelineLine {
  const TimelineLine({
    required this.id,
    required this.at,
    required this.kind,
    required this.summary,
    required this.tags,
    required this.detail,
    this.byStaff,
    this.leadId,
    this.jobId,
    this.note,
    this.result,
    this.nextStepAt,
    this.verified,
    this.refTable,
    this.refId,
  });

  factory TimelineLine.fromMap(Map<String, dynamic> m) => TimelineLine(
        id: readInt(m['id']) ?? 0,
        at: readMoment(m['at']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        kind: readText(m['kind']) ?? 'note',
        summary: readText(m['summary']) ?? '',
        tags: readTexts(m['tags']),
        detail: readMap(m['detail']),
        byStaff: readText(m['by_staff']),
        leadId: readText(m['lead_id']),
        jobId: readText(m['job_id']),
        note: readText(m['note']),
        result: readText(m['result']),
        nextStepAt: readMoment(m['next_step_at']),
        verified: readBool(m['verified']),
        refTable: readText(m['ref_table']),
        refId: readText(m['ref_id']),
      );

  final int id;
  final DateTime at;
  final String kind;
  final String summary;
  final List<String> tags;
  final Map<String, dynamic> detail;
  final String? byStaff;
  final String? leadId;
  final String? jobId;
  final String? note;
  final String? result;
  final DateTime? nextStepAt;
  final bool? verified;
  final String? refTable;
  final String? refId;

  /// Newest first, as the timeline is read: by time, then by id.
  static int newestFirst(TimelineLine a, TimelineLine b) {
    final byTime = b.at.compareTo(a.at);
    return byTime != 0 ? byTime : b.id.compareTo(a.id);
  }
}

/// An open task on the lead.
class LeadTask {
  const LeadTask({
    required this.id,
    required this.kind,
    required this.title,
    required this.dueAt,
    required this.status,
    this.filterGroup,
    this.reason,
    this.leadId,
    this.refTable,
    this.refId,
    this.ownerId,
    this.createdBy,
    this.action,
    this.cadence,
    this.cadenceStep,
    this.cadenceOf,
    this.tries = 0,
    this.moved = 0,
    this.coverId,
    this.coverUntil,
    this.callId,
    this.createdAt,
    this.progress,
    this.dueFirst,
    this.movedByUs = 0,
    this.waitsOn,
    this.coverKind,
    this.coverReason,
  });

  factory LeadTask.fromMap(Map<String, dynamic> m) => LeadTask(
        id: m['id'] as String,
        kind: readText(m['kind']) ?? 'other',
        title: readText(m['title']) ?? '',
        dueAt: readMoment(m['due_at']) ?? DateTime.now().toUtc(),
        status: readText(m['status']) ?? 'open',
        filterGroup: readText(m['filter_group']),
        reason: readText(m['reason']),
        leadId: readText(m['lead_id']),
        refTable: readText(m['ref_table']),
        refId: readText(m['ref_id']),
        ownerId: readText(m['owner_id']),
        createdBy: readText(m['created_by']),
        action: readText(m['action']),
        cadence: readText(m['cadence']),
        cadenceStep: readInt(m['cadence_step']),
        cadenceOf: readInt(m['cadence_of']),
        tries: readInt(m['tries']) ?? 0,
        moved: readInt(m['moved']) ?? 0,
        coverId: readText(m['cover_id']),
        coverUntil: readMoment(m['cover_until']),
        callId: readText(m['call_id']),
        createdAt: readMoment(m['created_at']),
        progress: readText(m['progress']),
        dueFirst: readMoment(m['due_first']),
        movedByUs: readInt(m['moved_by_us']) ?? 0,
        waitsOn: readText(m['waits_on']),
        coverKind: readText(m['cover_kind']),
        coverReason: readText(m['cover_reason']),
      );

  /// Build 20 (section 25): why the task is covered (leave, late, asked) and why he asked (at_site, no_pickup,
  /// asked_office). A covered follow-up is a cover call on the coverer's day.
  final String? coverKind;
  final String? coverReason;

  /// Covered now: on someone else's day as a cover call.
  bool coveredAt(DateTime now) => coverId != null && (coverUntil == null || coverUntil!.isAfter(now));

  final String id;
  final String kind;
  final String title;
  final DateTime dueAt;

  /// Build 18 (solution, section 21): the day it was due (late counts from it, whatever day it shows),
  /// how many times "my day is full" moved it, and the quote or technical check it waits on.
  final DateTime? dueFirst;
  final int movedByUs;
  final String? waitsOn;

  /// The day late counts from: the first due day when a move pushed it on.
  DateTime get dueDay => dueFirst != null && dueFirst!.isBefore(dueAt) ? dueFirst! : dueAt;
  final String status;
  final String? filterGroup;
  final String? reason;
  final String? leadId;
  final String? refTable;
  final String? refId;
  final String? ownerId;
  final String? createdBy;

  /// `call` `whatsapp` `site_visit` `office_meeting` `quote` `other` (Build 14; null on older rows).
  final String? action;

  /// The follow-up plan the task belongs to (`speed_to_lead` `qualification` `visit_confirmation`
  /// `proposal` `nurture`), its step and how many steps it has.
  final String? cadence;
  final int? cadenceStep;
  final int? cadenceOf;

  /// Unanswered tries counted from the call log, and how many times it was moved.
  final int tries;
  final int moved;

  /// Leave cover: who covers it today, and until when.
  final String? coverId;
  final DateTime? coverUntil;

  /// The call that closed it.
  final String? callId;
  final DateTime? createdAt;

  /// Where a quote task stands (note 32), as the database keeps it: "Requirement saved, quote to send".
  final String? progress;

  /// A quote task brought back because the requirement changed after a sent quote, or because the
  /// technical check asked for a change (notes 26 and 32).
  bool get isRevise => kind == 'quote' && (title.trim().toLowerCase().startsWith('revise') || progress == 'revise');

  /// The tasks a call closes through the outcome sheet (lead_log with p_task).
  static const callKinds = ['first_call', 'understand_call', 'follow_up', 'call_back', 'call_before_visit', 'find_number'];

  /// The tasks of a booked visit: they move with survey_move, never with task_move.
  static const visitKinds = ['visit', 'call_before_visit', 'assign_visit'];

  bool get isCall => callKinds.contains(kind);

  /// The kinds a cover call may take (Build 20, section 25): the follow-ups and Collect the booking amount, as
  /// private.follow_up_kinds() plus collect_booking in the database.
  static const coverKinds = ['first_call', 'understand_call', 'follow_up', 'call_back', 'whatsapp', 'find_number', 'collect_booking'];

  bool get canCover => coverKinds.contains(kind);

  /// The next action type: the task's own action, else the one its kind stands for.
  String get actionKey => action ?? LeadTaskActions.forKind(kind);

  /// A task of a booked visit (it moves with the visit).
  bool get isVisitTask => visitKinds.contains(kind) && refTable == 'survey_bookings';

  /// Closed by task_done with an outcome; the others close through their own action.
  bool get closesByHand =>
      ['quote', 'document', 'fix', 'other', 'stock_return', 'refund', 'cancel_paperwork'].contains(kind) ||
      (kind == 'visit' && refId == null);
}

/// What a task kind stands for when the task has no action of its own (rows made before Build 14).
class LeadTaskActions {
  static String forKind(String kind) => switch (kind) {
        'first_call' || 'understand_call' || 'follow_up' || 'call_back' || 'call_before_visit' || 'find_number' => 'call',
        'whatsapp' => 'whatsapp',
        'visit' || 'assign_visit' => 'site_visit',
        'meeting' => 'office_meeting',
        'quote' => 'quote',
        'collect_booking' => 'collect_booking',
        _ => 'other',
      };
}

/// A survey visit on the booking board.
class VisitBooking {
  const VisitBooking({
    required this.id,
    required this.leadId,
    required this.day,
    required this.slot,
    required this.visitAt,
    required this.status,
    required this.overCap,
    this.exactTime,
    this.executiveId,
    this.assignBy,
    this.area,
    this.bookedBy,
    this.outcomeNote,
    this.leadName,
    this.confirmResult,
    this.confirmTries = 0,
    this.leftAt,
    this.reachedAt,
    this.reachedDistanceM,
    this.codeState,
    this.meetingStartedAt,
    this.meetingEndedAt,
    this.verified,
    this.waitStartedAt,
    this.movesByCustomer = 0,
    this.movesByUs = 0,
    this.missedReason,
    this.lateMinutes,
    this.leftOpen = false,
    this.leadLat,
    this.leadLng,
  });

  factory VisitBooking.fromMap(Map<String, dynamic> m) {
    final lead = readMap(m['leads']);
    return VisitBooking(
      id: m['id'] as String,
      leadId: readText(m['lead_id']) ?? '',
      day: readDay(m['day']) ?? DateTime(2000),
      slot: readText(m['slot']) ?? 'morning',
      visitAt: readMoment(m['visit_at']) ?? DateTime.now().toUtc(),
      status: readText(m['status']) ?? 'pencilled',
      overCap: m['over_cap'] == true,
      exactTime: readText(m['exact_time']),
      executiveId: readText(m['executive_id']),
      assignBy: readMoment(m['assign_by']),
      area: readText(m['area']) ?? readText(lead['area']),
      bookedBy: readText(m['booked_by']),
      outcomeNote: readText(m['outcome_note']),
      leadName: readText(lead['name']),
      // Build 16 (F1): the visit's steps
      confirmResult: readText(m['confirm_result']),
      confirmTries: readInt(m['confirm_tries']) ?? 0,
      leftAt: readMoment(m['left_at']),
      reachedAt: readMoment(m['reached_at']),
      reachedDistanceM: readInt(m['reached_distance_m']),
      codeState: readText(m['code_state']),
      meetingStartedAt: readMoment(m['meeting_started_at']),
      meetingEndedAt: readMoment(m['meeting_ended_at']),
      verified: m['verified'] is bool ? m['verified'] as bool : null,
      waitStartedAt: readMoment(m['wait_started_at']),
      movesByCustomer: readInt(m['moves_by_customer']) ?? 0,
      movesByUs: readInt(m['moves_by_us']) ?? 0,
      missedReason: readText(m['missed_reason']),
      lateMinutes: readInt(m['late_minutes']),
      leftOpen: m['left_open'] == true,
      leadLat: readNum(lead['lat']),
      leadLng: readNum(lead['lng']),
    );
  }

  final String id;
  final String leadId;
  final DateTime day;
  final String slot;
  final DateTime visitAt;
  final String status;
  final bool overCap;
  final String? exactTime;
  final String? executiveId;
  final DateTime? assignBy;
  final String? area;
  final String? bookedBy;
  final String? outcomeNote;
  final String? leadName;

  /// Build 16 (F1, solution section 4): the call before leaving (`confirmed`, `other_time`, `no_answer`,
  /// `go_anyway`, `not_reachable`) and its unanswered tries; Start the trip; I have reached (and how far from
  /// the pin); the code (`off`, `sent`, `ok`, `skipped`); the meeting clock and Verified; the wait; the moves
  /// by the customer and by us; why it was missed; Running late.
  final String? confirmResult;
  final int confirmTries;
  final DateTime? leftAt;
  final DateTime? reachedAt;
  final int? reachedDistanceM;
  final String? codeState;
  final DateTime? meetingStartedAt;
  final DateTime? meetingEndedAt;
  final bool? verified;
  final DateTime? waitStartedAt;
  final int movesByCustomer;
  final int movesByUs;
  final String? missedReason;
  final int? lateMinutes;

  /// Build 16 (F1): the meeting was never ended, so Arka closed it at 8:30 pm with no result given.
  final bool leftOpen;

  /// The site's pin, when the lead was read with the booking (the visit row's Leave by).
  final double? leadLat;
  final double? leadLng;

  /// Where the visit stands among its steps: `confirm`, `leave`, `on_the_way`, `reached`, `waiting`,
  /// `meeting`, `over`.
  String get step {
    if (!isOpen) return 'over';
    if (meetingStartedAt != null) return 'meeting';
    if (waitStartedAt != null) return 'waiting';
    if (reachedAt != null) return 'reached';
    if (leftAt != null) return 'on_the_way';
    if (confirmResult == 'confirmed' || confirmResult == 'go_anyway' || status == 'confirmed') return 'leave';
    return 'confirm';
  }

  /// Still to happen: it can be moved, confirmed or called off.
  bool get isOpen => status == 'pencilled' || status == 'confirmed';

  /// Counts in an executive's slot (as private.slot_load does).
  bool get takesTheSlot => const ['pencilled', 'confirmed', 'met', 'done'].contains(status);

  /// The exact time as hours and minutes, when the customer gave one.
  ({int hour, int minute})? get time {
    final t = exactTime;
    if (t == null || t.length < 5) return null;
    final h = int.tryParse(t.substring(0, 2));
    final m = int.tryParse(t.substring(3, 5));
    return h == null || m == null ? null : (hour: h, minute: m);
  }
}

/// A technical site check by the installation team.
class SiteCheck {
  const SiteCheck({
    required this.id,
    required this.leadId,
    required this.installerId,
    required this.checkAt,
    required this.what,
    required this.status,
    this.bookingId,
    this.askedBy,
    this.askedAt,
    this.note,
    this.result,
    this.changes,
    this.resultNote,
    this.doneAt,
  });

  factory SiteCheck.fromMap(Map<String, dynamic> m) => SiteCheck(
        id: m['id'] as String,
        leadId: readText(m['lead_id']) ?? '',
        installerId: readText(m['installer_id']) ?? '',
        checkAt: readMoment(m['check_at']) ?? DateTime.now().toUtc(),
        what: readTexts(m['what']),
        status: readText(m['status']) ?? 'asked',
        bookingId: readText(m['booking_id']),
        askedBy: readText(m['asked_by']),
        askedAt: readMoment(m['asked_at']),
        note: readText(m['note']),
        result: readText(m['result']),
        changes: readText(m['changes']),
        resultNote: readText(m['result_note']),
        doneAt: readMoment(m['done_at']),
      );

  final String id;
  final String leadId;
  final String installerId;
  final DateTime checkAt;
  final List<String> what;
  final String status;
  final String? bookingId;
  final String? askedBy;
  final DateTime? askedAt;
  final String? note;
  final String? result;
  final String? changes;
  final String? resultNote;
  final DateTime? doneAt;

  bool get isOpen => status == 'asked';
}

/// One requirement line: one quote the customer wants. The form reads and writes the raw columns.
class RequirementLine {
  const RequirementLine({required this.raw});

  factory RequirementLine.fromMap(Map<String, dynamic> m) => RequirementLine(raw: Map<String, dynamic>.from(m));

  final Map<String, dynamic> raw;

  String get id => raw['id'] as String;
  String get name => readText(raw['name']) ?? 'Requirement';
  int get version => readInt(raw['version']) ?? 1;
  bool get active => raw['active'] != false;
  bool get nameCustom => raw['name_custom'] == true;
  String get basis => readText(raw['basis']) ?? 'before_survey';
  String get madeHow => readText(raw['made_how']) ?? 'office';
  String? get madeBy => readText(raw['made_by']);
  DateTime? get madeAt => readMoment(raw['made_at']);
  String? get updatedBy => readText(raw['updated_by']);
  DateTime? get updatedAt => readMoment(raw['updated_at']);
  String? text(String key) => readText(raw[key]);
  double? number(String key) => readNum(raw[key]);
  bool? flag(String key) => readBool(raw[key]);

  /// Items typed by hand, not in our list: whoever makes the quote takes their price from Shravan.
  List<String> get notInList => [
        if (text('panel_brand') != null && flag('panel_in_list') != true) 'Panels',
        if (text('inverter_brand') != null && flag('inverter_in_list') != true) 'Inverter',
        if (text('battery_brand') != null && flag('battery_in_list') != true) 'Battery',
      ];

  /// The short line under the name: panels, inverter, structure, battery.
  String get summary {
    final parts = <String>[];
    final panelBrand = text('panel_brand');
    if (panelBrand != null) {
      final watt = text('panel_watt');
      final count = readInt(raw['panel_count']);
      final kwp = number('panel_kwp');
      final panel = [panelBrand, if (watt != null) RegExp(r'^[0-9.]+$').hasMatch(watt) ? '$watt W' : watt].join(' ');
      parts.add(count == null ? panel : '$panel, $count panels${kwp != null ? ' (${_plain(kwp)} kWp)' : ''}');
    }
    final inverterBrand = text('inverter_brand');
    if (inverterBrand != null) {
      parts.add([inverterBrand, if (text('inverter_model') != null) text('inverter_model')!].join(' '));
    }
    final height = text('structure_height');
    final mounting = text('structure_mounting');
    if (mounting != null || height != null) {
      parts.add([
        if (mounting == 'elevated') 'elevated structure' else 'standard structure',
        if (height != null && height != 'custom') '$height ft',
        if (height == 'custom') 'with custom legs',
      ].join(' '));
    }
    final batteryBrand = text('battery_brand');
    if (batteryBrand != null) {
      final kwh = number('battery_kwh');
      parts.add([batteryBrand, if (kwh != null) '${_plain(kwh)} kWh'].join(' '));
    }
    if (raw['load_enhancement'] == true) {
      final to = number('load_enhancement_kw');
      parts.add(to == null ? 'load enhancement' : 'load enhancement to ${_plain(to)} kW');
    }
    return parts.join(', ');
  }

  static String _plain(double n) => n == n.roundToDouble() ? n.round().toString() : n.toString();
}

/// A quote in the lead's quote history.
class QuoteRow {
  const QuoteRow({
    required this.id,
    required this.version,
    required this.status,
    required this.isEstimate,
    required this.discount,
    required this.requirementChanged,
    this.lineId,
    this.lineVersion,
    this.quoteNo,
    this.systemKw,
    this.kit,
    this.price,
    this.netCost,
    this.sentAt,
    this.sentBy,
    this.sentHow,
    this.note,
    this.madeBy,
    this.madeAt,
    this.validUntil,
    this.option,
    this.revision,
    this.replaces,
    this.changes,
    this.state,
    this.beforeCheck = false,
    this.filePath,
    this.linkUrl,
    this.parts,
    this.terms,
    this.pdfKind,
  });

  factory QuoteRow.fromMap(Map<String, dynamic> m) => QuoteRow(
        id: m['id'] as String,
        version: readInt(m['version']) ?? 1,
        status: readText(m['status']) ?? 'sent',
        isEstimate: m['is_estimate'] == true,
        discount: readNum(m['discount']) ?? 0,
        requirementChanged: m['requirement_changed'] == true,
        lineId: readText(m['line_id']),
        lineVersion: readInt(m['line_version']),
        quoteNo: readText(m['quote_no']),
        systemKw: readNum(m['system_kw']),
        kit: readText(m['kit']),
        price: readNum(m['price']),
        netCost: readNum(m['net_cost']),
        sentAt: readMoment(m['sent_at']),
        sentBy: readText(m['sent_by']),
        sentHow: readText(m['sent_how']),
        note: readText(m['note']),
        madeBy: readText(m['made_by']),
        madeAt: readMoment(m['made_at']),
        validUntil: readDay(m['valid_until']),
        option: readText(m['option']),
        revision: readInt(m['revision']),
        replaces: readText(m['replaces']),
        changes: readText(m['changes']),
        state: readText(m['state']),
        beforeCheck: m['before_check'] == true,
        filePath: readText(m['file_path']),
        linkUrl: readText(m['link_url']),
        parts: m['parts'] is Map ? Map<String, dynamic>.from(m['parts'] as Map) : null,
        terms: m['terms'] is Map ? Map<String, dynamic>.from(m['terms'] as Map) : null,
        pdfKind: readText(m['pdf_kind']),
      );

  final String id;
  final int version;
  final String status;
  final bool isEstimate;
  final double discount;
  final bool requirementChanged;
  final String? lineId;
  final int? lineVersion;
  final String? quoteNo;
  final double? systemKw;
  final String? kit;
  final double? price;
  final double? netCost;
  final DateTime? sentAt;
  final String? sentBy;
  final String? sentHow;
  final String? note;
  final String? madeBy;
  final DateTime? madeAt;

  /// The last day the price holds (set when the quote is sent: the day sent plus quote_valid_days).
  final DateTime? validUntil;

  // Build 15 (notes 26, 30 and 31).

  /// The option letter when two choices go together ("A", "B").
  final String? option;

  /// 2 and up once a sent quote was changed ("R2").
  final int? revision;

  /// The quote this one replaces.
  final String? replaces;

  /// What changed from the one before, written by Arka ("4 kW to 5 kW").
  final String? changes;

  /// `current`, `replaced` or `booked`; null on quotes from before Build 15.
  final String? state;

  /// Sent while a technical check was still open.
  final bool beforeCheck;

  /// The quote's PDF or photo in lead-files, and a Quote Maker link.
  final String? filePath;
  final String? linkUrl;

  /// Build 17: the copy of the option when the quote was made (its parts and terms, Short or Full).
  final Map<String, dynamic>? parts;
  final Map<String, dynamic>? terms;
  final String? pdfKind;

  /// "Q-0118", "Q-0118 A", "Q-0118 R2", an older "R-118", or "Quote 2".
  String get label => quoteNumber(no: quoteNo, option: option, revision: revision, version: version);

  /// "R2" for a revision, else the whole number: how a replaced quote names the one after it.
  String get shortLabel => (revision ?? 1) > 1 ? 'R$revision' : label;

  bool get isSent => sentAt != null || status == 'sent' || status == 'booked';
  bool get isBooked => state == 'booked' || status == 'booked';
  bool get isReplaced => state == 'replaced';
  bool get hasFile => (filePath ?? '').isNotEmpty;
  bool get hasLink => (linkUrl ?? '').isNotEmpty;
}

/// Ask Anjali to help: a help request on the lead.
class HelpRequest {
  const HelpRequest({
    required this.id,
    required this.fromStaff,
    required this.toStaff,
    required this.message,
    required this.asks,
    required this.status,
    required this.createdAt,
    this.leadId,
    this.outcome,
    this.outcomeNote,
    this.closedAt,
  });

  factory HelpRequest.fromMap(Map<String, dynamic> m) => HelpRequest(
        id: m['id'] as String,
        fromStaff: readText(m['from_staff']) ?? '',
        toStaff: readText(m['to_staff']) ?? '',
        message: readText(m['message']) ?? '',
        asks: readTexts(m['asks']),
        status: readText(m['status']) ?? 'open',
        createdAt: readMoment(m['created_at']) ?? DateTime.now().toUtc(),
        leadId: readText(m['lead_id']),
        outcome: readText(m['outcome']),
        outcomeNote: readText(m['outcome_note']),
        closedAt: readMoment(m['closed_at']),
      );

  final String id;
  final String fromStaff;
  final String toStaff;
  final String message;
  final List<String> asks;
  final String status;
  final DateTime createdAt;
  final String? leadId;
  final String? outcome;
  final String? outcomeNote;
  final DateTime? closedAt;

  bool get isOpen => status == 'open';
}

/// The job a won lead became.
class JobLink {
  const JobLink({required this.id, required this.jobNo, this.stage, this.state, this.stageName, this.canOpen = true});

  factory JobLink.fromMap(Map<String, dynamic> m) => JobLink(
        id: m['id'] as String,
        jobNo: readText(m['job_no']) ?? '',
        stage: readText(m['stage']),
        state: readText(m['state']),
      );

  /// A row of lead_jobs(p_lead): the job made from the lead, and whether this person may open it.
  factory JobLink.fromLeadJobs(Map<String, dynamic> m) => JobLink(
        id: readText(m['job_id']) ?? readText(m['id']) ?? '',
        jobNo: readText(m['job_no']) ?? '',
        stage: readText(m['stage']),
        state: readText(m['state']),
        stageName: readText(m['stage_name']),
        canOpen: m['can_open'] != false,
      );

  final String id;
  final String jobNo;
  final String? stage;
  final String? state;

  /// The stage in words ("Installation").
  final String? stageName;

  /// False when the job is not this person's to open (the telecaller sees the line, not the job).
  final bool canOpen;
}

/// One call from the phone's call log (call_records), saved by calls_sync.
class CallRecord {
  const CallRecord({
    required this.id,
    required this.phone,
    required this.direction,
    required this.startedAt,
    required this.seconds,
    required this.status,
    this.staffId,
    this.leadId,
    this.jobId,
    this.taskId,
    this.source,
    this.conversationId,
    this.timelineId,
  });

  factory CallRecord.fromMap(Map<String, dynamic> m) => CallRecord(
        id: m['id'] as String,
        phone: readText(m['phone']) ?? '',
        direction: readText(m['direction']) ?? 'outgoing',
        startedAt: readMoment(m['started_at']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        seconds: readInt(m['seconds']) ?? 0,
        status: readText(m['status']) ?? 'to_log',
        staffId: readText(m['staff_id']),
        leadId: readText(m['lead_id']),
        jobId: readText(m['job_id']),
        taskId: readText(m['task_id']),
        source: readText(m['source']),
        conversationId: readText(m['conversation_id']),
        timelineId: readText(m['timeline_id']),
      );

  final String id;
  final String phone;

  /// `outgoing` `incoming` `missed` `rejected`.
  final String direction;
  final DateTime startedAt;

  /// Talk time.
  final int seconds;

  /// `to_log` `try` `missed` `grouped` `logged` `unlogged`.
  final String status;
  final String? staffId;
  final String? leadId;
  final String? jobId;
  final String? taskId;

  /// `arka` (dialled from Arka) or `dialpad` (found in the call log).
  final String? source;
  final String? conversationId;
  final String? timelineId;

  DateTime get endedAt => startedAt.add(Duration(seconds: seconds));

  /// Its outcome is already on the lead (it, or the conversation it belongs to).
  bool get isLogged => status == 'logged' || status == 'grouped';
  bool get answered => seconds > 0 && direction != 'missed' && direction != 'rejected';
}

/// What lead_next_proposal says comes next: a next action with its time, its owner and the follow-up
/// plan it belongs to, or a close to Nurture when a plan runs out.
class NextProposal {
  const NextProposal({this.type, this.at, this.ownerId, this.ownerName, this.cadence, this.step, this.of, this.label, this.why, this.close, this.until});

  factory NextProposal.fromMap(Map<String, dynamic> m) => NextProposal(
        type: readText(m['type']),
        at: readMoment(m['at']),
        ownerId: readText(m['owner']),
        ownerName: readText(m['owner_name']),
        cadence: readText(m['cadence']),
        step: readInt(m['step']),
        of: readInt(m['of']),
        label: readText(m['label']),
        why: readText(m['why']),
        close: readText(m['close']),
        until: readDay(m['until']),
      );

  /// `call` `whatsapp` `site_visit` `office_meeting` `quote`; null when it closes.
  final String? type;
  final DateTime? at;
  final String? ownerId;
  final String? ownerName;
  final String? cadence;
  final int? step;
  final int? of;

  /// "Follow-up 2 of 4 after the quote".
  final String? label;

  /// "No answer: next try in 1 hour, in office hours".
  final String? why;

  /// `nurture` when the plan runs out.
  final String? close;
  final DateTime? until;

  bool get closes => close != null;
}

/// The site survey's facts the lead page shows (surveys).
class SurveyFacts {
  const SurveyFacts({
    required this.id,
    required this.doneAt,
    required this.photoCount,
    required this.eligibility,
    this.result,
    this.recommendedKw,
    this.panelCount,
    this.shadowFreeSqft,
    this.floors,
    this.structure,
    this.doneBy,
    this.sanctionedKw,
    this.photos = const {},
    this.bookingId,
    this.keen,
    this.notes,
    this.noPhotosReason,
  });

  factory SurveyFacts.fromMap(Map<String, dynamic> m) {
    final photos = <String, List<String>>{};
    readMap(m['photos']).forEach((k, v) {
      final paths = readPaths(v);
      if (paths.isNotEmpty) photos[k] = paths;
    });
    var count = 0;
    for (final v in photos.values) {
      count += v.length;
    }
    final eligibility = <String, bool>{};
    readMap(m['eligibility']).forEach((k, v) {
      if (v is bool) eligibility[k] = v;
    });
    return SurveyFacts(
      id: m['id'] as String,
      doneAt: readMoment(m['done_at']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      photoCount: count,
      eligibility: eligibility,
      result: readText(m['result']),
      recommendedKw: readNum(m['recommended_kw']),
      panelCount: readInt(m['panel_count']),
      shadowFreeSqft: readNum(m['shadow_free_sqft']),
      floors: readInt(m['floors']),
      structure: readText(m['structure']),
      doneBy: readText(m['done_by']),
      sanctionedKw: readNum(m['sanctioned_kw']),
      photos: photos,
      bookingId: readText(m['booking_id']),
      keen: readText(m['keen']),
      notes: readText(m['notes']),
      noPhotosReason: readText(m['no_photos_reason']),
    );
  }

  /// Build 16 (solution, section 15): why the customer did not allow photos at this meeting (`price_first`,
  /// `roof_locked`, `another_day`, `other`); null when the photos were taken.
  final String? noPhotosReason;

  final String id;
  final DateTime doneAt;
  final int photoCount;

  /// The survey photos in lead-files (`<lead id>/survey/`), by group: `house_front` `roof_corners`
  /// `shade_objects` `meter_bill` `board_inverter` `earthing_cable`.
  final Map<String, List<String>> photos;
  final String? bookingId;

  /// `hot`, `warm`, `cold`.
  final String? keen;
  final String? notes;

  /// Every photo path, group by group.
  List<String> get photoPaths => [for (final v in photos.values) ...v];

  /// `names_match` `own_name` `no_dues` `load_ok` `phase_ok` `domestic` `no_earlier_subsidy` and the rest.
  final Map<String, bool> eligibility;

  /// `feasible`, `feasible_with_fixes`, `not_feasible`.
  final String? result;
  final double? recommendedKw;
  final int? panelCount;
  final double? shadowFreeSqft;
  final int? floors;
  final String? structure;
  final String? doneBy;
  final double? sanctionedKw;
}

/// Someone in the team, with the role keys and rights the Leads screens look at.
class StaffMember {
  const StaffMember({required this.id, required this.name, required this.active, required this.roleKeys, required this.rights});

  factory StaffMember.fromMap(Map<String, dynamic> m) {
    final keys = <String>{};
    final rights = <String>{};
    final links = m['staff_roles'];
    if (links is List) {
      for (final link in links) {
        final role = link is Map ? link['roles'] : null;
        if (role is! Map) continue;
        if (role['key'] is String) keys.add(role['key'] as String);
        final r = role['rights'];
        if (r is List) {
          for (final x in r) {
            if (x is String) rights.add(x);
          }
        }
      }
    }
    return StaffMember(id: m['id'] as String, name: readText(m['name']) ?? '', active: m['active'] != false, roleKeys: keys, rights: rights);
  }

  final String id;
  final String name;
  final bool active;
  final Set<String> roleKeys;
  final Set<String> rights;

  bool get isExecutive => rights.contains('leads.assigned');
  bool get isTelecaller => rights.contains('leads.new') || rights.contains('leads.sales_team');

  /// The inventory manager (Pankaj): his steps include the DISCOM corrections.
  bool get isInventory => roleKeys.contains('inventory');
  bool get isInstaller => rights.contains('site_checks.do');
  bool get worksLeads => rights.any(LeadRights.work.contains);
}

/// The rights that decide what the Leads screens offer; the database checks them again on every action.
class LeadRights {
  const LeadRights(this.rights);

  final Set<String> rights;

  static const work = {'leads.all', 'leads.assign', 'leads.assigned', 'leads.new', 'leads.sales_team'};

  bool get canWork => rights.any(work.contains);
  bool get canAssign => rights.contains('leads.assign');
  bool get seesAll => rights.contains('leads.all');
  bool get followsTeam =>
      rights.contains('leads.watch') || rights.contains('tasks.watch') || rights.contains('team.follow') || rights.contains('leads.sales_team') || seesAll;
  bool get onlySiteChecks => !canWork && rights.contains('site_checks.do');

  /// Every new and unassigned lead comes to this person first (Anjali).
  bool get takesNewLeads => rights.contains('leads.new') || rights.contains('leads.sales_team');

  /// Reads the sales team's leads, read only (watch mode).
  bool get watchesLeads => rights.contains('leads.watch') || rights.contains('leads.sales_team');

  /// May open a Lost, Disqualified or Nurture lead again (lead_reopen).
  bool get canReopen => rights.contains('leads.new') || canAssign || seesAll;

  /// View everything (read only): sees every lead and changes nothing (docs/build-15.md, section 2).
  bool get viewsAll => rights.contains('view.all');
}

/// Everyone in the team, by id, for names and pickers.
class StaffDirectory {
  StaffDirectory(List<StaffMember> people)
      : people = List.unmodifiable(people),
        _byId = {for (final p in people) p.id: p};

  final List<StaffMember> people;
  final Map<String, StaffMember> _byId;

  StaffMember? byId(String? id) => id == null ? null : _byId[id];

  /// The name, or a plain word when nobody is set.
  String nameOf(String? id, {String nobody = 'Nobody yet'}) => byId(id)?.name ?? nobody;

  List<StaffMember> get active => [for (final p in people) if (p.active) p];
  List<StaffMember> get executives => [for (final p in active) if (p.isExecutive) p];
  List<StaffMember> get installers => [for (final p in active) if (p.isInstaller) p];
  List<StaffMember> get leadWorkers => [for (final p in active) if (p.worksLeads) p];

  /// Saurav by default: the first installation lead by name, else the first installer.
  StaffMember? get defaultInstaller =>
      firstOr(installers, (p) => p.roleKeys.contains('installation_lead')) ?? (installers.isEmpty ? null : installers.first);
}

/// The CRM numbers the screens show (Settings key crm); the database uses the same ones.
class CrmSettings {
  const CrmSettings({
    this.slots = const {'morning': ['10:00', '13:00'], 'afternoon': ['13:00', '16:00'], 'evening': ['16:00', '19:00']},
    this.visitsPerSlot = 2,
    this.quoteDueTime = '19:00',
    this.followUpTime = '11:00',
    this.whatsapp = const {},
    this.quoteValidDays = 15,
    this.minTalkSeconds = 20,
    this.loanMaxAge = 55,
    this.closeReasons = defaultCloseReasons,
    this.hasCloseReasons = false,
    this.visitWaitMinutes = 15,
    this.companyName = 'ST Green Energy',
    this.cashPlan = const [35, 50, 15],
    this.officeLat,
    this.officeLng,
    this.farKm = 60,
    this.followUpRulesOn = true,
    this.collectBookingDays = 3,
  });

  /// Settings rows by key (`crm`, `company`, `operations`, `attendance`), as the settings table holds them.
  factory CrmSettings.fromSettings(Map<String, Map<String, dynamic>> rows) {
    final crm = rows['crm'] ?? const <String, dynamic>{};
    final base = CrmSettings.fromMap(crm);
    final calls = readMap(crm['calls']);
    final templates = <String, String>{};
    readMap(crm['whatsapp']).forEach((k, v) {
      if (v is String && v.trim().isNotEmpty) templates[k] = v;
    });
    final company = readText(readMap(rows['company'])['name']);
    final plan = readMap(rows['operations'])['cash_plan'];
    final office = readMap(readMap(rows['attendance'])['office']);
    return CrmSettings(
      slots: base.slots,
      visitsPerSlot: base.visitsPerSlot,
      quoteDueTime: base.quoteDueTime,
      followUpTime: base.followUpTime,
      whatsapp: templates,
      quoteValidDays: readInt(crm['quote_valid_days']) ?? 15,
      minTalkSeconds: readInt(calls['min_talk_seconds']) ?? 20,
      loanMaxAge: readInt(readMap(crm['loan_precheck'])['max_age']) ?? 55,
      farKm: readInt(readMap(crm['location'])['far_km']) ?? 60,
      closeReasons: crm['close_reasons'] is Map ? CloseReason.listFrom(readMap(crm['close_reasons'])) : defaultCloseReasons,
      hasCloseReasons: crm['close_reasons'] is Map,
      visitWaitMinutes: readInt(readMap(crm['visit'])['wait_minutes']) ?? 15,
      companyName: (company == null || company.trim().isEmpty) ? 'ST Green Energy' : company.trim(),
      cashPlan: plan is List ? [for (final p in plan) readInt(p) ?? 0] : const [35, 50, 15],
      officeLat: readNum(office['lat']),
      officeLng: readNum(office['lng']),
      followUpRulesOn: readMap(crm['follow_ups'])['on'] != false,
      collectBookingDays: readInt(readMap(crm['follow_ups'])['collect_booking_days']) ?? 3,
    );
  }

  factory CrmSettings.fromMap(Map<String, dynamic> m) {
    final slots = <String, List<String>>{};
    final s = m['slots'];
    if (s is Map) {
      for (final e in s.entries) {
        final v = readTexts(e.value);
        if (v.length == 2) slots[e.key.toString()] = v;
      }
    }
    const fallback = CrmSettings();
    return CrmSettings(
      slots: slots.length == 3 ? slots : fallback.slots,
      visitsPerSlot: readInt(m['visits_per_slot']) ?? 2,
      quoteDueTime: readText(m['quote_due_time']) ?? '19:00',
      followUpTime: readText(m['follow_up_time']) ?? '11:00',
    );
  }

  final Map<String, List<String>> slots;
  final int visitsPerSlot;
  final String quoteDueTime;
  final String followUpTime;

  /// The saved WhatsApp messages (Settings, crm.whatsapp): `intro` `bill_ask` `documents_list`
  /// `visit_confirm` `quote_follow_up` `nurture` `referral_ask`, with {name} and the other keys.
  final Map<String, String> whatsapp;
  final int quoteValidDays;

  /// A connected call shorter than this is a try (Settings, crm.calls.min_talk_seconds).
  final int minTalkSeconds;

  /// Build 16 (D2): the loan pre-check's age limit (Settings, Sales, crm.loan_precheck.max_age).
  final int loanMaxAge;

  /// Build 18 (solution, section 21): the follow-up rules are on (crm.follow_ups.on), and Collect the
  /// booking is due within this many days.
  final bool followUpRulesOn;
  final int collectBookingDays;

  /// Build 16 (D3): the reasons to close a lead (Settings, Sales, crm.close_reasons), in their order, retired
  /// ones included; [hasCloseReasons] is false on a database from before Build 16 (the old Lost sheet then).
  final List<CloseReason> closeReasons;
  final bool hasCloseReasons;

  /// Build 16 (F1): how long the executive waits when nobody is home (crm.visit.wait_minutes).
  final int visitWaitMinutes;

  /// The company's name in messages (Settings, company).
  final String companyName;

  /// The own-funds payment plan in percent: at booking, before dispatch, after installation.
  final List<int> cashPlan;

  /// The office pin (Settings, attendance.office), for how far a customer is.
  final double? officeLat;
  final double? officeLng;

  /// Build 16 (F3): a location further than this from the office is warned about before it is saved.
  final int farKm;

  /// The follow-up time as hours and minutes ("11:00" is 11 and 0).
  ({int hour, int minute}) get followUp => _clock(followUpTime);

  /// "10 to 1" for the morning slot.
  String slotHours(String slot) {
    final s = slots[slot];
    if (s == null) return '';
    return '${_hour(s[0])} to ${_hour(s[1])}';
  }

  /// The slot's first hour and minute, as private.slot_start.
  ({int hour, int minute}) slotStart(String slot) => _clock(slots[slot]?[0] ?? '10:00');

  static String _hour(String hhmm) {
    final c = _clock(hhmm);
    final h = c.hour % 12 == 0 ? 12 : c.hour % 12;
    return c.minute == 0 ? '$h' : '$h:${c.minute.toString().padLeft(2, '0')}';
  }

  static ({int hour, int minute}) _clock(String hhmm) {
    final parts = hhmm.split(':');
    return (hour: int.tryParse(parts[0]) ?? 10, minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0);
  }
}

/// A document the customer gave before booking (note 36): the bill, and Aadhaar, PAN or the passbook only
/// when the customer offers them. It joins the job when the job is made.
class LeadDocument {
  const LeadDocument({required this.id, required this.kind, this.label, this.filePath, this.status, this.receivedBy, this.receivedAt, this.jobId});

  factory LeadDocument.fromMap(Map<String, dynamic> m) => LeadDocument(
        id: m['id'] as String,
        kind: readText(m['kind']) ?? 'photo',
        label: readText(m['label']),
        filePath: readText(m['file_path']),
        status: readText(m['status']),
        receivedBy: readText(m['received_by']),
        receivedAt: readMoment(m['received_at']),
        jobId: readText(m['job_id']),
      );

  final String id;

  /// `aadhaar_front` `aadhaar_back` `pan` `passbook` `bill` and the other document kinds.
  final String kind;
  final String? label;
  final String? filePath;
  final String? status;
  final String? receivedBy;
  final DateTime? receivedAt;

  /// Set once the document has joined the job.
  final String? jobId;
}

/// What a customer may know of the job a won lead became, for the status card (lead_job_status): the
/// stage, what is happening now, who has it and their phone, and the next expected date.
class LeadJobStatus {
  const LeadJobStatus({required this.jobId, required this.jobNo, this.stage, this.stageName, this.nowText, this.ownerId, this.ownerName, this.ownerPhone, this.nextOn});

  factory LeadJobStatus.fromMap(Map<String, dynamic> m) => LeadJobStatus(
        jobId: readText(m['job_id']) ?? '',
        jobNo: readText(m['job_no']) ?? '',
        stage: readText(m['stage']),
        stageName: readText(m['stage_name']),
        nowText: readText(m['now_text']),
        ownerId: readText(m['owner_id']),
        ownerName: readText(m['owner_name']),
        ownerPhone: readText(m['owner_phone']),
        nextOn: readDay(m['next_on']),
      );

  final String jobId;
  final String jobNo;
  final String? stage;

  /// "Net meter".
  final String? stageName;

  /// "Waiting for the Torrent inspection".
  final String? nowText;
  final String? ownerId;
  final String? ownerName;
  final String? ownerPhone;

  /// When the next thing is expected (a plain day).
  final DateTime? nextOn;
}

/// Everything the lead page shows, read in one go.
class LeadPage {
  const LeadPage({
    required this.lead,
    required this.tasks,
    required this.visits,
    required this.checks,
    required this.lines,
    required this.quotes,
    required this.timeline,
    required this.help,
    required this.helperIds,
    required this.jobs,
    this.surveys = const [],
    this.documents = const [],
    this.feedback = const [],
  });

  final LeadRow lead;
  final List<LeadTask> tasks;

  /// Build 20 (section 25): the feedback calls after the visits, newest first.
  final List<VisitFeedback> feedback;

  /// The concern a feedback call raised that no Connected talk has answered yet.
  VisitFeedback? get openConcern => firstOr(feedback, (f) => f.result == 'concern' && f.concernClosedAt == null);
  final List<VisitBooking> visits;
  final List<SiteCheck> checks;
  final List<RequirementLine> lines;
  final List<QuoteRow> quotes;
  final List<TimelineLine> timeline;
  final List<HelpRequest> help;
  final List<String> helperIds;
  final List<JobLink> jobs;

  /// The site surveys, newest first.
  final List<SurveyFacts> surveys;

  /// The documents the customer gave before booking (note 36), newest first.
  final List<LeadDocument> documents;

  /// The technical check that is still open, the earliest first (note 26).
  SiteCheck? get openCheck {
    final open = [for (final c in checks) if (c.isOpen) c]..sort((a, b) => a.checkAt.compareTo(b.checkAt));
    return open.isEmpty ? null : open.first;
  }

  VisitBooking? get openVisit => firstOr(visits, (v) => v.isOpen || v.status == 'met');
  HelpRequest? get openHelp => firstOr(help, (h) => h.isOpen);
  List<RequirementLine> get activeLines => [for (final l in lines) if (l.active) l];
  List<TimelineLine> get calls => [for (final t in timeline) if (t.kind == 'call') t];

  /// The newest survey, if there was one.
  SurveyFacts? get survey => surveys.isEmpty ? null : surveys.first;

  /// The next action: the lead's earliest open task (lead_list.next_task_id when the view gives it).
  LeadTask? get nextTask {
    final id = lead.nextTaskId;
    if (id != null) {
      final t = firstOr(tasks, (t) => t.id == id);
      if (t != null) return t;
    }
    // a feedback call after a visit is the office's, never the lead's next action (Build 20, section 25)
    final own = [for (final t in tasks) if (t.kind != 'visit_feedback') t];
    if (own.isEmpty) return null;
    return (own..sort((a, b) => a.dueAt.compareTo(b.dueAt))).first;
  }

  /// The quote the customer is deciding on: the newest sent (or booked) one.
  QuoteRow? get latestQuote => firstOr(quotes, (q) => q.status == 'sent' || q.status == 'booked');
}

/// Build 16 (D2): Arka's loan pre-check result: `fine` (Loan looks fine), `note` (Loan possible, with a
/// note), `no` (Loan will not work), with the notes in words.
class LoanPrecheck {
  const LoanPrecheck({required this.verdict, this.notes = const []});

  factory LoanPrecheck.fromMap(Map<String, dynamic> m) => LoanPrecheck(verdict: readText(m['verdict']) ?? 'note', notes: readTexts(m['notes']));

  final String verdict;
  final List<String> notes;
}

/// What lead_first_call answers: the pre-check now, the musts still open, and the call's line once it ended.
class FirstCallSaved {
  const FirstCallSaved({this.precheck, this.missing = const [], this.ended = false});

  factory FirstCallSaved.fromMap(Map<String, dynamic> m) => FirstCallSaved(
        precheck: m['precheck'] is Map ? LoanPrecheck.fromMap(Map<String, dynamic>.from(m['precheck'] as Map)) : null,
        missing: readTexts(m['missing']),
        ended: m['line'] is Map,
      );

  final LoanPrecheck? precheck;
  final List<String> missing;
  final bool ended;
}

/// Build 16 (D3, solution section 13): one reason to close a lead, as Settings keeps it: its group, words,
/// how it closes (`lost`, `nurture`, `disqualified`, or `pick` for Other), the facts it asks, its order and
/// whether it is retired (kept on old leads, no longer offered).
class CloseReason {
  const CloseReason(this.key, this.group, this.label, this.closes, {this.asks = const [], this.order = 0, this.retired = false});

  factory CloseReason.fromMap(String key, Map<String, dynamic> m) => CloseReason(
        key,
        readText(m['group']) ?? 'other',
        readText(m['label']) ?? key,
        readText(m['closes']) ?? 'lost',
        asks: readTexts(m['asks']),
        order: readInt(m['order']) ?? 0,
        retired: m['retired'] == true,
      );

  /// The map Settings keeps, as a list in its order.
  static List<CloseReason> listFrom(Map<String, dynamic> m) => [
        for (final e in m.entries)
          if (e.value is Map) CloseReason.fromMap(e.key, Map<String, dynamic>.from(e.value as Map)),
      ]..sort((a, b) => a.order != b.order ? a.order.compareTo(b.order) : a.key.compareTo(b.key));

  final String key;
  final String group;
  final String label;
  final String closes;
  final List<String> asks;
  final int order;
  final bool retired;
}

/// The reasons the Build 16 migration starts with (20261125130000_build16_close_reasons.sql), for a sheet
/// drawn before the settings load.
const List<CloseReason> defaultCloseReasons = [
  CloseReason('price_over_budget', 'price', 'The price is above their budget', 'lost', asks: ['budget'], order: 10),
  CloseReason('lower_price_elsewhere', 'price', 'Got a lower price from another installer', 'lost', asks: ['installer', 'price'], order: 20),
  CloseReason('bought_elsewhere', 'competitor', 'Bought from another installer', 'lost', asks: ['installer', 'price', 'why_bought'], order: 30),
  CloseReason('postponed', 'timing', 'The plan is postponed', 'nurture', asks: ['until'], order: 40),
  CloseReason('construction_first', 'timing', 'House construction or repair comes first', 'nurture', asks: ['until'], order: 50),
  CloseReason('not_interested', 'interest', 'Not interested any more', 'lost', order: 60),
  CloseReason('only_asking', 'interest', 'Was only asking', 'lost', order: 70),
  CloseReason('loan_not_approved', 'finance', 'The bank did not approve the loan', 'lost', asks: ['bank'], order: 80),
  CloseReason('loan_papers_missing', 'finance', 'Papers missing for a loan', 'lost', asks: ['paper'], order: 90),
  CloseReason('money_not_now', 'finance', 'Cannot arrange the money now', 'nurture', asks: ['until'], order: 100),
  CloseReason('rented_house', 'eligibility', 'Rented house, or no right to the roof', 'disqualified', order: 110),
  CloseReason('connection_problem', 'eligibility', 'A connection problem that cannot be fixed', 'disqualified', asks: ['which'], order: 120),
  CloseReason('bill_too_low', 'eligibility', 'The bill is too low to gain from solar', 'disqualified', order: 130),
  CloseReason('roof_not_feasible', 'site', 'The roof is not feasible', 'disqualified', order: 140),
  CloseReason('outside_area', 'site', 'Outside our service area', 'disqualified', order: 150),
  CloseReason('not_reachable', 'contact', 'Not reachable after every try', 'lost', order: 160),
  CloseReason('wrong_number', 'contact', 'Wrong number, a duplicate or a fake enquiry', 'disqualified', order: 170),
  CloseReason('we_were_late', 'our_side', 'We were late, or we missed the visit', 'lost', order: 180),
  CloseReason('not_offered', 'our_side', 'We do not offer what they want', 'lost', asks: ['what'], order: 190),
  CloseReason('other', 'other', 'Other', 'pick', asks: ['words'], order: 200),
];

/// Build 16 (Step 2 C, solution section 7): a quote request on the quote desk. [state]: asked, making
/// (Being made), ready (made, the asker sends it), sent, cancelled.
class QuoteRequest {
  const QuoteRequest({
    required this.id,
    required this.leadId,
    required this.askedBy,
    required this.askedAt,
    required this.dueAt,
    required this.state,
    this.bookingId,
    this.makerId,
    this.assignedBy,
    this.urgent = false,
    this.budget,
    this.sendBy = 'asker',
    this.note,
    this.quoteId,
    this.taskId,
    this.doneAt,
    this.cancelReason,
    this.leadName,
    this.leadArea,
    this.sizeKw,
    this.systemType,
    this.payWay,
    this.lineId,
    this.dueHours,
  });

  factory QuoteRequest.fromMap(Map<String, dynamic> m) {
    final lead = readMap(m['leads']);
    return QuoteRequest(
      id: m['id'] as String,
      leadId: m['lead_id'] as String,
      askedBy: m['asked_by'] as String,
      askedAt: readMoment(m['asked_at']) ?? DateTime.now().toUtc(),
      dueAt: readMoment(m['due_at']) ?? DateTime.now().toUtc(),
      state: readText(m['state']) ?? 'asked',
      bookingId: readText(m['booking_id']),
      makerId: readText(m['maker_id']),
      assignedBy: readText(m['assigned_by']),
      urgent: m['urgent'] == true,
      budget: readNum(m['budget']),
      sendBy: readText(m['send_by']) ?? 'asker',
      note: readText(m['note']),
      quoteId: readText(m['quote_id']),
      taskId: readText(m['task_id']),
      doneAt: readMoment(m['done_at']),
      cancelReason: readText(m['cancel_reason']),
      leadName: readText(lead['name']),
      leadArea: readText(lead['area']),
      sizeKw: readNum(lead['size_wanted_kw']),
      systemType: readText(lead['system_type']),
      payWay: readText(lead['pay_way']),
      lineId: readText(m['line_id']),
      dueHours: readInt(m['due_hours']),
    );
  }

  final String id;
  final String leadId;
  final String askedBy;
  final DateTime askedAt;
  final DateTime dueAt;
  final String state;
  final String? bookingId;
  final String? makerId;
  final String? assignedBy;
  final bool urgent;
  final double? budget;
  final String sendBy;
  final String? note;
  final String? quoteId;
  final String? taskId;
  final DateTime? doneAt;
  final String? cancelReason;
  final String? leadName;
  final String? leadArea;
  final double? sizeKw;
  final String? systemType;
  final String? payWay;

  /// Build 17: the option the office is to quote, and the hours it was given (24, or 6 and 2 when urgent).
  final String? lineId;
  final int? dueHours;

  /// Still with its maker: asked or being made.
  bool get isOpen => state == 'asked' || state == 'making';

  bool isLate(DateTime now) => isOpen && dueAt.isBefore(now);
}

/// Whether [query] is this lead's code (Build 20, note 151): "AG1042", "ag 1042" or the number alone, "1042".
bool leadCodeMatches(String? code, String query) {
  if (code == null || code.isEmpty) return false;
  final t = query.replaceAll(RegExp(r'[\s-]'), '').toLowerCase();
  if (t.isEmpty) return false;
  if (code.toLowerCase() == t) return true;
  return RegExp(r'^\d+$').hasMatch(t) && code.replaceAll(RegExp(r'\D'), '') == t;
}

/// A feedback call after a visit (Build 20, section 25; table visit_feedback).
class VisitFeedback {
  const VisitFeedback({
    required this.id,
    required this.leadId,
    required this.callerId,
    required this.madeAt,
    required this.dueAt,
    this.bookingId,
    this.executiveId,
    this.taskId,
    this.tries = 0,
    this.result,
    this.concern,
    this.note,
    this.doneAt,
    this.concernClosedAt,
    this.decision,
  });

  factory VisitFeedback.fromMap(Map<String, dynamic> m) => VisitFeedback(
        id: m['id'] as String,
        leadId: readText(m['lead_id']) ?? '',
        callerId: readText(m['caller_id']) ?? '',
        madeAt: readMoment(m['made_at']) ?? DateTime.now().toUtc(),
        dueAt: readMoment(m['due_at']) ?? DateTime.now().toUtc(),
        bookingId: readText(m['booking_id']),
        executiveId: readText(m['executive_id']),
        taskId: readText(m['task_id']),
        tries: readInt(m['tries']) ?? 0,
        result: readText(m['result']),
        concern: readText(m['concern']),
        note: readText(m['note']),
        doneAt: readMoment(m['done_at']),
        concernClosedAt: readMoment(m['concern_closed_at']),
        decision: readText(m['decision']),
      );

  final String id;
  final String leadId;
  final String callerId;
  final DateTime madeAt;
  final DateTime dueAt;
  final String? bookingId;
  final String? executiveId;
  final String? taskId;
  final int tries;

  /// went_well, concern, did_not_happen, not_reached, booked, closed; null while open.
  final String? result;

  /// price, trust, money, family, technical, other.
  final String? concern;
  final String? note;
  final DateTime? doneAt;
  final DateTime? concernClosedAt;

  /// The CEO's decision on a visit the customer says did not happen: happened or not_happened.
  final String? decision;

  bool get isOpen => result == null;
  bool get disputed => result == 'did_not_happen' && decision == null;
}
