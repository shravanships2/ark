import 'package:intl/intl.dart';

import '../../core/ui/icons.dart' show stageNames;

// Customers (sprint 3a, docs/build-15.md 4.1 and 5.3): one customer per won lead, read from the view
// `customer_list` (security invoker: row security decides who sees which). The customer's id in the app is the
// won lead's id. The customer page adds the lead's own details, the jobs, the documents, the money, the
// service tickets and the referrals, each read under its own table's row security.

/// The job stages in order (jobs.stage), Booking to Service.
const List<String> jobStageKeys = ['booking', 'registration', 'discom_approval', 'payment', 'installation', 'net_meter', 'solar_on', 'subsidy', 'service'];

/// 1 to 9 for a stage key; 0 when there is none.
int stageNumber(String? key) => key == null ? 0 : jobStageKeys.indexOf(key) + 1;

/// The stage in words: the database's name when it gives one, else the design's ("Net meter").
String stageWords(String? key, {String? name}) {
  if (name != null && name.trim().isNotEmpty) return name.trim();
  final n = stageNumber(key);
  return n > 0 ? stageNames[n - 1] : 'No job yet';
}

/// How the customer pays, in words.
String payWayWords(String? v) => switch (v) {
      'own_funds' => 'Own funds',
      'bank_loan' => 'Bank loan',
      'not_decided' => 'Not decided',
      _ => 'Not asked',
    };

/// The DISCOM as a short word on a line: "Torrent", "DVVNL".
String discomShort(String? v) => switch (v) {
      'Torrent Power' => 'Torrent',
      null => '',
      _ => v,
    };

/// The DISCOMs a customer can be with, as `customers.discom` and `leads.discom` hold them.
const List<String> discoms = ['Torrent Power', 'DVVNL'];

/// The ways to pay the filter offers.
const List<String> payWays = ['own_funds', 'bank_loan'];

/// "STG-2026-045" from "STG_2026_045", as the jobs show their numbers.
String jobNoText(String? jobNo) => (jobNo ?? '').replaceAll('_', '-');

final NumberFormat _whole = NumberFormat('#,##,##0', 'en_IN');

/// Rupees with Indian grouping: "₹1,20,000"; paise are rounded away (these are totals).
String rupees(num? v) => v == null ? '' : '₹${_whole.format(v.round())}';

double _num(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) ?? 0 : 0);
int _int(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? 0 : 0);
String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;
double? _numOrNull(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);

/// "4 kW", "3.5 kW".
String kwWords(num? kw) {
  if (kw == null) return '';
  final v = kw.toDouble();
  final shown = v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return '$shown kW';
}

/// One row of `customer_list`.
class CustomerRow {
  const CustomerRow({
    required this.leadId,
    required this.name,
    this.phone,
    this.area,
    this.address,
    this.discom,
    this.consumerNo,
    this.payWay = 'not_asked',
    this.jobId,
    this.jobNo,
    this.stage,
    this.stageName,
    this.state,
    this.jobs = 0,
    this.moneyDue = 0,
    this.wonAt,
    this.lastActivityAt,
    this.referredLeads = 0,
    this.openTickets = 0,
  });

  factory CustomerRow.fromMap(Map<String, dynamic> m) => CustomerRow(
        leadId: m['lead_id'] as String,
        name: _text(m['name']) ?? 'Customer',
        phone: _text(m['phone']),
        area: _text(m['area']),
        address: _text(m['address']),
        discom: _text(m['discom']),
        consumerNo: _text(m['consumer_no']),
        payWay: _text(m['pay_way']) ?? 'not_asked',
        jobId: _text(m['job_id']),
        jobNo: _text(m['job_no']),
        stage: _text(m['stage']),
        stageName: _text(m['stage_name']),
        state: _text(m['state']),
        jobs: _int(m['jobs']),
        moneyDue: _num(m['money_due']),
        wonAt: _time(m['won_at']),
        lastActivityAt: _time(m['last_activity_at']),
        referredLeads: _int(m['referred_leads']),
        openTickets: _int(m['open_tickets']),
      );

  /// The won lead's id: the customer's id in the app.
  final String leadId;
  final String name;
  final String? phone;
  final String? area;
  final String? address;
  final String? discom;
  final String? consumerNo;
  final String payWay;

  /// The latest job.
  final String? jobId;
  final String? jobNo;
  final String? stage;
  final String? stageName;

  /// The latest job's state: `active`, `cancel_asked`, `cancelled`.
  final String? state;
  final int jobs;
  final double moneyDue;
  final DateTime? wonAt;
  final DateTime? lastActivityAt;
  final int referredLeads;
  final int openTickets;

  bool get cancelled => state == 'cancelled';

  /// The line under the name: "STG-2026-045 · Net meter · Torrent · loan".
  String get line => [
        if (jobNo != null) jobNoText(jobNo),
        if (jobNo != null) cancelled ? 'Cancelled' : stageWords(stage, name: stageName),
        if (jobNo == null) 'Won',
        if (discom != null) discomShort(discom),
        if (payWay == 'bank_loan') 'loan',
        if (area != null) area!,
      ].join(' · ');
}

/// What the Customers list shows: the words typed and the three filters (null: all).
class CustomerFilter {
  const CustomerFilter({this.query = '', this.stage, this.discom, this.payWay});

  final String query;
  final String? stage;
  final String? discom;
  final String? payWay;

  bool get isEmpty => query.trim().isEmpty && stage == null && discom == null && payWay == null;

  CustomerFilter copyWith({String? query, String? stage, String? discom, String? payWay, bool clearStage = false, bool clearDiscom = false, bool clearPayWay = false}) =>
      CustomerFilter(
        query: query ?? this.query,
        stage: clearStage ? null : (stage ?? this.stage),
        discom: clearDiscom ? null : (discom ?? this.discom),
        payWay: clearPayWay ? null : (payWay ?? this.payWay),
      );
}

String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

/// Whether [c] answers [f]: every filter, and the words typed in the name, area, address, job number or
/// consumer number, or the digits in the phone, the consumer number or the job number.
bool customerMatches(CustomerRow c, CustomerFilter f) {
  if (f.stage != null && c.stage != f.stage) return false;
  if (f.discom != null && c.discom != f.discom) return false;
  if (f.payWay != null && c.payWay != f.payWay) return false;
  final q = f.query.trim().toLowerCase();
  if (q.isEmpty) return true;
  final words = [c.name, c.area, c.address, jobNoText(c.jobNo), c.jobNo, c.consumerNo].whereType<String>().join(' ').toLowerCase();
  if (words.contains(q)) return true;
  final digits = _digits(q);
  if (digits.length >= 3 && digits.length == q.replaceAll(RegExp(r'[\s+-]'), '').length) {
    for (final s in [c.phone, c.consumerNo, c.jobNo]) {
      if (s != null && _digits(s).contains(digits)) return true;
    }
  }
  return false;
}

/// The customers that answer [f], the most recently active first.
List<CustomerRow> filterCustomers(List<CustomerRow> all, CustomerFilter f) {
  final out = [for (final c in all) if (customerMatches(c, f)) c];
  out.sort((a, b) {
    final x = a.lastActivityAt ?? a.wonAt ?? DateTime.utc(1970);
    final y = b.lastActivityAt ?? b.wonAt ?? DateTime.utc(1970);
    return y.compareTo(x);
  });
  return out;
}

/// The list's numbers: how many, with money due, with an open service ticket.
({int count, int due, double dueTotal, int tickets}) customerNumbers(List<CustomerRow> list) => (
      count: list.length,
      due: list.where((c) => c.moneyDue > 0).length,
      dueTotal: list.fold<double>(0, (s, c) => s + (c.moneyDue > 0 ? c.moneyDue : 0)),
      tickets: list.where((c) => c.openTickets > 0).length,
    );

/// One job of the customer (`job_list`).
class CustomerJob {
  const CustomerJob({
    required this.id,
    required this.jobNo,
    this.customerId,
    this.stage,
    this.stageLabel,
    this.state = 'active',
    this.systemKw,
    this.installedKw,
    this.payWay,
    this.discom,
    this.bookedAt,
    this.stageSince,
    this.nextStepTitle,
  });

  factory CustomerJob.fromMap(Map<String, dynamic> m) => CustomerJob(
        id: m['id'] as String,
        jobNo: _text(m['job_no']) ?? '',
        customerId: _text(m['customer_id']),
        stage: _text(m['stage']),
        stageLabel: _text(m['stage_label']),
        state: _text(m['state']) ?? 'active',
        systemKw: _numOrNull(m['system_kw']),
        installedKw: _numOrNull(m['installed_kw']),
        payWay: _text(m['pay_way']),
        discom: _text(m['discom']),
        bookedAt: _time(m['booked_at']),
        stageSince: _time(m['stage_since']),
        nextStepTitle: _text(m['next_step_title']),
      );

  final String id;
  final String jobNo;
  final String? customerId;
  final String? stage;
  final String? stageLabel;
  final String state;
  final double? systemKw;
  final double? installedKw;
  final String? payWay;
  final String? discom;
  final DateTime? bookedAt;
  final DateTime? stageSince;
  final String? nextStepTitle;

  bool get cancelled => state == 'cancelled';
  int get stageNo => stageNumber(stage);
  String get stageText => cancelled ? 'Cancelled' : (state == 'cancel_asked' ? 'Cancel asked' : stageWords(stage, name: stageLabel));
}

/// One document of the customer's jobs (`documents`).
class CustomerDocument {
  const CustomerDocument({required this.id, required this.kind, required this.label, this.jobId, this.status = 'missing', this.required = false, this.folder});

  factory CustomerDocument.fromMap(Map<String, dynamic> m) => CustomerDocument(
        id: m['id'] as String,
        jobId: _text(m['job_id']),
        kind: _text(m['kind']) ?? 'photo',
        label: _text(m['label']) ?? (_text(m['kind']) ?? 'Document').replaceAll('_', ' '),
        status: _text(m['status']) ?? 'missing',
        required: m['required'] == true,
        folder: _text(m['folder']),
      );

  final String id;
  final String? jobId;
  final String kind;
  final String label;

  /// `missing`, `received`, `verified`, `rejected`.
  final String status;
  final bool required;
  final String? folder;

  bool get inHand => status == 'received' || status == 'verified';
}

/// A document's status in words.
String documentStatusWords(String status) => switch (status) {
      'verified' => 'Verified',
      'received' => 'Received',
      'rejected' => 'Rejected',
      _ => 'Missing',
    };

/// The money of one job the person sees the money of (`job_money`).
class CustomerMoney {
  const CustomerMoney({required this.jobId, this.planned = 0, this.received = 0, this.dueNow = 0, this.credit = 0, this.refunded = 0, this.bankPlanned = 0, this.bankReceived = 0});

  factory CustomerMoney.fromMap(Map<String, dynamic> m) => CustomerMoney(
        jobId: m['job_id'] as String,
        planned: _num(m['planned']),
        received: _num(m['received']),
        dueNow: _num(m['due_now']),
        credit: _num(m['credit']),
        refunded: _num(m['refunded']),
        bankPlanned: _num(m['bank_planned']),
        bankReceived: _num(m['bank_received']),
      );

  final String jobId;

  /// The customer's dues.
  final double planned;

  /// What the customer's side paid that counts.
  final double received;

  /// The customer's dues that are due and unpaid.
  final double dueNow;
  final double credit;
  final double refunded;
  final double bankPlanned;
  final double bankReceived;
}

/// The money of every job together.
CustomerMoney moneyTotal(List<CustomerMoney> all) => CustomerMoney(
      jobId: '',
      planned: all.fold(0, (s, m) => s + m.planned),
      received: all.fold(0, (s, m) => s + m.received),
      dueNow: all.fold(0, (s, m) => s + m.dueNow),
      credit: all.fold(0, (s, m) => s + m.credit),
      refunded: all.fold(0, (s, m) => s + m.refunded),
      bankPlanned: all.fold(0, (s, m) => s + m.bankPlanned),
      bankReceived: all.fold(0, (s, m) => s + m.bankReceived),
    );

/// One service ticket of the customer's jobs (`service_tickets`).
class CustomerTicket {
  const CustomerTicket({
    required this.id,
    required this.ticketNo,
    required this.kind,
    this.jobId,
    this.category,
    this.description = '',
    this.status = 'open',
    this.openedAt,
    this.dueAt,
    this.closedAt,
    this.ownerId,
    this.resolution,
  });

  factory CustomerTicket.fromMap(Map<String, dynamic> m) => CustomerTicket(
        id: m['id'] as String,
        ticketNo: _int(m['ticket_no']),
        jobId: _text(m['job_id']),
        kind: _text(m['kind']) ?? 'complaint',
        category: _text(m['category']),
        description: _text(m['description']) ?? '',
        status: _text(m['status']) ?? 'open',
        openedAt: _time(m['opened_at']),
        dueAt: _time(m['due_at']),
        closedAt: _time(m['closed_at']),
        ownerId: _text(m['owner_id']),
        resolution: _text(m['resolution']),
      );

  final String id;
  final int ticketNo;
  final String? jobId;
  final String kind;
  final String? category;
  final String description;
  final String status;
  final DateTime? openedAt;
  final DateTime? dueAt;
  final DateTime? closedAt;
  final String? ownerId;
  final String? resolution;

  bool get open => status == 'open';

  /// "Complaint: Low generation", "AMC visit".
  String get title => category == null ? ticketKindWords(kind) : '${ticketKindWords(kind)}: ${ticketCategoryWords(category!)}';
}

/// A ticket's kind in words.
String ticketKindWords(String kind) => switch (kind) {
      'complaint' => 'Complaint',
      'amc_visit' => 'AMC visit',
      'portal_complaint' => 'Portal complaint',
      'inspection_defect' => 'Inspection defect',
      'first_bill_check' => 'First bill check',
      _ => kind.replaceAll('_', ' '),
    };

/// A complaint's category in words.
String ticketCategoryWords(String c) => switch (c) {
      'no_generation' => 'No generation',
      'low_generation' => 'Low generation',
      'inverter_error' => 'Inverter error',
      'bill_not_reduced' => 'Bill not reduced',
      'panel_damage' => 'Panel damage',
      'leakage' => 'Leakage',
      'loose_wire' => 'Loose wire',
      'app_offline' => 'App offline',
      'meter' => 'Meter',
      'structure' => 'Structure',
      _ => 'Other',
    };

/// A lead this customer referred (`leads.referrer_customer_id`), as far as the person may see it.
class CustomerReferral {
  const CustomerReferral({required this.leadId, required this.name, this.area, this.stage = 'new', this.status = 'open', this.createdAt, this.wonAt});

  factory CustomerReferral.fromMap(Map<String, dynamic> m) => CustomerReferral(
        leadId: m['id'] as String,
        name: _text(m['name']) ?? 'Lead',
        area: _text(m['area']),
        stage: _text(m['stage']) ?? 'new',
        status: _text(m['status']) ?? 'open',
        createdAt: _time(m['created_at']),
        wonAt: _time(m['won_at']),
      );

  final String leadId;
  final String name;
  final String? area;
  final String stage;
  final String status;
  final DateTime? createdAt;
  final DateTime? wonAt;

  bool get won => status == 'won';

  /// Where the lead stands, in the glossary's words: "Quote sent", "Won", "Nurture", "Disqualified".
  String get standing => switch (status) {
        'won' => 'Won',
        'later' => 'Nurture',
        'lost' => 'Lost',
        'not_a_fit' => 'Disqualified',
        _ => switch (stage) {
            'contacted' => 'Contacted',
            'survey_booked' => 'Survey booked',
            'survey_done' => 'Survey done',
            'quote_sent' => 'Quote sent',
            'won' => 'Won',
            _ => 'New',
          },
      };
}

/// Everything the customer page shows. Each part is read under its own row security: a part the person may
/// not see is empty, and [moneyShown], [documentsShown] say whether it was readable at all.
class CustomerPage {
  const CustomerPage({
    required this.leadId,
    this.row,
    this.lead,
    this.customer,
    this.jobs = const [],
    this.documents = const [],
    this.money = const [],
    this.tickets = const [],
    this.referrals = const [],
    this.referredCount,
    this.referredWon,
    this.moneyShown = false,
    this.documentsShown = false,
  });

  final String leadId;

  /// The customer_list row.
  final CustomerRow? row;

  /// The won lead itself, when the person may see it.
  final Map<String, dynamic>? lead;

  /// The `customers` row (every staff member reads it).
  final Map<String, dynamic>? customer;
  final List<CustomerJob> jobs;
  final List<CustomerDocument> documents;
  final List<CustomerMoney> money;
  final List<CustomerTicket> tickets;
  final List<CustomerReferral> referrals;

  /// How many leads this customer referred and how many were won (every staff member reads the counts).
  final int? referredCount;
  final int? referredWon;
  final bool moneyShown;
  final bool documentsShown;

  String get name => row?.name ?? _text(lead?['name']) ?? _text(customer?['name']) ?? 'Customer';

  /// Every number to call, the main one first.
  List<String> get phones {
    final out = <String>[];
    void add(Object? v) {
      if (v is String && v.trim().isNotEmpty && !out.contains(v.trim())) out.add(v.trim());
    }

    add(row?.phone);
    for (final source in [lead?['phones'], customer?['phones']]) {
      if (source is List) {
        for (final p in source) {
          add(p);
        }
      }
    }
    return out;
  }

  String? get address => row?.address ?? _text(lead?['address']) ?? _text(customer?['address']);
  String? get area => row?.area ?? _text(lead?['area']) ?? _text(customer?['area']);
  String? get landmark => _text(lead?['landmark']);
  String? get secondName => _text(lead?['second_contact_name']);
  String? get secondPhone => _text(lead?['second_contact_phone']);
  double? get lat => _numOrNull(lead?['lat']) ?? _numOrNull(customer?['lat']);
  double? get lng => _numOrNull(lead?['lng']) ?? _numOrNull(customer?['lng']);
  String? get discom => row?.discom ?? _text(customer?['discom']) ?? _text(lead?['discom']);
  String? get consumerNo => row?.consumerNo ?? _text(customer?['consumer_no']) ?? _text(lead?['consumer_no']);
  String get payWay => row?.payWay ?? _text(lead?['pay_way']) ?? 'not_asked';
  double? get sanctionedKw => _numOrNull(customer?['sanctioned_kw']) ?? _numOrNull(lead?['sanctioned_kw']);
  String? get phase => _text(customer?['phase']) ?? _text(lead?['phase']);
  String? get connectionType => _text(lead?['connection_type']) ?? _text(customer?['category']);
  String? get nameOnBill => _text(lead?['name_on_bill']);
  int? get monthlyUnits => lead?['monthly_units'] is num ? (lead!['monthly_units'] as num).toInt() : null;
  double? get monthlyBill => _numOrNull(lead?['monthly_bill']);
  String? get loanBank => _text(lead?['loan_bank']);

  /// The connection's facts as label and value, only those known.
  List<(String, String)> get connection => [
        if (discom != null) ('DISCOM', discom!),
        if (consumerNo != null) ('Consumer number', consumerNo!),
        if (nameOnBill != null) ('Name on the bill', nameOnBill!),
        if (sanctionedKw != null) ('Sanctioned load', kwWords(sanctionedKw)),
        if (phase != null) ('Phase', phase == 'three' ? 'Three phase' : 'Single phase'),
        if (connectionType != null) ('Connection', connectionType!),
        if (monthlyUnits != null) ('Units a month', '$monthlyUnits'),
        if (monthlyBill != null) ('Bill a month', rupees(monthlyBill)),
        ('Pays by', payWayWords(payWay)),
        if (loanBank != null && payWay == 'bank_loan') ('Bank', loanBank!),
      ];

  CustomerMoney get moneyAll => moneyTotal(money);

  /// The documents in hand, of how many.
  ({int inHand, int of}) get documentCount => (inHand: documents.where((d) => d.inHand).length, of: documents.length);

  List<CustomerTicket> get openTickets => [for (final t in tickets) if (t.open) t];

  /// The jobs' numbers by id, for a line that names its job.
  Map<String, String> get jobNos => {for (final j in jobs) j.id: jobNoText(j.jobNo)};
}
