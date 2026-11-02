// The Leads queues (docs/build-14.md, 5.2): the rows of lead_list with the Build 14 columns, the rights
// that decide which queues a person works, which queue a lead falls in and in what order, the card for a
// known number on Add a lead, Needs attention, and the calls waiting for an outcome. Moments stay in UTC
// here; leads_queue_words.dart says them on the office clock.

DateTime? _moment(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toUtc() : null;

/// A date column ("2026-11-05") as a plain day.
DateTime? _day(Object? v) {
  if (v is! String || v.length < 10) return null;
  final d = DateTime.tryParse(v.substring(0, 10));
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

int? _int(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);

double? _num(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);

List<String> _texts(Object? v) => v is List ? [for (final x in v) if (x != null) x.toString()] : const [];

Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// The lead score, 0 to 5.
int _score(Object? v) {
  final n = _int(v) ?? 0;
  return n < 0 ? 0 : (n > 5 ? 5 : n);
}

/// The task kinds whose next action is a phone call to the customer.
const queueCallKinds = {'first_call', 'understand_call', 'follow_up', 'call_back', 'find_number'};

/// The task kinds that are about a visit (the survey at the customer's, or a meeting at the office).
const queueVisitKinds = {'visit', 'assign_visit', 'call_before_visit', 'site_check', 'meeting'};

/// Tasks with a deadline rather than an appointment: they can be done now, any time before it ("By 7 pm").
/// One due today is Due now; a call the customer asked for at 6 pm is not.
const queueDeadlineKinds = {'first_call', 'assign_visit', 'quote', 'call_before_visit'};

/// One lead of the queues, read from the lead_list view: the leads columns the rows show, the names, and the
/// Build 14 columns about the next action, the visit, the quote and the person's access.
class QueueLead {
  const QueueLead({
    required this.id,
    required this.name,
    this.phones = const [],
    this.area,
    this.address,
    this.source = 'other',
    this.payWay = 'not_asked',
    this.loanBank,
    this.stage = 'new',
    this.stageLabel,
    this.status = 'open',
    this.score = 0,
    this.temperature,
    this.monthlyBill,
    this.suggestedKw,
    this.ownerId,
    this.ownerName,
    this.telecallerId,
    this.telecallerName,
    this.helpOpen = false,
    this.nextTitle,
    this.nextAt,
    this.nextOwnerId,
    this.nextTaskId,
    this.nextAction,
    this.nextKind,
    this.nextReason,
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
    this.access = 'full',
    this.reviveOn,
    this.closeReason,
    this.wonAt,
    this.createdAt,
    this.updatedAt,
  });

  factory QueueLead.fromMap(Map<String, dynamic> m) => QueueLead(
        id: m['id'] as String,
        name: _text(m['name']) ?? '',
        phones: _texts(m['phones']),
        area: _text(m['area']),
        address: _text(m['address']),
        source: _text(m['source']) ?? 'other',
        payWay: _text(m['pay_way']) ?? 'not_asked',
        loanBank: _text(m['loan_bank']),
        stage: _text(m['stage']) ?? 'new',
        stageLabel: _text(m['stage_label']),
        status: _text(m['status']) ?? 'open',
        score: _score(m['dots']),
        temperature: _text(m['temperature']),
        monthlyBill: _num(m['monthly_bill']),
        suggestedKw: _num(m['suggested_kw']),
        ownerId: _text(m['owner_id']),
        ownerName: _text(m['owner_name']),
        telecallerId: _text(m['telecaller_id']),
        telecallerName: _text(m['telecaller_name']),
        helpOpen: m['help_open'] == true,
        nextTitle: _text(m['next_step']),
        nextAt: _moment(m['next_step_at']),
        nextOwnerId: _text(m['next_step_owner']),
        nextTaskId: _text(m['next_task_id']),
        nextAction: _text(m['next_action']),
        nextKind: _text(m['next_kind']),
        nextReason: _text(m['next_reason']),
        nextCadence: _text(m['next_cadence']),
        nextCadenceStep: _int(m['next_cadence_step']),
        nextCadenceOf: _int(m['next_cadence_of']),
        nextTries: _int(m['next_tries']) ?? 0,
        enquiries: _int(m['enquiries']) ?? 0,
        lastSource: _text(m['last_source']),
        lastActivityAt: _moment(m['last_activity_at']),
        visitId: _text(m['visit_id']),
        visitAt: _moment(m['visit_at']),
        visitStatus: _text(m['visit_status']),
        quoteNo: _text(m['quote_no']),
        quoteValidUntil: _day(m['quote_valid_until']),
        access: _text(m['access']) ?? 'full',
        reviveOn: _day(m['revive_on']),
        closeReason: _text(m['close_reason']),
        wonAt: _moment(m['won_at']),
        createdAt: _moment(m['created_at']),
        updatedAt: _moment(m['updated_at']),
      );

  final String id;
  final String name;
  final List<String> phones;
  final String? area;
  final String? address;
  final String source;
  final String payWay;
  final String? loanBank;
  final String stage;
  final String? stageLabel;

  /// open, later (shown as Nurture), lost, not_a_fit (shown as Disqualified), won.
  final String status;

  /// The lead score, 0 to 5 (the database's dots).
  final int score;
  final String? temperature;
  final double? monthlyBill;
  final double? suggestedKw;
  final String? ownerId;
  final String? ownerName;
  final String? telecallerId;
  final String? telecallerName;
  final bool helpOpen;

  /// The next action: the lead's earliest open task (its title, due time, owner, id, action and kind).
  final String? nextTitle;
  final DateTime? nextAt;
  final String? nextOwnerId;
  final String? nextTaskId;

  /// call, whatsapp, site_visit, office_meeting, quote or other.
  final String? nextAction;
  final String? nextKind;
  final String? nextReason;
  final String? nextCadence;
  final int? nextCadenceStep;
  final int? nextCadenceOf;

  /// Unanswered tries on the next call task, counted from the call log.
  final int nextTries;
  final int enquiries;
  final String? lastSource;
  final DateTime? lastActivityAt;
  final String? visitId;
  final DateTime? visitAt;

  /// pencilled (shown as Tentative), confirmed, met, couldnt_meet, done, cancelled.
  final String? visitStatus;
  final String? quoteNo;
  final DateTime? quoteValidUntil;

  /// full (works the lead) or watch (reads a sales person's lead, as a watcher).
  final String access;
  final DateTime? reviveOn;
  final String? closeReason;
  final DateTime? wonAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isOpen => status == 'open';
  bool get isNurture => status == 'later';
  bool get isClosed => status == 'lost' || status == 'not_a_fit' || status == 'won';
  bool get isWatched => access == 'watch';
  bool get hasOpenVisit => visitId != null && (visitStatus == 'pencilled' || visitStatus == 'confirmed');

  /// Who works it now: the owner, or the telecaller while it has none.
  String? get workerId => ownerId ?? telecallerId;
  String? get workerName => ownerId != null ? ownerName : telecallerName;

  /// What the next action is about: call, whatsapp, visit, meeting, quote, help or other (null: none).
  String? get what {
    if (nextAt == null && nextKind == null && nextAction == null) return null;
    switch (nextKind) {
      case 'help_request':
        return 'help';
      case 'whatsapp':
        return 'whatsapp';
      case 'meeting':
        return 'meeting';
      case 'quote':
        return 'quote';
      case 'visit':
      case 'assign_visit':
      case 'call_before_visit':
      case 'site_check':
        return 'visit';
    }
    if (queueCallKinds.contains(nextKind)) return 'call';
    return switch (nextAction) {
      'call' => 'call',
      'whatsapp' => 'whatsapp',
      'site_visit' => 'visit',
      'office_meeting' => 'meeting',
      'quote' => 'quote',
      _ => 'other',
    };
  }

  bool get hasNext => nextAt != null;

  /// Late at [now]: an open or Nurture lead whose next action is past its time. An open lead with nothing
  /// planned is treated as late too: it needs a next action now. A help request is due from the moment it
  /// is asked and is never late (it says Help, and when it was asked).
  bool isLateAt(DateTime now) {
    if (isClosed) return false;
    final at = nextAt;
    if (at == null) return isOpen;
    if (nextKind == 'help_request') return false;
    return at.isBefore(now);
  }

  /// What the search box matches: the name, the area, the address and every phone number.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final digits = q.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 3 && digits.length == q.replaceAll(RegExp(r'[\s+-]'), '').length) {
      final tail = digits.length > 10 ? digits.substring(digits.length - 10) : digits;
      return phones.any((p) => p.contains(tail));
    }
    return name.toLowerCase().contains(q) || (area ?? '').toLowerCase().contains(q) || (address ?? '').toLowerCase().contains(q);
  }
}

/// The rights that shape the Leads screens. The database checks them again on every change.
class QueueRights {
  const QueueRights(this.rights);

  final Set<String> rights;

  /// Every lead (the owner, the manager).
  bool get seesAll => rights.contains('leads.all');

  /// Every new and unassigned lead comes to them first (the telecaller).
  bool get takesNew => rights.contains('leads.new');

  /// Reads the sales team's leads (a person right).
  bool get watches => rights.contains('leads.watch');
  bool get canAssign => rights.contains('leads.assign');

  /// Works the leads given to them (a sales executive).
  bool get worksOwn => rights.contains('leads.assigned');

  /// Leads opens as the work queues (New, Follow-ups, ...); otherwise it is My leads.
  bool get queueView => takesNew || seesAll;
  bool get showsTeam => watches || seesAll;
  bool get canAdd => takesNew || seesAll || canAssign || worksOwn;
  bool get canReopen => takesNew || canAssign || seesAll;
}

/// The queues on the Leads tab.
enum LeadQueue { dueNow, fresh, followUps, visits, quotes, nurture, all, team }

/// The queues a person has, in the order the boards draw them: the telecaller's (LeadQueue board) or an
/// executive's My leads (LeadQueueExec board); Team for watchers and those who see every lead.
List<LeadQueue> queuesFor(QueueRights r) => [
      LeadQueue.dueNow,
      if (r.queueView) ...[LeadQueue.fresh, LeadQueue.followUps, LeadQueue.visits] else ...[LeadQueue.visits, LeadQueue.followUps, LeadQueue.quotes],
      LeadQueue.nurture,
      LeadQueue.all,
      if (r.showsTeam) LeadQueue.team,
    ];

/// Who is looking, for the rules below.
class QueueViewer {
  const QueueViewer({required this.rights, this.meId});

  final QueueRights rights;
  final String? meId;
}

/// A lead the person works (not one they only watch).
bool isWorked(QueueLead l) => !l.isWatched;

/// Team: the sales team's leads, read only, with the owner's name. For a watcher, the leads they read as a
/// watcher; for someone who sees every lead, those someone else owns.
bool isTeamLead(QueueLead l, QueueViewer v) {
  if (!v.rights.showsTeam || l.isClosed) return false;
  if (l.isWatched) return true;
  return v.rights.seesAll && l.ownerId != null && l.ownerId != v.meId;
}

/// Due now: late, or due within the hour, or a deadline task due today; an open lead with no next action
/// at all is due now as well.
bool isDueNow(QueueLead l, DateTime now) {
  if (l.isClosed) return false;
  final at = l.nextAt;
  if (at == null) return l.isOpen;
  if (!at.isAfter(now.add(const Duration(hours: 1)))) return true;
  return queueDeadlineKinds.contains(l.nextKind) && sameOfficeDay(at, now);
}

/// Whether a lead falls in [q] for the viewer at [now].
bool inQueue(QueueLead l, LeadQueue q, {required DateTime now, required QueueViewer viewer}) {
  if (q == LeadQueue.team) return isTeamLead(l, viewer);
  if (!isWorked(l) || l.isClosed) return false;
  final what = l.what;
  switch (q) {
    case LeadQueue.dueNow:
      return isDueNow(l, now);
    case LeadQueue.fresh:
      return l.isOpen && l.stage == 'new';
    case LeadQueue.followUps:
      if (!l.isOpen || (what != 'call' && what != 'whatsapp')) return false;
      // the telecaller's New queue has the new leads and their first calls
      return viewer.rights.queueView ? l.stage != 'new' && l.nextKind != 'first_call' : true;
    case LeadQueue.visits:
      return l.isOpen && (what == 'visit' || what == 'meeting' || l.hasOpenVisit);
    case LeadQueue.quotes:
      return l.isOpen && (what == 'quote' || l.stage == 'survey_done');
    case LeadQueue.nurture:
      return l.isNurture;
    case LeadQueue.all:
      return l.isOpen;
    case LeadQueue.team:
      return false;
  }
}

/// The order of every queue: late first, then by the next action's time, then the stronger lead score, then
/// by name. Nothing planned counts as the latest of all.
int compareQueue(QueueLead a, QueueLead b, DateTime now) {
  final la = a.isLateAt(now);
  final lb = b.isLateAt(now);
  if (la != lb) return la ? -1 : 1;
  final da = a.nextAt;
  final db = b.nextAt;
  if (da == null && db != null) return -1;
  if (da != null && db == null) return 1;
  if (da != null && db != null) {
    final c = da.compareTo(db);
    if (c != 0) return c;
  }
  final s = b.score.compareTo(a.score);
  if (s != 0) return s;
  return a.name.toLowerCase().compareTo(b.name.toLowerCase());
}

/// The leads of [q], in the queue's order.
List<QueueLead> queueLeads(List<QueueLead> all, LeadQueue q, {required DateTime now, required QueueViewer viewer}) =>
    [for (final l in all) if (inQueue(l, q, now: now, viewer: viewer)) l]..sort((a, b) => compareQueue(a, b, now));

/// How many leads each queue has.
Map<LeadQueue, int> queueCounts(List<QueueLead> all, List<LeadQueue> queues, {required DateTime now, required QueueViewer viewer}) => {
      for (final q in queues) q: all.where((l) => inQueue(l, q, now: now, viewer: viewer)).length,
    };

// ------------------------------------------------------------------ office days

/// Office time is India time, 5 h 30 min ahead of UTC all year.
const officeOffset = Duration(hours: 5, minutes: 30);

/// The office wall clock of a moment, as a plain DateTime.
DateTime officeWall(DateTime moment) {
  final u = moment.toUtc().add(officeOffset);
  return DateTime(u.year, u.month, u.day, u.hour, u.minute, u.second);
}

DateTime officeDayOf(DateTime moment) {
  final w = officeWall(moment);
  return DateTime(w.year, w.month, w.day);
}

/// Whole office days from [from] to [to] (negative when [to] is earlier).
int officeDaysBetween(DateTime from, DateTime to) {
  final a = officeDayOf(from);
  final b = officeDayOf(to);
  return DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
}

bool sameOfficeDay(DateTime a, DateTime b) => officeDaysBetween(a, b) == 0;

// ------------------------------------------------------------------ sections of a queue page

/// A labelled group of rows on a queue page.
class QueueSection {
  const QueueSection(this.title, this.leads, {this.hint, this.ownerName});

  final String title;
  final List<QueueLead> leads;

  /// The words on the right of the label ("Late first").
  final String? hint;

  /// For a Team section: whose leads these are.
  final String? ownerName;
}

/// The groups the phone shows for [q]: Due now is followed by what is coming later today and this week;
/// Team is grouped by owner; the others are one group.
List<QueueSection> queueSections(List<QueueLead> all, LeadQueue q, {required DateTime now, required QueueViewer viewer}) {
  final rows = queueLeads(all, q, now: now, viewer: viewer);
  switch (q) {
    case LeadQueue.dueNow:
      final due = {for (final l in rows) l.id};
      final coming = [
        for (final l in all)
          if (isWorked(l) && !l.isClosed && !due.contains(l.id) && l.nextAt != null && l.nextAt!.isAfter(now)) l,
      ]..sort((a, b) => compareQueue(a, b, now));
      final today = [for (final l in coming) if (sameOfficeDay(l.nextAt!, now)) l];
      final week = [
        for (final l in coming)
          if (!sameOfficeDay(l.nextAt!, now) && officeDaysBetween(now, l.nextAt!) < 7) l,
      ];
      return [
        QueueSection('Due now', rows, hint: 'Late first'),
        if (today.isNotEmpty) QueueSection('Later today', today),
        if (week.isNotEmpty) QueueSection('This week', week),
      ];
    case LeadQueue.team:
      final byOwner = <String, List<QueueLead>>{};
      for (final l in rows) {
        byOwner.putIfAbsent(l.workerName ?? 'Nobody yet', () => []).add(l);
      }
      final names = byOwner.keys.toList()..sort();
      return [for (final n in names) QueueSection('With $n', byOwner[n]!, hint: byOwner[n]!.length == 1 ? '1 lead' : '${byOwner[n]!.length} leads', ownerName: n)];
    case LeadQueue.nurture:
      return [QueueSection('Nurture', rows, hint: 'By the call-back date')];
    default:
      return [QueueSection(queueWords[q]!, rows, hint: 'Late first')];
  }
}

/// The queue names, as the boards write them.
const queueWords = {
  LeadQueue.dueNow: 'Due now',
  LeadQueue.fresh: 'New',
  LeadQueue.followUps: 'Follow-ups',
  LeadQueue.visits: 'Visits',
  LeadQueue.quotes: 'Quotes to make',
  LeadQueue.nurture: 'Nurture',
  LeadQueue.all: 'All',
  LeadQueue.team: 'Team',
};

// ------------------------------------------------------------------ a known number on Add a lead

/// One lead with the typed number, from lead_find_by_phone: newest first, even ones the person cannot open.
class PhoneMatch {
  const PhoneMatch({
    required this.leadId,
    required this.name,
    this.area,
    this.stage = 'new',
    this.status = 'open',
    this.ownerId,
    this.ownerName,
    this.telecallerName,
    this.canOpen = false,
    this.lastActivityAt,
    this.jobNo,
  });

  factory PhoneMatch.fromMap(Map<String, dynamic> m) => PhoneMatch(
        leadId: m['lead_id'] as String,
        name: _text(m['name']) ?? '',
        area: _text(m['area']),
        stage: _text(m['stage']) ?? 'new',
        status: _text(m['status']) ?? 'open',
        ownerId: _text(m['owner_id']),
        ownerName: _text(m['owner_name']),
        telecallerName: _text(m['telecaller_name']),
        canOpen: m['can_open'] == true,
        lastActivityAt: _moment(m['last_activity_at']),
        jobNo: _text(m['job_no']),
      );

  final String leadId;
  final String name;
  final String? area;
  final String stage;
  final String status;
  final String? ownerId;
  final String? ownerName;
  final String? telecallerName;
  final bool canOpen;
  final DateTime? lastActivityAt;
  final String? jobNo;

  /// Who works it: the owner, or the telecaller while it has none.
  String? get workerName => ownerName ?? telecallerName;
}

/// What the person can do with a known number.
enum DuplicateChoice { openLead, addEnquiry, reopen }

/// The buttons of the duplicate card, the main one, and whether a new lead with this number is refused
/// (an open or Nurture lead takes the enquiry; a closed one is reopened by those who may).
class DuplicateChoices {
  const DuplicateChoices({required this.buttons, this.primary, required this.blocksNewLead});

  final List<DuplicateChoice> buttons;
  final DuplicateChoice? primary;
  final bool blocksNewLead;
}

/// The duplicate card's choices for [m]: Open the lead when the person may open it; Add this enquiry for an
/// open or Nurture lead (lead_add_enquiry); Reopen for a Nurture, Lost or Disqualified lead
/// (lead_reopen, for leads.new, leads.assign or leads.all). A won customer, or a closed lead the person may
/// not reopen, leaves a new lead possible.
DuplicateChoices duplicateChoices(PhoneMatch m, QueueRights rights) {
  final open = m.canOpen ? const [DuplicateChoice.openLead] : const <DuplicateChoice>[];
  switch (m.status) {
    case 'open':
      return DuplicateChoices(buttons: [...open, DuplicateChoice.addEnquiry], primary: DuplicateChoice.addEnquiry, blocksNewLead: true);
    case 'later':
      return DuplicateChoices(
        buttons: [...open, DuplicateChoice.addEnquiry, if (rights.canReopen) DuplicateChoice.reopen],
        primary: rights.canReopen ? DuplicateChoice.reopen : DuplicateChoice.addEnquiry,
        blocksNewLead: true,
      );
    case 'lost':
    case 'not_a_fit':
      if (rights.canReopen) {
        return DuplicateChoices(buttons: [...open, DuplicateChoice.reopen], primary: DuplicateChoice.reopen, blocksNewLead: true);
      }
      return DuplicateChoices(buttons: open, blocksNewLead: false);
    default:
      return DuplicateChoices(buttons: open, blocksNewLead: false);
  }
}

/// The ten digits of an Indian mobile number from what was typed, as far as it goes: other characters, a
/// leading 0 and the +91 in front of a full number are dropped.
String phoneDigits(String typed) {
  var d = typed.replaceAll(RegExp(r'\D'), '');
  while (d.startsWith('0')) {
    d = d.substring(1);
  }
  if (d.length > 10 && d.startsWith('91')) d = d.substring(2);
  return d.length > 10 ? d.substring(0, 10) : d;
}

/// A 10-digit Indian mobile number (it starts with 6, 7, 8 or 9), as the database stores it.
bool isMobile(String digits) => RegExp(r'^[6-9][0-9]{9}$').hasMatch(digits);

/// "98370 10015", the number as people read it.
String spacedDigits(String digits) => digits.length > 5 ? '${digits.substring(0, 5)} ${digits.substring(5)}' : digits;

/// Who sees a new lead after it is added: the person adding it when they may open it, else nobody but the
/// telecaller it went to (and those who see every lead).
bool canOpenNewLead({required QueueRights rights, String? meId, String? ownerId, String? telecallerId}) {
  if (rights.seesAll) return true;
  if (meId == null) return false;
  if (ownerId == meId) return true;
  return ownerId == null && (telecallerId == meId || rights.takesNew);
}

// ------------------------------------------------------------------ Needs attention

/// One row of needs_attention: something past its time limit, with whose it is and how late.
class AttentionItem {
  const AttentionItem({
    required this.kind,
    this.leadId,
    this.leadName,
    this.taskId,
    this.callId,
    this.ownerId,
    this.ownerName,
    this.dueAt,
    this.lateMinutes = 0,
    this.detail = const {},
  });

  factory AttentionItem.fromMap(Map<String, dynamic> m) => AttentionItem(
        kind: _text(m['kind']) ?? 'other',
        leadId: _text(m['lead_id']),
        leadName: _text(m['lead_name']),
        taskId: _text(m['task_id']),
        callId: _text(m['call_id']),
        ownerId: _text(m['owner_id']),
        ownerName: _text(m['owner_name']),
        dueAt: _moment(m['due_at']),
        lateMinutes: _int(m['late_minutes']) ?? 0,
        detail: _map(m['detail']),
      );

  final String kind;
  final String? leadId;
  final String? leadName;
  final String? taskId;
  final String? callId;
  final String? ownerId;
  final String? ownerName;
  final DateTime? dueAt;
  final int lateMinutes;
  final Map<String, dynamic> detail;

  /// For unlogged_calls: how many of the person's calls today have no outcome.
  int? get count => _int(detail['count']) ?? _int(detail['calls']);

  /// The lead page, with the call's outcome sheet open for a call that waits for one.
  String? get path {
    final id = leadId;
    if (id == null) return null;
    final call = callId;
    return call == null ? '/leads/$id' : '/leads/$id?call=$call';
  }
}

/// The kinds of needs_attention, in the order the page shows them.
const attentionKinds = [
  'first_call_late',
  'attempt_overdue',
  'outcome_missing',
  'survey_unassigned',
  'quote_late',
  'no_next_action',
  'unlogged_calls',
];

/// The rows grouped by kind (in [attentionKinds] order, any other kind after), most late first in each.
List<MapEntry<String, List<AttentionItem>>> attentionGroups(List<AttentionItem> items) {
  final by = <String, List<AttentionItem>>{};
  for (final i in items) {
    by.putIfAbsent(i.kind, () => []).add(i);
  }
  final kinds = [
    for (final k in attentionKinds)
      if (by.containsKey(k)) k,
    for (final k in by.keys)
      if (!attentionKinds.contains(k)) k,
  ];
  return [
    for (final k in kinds)
      MapEntry(
        k,
        by[k]!
          ..sort((a, b) {
            final c = b.lateMinutes.compareTo(a.lateMinutes);
            return c != 0 ? c : (a.leadName ?? a.ownerName ?? '').compareTo(b.leadName ?? b.ownerName ?? '');
          }),
      ),
  ];
}

// ------------------------------------------------------------------ calls waiting for an outcome

/// One of the person's conversations waiting for an outcome (my_calls_to_log), newest first.
class CallToLog {
  const CallToLog({required this.callId, this.leadId, this.leadName, this.phone, this.direction, this.startedAt, this.seconds = 0, this.calls = 1});

  factory CallToLog.fromMap(Map<String, dynamic> m) => CallToLog(
        callId: m['call_id'] as String,
        leadId: _text(m['lead_id']),
        leadName: _text(m['lead_name']),
        phone: _text(m['phone']),
        direction: _text(m['direction']),
        startedAt: _moment(m['started_at']),
        seconds: _int(m['seconds']) ?? 0,
        calls: _int(m['calls']) ?? 1,
      );

  final String callId;
  final String? leadId;
  final String? leadName;
  final String? phone;
  final String? direction;
  final DateTime? startedAt;
  final int seconds;
  final int calls;

  /// The lead page with this call's outcome sheet open.
  String? get path => leadId == null ? null : '/leads/$leadId?call=$callId';
}

// ------------------------------------------------------------------ the team

/// Someone in the team, with the rights the Leads screens look at (role rights and person rights).
class QueueStaff {
  const QueueStaff({required this.id, required this.name, this.active = true, this.rights = const {}});

  factory QueueStaff.fromMap(Map<String, dynamic> m) {
    final rights = <String>{};
    final links = m['staff_roles'];
    if (links is List) {
      for (final link in links) {
        final role = link is Map ? link['roles'] : null;
        final r = role is Map ? role['rights'] : null;
        if (r is List) {
          for (final x in r) {
            if (x is String) rights.add(x);
          }
        }
      }
    }
    final own = m['staff_rights'];
    if (own is List) {
      for (final x in own) {
        final key = x is Map ? x['right_key'] : null;
        if (key is String) rights.add(key);
      }
    }
    return QueueStaff(id: m['id'] as String, name: _text(m['name']) ?? '', active: m['active'] != false, rights: rights);
  }

  final String id;
  final String name;
  final bool active;
  final Set<String> rights;

  bool get isExecutive => rights.contains('leads.assigned');
  bool get isTelecaller => rights.contains('leads.new');
  bool get seesAll => rights.contains('leads.all');
  bool get worksLeads => isExecutive || isTelecaller || seesAll;
}

/// "Aryan", "Aryan and Gaurav", "Aryan, Gaurav and Rohit".
String namesInWords(List<String> names) {
  if (names.isEmpty) return '';
  if (names.length == 1) return names.first;
  return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
}
