import 'dart:math' as math;

import 'leads_models.dart';
import 'leads_time.dart';
import 'leads_words.dart';

// The lead page's rules in plain Dart, without widgets, so they can be tested: the next action's words,
// the proposal and what Save sends, the activity's folding, eligibility, the win checklist and the size
// suggestion. The screens (lead_page_*.dart and the sheets) only lay these out.

// ====================================================================== next action words

/// The follow-up plan a task belongs to, in a phrase: "follow-up 2 of 4 after the quote". Null without a
/// plan.
String? cadenceLabel(String? cadence, int? step, int? of) {
  if (cadence == null) return null;
  final n = step == null ? '' : (of == null ? ' $step' : ' $step of $of');
  return switch (cadence) {
    'speed_to_lead' => 'first contact, try$n',
    'qualification' => 'qualifying call$n',
    'visit_confirmation' => 'confirm the visit',
    'proposal' => 'follow-up$n after the quote',
    'nurture' => 'nurture check-in',
    _ => null,
  };
}

/// What a task is for when it has no plan: "call back requested" for a call back.
String? kindLabel(String kind) => switch (kind) {
      'first_call' => 'first call',
      'understand_call' => 'understand what they want',
      'call_back' => 'call back requested',
      'call_before_visit' => 'call before the visit',
      'find_number' => 'find a working number',
      'follow_up' => 'follow-up',
      'quote' => 'make the quote',
      'visit' => 'the survey visit',
      'assign_visit' => 'pick who goes to the visit',
      _ => null,
    };

/// A phrase with a capital: "Follow-up 2 of 4 after the quote".
String capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// The next action type in words, with the customer: "Call Ritu", "WhatsApp Ritu", "Site visit at Ritu's".
String actionWithName(String action, String firstName) => switch (action) {
      'call' => 'Call $firstName',
      'whatsapp' => 'WhatsApp $firstName',
      'site_visit' => "Site visit at $firstName's",
      'office_meeting' => '$firstName at the office',
      'quote' => 'Quote for $firstName',
      _ => firstName,
    };

/// The next action card's line under the time: "Call Ritu: follow-up 2 of 4 after the quote".
String nextActionTitle(LeadTask task, LeadRow lead) {
  final label = task.isRevise ? 'revise the quote' : (cadenceLabel(task.cadence, task.cadenceStep, task.cadenceOf) ?? kindLabel(task.kind));
  final action = task.actionKey;
  if (action == 'other') return shortStep(task.title, lead.name);
  return label == null ? actionWithName(action, lead.firstName) : '${actionWithName(action, lead.firstName)}: $label';
}

/// Build 19 (solution, section 23): the next action in a few words with the customer's first name: "Call Pooja".
String nextActionShort(LeadTask task, LeadRow lead) {
  if (task.isRevise) return 'Revise the quote';
  final action = task.actionKey;
  if (action == 'other') return shortStep(task.title, lead.name);
  if (task.kind == 'collect_booking') return 'Collect the booking';
  return actionWithName(action, lead.firstName);
}

/// The step under it, as a label: "Follow-up 2 of 4 after the quote", "First call"; null when there is none.
String? nextPurpose(LeadTask task) {
  if (task.kind == 'collect_booking') return 'The booking amount with its receipt';
  final label = cadenceLabel(task.cadence, task.cadenceStep, task.cadenceOf) ?? kindLabel(task.kind);
  return label == null || label.isEmpty ? null : capital(label);
}

/// Whose it is, only when it is not yours ("Aryan's", "Office queue"), the tries today and the cover; null when
/// there is nothing to say. How it came (given by, the plan's step) is on Activity.
String? nextWhoseShort(LeadTask task, {required String owner, String? cover, required bool mine}) {
  final parts = [
    if (!mine) task.ownerId == null ? 'Office queue' : "$owner's",
    if (task.tries > 0) '${task.tries} ${task.tries == 1 ? 'try' : 'tries'} today',
    if (cover != null) '$cover covers it today',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// The tag beside the next action: how late, or how soon.
({String text, String status}) dueTag(DateTime due, {required DateTime now}) {
  final late = OfficeTime.late(due, now: now);
  if (late != null) return (text: late, status: 'late');
  final minutes = due.difference(now).inMinutes;
  final days = OfficeTime.daysBetween(OfficeTime.wall(now), OfficeTime.wall(due));
  if (days == 0) return (text: minutes < 60 ? 'In $minutes min' : 'Today', status: 'ok');
  if (days == 1) return (text: 'Tomorrow', status: 'out');
  return (text: 'In $days days', status: 'out');
}

/// "Fri 6 Nov, 11:00 am": the time of a next action as the card shows it.
String nextWhen(DateTime due, {required DateTime now}) => OfficeTime.dayAndTime(due, now: now);

/// Whose late work it is and how late (note 28): "Aryan, 2 days late", "Office queue, 1 h late", or "2 h
/// late" when nobody is named. Null while it is not due.
String? lateFor(String? who, DateTime due, {required DateTime now}) {
  final late = OfficeTime.late(due, now: now);
  if (late == null) return null;
  final words = late == 'Due now' ? 'due now' : late;
  final name = (who ?? '').trim();
  return name.isEmpty ? capital(words) : '$name, $words';
}

/// The late next action waits on the customer, not on us: a call tried today that nobody answered.
bool customerWait(LeadTask task) => task.isCall && task.tries > 0;

/// The tag of an open lead's next action (note 28): late and ours names the person and how late, late and
/// waiting on the customer says so, otherwise On track. [who] is the next action owner's name, or null
/// for the office queue.
({String text, String status}) nextStatusTag(LeadTask task, {required String? who, required DateTime now}) {
  final late = lateFor(task.ownerId == null ? 'Office queue' : who, task.dueAt, now: now);
  if (late == null) return (text: 'On track', status: 'ok');
  if (customerWait(task)) return (text: 'Waiting on customer', status: 'cust');
  return (text: late, status: 'late');
}

/// "Aryan's · she decides with her husband by Friday · 2 tries today": whose it is and why.
String nextWhose(LeadTask task, {required String owner, String? cover}) => [
      task.ownerId == null ? 'Office queue' : "$owner's",
      if ((task.reason ?? '').trim().isNotEmpty) task.reason!.trim(),
      if (task.tries > 0) '${task.tries} ${task.tries == 1 ? 'try' : 'tries'} today',
      if (cover != null) '$cover covers it today',
    ].join(' · ');

// ====================================================================== the next action: a choice and Save

/// The next action types that have a time and become a task (Collect the booking since Build 18).
const timedTypes = {'call', 'whatsapp', 'office_meeting', 'quote', 'collect_booking'};

/// What someone picked as the next action: a type with its time and owner, or a close.
class NextChoice {
  const NextChoice({required this.type, this.at, this.ownerId, this.until, this.reason, this.note});

  /// The proposal as it is (one tap to accept).
  factory NextChoice.fromProposal(NextProposal p) => p.closes
      ? NextChoice(type: p.close == 'nurture' ? 'nurture' : p.close!, until: p.until, reason: p.why)
      : NextChoice(type: p.type ?? 'call', at: p.at, ownerId: p.ownerId);

  /// The task that carries the lead now, as a choice to change.
  factory NextChoice.fromTask(LeadTask t) => NextChoice(type: t.actionKey == 'other' ? 'call' : t.actionKey, at: t.dueAt, ownerId: t.ownerId);

  /// `call` `whatsapp` `site_visit` `office_meeting` `quote`, or a close: `nurture` `lost` `disqualified`
  /// `won`.
  final String type;

  /// When (a moment), for the types with a time.
  final DateTime? at;
  final String? ownerId;

  /// Nurture until (a plain day).
  final DateTime? until;

  /// Why it moves, or why it closes.
  final String? reason;

  /// Lost: anything else, in the person's words.
  final String? note;

  bool get timed => timedTypes.contains(type);
  bool get closes => type == 'nurture' || type == 'lost' || type == 'disqualified' || type == 'won';

  /// Done by its own action before the log: the visit is booked, the job is made.
  bool get ownAction => type == 'site_visit' || type == 'won';

  NextChoice copyWith({String? type, DateTime? at, String? ownerId, DateTime? until, String? reason, String? note, bool clearReason = false}) => NextChoice(
        type: type ?? this.type,
        at: at ?? this.at,
        ownerId: ownerId ?? this.ownerId,
        until: until ?? this.until,
        reason: clearReason ? null : (reason ?? this.reason),
        note: note ?? this.note,
      );
}

bool _sameMinute(DateTime? a, DateTime? b) =>
    a != null && b != null && a.toUtc().difference(b.toUtc()).inMinutes.abs() < 1;

/// Whether the choice is the proposal unchanged (then no reason is needed).
bool sameAsProposal(NextChoice c, NextProposal? p) {
  if (p == null) return false;
  if (p.closes) return c.type == p.close && (c.until == null || p.until == null || OfficeTime.dayKey(c.until!) == OfficeTime.dayKey(p.until!));
  if (c.type == 'site_visit') return p.type == 'site_visit';
  return c.type == p.type && _sameMinute(c.at, p.at) && (c.ownerId == null || c.ownerId == p.ownerId);
}

/// Whether the choice is the current task unchanged.
bool sameAsTask(NextChoice c, LeadTask? t) =>
    t != null && c.type == t.actionKey && _sameMinute(c.at, t.dueAt) && (c.ownerId == null || c.ownerId == t.ownerId);

/// lead_log's p_next for a choice (docs/build-14.md, lead_log in detail). Null for a visit or Won, which
/// go through their own action first.
Map<String, dynamic>? nextPayload(NextChoice c, NextProposal? proposal) {
  final same = sameAsProposal(c, proposal);
  final reason = (c.reason ?? '').trim();
  switch (c.type) {
    case 'call':
    case 'whatsapp':
    case 'office_meeting':
    case 'quote':
    case 'collect_booking':
      return {
        'type': c.type,
        'at': c.at?.toUtc().toIso8601String(),
        'owner': c.ownerId,
        'reason': same || reason.isEmpty ? null : reason,
        'proposed': same,
      };
    case 'nurture':
      return {
        'close': 'nurture',
        'until': c.until == null ? null : OfficeTime.dayKey(c.until!),
        'reason': reason.isNotEmpty ? reason : proposal?.why,
      };
    case 'lost':
      return {'close': 'lost', 'reason': reason, if ((c.note ?? '').trim().isNotEmpty) 'note': c.note!.trim()};
    case 'disqualified':
      return {'close': 'disqualified', 'reason': reason};
    default:
      return null;
  }
}

/// What stops Save, in words; null when the choice can be saved. [against] is what it changes: the
/// proposal after a call, or the current task on the card; a change needs a reason.
String? nextProblem(NextChoice? c, {required DateTime now, NextProposal? proposal, LeadTask? current, bool needed = true}) {
  if (c == null) return needed ? 'Pick the next action.' : null;
  final reason = (c.reason ?? '').trim();
  if (c.timed) {
    if (c.at == null) return 'Pick when.';
    if (!c.at!.isAfter(now)) return 'That time has passed. Pick a later time.';
  }
  if (c.type == 'nurture') {
    if (c.until == null) return 'Pick until when.';
    if (!c.until!.isAfter(OfficeTime.todayOf(now))) return 'Pick a day after today.';
  }
  if ((c.type == 'lost' || c.type == 'disqualified') && reason.isEmpty) return 'Give the reason.';
  final changed = proposal != null ? !sameAsProposal(c, proposal) : (current != null && !sameAsTask(c, current));
  if (changed && (c.timed || c.type == 'nurture' || c.type == 'site_visit') && reason.isEmpty) return 'Pick why it moves.';
  return null;
}

/// How Change on the card saves: move the task (same type), log a new next action (another type, or a
/// close), or book the visit first.
sealed class ChangePlan {
  const ChangePlan();
}

/// task_move: the same follow-up at another time, or to another person. [kind] is how it moves (Build 18):
/// `customer` `mine` `waiting`, from the reason picked; null leaves it to the reason.
class MovePlan extends ChangePlan {
  const MovePlan({required this.task, required this.at, required this.reason, this.owner, this.kind});
  final String task;
  final DateTime at;
  final String reason;
  final String? owner;
  final String? kind;
}

/// lead_log with p_next (and p_task, which closes the task it replaces).
class LogPlan extends ChangePlan {
  const LogPlan({required this.next, required this.note, this.task});
  final Map<String, dynamic> next;
  final String note;
  final String? task;
}

/// Book the visit (survey_book), then close the task it replaces with lead_log and no p_next.
class VisitPlan extends ChangePlan {
  const VisitPlan({required this.note, this.task});
  final String note;
  final String? task;
}

/// The Won page makes the job; nothing else to save.
class WonPlan extends ChangePlan {
  const WonPlan();
}

/// [proposal] is what the plan proposed when the lead had no next action (then taking it as it is needs
/// no reason).
ChangePlan changePlan(LeadTask? current, NextChoice c, {required DateTime now, NextProposal? proposal}) {
  final reason = (c.reason ?? '').trim();
  if (c.type == 'won') return const WonPlan();
  if (c.type == 'site_visit') return VisitPlan(task: current?.id, note: reason.isEmpty ? 'Next action: the site visit.' : 'Next action: the site visit. $reason.');
  if (current != null && c.timed && c.type == current.actionKey && !current.isVisitTask && c.at != null) {
    return MovePlan(
      task: current.id,
      at: c.at!,
      reason: reason,
      owner: c.ownerId != null && c.ownerId != current.ownerId ? c.ownerId : null,
      kind: LeadWords.moveKinds[reason],
    );
  }
  final what = switch (c.type) {
    'nurture' => 'Nurture until ${c.until == null ? 'a date' : OfficeTime.date(c.until!, now: now)}',
    'lost' => 'Lost',
    'disqualified' => 'Disqualified',
    _ => '${LeadWords.of(LeadWords.actionVerbs, c.type)}, ${c.at == null ? '' : OfficeTime.dayAndTime(c.at!, now: now)}',
  };
  return LogPlan(
    next: nextPayload(c, current == null ? proposal : null)!,
    task: current?.id,
    note: reason.isEmpty ? 'Next action: $what.' : 'Next action: $what. $reason.',
  );
}

/// The quick times on the Next action sheet: tomorrow, three working days on, a week on (at the follow-up
/// time, on working days), and the label of each ("Tomorrow, 11 am", "Thu, 11 am", "Next week").
List<({String label, DateTime at})> quickTimes({required DateTime now, required ({int hour, int minute}) time}) {
  final today = OfficeTime.todayOf(now);
  final tomorrow = OfficeTime.nextWorkingDay(today);
  final third = OfficeTime.workingDaysAfter(today, 3);
  var week = DateTime(today.year, today.month, today.day + 7);
  if (week.weekday == DateTime.sunday) week = DateTime(week.year, week.month, week.day + 1);
  final t = OfficeTime.clockShort(DateTime(2000, 1, 1, time.hour, time.minute));
  String day(DateTime d) => OfficeTime.daysBetween(today, d) == 1 ? 'Tomorrow' : OfficeTime.dayWord(d, now: now).substring(0, 3);
  return [
    (label: '${day(tomorrow)}, $t', at: OfficeTime.at(tomorrow, time.hour, time.minute)),
    (label: '${day(third)}, $t', at: OfficeTime.at(third, time.hour, time.minute)),
    (label: 'Next week', at: OfficeTime.at(week, time.hour, time.minute)),
  ];
}

// ====================================================================== what the customer said (note 24)

/// Whether the plan's proposal (lead_next_proposal with p_said) is the follow-up a pick stands for: a call
/// for Thinking about it, a close to Nurture for Not interested.
bool proposalFitsSaid(String said, NextProposal p) => switch (said) {
      'thinking' => (p.closes && p.close == 'nurture') || (!p.closes && p.type == 'call' && p.at != null),
      'not_interested' => p.closes && p.close == 'nurture',
      'wants_visit' => !p.closes && p.type == 'site_visit',
      'wants_quote' => !p.closes && p.type == 'quote',
      'family_money' || 'comparing' => !p.closes && p.type == 'call' && p.at != null,
      'ready_to_book' => !p.closes && p.type == 'collect_booking',
      _ => false,
    };

/// The picks whose next action needs a day picked in the sheet: the day they gave, the day they decide
/// (when the plan does not know it), the day to collect the booking.
bool saidNeedsDay(String? said, NextProposal? p) =>
    said == 'call_later' || said == 'ready_to_book' || (said == 'thinking' && p != null && !p.closes && p.at == null);

/// The next follow-up one quick pick after a connected call leads to (note 24; eight picks since Build 18):
/// - Ready to book: Collect the booking on the day picked ([callAt]), within 3 days; null until picked.
/// - Wants a visit: the site visit, booked next (the booking page opens on Save).
/// - Wants a quote or a new price: the plan's quote, else the quote tomorrow.
/// - Thinking it over: the plan's call on the day they decide (or Nurture past 30 days); when the plan does
///   not know the day, the day picked ([callAt]); null until then.
/// - Waiting on family or money: a call in 2 working days; comparing: a call the next working day (or the
///   plan's).
/// - Call me on a day: a call at the day and time the customer asked for ([callAt]); null until it is picked.
/// - Not interested: Nurture ([until], three months by default, or the plan's date), or Lost ([close]
///   `lost`, with the [reason]).
/// A follow-up that is not the plan's carries the pick as its reason, so it needs no other.
NextChoice? saidChoice(
  String said, {
  NextProposal? proposal,
  required DateTime now,
  ({int hour, int minute}) followUp = (hour: 11, minute: 0),
  DateTime? callAt,
  String close = 'nurture',
  DateTime? until,
  String? reason,
}) {
  final fits = proposal != null && proposalFitsSaid(said, proposal);
  final why = LeadWords.saidReasons[said];
  NextChoice callIn(int days) {
    final day = OfficeTime.workingDaysAfter(OfficeTime.todayOf(now), days);
    return NextChoice(type: 'call', at: OfficeTime.at(day, followUp.hour, followUp.minute), ownerId: proposal?.ownerId, reason: why);
  }

  switch (said) {
    case 'ready_to_book':
      if (callAt == null) return null;
      return NextChoice(type: 'collect_booking', at: callAt, ownerId: proposal?.ownerId, reason: why);
    case 'wants_visit':
      return NextChoice(type: 'site_visit', reason: fits ? null : why);
    case 'wants_quote':
      if (fits) return NextChoice.fromProposal(proposal);
      final day = OfficeTime.nextWorkingDay(OfficeTime.todayOf(now));
      return NextChoice(type: 'quote', at: OfficeTime.at(day, followUp.hour, followUp.minute), ownerId: proposal?.ownerId, reason: why);
    case 'family_money':
      return fits ? NextChoice.fromProposal(proposal) : callIn(2);
    case 'comparing':
      return fits ? NextChoice.fromProposal(proposal) : callIn(1);
    case 'thinking':
      if (fits && callAt == null) return NextChoice.fromProposal(proposal);
      if (callAt == null) return null;
      return NextChoice(type: 'call', at: callAt, ownerId: proposal?.ownerId, reason: why);
    case 'call_later':
      if (callAt == null) return null;
      return NextChoice(type: 'call', at: callAt, ownerId: proposal?.ownerId, reason: why);
    case 'not_interested':
      final typed = (reason ?? '').trim();
      if (close == 'lost') return NextChoice(type: 'lost', reason: typed.isEmpty ? null : typed);
      if (fits && until == null) return NextChoice.fromProposal(proposal);
      final today = OfficeTime.todayOf(now);
      return NextChoice(type: 'nurture', until: until ?? DateTime(today.year, today.month + 3, today.day), reason: typed.isEmpty ? why : typed);
  }
  return null;
}

// ====================================================================== the activity

enum ActivityFilter { key, calls, visits, changes, everything }

/// One row of the activity: a line (with the line it was merged with), or the day's tries folded into one.
sealed class ActivityItem {
  const ActivityItem();
  DateTime get at;
}

class ActivityLine extends ActivityItem {
  const ActivityLine(this.line, {this.merged});
  final TimelineLine line;

  /// A line shown in the same row: the visit booked with the hand-off at the same moment.
  final TimelineLine? merged;

  @override
  DateTime get at => line.at;
}

class ActivityFold extends ActivityItem {
  const ActivityFold(this.lines);

  /// The day's unanswered tries, newest first.
  final List<TimelineLine> lines;

  @override
  DateTime get at => lines.first.at;
}

/// Build 16 (solution section 11 B): one visit, one line. The visit's steps (confirmed, on the way, reached,
/// the meeting and its end) fold into one line, "Site visit 31 Oct, 42 min, Verified", with the steps inside.
class ActivityVisit extends ActivityItem {
  const ActivityVisit(this.lines);

  /// The visit's step lines, newest first.
  final List<TimelineLine> lines;

  @override
  DateTime get at => lines.first.at;
}

/// A step line of a visit: written about the booking (survey_bookings), not the booking itself, which shows
/// with the hand-off.
bool isVisitStep(TimelineLine l) =>
    l.kind == 'survey' && l.refTable == 'survey_bookings' && l.refId != null && !l.summary.startsWith('Visit booked');

/// "Site visit 31 Oct, 42 min, Verified": from the meeting's end line when there is one.
String visitFoldTitle(List<TimelineLine> lines) {
  final day = OfficeTime.dayWord(OfficeTime.dayOf(OfficeTime.wall(lines.last.at)), now: lines.first.at);
  final end = firstOr(lines, (l) => l.summary.startsWith('Meeting ended'));
  if (end == null) return 'Site visit $day';
  final m = RegExp(r'Meeting ended, (\d+) min, (verified|not verified)').firstMatch(end.summary);
  if (m == null) return 'Site visit $day';
  return 'Site visit $day, ${m[1]} min, ${m[2] == 'verified' ? 'Verified' : 'Not verified'}';
}

class ActivityDay {
  const ActivityDay(this.day, this.items);

  /// The office day (a plain day).
  final DateTime day;
  final List<ActivityItem> items;
}

class ActivityView {
  const ActivityView(this.days, this.hidden);
  final List<ActivityDay> days;

  /// Lines not shown one by one under this filter (Show everything: 9 more).
  final int hidden;
}

/// A call nobody spoke on: an unanswered try, or a call under the talk line (detail.try). A missed call
/// from the customer is never one.
bool isTry(TimelineLine l) =>
    l.kind == 'call' && l.result != 'missed' && (l.detail['try'] == true || LeadWords.unanswered.contains(l.result));

/// The talk time of a call line, from the call log when it is known.
int? lineSeconds(TimelineLine l) => readInt(l.detail['seconds']);

/// A stage line written at the same moment as the event that moved the stage (the quote, the survey):
/// that event already says it.
bool _coincides(TimelineLine stage, List<TimelineLine> all) => all.any((o) =>
    o.kind != 'stage' && o.id != stage.id && o.at.difference(stage.at).inSeconds.abs() <= 90);

Set<ActivityFilter> _filters(TimelineLine l, List<TimelineLine> all) {
  switch (l.kind) {
    case 'call':
      return isTry(l) ? {ActivityFilter.calls} : {ActivityFilter.key, ActivityFilter.calls};
    case 'visit':
    case 'survey':
    case 'site_check':
    case 'office_visit':
      return {ActivityFilter.key, ActivityFilter.visits};
    case 'feedback':
      return l.result == 'no_answer' ? {ActivityFilter.calls} : {ActivityFilter.key, ActivityFilter.calls};
    case 'stage':
      return _coincides(l, all) ? {ActivityFilter.changes} : {ActivityFilter.key, ActivityFilter.changes};
    case 'assigned':
    case 'status':
      return {ActivityFilter.key, ActivityFilter.changes};
    case 'details':
    case 'reminder':
    case 'next_action':
    case 'task':
    case 'requirement':
      return {ActivityFilter.changes};
    case 'note':
    case 'whatsapp':
    case 'quote':
    case 'won':
    case 'help':
    case 'enquiry':
    case 'created':
    case 'payment':
      return {ActivityFilter.key};
    default:
      return l.byStaff == null ? {ActivityFilter.changes} : {ActivityFilter.key};
  }
}

/// The visit booked together with the hand-off (the same person within a minute and a half): one row.
TimelineLine? _bookingWith(TimelineLine assigned, List<TimelineLine> all) => firstOr(
    all,
    (o) =>
        o.kind == 'survey' &&
        o.refTable == 'survey_bookings' &&
        o.summary.startsWith('Visit booked') &&
        o.byStaff == assigned.byStaff &&
        o.at.difference(assigned.at).inSeconds.abs() <= 90);

/// The activity under a filter: key events by day with the day's tries folded into one line, or every
/// line of one sort, or everything.
ActivityView buildActivity(List<TimelineLine> timeline, ActivityFilter filter) {
  final all = [...timeline]..sort(TimelineLine.newestFirst);
  final shown = <ActivityItem>[];
  var individual = 0;
  final mergedIds = <int>{};
  final folds = <String, List<TimelineLine>>{};

  if (filter == ActivityFilter.key) {
    for (final l in all) {
      if (l.kind == 'assigned') {
        final b = _bookingWith(l, all);
        if (b != null) mergedIds.add(b.id);
      }
    }
  }

  for (final l in all) {
    if (filter == ActivityFilter.everything) {
      shown.add(ActivityLine(l));
      individual++;
      continue;
    }
    if (filter == ActivityFilter.key && isTry(l)) {
      final day = OfficeTime.dayKey(OfficeTime.wall(l.at));
      final fold = folds[day];
      if (fold == null) {
        final list = [l];
        folds[day] = list;
        shown.add(ActivityFold(list));
      } else {
        fold.add(l);
      }
      continue;
    }
    if (mergedIds.contains(l.id)) continue;
    if (!_filters(l, all).contains(filter)) continue;
    if ((filter == ActivityFilter.key || filter == ActivityFilter.visits) && isVisitStep(l)) {
      final key = 'visit:${l.refId}';
      final fold = folds[key];
      if (fold == null) {
        final list = [l];
        folds[key] = list;
        shown.add(ActivityVisit(list));
      } else {
        fold.add(l);
      }
      individual++;
      continue;
    }
    final merged = filter == ActivityFilter.key && l.kind == 'assigned' ? _bookingWith(l, all) : null;
    shown.add(ActivityLine(l, merged: merged));
    individual += merged == null ? 1 : 2;
  }

  final days = <ActivityDay>[];
  for (final item in shown) {
    final day = OfficeTime.dayOf(OfficeTime.wall(item.at));
    if (days.isEmpty || days.last.day != day) {
      days.add(ActivityDay(day, [item]));
    } else {
      days.last.items.add(item);
    }
  }
  return ActivityView(days, all.length - individual);
}

/// "10:05 and 10:50 am", "10:05 am and 4:30 pm", "9:10, 10:05 and 10:50 am": the times of the day's tries,
/// earliest first.
String foldTimes(List<TimelineLine> lines) {
  final walls = [for (final l in lines) OfficeTime.wall(l.at)]..sort();
  if (walls.isEmpty) return '';
  final samePart = walls.every((w) => (w.hour < 12) == (walls.first.hour < 12));
  final parts = [
    for (var i = 0; i < walls.length; i++)
      samePart && i < walls.length - 1 ? OfficeTime.clock(walls[i]).replaceAll(RegExp(r' (am|pm)$'), '') : OfficeTime.clock(walls[i]),
  ];
  if (parts.length == 1) return parts.single;
  return '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
}

/// "2 tries, no answer" or "3 tries: no answer, busy".
String foldTitle(List<TimelineLine> lines) {
  final n = lines.length;
  final results = <String>[];
  for (final l in lines.reversed) {
    final w = l.detail['try'] == true && !LeadWords.unanswered.contains(l.result) ? 'under the talk line' : LeadWords.of(LeadWords.callResults, l.result ?? 'no_answer').toLowerCase();
    if (!results.contains(w)) results.add(w);
  }
  final count = '$n ${n == 1 ? 'try' : 'tries'}';
  return results.length == 1 ? '$count, ${results.single}' : '$count: ${results.join(', ')}';
}

// ====================================================================== where it stands

/// One line of "where it stands" under the next action: Last contact, Waiting on.
class StandLine {
  const StandLine(this.label, this.value, this.tone);
  final String label;
  final String value;

  /// `ok` (green: contact), `cust` (amber: waiting on the customer), `out` (blue: someone outside or
  /// helping), `wait` (gray: on us, in time), `late` (red: on us, past its time).
  final String tone;
}

/// The qualifying answers still missing (note 25): the database's list when it sends one, else worked out
/// from the lead.
List<String> leadMissing(LeadRow lead) => lead.missing ?? missingAnswers(lead);

/// "the bill, the DISCOM and how they pay": the missing answers in plain words, at most three named and
/// the rest counted ("and 4 more"). Empty for none.
String missingWords(List<String> keys) {
  final words = [for (final k in keys) LeadWords.missingWords[k] ?? LeadWords.plain(k).toLowerCase()];
  if (words.isEmpty) return '';
  if (words.length <= 3) {
    return words.length == 1 ? words.single : '${words.sublist(0, words.length - 1).join(', ')} and ${words.last}';
  }
  return '${words.take(3).join(', ')} and ${words.length - 3} more';
}

/// The open technical check as the card says it (note 26), who, when and how late: "Saurav, technical
/// check Tue 3 Nov · 8 days late", or "Saurav, technical check Fri 6 Nov, 11:00 am" while it is not due.
String checkWords(SiteCheck check, {required String who, required DateTime now}) {
  final late = OfficeTime.late(check.checkAt, now: now);
  if (late == null) return '$who, technical check ${OfficeTime.dayAndTime(check.checkAt, now: now)}';
  return '$who, technical check ${OfficeTime.shortDay(check.checkAt)} · ${late == 'Due now' ? 'due now' : late}';
}

/// The newest contact with the customer: a connected call, a visit, an office visit or a WhatsApp chat.
TimelineLine? lastContact(List<TimelineLine> timeline) => firstOr(
    [...timeline]..sort(TimelineLine.newestFirst),
    (l) =>
        (l.kind == 'call' && (l.result == 'talked' || l.result == 'call_back') && l.detail['try'] != true) ||
        (l.kind == 'visit' && l.result == 'met') ||
        l.kind == 'office_visit' ||
        l.kind == 'whatsapp' ||
        (l.kind == 'survey' && l.refTable == 'surveys'));

/// What [staffId] last picked as where the customer stands (the said of a call or a visit), in words.
String? saidBy(LeadPage page, String? staffId) {
  if (staffId == null) return null;
  for (final t in [...page.timeline]..sort(TimelineLine.newestFirst)) {
    if (t.byStaff != staffId) continue;
    final s = t.detail['said'];
    if (s is String && LeadWords.said.containsKey(s)) return LeadWords.said[s];
  }
  return null;
}

List<StandLine> whereItStands(LeadPage page, {required DateTime now, required String Function(String? id) name}) {
  final lead = page.lead;
  final out = <StandLine>[];
  final last = lastContact(page.timeline);
  if (last != null) {
    final seconds = lineSeconds(last);
    final how = switch (last.kind) {
      'call' => seconds == null ? 'connected' : 'spoke ${talkTime(seconds)}',
      'visit' => 'met at the visit',
      'survey' => 'the survey',
      'office_visit' => 'came to the office',
      'whatsapp' => 'on WhatsApp',
      _ => '',
    };
    out.add(StandLine('Last contact', [OfficeTime.happened(last.at, now: now), if (how.isNotEmpty) how].join(' · '), 'ok'));
  } else if (lead.isOpen) {
    out.add(const StandLine('Last contact', 'Not reached yet', 'wait'));
  }
  if (!lead.isOpen) return out;
  // Build 20 (section 25): the two views when the feedback call found a concern ("Aryan: thinking it over" beside
  // "To the office: price"), and a visit the customer says did not happen, until the CEO decides
  final concern = page.openConcern;
  if (concern != null) {
    final pick = saidBy(page, concern.executiveId);
    if (pick != null) out.add(StandLine(name(concern.executiveId).split(' ').first, pick, 'ok'));
    final what = concernWords[concern.concern] ?? 'Concern';
    final note = (concern.note ?? '').trim();
    out.add(StandLine('To the office', note.isEmpty ? what : '$what: $note', 'cust'));
  }
  final disputed = firstOr(page.feedback, (f) => f.disputed);
  if (disputed != null) {
    out.add(StandLine('Disputed', 'Visit ${OfficeTime.shortDay(disputed.madeAt)} · ${lead.firstName} says it did not happen', 'late'));
  }
  final help = page.openHelp;
  final check = page.openCheck;
  final tentative = firstOr(page.visits, (v) => v.status == 'pencilled');
  final quoteTask = firstOr(page.tasks, (t) => t.kind == 'quote');
  if (check != null) {
    // the check runs beside the quote and never holds it; Waiting on names whose it is (note 26)
    final who = check.installerId.isEmpty ? (lead.checkOwnerName ?? 'The installation team') : name(check.installerId);
    out.add(StandLine('Waiting on', checkWords(check, who: who, now: now), OfficeTime.late(check.checkAt, now: now) == null ? 'out' : 'late'));
  }
  if (help != null) {
    out.add(StandLine('Waiting on', '${name(help.toStaff)}, trying to reach ${lead.firstName}', 'out'));
  } else if (check != null) {
    // the quote is the next action already; the check above is what it waits on
  } else if (tentative != null) {
    out.add(StandLine('Waiting on', '${name(tentative.executiveId)} to confirm the visit', 'wait'));
  } else if (quoteTask != null) {
    out.add(StandLine('Waiting on', quoteTask.ownerId == null ? 'The quote, from the office queue' : 'The quote, from ${name(quoteTask.ownerId)}', 'wait'));
  } else if (lead.stage == 'quote_sent') {
    final by = lead.decidesBy;
    final valid = page.latestQuote?.validUntil;
    out.add(StandLine(
      'Waiting on',
      by != null
          ? "${lead.firstName}'s decision, by ${OfficeTime.shortDay(OfficeTime.at(by, 12, 0))}"
          : (valid != null ? "${lead.firstName}'s decision, quote valid until ${OfficeTime.date(valid, now: now)}" : "${lead.firstName}'s decision"),
      'cust',
    ));
  } else if (waitsOnBill(page)) {
    out.add(StandLine('Waiting on', "${lead.firstName}'s electricity bill", 'cust'));
  }
  return out;
}

/// The card's Waiting on names the bill: an open new or contacted lead with no bill yet and nothing else
/// it waits on first.
bool waitsOnBill(LeadPage page) {
  final lead = page.lead;
  if (!lead.isOpen || page.openHelp != null || page.openCheck != null) return false;
  if (page.visits.any((v) => v.status == 'pencilled') || page.tasks.any((t) => t.kind == 'quote') || lead.stage == 'quote_sent') return false;
  return lead.billPhotoPath == null && lead.monthlyBill == null && (lead.stage == 'new' || lead.stage == 'contacted');
}

/// What the header names as still to ask (note 25), from lead_list.missing: the bill only once, so not
/// when the card already says it waits on the bill. Empty for a closed lead.
List<String> headerMissing(LeadPage page) {
  final lead = page.lead;
  if (!lead.isOpen) return const [];
  final bill = waitsOnBill(page);
  return [for (final k in leadMissing(lead)) if (!(bill && (k == 'monthly_bill' || k == 'monthly_units'))) k];
}

// ====================================================================== eligibility under the scheme

enum EligibilityState { eligible, afterCorrections, notEligible, notKnown }

class Eligibility {
  const Eligibility(this.state, {this.corrections = const [], this.blockers = const []});
  final EligibilityState state;

  /// "Load enhancement, 3 kW to 4 kW", "Name correction".
  final List<String> corrections;

  /// What stops it: "Rented house: the scheme needs the roof owner's bill".
  final List<String> blockers;

  /// "Eligible", "Eligible after 1 correction", "Not eligible", "Eligibility not checked yet".
  String get title => switch (state) {
        EligibilityState.eligible => 'Eligible',
        EligibilityState.afterCorrections => 'Eligible after ${corrections.length} ${corrections.length == 1 ? 'correction' : 'corrections'}',
        EligibilityState.notEligible => 'Not eligible',
        EligibilityState.notKnown => 'Eligibility not checked yet',
      };
}

/// The size the job is planned for: the booked quote, else the requirement, else the suggested size.
double? plannedKw(LeadPage page) {
  final booked = firstOr(page.quotes, (q) => q.status == 'booked')?.systemKw;
  if (booked != null) return booked;
  final line = firstOr(page.activeLines, (l) => l.number('system_kw') != null)?.number('system_kw');
  if (line != null) return line;
  return page.lead.suggestedKw ?? page.survey?.recommendedKw;
}

/// Whether the lead can get the PM Surya Ghar subsidy as it stands: Eligible, Eligible after corrections
/// (load enhancement to the planned kW, a name correction on the bill; Arka adds them to the job at
/// booking) or Not eligible (a rented house, not a domestic connection, a subsidy taken before, a roof
/// that cannot take the panels). Not known until the bill's details are in.
Eligibility eligibilityOf(LeadRow lead, {SurveyFacts? survey, double? planned}) {
  final blockers = <String>[
    if (lead.ownHouse == false) "Rented house: the scheme needs the roof owner's connection",
    if (survey?.eligibility['domestic'] == false) 'Not a domestic connection',
    if (survey?.eligibility['no_earlier_subsidy'] == false) 'A subsidy was taken on this connection before',
    if (survey?.result == 'not_feasible') 'The roof cannot take the panels',
  ];
  if (blockers.isNotEmpty) return Eligibility(EligibilityState.notEligible, blockers: blockers);
  final sanctioned = lead.sanctionedKw ?? survey?.sanctionedKw;
  final corrections = <String>[
    if (sanctioned != null && planned != null && sanctioned < planned) 'Load enhancement, ${plainNumber(sanctioned)} kW to ${plainNumber(planned)} kW',
    if (lead.namesMatch == false || survey?.eligibility['names_match'] == false) 'Name correction on the bill',
  ];
  if (corrections.isNotEmpty) return Eligibility(EligibilityState.afterCorrections, corrections: corrections);
  if (sanctioned == null && lead.discom == null) return const Eligibility(EligibilityState.notKnown);
  return const Eligibility(EligibilityState.eligible);
}

String _lowerFirst(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

/// "Load enhancement, 3 kW to 4 kW; name correction on the bill".
String _corrections(List<String> items) => [for (var i = 0; i < items.length; i++) i == 0 ? items[i] : _lowerFirst(items[i])].join('; ');

/// The line under the eligibility title.
String eligibilityLine(Eligibility e, {String? discom, String? inventoryName}) {
  final at = discom == null ? '' : ' at ${LeadWords.discomShort[discom] ?? discom}';
  final who = inventoryName == null ? "the inventory manager's" : "$inventoryName's";
  final one = e.corrections.length == 1;
  return switch (e.state) {
    EligibilityState.afterCorrections =>
      '${_corrections(e.corrections)}. Arka adds ${one ? 'it' : 'them'} to the job as $who ${one ? 'step' : 'steps'}$at, started at booking.',
    EligibilityState.notEligible => '${e.blockers.join('. ')}.',
    EligibilityState.notKnown => 'Ask for the bill: the DISCOM, the sanctioned load and the name on it decide.',
    EligibilityState.eligible => 'The sanctioned load covers the plan and the bill is in the right name.',
  };
}

/// The same, short, after the title in a note: "load enhancement, 3 kW to 4 kW, as Pankaj's step at
/// Torrent from booking."
String eligibilityShort(Eligibility e, {String? discom, String? inventoryName}) {
  if (e.state != EligibilityState.afterCorrections) return _lowerFirst(eligibilityLine(e, discom: discom, inventoryName: inventoryName));
  final at = discom == null ? '' : ' at ${LeadWords.discomShort[discom] ?? discom}';
  final who = inventoryName == null ? "the inventory manager's" : "$inventoryName's";
  final one = e.corrections.length == 1;
  return '${_lowerFirst(_corrections(e.corrections))}, as $who ${one ? 'step' : 'steps'}$at from booking.';
}

// ====================================================================== size, worry, missing answers

/// The size from the bill: monthly units divided by 120 is about the kW, to the nearest half kW.
double? sizeFromUnits(int? units) {
  if (units == null || units <= 0) return null;
  return (units / 120 * 2).round() / 2;
}

/// "450 units a month suits about 4 kW, the size the survey found room for."
String? sizeLine(LeadRow lead, SurveyFacts? survey) {
  final kw = sizeFromUnits(lead.monthlyUnits);
  if (kw == null) return null;
  final room = survey?.recommendedKw;
  final head = '${lead.monthlyUnits} units a month suits about ${plainNumber(kw)} kW';
  if (room == null) return '$head.';
  if ((room - kw).abs() < 0.26) return '$head, the size the survey found room for.';
  return '$head; the survey found room for ${plainNumber(room)} kW.';
}

/// A phrase after a colon in lower case ("how long the load enhancement takes"), unless it starts with a
/// name the lead page knows.
String lowerPhrase(String s, {Iterable<String> names = const []}) {
  final t = s.trim();
  if (t.length < 2) return t;
  final first = t.split(RegExp(r'[\s,.:;]')).first;
  final known = {for (final n in names) ...n.toLowerCase().split(RegExp(r'\s+'))};
  if (known.contains(first.toLowerCase())) return t;
  if (first.length > 1 && first == first.toUpperCase()) return t; // an abbreviation: DVVNL, PAN
  return t[0].toLowerCase() + t.substring(1);
}

/// A phrase that is a question in itself: "How long the load enhancement takes", "Whether the subsidy
/// comes".
bool isQuestionPhrase(String s) {
  final first = s.trim().split(RegExp(r'\s+')).first.toLowerCase();
  return const {'how', 'what', 'when', 'whether', 'why', 'which', 'who', 'if', 'will', 'can', 'is', 'are', 'does', 'do'}.contains(first);
}

/// The worry as a call heard it: "asked how long the load enhancement takes", "worried about the price".
String worryHeard(String worry, {Iterable<String> names = const []}) {
  final w = lowerPhrase(worry, names: names);
  return isQuestionPhrase(worry) ? 'asked $w' : 'worried about $w';
}

/// Whether the worry was answered after it was written down: a line tagged "Answered the worry" newer
/// than the newest change of the worry.
bool worryAnswered(LeadPage page) {
  if ((page.lead.worry ?? '').trim().isEmpty) return false;
  DateTime? setAt;
  for (final l in page.timeline) {
    final fields = readTexts(l.detail['fields']);
    final answers = readMap(l.detail['answers']);
    if (fields.contains('worry') || answers.containsKey('worry')) {
      if (setAt == null || l.at.isAfter(setAt)) setAt = l.at;
    }
  }
  return page.timeline.any((l) => l.tags.contains('worry_answered') && (setAt == null || !l.at.isBefore(setAt)));
}

/// The qualifying answers still missing, in the order a call asks them (lead_log's p_details.answers).
/// Build 16 (solution section 11 C, Ask once): after a Connected call that is not the first, the sheet asks
/// only what the rating needs, while it is missing: own house, the monthly bill, when they decide.
List<String> askOnceAnswers(LeadRow lead) => [
      if (lead.ownHouse == null) 'own_house',
      if (lead.monthlyBill == null && lead.monthlyUnits == null) 'monthly_bill',
      if (lead.decidesBy == null) 'decides_by',
    ];

/// A quote made after a meeting where the customer did not allow photos is an estimate with the roof not
/// seen (solution, section 15); other estimates were made before any survey.
bool roofNotSeen(LeadPage page, QuoteRow q) {
  if (page.surveys.isEmpty) return false;
  final latest = page.surveys.reduce((a, b) => a.doneAt.isAfter(b.doneAt) ? a : b);
  return latest.noPhotosReason != null && (q.madeAt == null || !q.madeAt!.isBefore(latest.doneAt));
}

/// The visit to book again (solution, section 4): the lead's latest visit when it was not done (the
/// customer was not there, or could not be reached) and no other visit is open. Null otherwise.
VisitBooking? missedVisit(List<VisitBooking> visits) {
  if (visits.isEmpty || visits.any((b) => b.isOpen)) return null;
  final last = visits.reduce((a, b) => b.visitAt.isAfter(a.visitAt) ? b : a);
  return last.status == 'couldnt_meet' ? last : null;
}

/// Why that visit was not done, in words for the outcome sheet.
String missedVisitWords(VisitBooking b) => switch (b.missedReason) {
      'not_there' => 'the customer was not there',
      'not_reachable' => 'the customer could not be reached',
      _ => 'it was not done',
    };

/// When they decide, as Ask once offers it: this month (its last day), in 1 to 3 months (45 days), later
/// (120 days), the same days the first call form sets.
Map<String, DateTime> decidesChoices(DateTime today) => {
      'This month': DateTime(today.year, today.month + 1, 0),
      '1 to 3 months': DateTime(today.year, today.month, today.day + 45),
      'Later': DateTime(today.year, today.month, today.day + 120),
    };

List<String> missingAnswers(LeadRow lead) => [
      if (lead.monthlyBill == null && lead.monthlyUnits == null) 'monthly_bill',
      if (lead.ownHouse == null) 'own_house',
      if (lead.discom == null) 'discom',
      if (lead.sanctionedKw == null) 'sanctioned_kw',
      if (lead.payWay == 'not_asked') 'pay_way',
      if ((lead.decider ?? '').trim().isEmpty) 'decider',
      if (lead.decidesBy == null) 'decides_by',
      if ((lead.worry ?? '').trim().isEmpty) 'worry',
      if (lead.roofType == null) 'roof_type',
    ];

// ====================================================================== the win checklist

class WinItem {
  const WinItem({required this.title, required this.line, required this.done, required this.next});
  final String title;
  final String line;
  final bool done;

  /// What to do to tick it: "ask who decides and by when".
  final String next;
}

/// What a lead needs to be won, as the stage card counts it: who decides, how they pay, the requirement
/// agreed, the quote sent (the day of the survey at best) and the main worry answered.
List<WinItem> winChecklist(LeadPage page, {required DateTime now}) {
  final lead = page.lead;
  final first = lead.firstName;
  final names = [lead.name, lead.secondContactName ?? '', lead.decider ?? ''];
  final decider = (lead.decider ?? '').trim();
  final line = firstOr(page.activeLines, (l) => l.number('system_kw') != null);
  final sent = [for (final q in page.quotes) if (q.sentAt != null) q]..sort((a, b) => a.sentAt!.compareTo(b.sentAt!));
  final quote = sent.isEmpty ? null : sent.first;
  final survey = page.survey;
  final worry = (lead.worry ?? '').trim();
  final answered = worryAnswered(page);

  String sizeWords(RequirementLine l) {
    final kw = l.number('system_kw');
    final type = l.text('system_type');
    final panels = readInt(l.raw['panel_count']);
    return [
      [if (kw != null) '${plainNumber(kw)} kW', if (type != null) LeadWords.of(LeadWords.systemTypes, type).toLowerCase()].join(' '),
      if (panels != null) '$panels panels',
    ].where((s) => s.isNotEmpty).join(', ');
  }

  String quoteWords(QuoteRow q) {
    final day = OfficeTime.dayAndTime(q.sentAt!, now: now).split(',').first;
    if (survey == null) return '${q.label} on $day';
    final gap = OfficeTime.daysBetween(OfficeTime.wall(survey.doneAt), OfficeTime.wall(q.sentAt!));
    if (gap <= 0) return '${q.label} on $day, the day of the survey';
    return '${q.label} on $day, $gap ${gap == 1 ? 'day' : 'days'} after the survey';
  }

  return [
    WinItem(
      title: 'Who decides',
      line: decider.isEmpty ? 'Not asked yet' : [decider, if (lead.decidesBy != null) 'by ${OfficeTime.dayWord(lead.decidesBy!, now: now)}'].join(', '),
      done: decider.isNotEmpty,
      next: 'ask who decides and by when',
    ),
    WinItem(
      title: 'How they pay',
      line: lead.payWay == 'bank_loan' && (lead.loanBank ?? '').isNotEmpty ? 'Bank loan, ${lead.loanBank}' : LeadWords.of(LeadWords.payWays, lead.payWay),
      done: lead.payWay == 'own_funds' || lead.payWay == 'bank_loan',
      next: 'ask how $first will pay',
    ),
    WinItem(
      title: 'Requirement agreed',
      line: line == null ? 'No requirement line yet' : sizeWords(line),
      done: line != null,
      next: 'agree the requirement',
    ),
    WinItem(
      title: 'Quote the same day',
      line: quote == null ? (survey == null ? 'Send it the day of the survey' : 'Not sent yet') : quoteWords(quote),
      done: quote != null,
      next: 'send the quote',
    ),
    WinItem(
      title: 'Main worry answered',
      line: worry.isEmpty ? 'Ask what worries $first most' : '$worry: ${answered ? 'answered' : 'not answered yet'}',
      done: answered,
      next: worry.isEmpty
          ? 'ask what worries $first most'
          : (isQuestionPhrase(worry) ? 'tell $first ${lowerPhrase(worry, names: names)}' : "answer $first's worry: ${lowerPhrase(worry, names: names)}"),
    ),
  ];
}

// ====================================================================== quotes (notes 26, 30, 31, 32)

/// The state tag of a quote (note 31): Booked, Replaced by R2, Current, or Lost; null for an older quote
/// that has none. `status` is an ArkaStatus name.
({String text, String status})? quoteStateTag(QuoteRow q, List<QuoteRow> all) {
  if (q.isBooked) return (text: 'Booked', status: 'ok');
  if (q.isReplaced) {
    final next = firstOr(all, (x) => x.replaces == q.id);
    return (text: next == null ? 'Replaced' : 'Replaced by ${next.shortLabel}', status: 'wait');
  }
  if (q.status == 'lost') return (text: 'Lost', status: 'wait');
  if (q.state == 'current') return (text: 'Current', status: 'mint');
  return null;
}

/// What changed from the quote before, as Arka wrote it (note 31): "R2: 4 kW to 5 kW". Null when nothing
/// is written.
String? quoteChangeLine(QuoteRow q) {
  final text = (q.changes ?? '').trim();
  if (text.isEmpty) return null;
  final mark = (q.revision ?? 1) > 1 ? 'R${q.revision}' : null;
  if (mark == null || text.startsWith('$mark:')) return text;
  return '$mark: $text';
}

/// The quote of a requirement line that is made and not sent yet (step 2 done, step 3 to do).
QuoteRow? unsentQuote(LeadPage page, {String? lineId}) =>
    firstOr(page.quotes, (q) => q.status == 'not_sent' && !q.isReplaced && (lineId == null || q.lineId == lineId));

/// The sent quote a line has now, the one a revision replaces.
QuoteRow? currentQuote(LeadPage page, {String? lineId}) => firstOr(
    page.quotes, (q) => q.isSent && !q.isReplaced && !q.isBooked && q.status != 'lost' && (lineId == null || q.lineId == null || q.lineId == lineId));

/// Where a quote task stands (note 32): the database's own words, or worked out from the lead: a revision
/// to make, a quote made and not sent, a requirement saved with no quote yet, or the requirement first.
String quoteProgressWords(LeadPage page, LeadTask? task) {
  final p = (task?.progress ?? '').trim();
  if (p.isNotEmpty) return LeadWords.quoteProgress[p] ?? (p.contains(' ') ? LeadWords.glossary(p) : LeadWords.plain(p));
  if (task?.isRevise == true) return 'Revise the quote';
  if (unsentQuote(page) != null) return 'Quote made, to send';
  if (page.activeLines.isNotEmpty) return 'Requirement saved, quote to make';
  return 'Requirement to confirm';
}

/// The button of a quote next action: Revise the quote, Send the quote (made, not sent) or Make the quote.
String quoteButtonWords(LeadPage page, LeadTask? task) {
  if (task?.isRevise == true) return 'Revise the quote';
  if (unsentQuote(page) != null) return 'Send the quote';
  return 'Make the quote';
}

/// The option letter of a line's quote when two or more choices go together ("A" for the first line);
/// null for a single line (note 31).
String? quoteOption(LeadPage page, RequirementLine line) {
  final lines = page.activeLines;
  if (lines.length < 2) return null;
  final i = lines.indexWhere((l) => l.id == line.id);
  return i < 0 || i > 25 ? null : String.fromCharCode(65 + i);
}

/// The requirement a new line takes from the survey and the lead (Make the quote, step 1): the size the
/// survey found room for, its panels, and the connection the bill gave.
Map<String, dynamic> requirementFromSurvey(LeadPage page, {required String type, num? kw, num? panels}) {
  final lead = page.lead;
  final survey = page.survey;
  final size = kw ?? survey?.recommendedKw ?? lead.suggestedKw;
  final sanctioned = lead.sanctionedKw ?? survey?.sanctionedKw;
  final enhance = sanctioned != null && size != null && sanctioned < size;
  return {
    'system_type': type,
    if (size != null) 'system_kw': size,
    if ((panels ?? survey?.panelCount) != null) 'panel_count': (panels ?? survey!.panelCount!).round(),
    if (lead.discom != null) 'discom': lead.discom,
    if (lead.roofType != null) 'roof_type': lead.roofType,
    if (sanctioned != null) 'sanctioned_kw': sanctioned,
    if (lead.phase != null) 'phase': lead.phase,
    if (lead.monthlyUnits != null) 'monthly_units': lead.monthlyUnits,
    if (lead.monthlyBill != null) 'monthly_bill': lead.monthlyBill,
    if (lead.payWay == 'own_funds' || lead.payWay == 'bank_loan') 'pay_way': lead.payWay,
    if (lead.payWay == 'bank_loan' && (lead.loanBank ?? '').isNotEmpty) 'loan_bank': lead.loanBank,
    if (enhance) 'load_enhancement': true,
    if (enhance) 'load_enhancement_kw': size,
  };
}

// ====================================================================== small things the page shows

/// "4 kW on-grid": the size and type of the system, from the newest quote, else the requirement, else the
/// suggestion.
String? systemWords(LeadPage page) {
  final line = firstOr(page.activeLines, (l) => l.number('system_kw') != null);
  final type = line?.text('system_type');
  final kw = page.latestQuote?.systemKw ?? line?.number('system_kw');
  if (kw != null) return [('${plainNumber(kw)} kW'), if (type != null) LeadWords.of(LeadWords.systemTypes, type).toLowerCase()].join(' ');
  final s = page.lead.suggestedKw;
  return s == null ? null : 'about ${plainNumber(s)} kW';
}

/// How far the customer is from the office, in km, when both pins are known.
double? kmFromOffice(LeadRow lead, CrmSettings s) {
  final lat = lead.lat, lng = lead.lng, olat = s.officeLat, olng = s.officeLng;
  if (lat == null || lng == null || olat == null || olng == null) return null;
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat - olat), dLng = rad(lng - olng);
  final a = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(olat)) * math.cos(rad(lat)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(a.toDouble()));
}

/// The minutes from the enquiry to the first connected call: "3 min after the enquiry".
String? firstCallGap(TimelineLine call, LeadRow lead, List<TimelineLine> timeline) {
  final created = lead.createdAt;
  if (created == null) return null;
  final talked = [for (final l in timeline) if (l.kind == 'call' && l.result == 'talked') l]..sort((a, b) => a.at.compareTo(b.at));
  if (talked.isEmpty || talked.first.id != call.id) return null;
  final minutes = call.at.difference(created).inMinutes;
  if (minutes < 0) return null;
  if (minutes < 60) return '${minutes < 1 ? 1 : minutes} min after the enquiry';
  final hours = (minutes / 60).round();
  return hours < 24 ? '$hours h after the enquiry' : null;
}
