import 'package:intl/intl.dart';

import 'leads_queue_models.dart';
import 'leads_words.dart' show concernWords;

// The words of the Leads queues, Add a lead and Needs attention, with the Build 14 glossary: Nurture (status
// later), Disqualified (not_a_fit), Lead score (dots), Next action (next step), Tentative (pencilled). The
// screens never show a database value; every key has its words here.

const queueStageWords = {
  'new': 'New',
  'contacted': 'Contacted',
  'survey_booked': 'Visit booked',
  'survey_done': 'Visit done',
  'quote_sent': 'Quote sent',
  'won': 'Won',
};

/// The open stages, in the order a lead moves through them.
const queueStageOrder = ['new', 'contacted', 'survey_booked', 'survey_done', 'quote_sent'];

const queueStatusWords = {'open': 'Open', 'later': 'Nurture', 'lost': 'Lost', 'not_a_fit': 'Disqualified', 'won': 'Won'};

const queuePayWords = {'own_funds': 'Own funds', 'bank_loan': 'Bank loan', 'not_decided': 'Not decided', 'not_asked': 'Not asked yet'};

/// Where a lead came from, for the Came from picker.
const queueSourceWords = {
  'call': 'Call',
  'walk_in': 'Walk-in',
  'whatsapp': 'WhatsApp',
  'website': 'Website form',
  'ivr': 'IVR call',
  'referral': 'Referral',
  'camp': 'Camp',
  'meta_form': 'Meta ad',
  'indiamart': 'IndiaMART',
  'justdial': 'JustDial',
  'list': 'List',
  'old_crm': 'Old CRM',
  'other': 'Other',
};

/// The shorter words on a row ("Dayal Bagh · Meta ad").
const queueSourceShort = {'website': 'Website', 'ivr': 'IVR'};

/// The words of a task kind when its title says nothing more.
const queueKindWords = {
  'first_call': 'First call',
  'understand_call': 'Call to understand the need',
  'follow_up': 'Follow-up',
  'call_back': 'Call back',
  'call_before_visit': 'Call before the survey',
  'visit': 'Survey',
  'assign_visit': 'Assign the survey',
  'quote': 'Make the quote',
  'help_request': 'Help asked',
  'site_check': 'Technical check',
  'whatsapp': 'WhatsApp',
  'meeting': 'Office meeting',
  'find_number': 'Find the right number',
};

/// The first tasks of Give to (lead_assign's p_first_task); null gives no first task.
const assignFirstTasks = <String?, String>{
  'understand_call': 'Call to understand what they want',
  'quote': 'Make the quote',
  'visit': 'Book a visit',
  null: 'No first task',
};

String wordFor(Map<String, String> words, String? key) {
  if (key == null || key.isEmpty) return '';
  final w = words[key];
  if (w != null) return w;
  final t = key.replaceAll('_', ' ');
  return t[0].toUpperCase() + t.substring(1);
}

String stageWords(String stage) => wordFor(queueStageWords, stage);
String statusWords(String status) => wordFor(queueStatusWords, status);
String payWords(String payWay) => wordFor(queuePayWords, payWay);
String sourceWords(String source) => wordFor(queueSourceWords, source);
String sourceShort(String source) => queueSourceShort[source] ?? sourceWords(source);

/// "STG-2026-045".
String jobNoWords(String jobNo) => jobNo.replaceAll('_', '-');

// ------------------------------------------------------------------ the office clock

/// "10:30 am", "6:00 pm".
String officeClock(DateTime moment) => DateFormat('h:mm a').format(officeWall(moment)).toLowerCase();

/// A clock inside a phrase ("since 9:00", "call by 10:08", "By 7 pm"): the office morning (9 to 12:59)
/// reads plain, any other hour says am or pm, and a full hour drops its minutes.
String compactClock(DateTime moment) {
  final w = officeWall(moment);
  final mm = w.minute.toString().padLeft(2, '0');
  if (w.hour >= 9 && w.hour <= 12) return '${w.hour}:$mm';
  final h = w.hour % 12 == 0 ? 12 : w.hour % 12;
  final half = w.hour < 12 ? 'am' : 'pm';
  return w.minute == 0 ? '$h $half' : '$h:$mm $half';
}

/// "today", "tomorrow", "yesterday", "Sat", "10 Nov", "10 Nov 2027".
String dayWord(DateTime moment, DateTime now) {
  final days = officeDaysBetween(now, moment);
  if (days == 0) return 'today';
  if (days == 1) return 'tomorrow';
  if (days == -1) return 'yesterday';
  final w = officeWall(moment);
  if (days > 1 && days < 7) return DateFormat('EEE').format(w);
  if (days < -1 && days > -7) return DateFormat('EEE').format(w);
  return w.year == officeWall(now).year ? DateFormat('d MMM').format(w) : DateFormat('d MMM yyyy').format(w);
}

/// A plain day ("10 Nov"), for dates such as the Nurture call-back day.
String dateWords(DateTime day, DateTime now) {
  final n = officeWall(now);
  return day.year == n.year ? DateFormat('d MMM').format(day) : DateFormat('d MMM yyyy').format(day);
}

/// How late: "25 min late", "1 h late", "1 day late", "3 days late".
/// "Open 2 days": how long a concern or a dispute has waited (Build 20, section 25).
String openWords(int minutes) {
  final h = (minutes < 1 ? 1 : minutes) ~/ 60;
  if (h < 24) return h < 1 ? 'Open now' : 'Open $h h';
  final d = h ~/ 24;
  return d == 1 ? 'Open 1 day' : 'Open $d days';
}

String lateWords(int minutes) {
  final m = minutes < 1 ? 1 : minutes;
  if (m < 60) return '$m min late';
  final h = m ~/ 60;
  if (h < 24) return '$h h late';
  final d = h ~/ 24;
  return d == 1 ? '1 day late' : '$d days late';
}

int _minutesLate(DateTime due, DateTime now) => now.toUtc().difference(due.toUtc()).inMinutes;

/// "since 9:00" today, "since Thu" this week, "since 28 Oct" before.
String sinceWords(DateTime due, DateTime now) => sameOfficeDay(due, now) ? 'since ${compactClock(due)}' : 'since ${dayWord(due, now)}';

/// "2 min ago" for a lead that came in within the hour, else null.
String? agoWords(DateTime? at, DateTime now) {
  if (at == null) return null;
  final m = now.toUtc().difference(at.toUtc()).inMinutes;
  if (m < 0 || m >= 60) return null;
  return m < 1 ? 'just now' : '$m min ago';
}

/// "Last contact today, 11:40 am", "Last contact yesterday, 4:15 pm", "Last contact Mon 26 Oct".
String lastContactWords(DateTime? at, DateTime now) {
  if (at == null) return 'No contact yet';
  final days = officeDaysBetween(at, now);
  if (days == 0) return 'Last contact today, ${officeClock(at)}';
  if (days == 1) return 'Last contact yesterday, ${officeClock(at)}';
  final w = officeWall(at);
  return w.year == officeWall(now).year ? 'Last contact ${DateFormat('EEE d MMM').format(w)}' : 'Last contact ${DateFormat('d MMM yyyy').format(w)}';
}

/// "6 min", "45 s": how long a call lasted.
String talkWords(int seconds) {
  if (seconds < 60) return '$seconds s';
  return '${(seconds / 60).round()} min';
}

// ------------------------------------------------------------------ a row: the next action and its reason

String _withoutName(String title, String name) {
  final n = name.trim();
  if (n.isEmpty) return title.trim();
  var t = title.replaceAll(': $n', '').replaceAll(', $n', '');
  if (t.endsWith(' $n')) t = t.substring(0, t.length - n.length - 1);
  t = t.replaceAll(' $n ', ' ').trim();
  return t.isEmpty ? title.trim() : t;
}

String _join(List<String?> parts, [String sep = ' · ']) => [
      for (final p in parts)
        if (p != null && p.trim().isNotEmpty) p.trim(),
    ].join(sep);

String? _tries(QueueLead l) {
  if (l.nextTries <= 0 || l.what != 'call') return null;
  return l.nextTries == 1 ? '1 try' : '${l.nextTries} tries';
}

/// The next action of a row in words, with its reason: "New · first call · 4 tries", "Call back, she asked
/// for the evening", "Assign the survey · wants Sat 11:00", "Help asked by Aryan: try the office number",
/// "Survey at 12:30 pm · call first", "Follow-up 1 of 4 after the quote". With [owner] the line
/// starts with whose lead it is ("with Aryan · ...").
String actionLine(QueueLead l, {String? owner}) {
  // Build 16 (E1): a quote that went before the visit names the visit still to do
  final words = _join([_actionWords(l), if (l.visitNotDone) 'quote sent, visit not done']);
  return owner == null ? words : _join(['with $owner', words]);
}

String _actionWords(QueueLead l) {
  final kind = l.nextKind;
  final reason = l.nextReason;
  final title = l.nextTitle == null ? null : _withoutName(l.nextTitle!, l.name);
  if (!l.hasNext && kind == null) {
    if (l.isNurture) return _join([l.reviveOn == null ? 'Nurture' : 'Nurture, a call back is due', l.closeReason]);
    if (l.isClosed) return _join([statusWords(l.status), l.closeReason]);
    return 'No next action yet';
  }
  switch (kind) {
    case 'first_call':
      return _join([l.stage == 'new' ? 'New · first call' : 'First call', _tries(l)]);
    case 'call_back':
      return _join([reason == null ? 'Call back requested' : 'Call back, $reason', _tries(l)]);
    case 'help_request':
      var from = 'Help asked';
      final t = title ?? '';
      final by = RegExp(r'^Help (?:request from|asked by) (.+)$').firstMatch(t);
      if (by != null) from = 'Help asked by ${by.group(1)}';
      return reason == null ? from : '$from: $reason';
    // Build 16 (E1): the executive's visit is a site visit; Survey means only the technical survey
    case 'assign_visit':
      return _join(['Assign the visit', reason]);
    case 'visit':
      return _join([l.visitStatus == 'pencilled' ? 'Site visit, tentative' : 'Site visit', l.area ?? reason]);
    case 'call_before_visit':
      final at = l.visitAt;
      return _join([at == null ? 'Site visit' : 'Visit at ${officeClock(at)}', 'call first']);
  }
  var base = title ?? queueKindWords[kind] ?? 'Next action';
  final step = l.nextCadenceStep;
  final of = l.nextCadenceOf;
  if (step != null && of != null && !RegExp(r'\d').hasMatch(base)) base = '$base $step of $of';
  return _join([base, reason, _tries(l)]);
}

/// The second line of a row after the lead score: how they pay once it is known, else where they are and
/// where the lead came from ("Dayal Bagh · Meta ad, 2 min ago").
String placeLine(QueueLead l, DateTime now) {
  final ago = l.stage == 'new' ? agoWords(l.createdAt, now) : null;
  final from = ago == null ? sourceShort(l.source) : '${sourceShort(l.source)}, $ago';
  return _join([l.area, from]);
}

// ------------------------------------------------------------------ a row: when, on the right

/// The colour of the words on the right of a row.
enum DueTone { plain, late, soon, help, paused, won, lost, customer }

/// What a row says on the right: a tag ("1 h late", "3 min left", "By 7 pm", "Help") or a strong time
/// ("10:30 am", "Fri"), and a small line under it ("since 9:00", "call by 10:08", "today", "11:00 am").
class DueWords {
  const DueWords({this.tag, this.strong, this.line, this.tone = DueTone.plain});

  final String? tag;
  final String? strong;
  final String? line;
  final DueTone tone;

  @override
  String toString() => [tag, strong, line].whereType<String>().join(' / ');
}

/// "Aryan, 2 days late" (note 28): the person who holds the late next action and how late; "Office
/// queue, 1 h late" for a queue task; "2 days late" when nobody is named.
String lateTagWords(QueueLead l, int minutes) {
  final late = lateWords(minutes);
  final who = l.nextWho ?? (l.nextOwnerId == null && l.nextKind == 'quote' ? 'Office queue' : null);
  return who == null ? '${late[0].toUpperCase()}${late.substring(1)}' : '$who, $late';
}

DueWords dueWords(QueueLead l, DateTime now) {
  switch (l.status) {
    case 'won':
      return DueWords(tag: 'Won', tone: DueTone.won, line: l.wonAt == null ? null : dayWord(l.wonAt!, now));
    case 'lost':
      return DueWords(tag: 'Lost', tone: DueTone.lost, line: l.updatedAt == null ? null : dayWord(l.updatedAt!, now));
    case 'not_a_fit':
      return DueWords(tag: 'Disqualified', tone: DueTone.paused, line: l.updatedAt == null ? null : dayWord(l.updatedAt!, now));
  }
  final at = l.nextAt;
  if (at == null) {
    if (l.isNurture) return DueWords(tag: 'Nurture', tone: DueTone.paused, line: l.reviveOn == null ? null : 'until ${dateWords(l.reviveOn!, now)}');
    return const DueWords(tag: 'No next action', tone: DueTone.late);
  }
  if (l.nextKind == 'help_request') return DueWords(tag: 'Help', tone: DueTone.help, line: officeClock(at));
  if (at.isBefore(now)) {
    // whose the late work is and how late, or the customer's when the calls go unanswered (note 28)
    if (l.what == 'call' && l.nextTries > 0) return DueWords(tag: 'Waiting on customer', tone: DueTone.customer, line: sinceWords(at, now));
    return DueWords(tag: lateTagWords(l, _minutesLate(at, now)), tone: DueTone.late, line: sinceWords(at, now));
  }
  final left = at.toUtc().difference(now.toUtc());
  if (l.nextKind == 'first_call' && left <= const Duration(hours: 1)) {
    final m = (left.inSeconds / 60).ceil();
    return DueWords(tag: '${m < 1 ? 1 : m} min left', tone: DueTone.soon, line: 'call by ${compactClock(at)}');
  }
  if (queueDeadlineKinds.contains(l.nextKind)) return DueWords(tag: 'By ${compactClock(at)}', tone: DueTone.soon, line: dayWord(at, now));
  final days = officeDaysBetween(now, at);
  if (days == 0) return DueWords(strong: officeClock(at), line: 'today');
  if (days == 1) return DueWords(strong: 'Tomorrow', line: officeClock(at));
  return DueWords(strong: dayWord(at, now), line: officeClock(at));
}

/// Build 19 (solution, section 23): the due on a phone row in a word or two: "11:00", "Tomorrow", "Sat",
/// "2d late", "45m late", "On customer", "Nurture", "Won".
String dueShort(QueueLead l, DateTime now) {
  final d = dueWords(l, now);
  final at = l.nextAt;
  if (d.tone == DueTone.customer) return 'On customer';
  if (at != null && d.tone == DueTone.late && at.isBefore(now)) return lateShort(_minutesLate(at, now));
  return d.tag ?? d.strong ?? '';
}

/// "45m late", "3h late", "2d late".
String lateShort(int minutes) {
  final m = minutes < 1 ? 1 : minutes;
  if (m < 60) return '${m}m late';
  final h = m ~/ 60;
  if (h < 24) return '${h}h late';
  return '${h ~/ 24}d late';
}

/// Build 19 (solution, section 23): the next action in 2 to 4 words: "First call", "Make the quote", "Visit Sat
/// 11:00", "Follow-up 2 of 4". The reason and the last note are on the lead page.
String actionShort(QueueLead l, DateTime now) {
  final kind = l.nextKind;
  if (!l.hasNext && kind == null) {
    if (l.isNurture) return 'Nurture';
    if (l.isClosed) return statusWords(l.status);
    return 'No next action';
  }
  switch (kind) {
    case 'visit':
      final at = l.visitAt;
      return at == null ? 'Site visit' : 'Visit ${dayWord(at, now)} ${compactClock(at)}';
    case 'call_before_visit':
      return 'Call before the visit';
    case 'assign_visit':
      return 'Assign the visit';
    case 'understand_call':
      return 'Understand the need';
    case 'find_number':
      return 'Find the number';
    case 'collect_booking':
      return 'Collect the booking';
    case 'help_request':
      return 'Help asked';
    case 'follow_up':
      final step = l.nextCadenceStep;
      final of = l.nextCadenceOf;
      return step != null && of != null ? 'Follow-up $step of $of' : 'Follow-up';
  }
  return queueKindWords[kind] ?? 'Next action';
}

/// The Due cell of the Windows table: "1 h late", "Today 10:30 am", "By 7 pm today", "Sat 10:30 am".
String dueCellWords(QueueLead l, DateTime now) {
  final at = l.nextAt;
  if (l.isClosed) return statusWords(l.status);
  if (at == null) return l.isNurture && l.reviveOn != null ? 'Call back ${dateWords(l.reviveOn!, now)}' : 'Nothing planned';
  if (l.nextKind == 'help_request') return sameOfficeDay(at, now) ? 'Asked ${compactClock(at)}' : 'Asked ${dayWord(at, now)}';
  if (at.isBefore(now)) return lateWords(_minutesLate(at, now));
  final day = dayWord(at, now);
  if (queueDeadlineKinds.contains(l.nextKind)) return 'By ${compactClock(at)} $day';
  final d = officeDaysBetween(now, at);
  if (d < 7) return '${day[0].toUpperCase()}${day.substring(1)} ${officeClock(at)}';
  return '${day[0].toUpperCase()}${day.substring(1)}';
}

/// The status tag of the Windows table and the pipeline cards: whose delay, help, waiting or on track.
({String words, DueTone tone}) statusWordsOf(QueueLead l, DateTime now) {
  if (l.isClosed) return (words: statusWords(l.status), tone: l.status == 'won' ? DueTone.won : (l.status == 'lost' ? DueTone.lost : DueTone.paused));
  if (l.nextKind == 'help_request' || l.helpOpen) {
    final at = l.nextAt;
    return (words: at == null || l.nextKind != 'help_request' ? 'Help asked' : 'Help asked ${compactClock(at)}', tone: DueTone.help);
  }
  final at = l.nextAt;
  if (at == null) {
    if (l.isNurture) return (words: l.reviveOn == null ? 'Nurture' : 'Nurture until ${dateWords(l.reviveOn!, now)}', tone: DueTone.paused);
    return (words: 'No next action', tone: DueTone.late);
  }
  if (at.isBefore(now)) {
    // whose the late work is, and how late (note 28); a call nobody answers waits on the customer
    if (l.what == 'call' && l.nextTries > 0) return (words: 'Waiting on customer', tone: DueTone.customer);
    return (words: lateTagWords(l, _minutesLate(at, now)), tone: DueTone.late);
  }
  if (l.isNurture) return (words: 'Nurture until ${dateWords(l.reviveOn ?? officeDayOf(at), now)}', tone: DueTone.paused);
  if (l.nextKind == 'first_call' && at.toUtc().difference(now.toUtc()) <= const Duration(hours: 1)) {
    return (words: 'Call by ${compactClock(at)}', tone: DueTone.soon);
  }
  if (l.stage == 'survey_booked' && l.nextKind == 'assign_visit') return (words: 'No executive yet', tone: DueTone.soon);
  final valid = l.quoteValidUntil;
  if (valid != null && l.stage == 'quote_sent') {
    final left = DateTime.utc(valid.year, valid.month, valid.day).difference(_officeToday(now)).inDays;
    if (left < 0) return (words: 'Quote expired ${dateWords(valid, now)}', tone: DueTone.late);
    if (left <= 3) return (words: 'Quote valid until ${dateWords(valid, now)}', tone: DueTone.soon);
  }
  // the technical check beside the quote, past its limit, in its owner's name (note 26)
  if (l.checkLate && l.checkAt != null) {
    final late = lateWords(_minutesLate(l.checkAt!, now));
    return (words: l.checkOwnerName == null ? 'Technical check, $late' : 'Check: ${l.checkOwnerName}, $late', tone: DueTone.late);
  }
  return (words: 'On track', tone: DueTone.plain);
}

DateTime _officeToday(DateTime now) {
  final d = officeDayOf(now);
  return DateTime.utc(d.year, d.month, d.day);
}

/// "R-118, valid until 15 Nov" for the Quote cell; null with no quote sent.
String? quoteWords(QueueLead l, DateTime now) {
  final no = l.quoteNo;
  if (no == null) return null;
  final valid = l.quoteValidUntil;
  return valid == null ? no : '$no, until ${dateWords(valid, now)}';
}

/// A line under the name in the Windows table: "Sikandra · bill ₹1,900 a month · JustDial", with the
/// quote once one is sent ("R-112, until 8 Nov").
String tableLine(QueueLead l, DateTime now) {
  final bill = l.monthlyBill;
  final kw = l.suggestedKw;
  return _join([
    l.area,
    if (bill != null && bill > 0) 'bill ${rupeeWords(bill)} a month' else if (kw != null && kw > 0) '${_plain(kw)} kW',
    sourceShort(l.source),
    quoteWords(l, now),
  ]);
}

String _plain(double n) => n == n.roundToDouble() ? n.round().toString() : n.toString();

/// Rupees with Indian grouping: 185000 is "₹1,85,000".
String rupeeWords(num amount) {
  final whole = amount.round().abs().toString();
  String grouped;
  if (whole.length <= 3) {
    grouped = whole;
  } else {
    final head = whole.substring(0, whole.length - 3);
    final tail = whole.substring(whole.length - 3);
    final parts = <String>[];
    for (var i = head.length; i > 0; i -= 2) {
      parts.insert(0, head.substring(i - 2 < 0 ? 0 : i - 2, i));
    }
    grouped = '${parts.join(',')},$tail';
  }
  return '${amount < 0 ? '-' : ''}₹$grouped';
}

// ------------------------------------------------------------------ the duplicate card

/// "Quote sent · with Aryan · Sikandra", "Nurture · with Anjali · Kamla Nagar", "Won · Job STG-2026-045".
String matchLine(PhoneMatch m) {
  final state = switch (m.status) {
    'open' => stageWords(m.stage),
    'won' => m.jobNo == null ? 'Won' : 'Won · Job ${jobNoWords(m.jobNo!)}',
    _ => statusWords(m.status),
  };
  final who = m.workerName;
  return _join([state, if (who != null && m.status != 'won') 'with $who', m.area]);
}

// ------------------------------------------------------------------ Needs attention

const attentionTitles = {
  'first_call_late': 'First calls late',
  'hot_quiet': 'Hot leads not touched',
  'visit_disputed': 'Visits disputed',
  'concern_open': 'Concerns still open',
  'attempt_overdue': 'Follow-ups overdue',
  'outcome_missing': 'Calls waiting for an outcome',
  'survey_unassigned': 'Surveys without an executive',
  'visit_no_result': 'Meetings left open, no result',
  'quote_late': 'Quotes late',
  'quote_request_late': 'Quote requests late',
  'check_late': 'Technical checks late',
  'no_next_action': 'No next action',
  'unlogged_calls': 'Calls not logged today',
};

String attentionTitle(String kind) => wordFor(attentionTitles, kind);

/// The line under a Needs attention row: whose it is and when it was due.
String attentionLine(AttentionItem i, DateTime now) {
  if (i.kind == 'unlogged_calls') {
    final n = i.count;
    return n == null ? 'Calls today with no outcome' : (n == 1 ? '1 call today with no outcome' : '$n calls today with no outcome');
  }
  if (i.kind == 'visit_no_result') {
    final due = i.dueAt;
    return _join([
      if (i.ownerName != null) 'with ${i.ownerName}',
      if (due != null) 'closed by Arka ${sameOfficeDay(due, now) ? 'at ${compactClock(due)}' : dayWord(due, now)}',
      'give its result',
    ]);
  }
  // Build 20 (section 25): fixed short labels, the kind only
  if (i.kind == 'concern_open') {
    final c = i.concern;
    return _join([if (i.ownerName != null) 'with ${i.ownerName}', 'Concern: ${(concernWords[c] ?? c ?? 'other').toLowerCase()}']);
  }
  if (i.kind == 'visit_disputed') {
    final due = i.dueAt;
    return _join([if (i.ownerName != null) 'visit by ${i.ownerName}', if (due != null) dayWord(due, now), 'Disputed']);
  }
  if (i.kind == 'hot_quiet') {
    final t = i.touchedAt;
    return _join([
      if (i.ownerName != null) 'with ${i.ownerName}',
      t == null ? 'never touched' : 'no touch since ${sameOfficeDay(t, now) ? compactClock(t) : dayWord(t, now)}',
    ]);
  }
  final due = i.dueAt;
  return _join([
    if (i.ownerName != null) 'with ${i.ownerName}',
    if (due != null) 'was due ${sameOfficeDay(due, now) ? compactClock(due) : dayWord(due, now)}',
  ]);
}

// ------------------------------------------------------------------ Needs attention, the jobs side (Build 15)

const jobAttentionTitles = {
  'step_late': 'Steps late',
  'wait_overdue': 'Waits past their days',
  'issue_open': 'Open issues',
};

String jobAttentionTitle(String kind) => wordFor(jobAttentionTitles, kind);

/// "Akansha · Agreement made · Job 1043": whose it is, the step and the job, with the database's words.
String jobAttentionLine(JobAttentionItem i) => _join([
      if (i.ownerName != null) 'with ${i.ownerName}',
      i.stepTitle,
      if (i.jobNo != null) 'Job ${jobNoWords(i.jobNo!)}',
      i.detailWords,
    ]);

/// The tag on a row: "3 days late" for a step, "2 days over" for a wait, "Open 4 days" for an issue.
String jobAttentionTag(JobAttentionItem i) {
  final n = i.lateDays;
  String days(int d) => d == 1 ? '1 day' : '$d days';
  return switch (i.kind) {
    'issue_open' => n <= 0 ? 'Open today' : 'Open ${days(n)}',
    'wait_overdue' => n <= 0 ? 'Due today' : '${days(n)} over',
    _ => n <= 0 ? 'Due today' : '${days(n)} late',
  };
}
