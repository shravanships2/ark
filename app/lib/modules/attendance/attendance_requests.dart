import '../my_day/my_day_time.dart';
import 'attendance_models.dart';

// Attendance requests (Build 15, "13 Nov 2026: roles and their powers"): coming late, leaving early and checking
// in away are approved by the holders of `attendance.approve` (the CEO, the Operations manager and the Founder),
// and nobody decides their own (the database refuses it: attendance_decide, not_allowed). These are the rules
// and the words the Attendance page shows them with.

/// The requests the page shows: those waiting for a decision (the oldest day first) and those decided lately
/// (the newest decision first).
class AttendanceRequests {
  const AttendanceRequests({this.waiting = const [], this.decided = const []});

  final List<AttendanceRequest> waiting;
  final List<AttendanceRequest> decided;

  static const none = AttendanceRequests();
}

/// Whether the signed-in person ([meId], with [rights]) may decide [r]: it waits, they approve attendance, and
/// it is not their own.
bool canDecide(AttendanceRequest r, {required String? meId, required Set<String> rights}) =>
    r.pending && rights.contains('attendance.approve') && meId != null && r.staffId != meId;

/// How many of [waiting] the signed-in person may decide.
int waitingFor(List<AttendanceRequest> waiting, {required String? meId, required Set<String> rights}) =>
    waiting.where((r) => canDecide(r, meId: meId, rights: rights)).length;

/// What is asked, in words: "late", "early leave", "check-in away".
String requestKindWords(String kind) => switch (kind) {
      'late' => 'late',
      'early_leave' => 'early leave',
      'away' => 'check-in away',
      _ => kind.replaceAll('_', ' '),
    };

/// A time of day as the database sends it ("17:00:00" or "17:00") in words: "5:00 pm". Null when it is none.
String? timeOfDayWords(String? t) {
  if (t == null) return null;
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(t.trim());
  if (m == null) return null;
  final h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  if (h > 23 || min > 59) return null;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${min.toString().padLeft(2, '0')} ${h < 12 ? 'am' : 'pm'}';
}

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// The office date [day] said from [now]: "today", "tomorrow Sat 31 Oct", "yesterday Thu 29 Oct", else
/// "Mon 2 Nov".
String requestDayWords(DateTime day, DateTime now) {
  final d = DateTime.utc(day.year, day.month, day.day);
  final today = OfficeTime.dayOf(now);
  final name = '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
  final diff = d.difference(today).inDays;
  if (diff == 0) return 'today';
  if (diff == 1) return 'tomorrow $name';
  if (diff == -1) return 'yesterday $name';
  return name;
}

/// What is asked for which day: "check-in away, tomorrow Sat 31 Oct", "early leave, Mon 2 Nov from 5:00 pm",
/// "late, today, by 11:30 am".
String requestWhat(AttendanceRequest r, DateTime now) {
  final day = requestDayWords(r.day, now);
  final time = timeOfDayWords(r.atTime);
  final when = switch (r.kind) {
    'early_leave' => time == null ? day : '$day from $time',
    'late' => time == null ? day : '$day, by $time',
    _ => day,
  };
  return '${requestKindWords(r.kind)}, $when';
}

/// The request's title on a row: "Gaurav · check-in away, tomorrow Sat 31 Oct".
String requestTitle(AttendanceRequest r, String name, DateTime now) => '$name · ${requestWhat(r, now)}';

/// The line under it: the reason in quotes, where (away), and when it was sent, or how it was decided:
/// "Survey at 10:15 in Lohamandi" · at Lohamandi · sent 6:41 pm.
String requestLine(AttendanceRequest r, DateTime now, {String? decidedByName, bool own = false}) {
  final parts = <String>[
    if (r.reason.isNotEmpty) '"${r.reason}"',
    if (r.kind == 'away' && (r.place ?? '').trim().isNotEmpty) 'at ${r.place!.trim()}',
  ];
  if (r.pending) {
    parts.add('sent ${OfficeTime.when(r.createdAt, now)}');
    if (own) parts.add('yours: another approver decides it');
  } else {
    final at = r.decidedAt == null ? '' : ' ${OfficeTime.when(r.decidedAt!, now)}';
    final by = decidedByName == null ? '' : ' by $decidedByName';
    parts.add('${r.status == 'approved' ? 'approved' : 'declined'}$at$by');
  }
  return parts.join(' · ');
}

/// What Approve does to the day, in a line for the decision sheet.
String approveMeans(AttendanceRequest r) => switch (r.kind) {
      'late' => 'Approved, the late check-in is excused: it counts nothing for salary.',
      'early_leave' => 'Approved, leaving at the time asked counts as approved early leave.',
      _ => 'Approved, the check-in from there counts at the time it was made.',
    };

/// What Decline does to the day, in a line for the decision sheet and its confirmation.
String declineMeans(AttendanceRequest r) => switch (r.kind) {
      'late' => 'Declined, the late check-in counts as late, as the rule says.',
      'early_leave' => 'Declined, the time from check-out to the office close counts as early leave, not approved.',
      _ => 'Declined, the check-in counts as a late check-in.',
    };

/// The tag of a decided request: Approved (green) or Declined (red), as the status names it.
String decidedWords(AttendanceRequest r) => r.status == 'approved' ? 'Approved' : 'Declined';

/// Requests waiting, sorted: the oldest day first, then the first sent.
List<AttendanceRequest> sortWaiting(Iterable<AttendanceRequest> all) => [for (final r in all) if (r.pending) r]..sort((a, b) {
    final byDay = a.day.compareTo(b.day);
    return byDay != 0 ? byDay : a.createdAt.compareTo(b.createdAt);
  });

/// Requests decided, the newest decision first.
List<AttendanceRequest> sortDecided(Iterable<AttendanceRequest> all) => [for (final r in all) if (!r.pending) r]..sort((a, b) {
    final x = a.decidedAt ?? a.createdAt;
    final y = b.decidedAt ?? b.createdAt;
    return y.compareTo(x);
  });

// ----- today's team (the Today table and its numbers)

/// How a person's day stands, in a tag's words with its tone: "Not in yet", "Away, waiting", "Away, approved",
/// "Excused", "Late, 2 h counted", "On time".
({String words, String tone}) dayTag(AttendanceDay? d) {
  if (d == null || !d.checkedIn) return (words: 'Not in yet', tone: 'wait');
  if (d.away && d.awayStatus == 'pending') return (words: 'Away, waiting', tone: 'out');
  if (d.away && d.awayStatus == 'declined') return (words: 'Away, declined', tone: 'late');
  if (d.excused) return (words: 'Excused', tone: 'mint');
  if (d.lateCountedMinutes > 0) return (words: 'Late, ${lateHoursWords(d.lateCountedMinutes)} counted', tone: 'cust');
  if (d.away) return (words: 'Away, approved', tone: 'out');
  return (words: 'On time', tone: 'ok');
}

/// "2 h", "2 h 30 m", "40 m".
String lateHoursWords(int minutes) {
  if (minutes < 60) return '$minutes m';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '$h h' : '$h h $m m';
}

/// The day's numbers: checked in, of how many, and late (counted, not excused).
({int checkedIn, int of, int late}) teamNumbers(List<TeamDay> team) => (
      checkedIn: team.where((t) => t.day?.checkedIn ?? false).length,
      of: team.length,
      late: team.where((t) => (t.day?.lateCountedMinutes ?? 0) > 0 && !(t.day?.excused ?? false)).length,
    );
