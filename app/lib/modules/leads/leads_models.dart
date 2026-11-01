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

  bool get isOpen => status == 'open';
  bool get isClosed => status == 'lost' || status == 'not_a_fit' || status == 'won';
  bool get isHot => temperature == 'hot';
  String? get mainPhone => phones.isEmpty ? null : phones.first;
  int get stagePosition => LeadRowStages.position(stage);

  /// What the search box matches: the name, the area, the address and every phone number.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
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
      );

  final String id;
  final String kind;
  final String title;
  final DateTime dueAt;
  final String status;
  final String? filterGroup;
  final String? reason;
  final String? leadId;
  final String? refTable;
  final String? refId;
  final String? ownerId;
  final String? createdBy;

  /// The tasks a call closes through the outcome sheet (lead_log_call with p_task).
  static const callKinds = ['first_call', 'understand_call', 'follow_up', 'call_back', 'call_before_visit'];

  bool get isCall => callKinds.contains(kind);

  /// Closed by task_done with an outcome; the others close through their own action.
  bool get closesByHand =>
      ['quote', 'document', 'fix', 'other', 'stock_return', 'refund', 'cancel_paperwork'].contains(kind) ||
      (kind == 'visit' && refId == null);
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

  /// "R-041" or "Quote 2".
  String get label => quoteNo ?? 'Quote $version';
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
  const JobLink({required this.id, required this.jobNo, this.stage, this.state});

  factory JobLink.fromMap(Map<String, dynamic> m) => JobLink(
        id: m['id'] as String,
        jobNo: readText(m['job_no']) ?? '',
        stage: readText(m['stage']),
        state: readText(m['state']),
      );

  final String id;
  final String jobNo;
  final String? stage;
  final String? state;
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
  bool get isTelecaller => rights.contains('leads.sales_team');
  bool get isInstaller => rights.contains('site_checks.do');
  bool get worksLeads => rights.any(LeadRights.work.contains);
}

/// The rights that decide what the Leads screens offer; the database checks them again on every action.
class LeadRights {
  const LeadRights(this.rights);

  final Set<String> rights;

  static const work = {'leads.all', 'leads.assign', 'leads.assigned', 'leads.sales_team'};

  bool get canWork => rights.any(work.contains);
  bool get canAssign => rights.contains('leads.assign');
  bool get seesAll => rights.contains('leads.all');
  bool get followsTeam => rights.contains('team.follow') || rights.contains('leads.sales_team') || seesAll;
  bool get onlySiteChecks => !canWork && rights.contains('site_checks.do');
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
  });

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
  });

  final LeadRow lead;
  final List<LeadTask> tasks;
  final List<VisitBooking> visits;
  final List<SiteCheck> checks;
  final List<RequirementLine> lines;
  final List<QuoteRow> quotes;
  final List<TimelineLine> timeline;
  final List<HelpRequest> help;
  final List<String> helperIds;
  final List<JobLink> jobs;

  VisitBooking? get openVisit => firstOr(visits, (v) => v.isOpen || v.status == 'met');
  HelpRequest? get openHelp => firstOr(help, (h) => h.isOpen);
  List<RequirementLine> get activeLines => [for (final l in lines) if (l.active) l];
  List<TimelineLine> get calls => [for (final t in timeline) if (t.kind == 'call') t];
}
