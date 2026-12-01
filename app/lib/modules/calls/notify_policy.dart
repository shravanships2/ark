// Quiet notifications (docs/build-14.md, 5.3), as plain Dart so the tests can check the policy. Only four
// kinds ring on the phone: a new lead to call now (new_lead), a missed call from a customer (missed_call), a
// visit in 30 minutes (scheduled on the phone from the person's visit tasks) and a call waiting for its
// outcome. The caller card shows without a sound (the phone is ringing already). Everything else waits in
// My Day, without a sound.

import '../my_day/my_day_models.dart';
import '../my_day/my_day_time.dart';

/// What a notification does on the phone.
enum NoticeLevel {
  /// Sound and a banner.
  ring,

  /// A banner without sound (the caller card).
  silent,

  /// No phone notification: it waits in My Day.
  none,
}

/// The database notification kinds that ring.
// Build 16 (G1): time to leave for a visit, a quote request on the desk, and Call on the tablet (dial)
const Set<String> ringingKinds = {'new_lead', 'missed_call', 'time_to_leave', 'quote_request', 'dial'};

/// The phone's own kinds: a visit in 30 minutes, a call waiting for its outcome, the caller card.
const String visitSoonKind = 'visit_soon';
const String callOutcomeKind = 'call_outcome';
const String callerKind = 'caller';

NoticeLevel noticeLevel(String kind) {
  if (ringingKinds.contains(kind) || kind == visitSoonKind || kind == callOutcomeKind) return NoticeLevel.ring;
  if (kind == callerKind) return NoticeLevel.silent;
  return NoticeLevel.none;
}

/// A database notification rings only when it is new: one that came while Arka was closed waits in My Day.
bool ringsNow(String kind, DateTime? createdAt, DateTime now, {Duration fresh = const Duration(minutes: 10)}) {
  if (noticeLevel(kind) != NoticeLevel.ring) return false;
  if (createdAt == null) return true;
  return now.difference(createdAt) <= fresh;
}

/// Where a database notification opens, from what it is about. [leadId] and [jobId] are what a task, call
/// record or enquiry row points at, looked up when the notification comes.
String routeForNotice({String? refTable, String? refId, String? leadId, String? jobId}) {
  if (refId != null) {
    switch (refTable) {
      case 'leads':
        return '/leads/$refId';
      case 'jobs':
        return '/jobs/$refId';
      case 'help_requests':
        return '/my-day/help/$refId';
      case 'site_checks':
        return '/my-day/site-check/$refId';
      // Build 20: a leave (asked, put, decided) and the attendance requests open the Attendance page
      case 'leaves':
      case 'attendance_requests':
        return '/attendance';
    }
  }
  if (leadId != null) return '/leads/$leadId';
  if (jobId != null) return '/jobs/$jobId';
  return '/my-day';
}

// ---------------------------------------------------------------- notification ids

/// A stable number from text (FNV-1a), for notification ids that stay the same for the same task or call.
int stableHash(String text) {
  var h = 0x811c9dc5;
  for (final c in text.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h;
}

/// The id ranges, so a visit reminder is never mistaken for a call notice.
const int callerNoticeId = 7001;

int visitNoticeId(String taskId) => 100000 + stableHash(taskId) % 800000;
bool isVisitNoticeId(int id) => id >= 100000 && id < 900000;
int callNoticeId(String callId) => 1000000 + stableHash(callId) % 800000;
int databaseNoticeId(String notificationId) => 2000000 + stableHash(notificationId) % 800000;

// ---------------------------------------------------------------- a visit in 30 minutes

/// One reminder to schedule on the phone.
class VisitReminder {
  const VisitReminder({required this.id, required this.at, required this.title, required this.body, required this.route});

  final int id;
  final DateTime at;
  final String title;
  final String body;
  final String route;

  /// What the scheduled notification carries, so a later look can tell whether it changed.
  String get payload => '$route|${at.toUtc().millisecondsSinceEpoch}';

  @override
  String toString() => 'VisitReminder($title at $at)';
}

/// The reminders for the visits on a person's day: 30 minutes before each open visit and technical check
/// that has not started. A call before the visit, still open, is said on the reminder. A call before a
/// visit whose visit task is not on the day reminds at its own time (it is due half an hour or more before
/// the visit). Only times still to come, at most two days ahead.
List<VisitReminder> visitReminders(Iterable<DayTask> tasks, DateTime now, {Duration before = const Duration(minutes: 30)}) {
  final open = [for (final t in tasks) if (t.isOpen && !t.paused) t];
  final callFirst = <String, DayTask>{};
  for (final t in open) {
    if (t.kind == 'call_before_visit' && t.leadId != null) callFirst[t.leadId!] = t;
  }
  final visited = <String>{};
  final out = <VisitReminder>[];
  final until = now.add(const Duration(days: 2));
  for (final t in open) {
    final isVisit = t.kind == 'visit' ||
        t.kind == 'site_check' ||
        (t.action == 'site_visit' && t.kind != 'assign_visit' && t.kind != 'call_before_visit');
    if (!isVisit) continue;
    final at = t.dueAt.subtract(before);
    if (t.leadId != null) visited.add(t.leadId!);
    if (!at.isAfter(now) || at.isAfter(until)) continue;
    final who = t.name ?? t.title;
    final call = t.leadId == null ? null : callFirst[t.leadId];
    final where = t.leadArea;
    out.add(VisitReminder(
      id: visitNoticeId(t.id),
      at: at,
      title: 'Visit in 30 min: $who',
      body: [
        OfficeTime.clock(t.dueAt),
        if (where != null) where,
        if (call != null) 'call before you leave',
      ].join(' · '),
      route: t.kind == 'site_check' && t.refId != null ? '/my-day/site-check/${t.refId}' : (t.leadId != null ? '/leads/${t.leadId}' : '/my-day'),
    ));
  }
  for (final t in callFirst.values) {
    if (visited.contains(t.leadId)) continue;
    final at = t.dueAt;
    if (!at.isAfter(now) || at.isAfter(until)) continue;
    out.add(VisitReminder(
      id: visitNoticeId(t.id),
      at: at,
      title: 'Visit soon: ${t.name ?? t.title}',
      body: ['Call before you leave', if (t.leadArea != null) t.leadArea!].join(' · '),
      route: '/leads/${t.leadId}',
    ));
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}
