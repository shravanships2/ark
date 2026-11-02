import 'package:intl/intl.dart';

/// Office time. The database keeps moments in UTC; Arka shows them on the office clock (Asia/Kolkata, 5 h 30
/// min ahead of UTC all year, no summer time), whatever the device's own zone is set to.
class OfficeTime {
  static const offset = Duration(hours: 5, minutes: 30);

  /// The office wall clock of a moment, as a plain DateTime for showing and for counting days.
  static DateTime wall(DateTime moment) {
    final u = moment.toUtc().add(offset);
    return DateTime(u.year, u.month, u.day, u.hour, u.minute, u.second);
  }

  static DateTime now() => wall(DateTime.now());

  static DateTime today() {
    final n = now();
    return DateTime(n.year, n.month, n.day);
  }

  /// A wall time picked on screen, back to the moment it means.
  static DateTime moment(DateTime wall) =>
      DateTime.utc(wall.year, wall.month, wall.day, wall.hour, wall.minute).subtract(offset);

  /// The moment of a wall time, as the database takes it (UTC, ISO 8601).
  static String iso(DateTime wall) => moment(wall).toIso8601String();

  /// A day as the database takes a date.
  static String dayKey(DateTime day) => DateFormat('yyyy-MM-dd').format(day);

  static DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Whole days from one wall day to another (DST-proof: counted on UTC dates).
  static int daysBetween(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

  static String clock(DateTime wall) => DateFormat('h:mm a').format(wall).toLowerCase();

  /// "Today 10:30 am", "Tomorrow 11:00 am", "Sat 10:30 am", "Tue 10 Nov", "10 Nov 2027".
  static String when(DateTime moment, {DateTime? now}) {
    final w = wall(moment);
    final n = wall(now ?? DateTime.now());
    final days = daysBetween(n, w);
    if (days == 0) return 'Today ${clock(w)}';
    if (days == 1) return 'Tomorrow ${clock(w)}';
    if (days == -1) return 'Yesterday ${clock(w)}';
    if (days > 1 && days < 7) return '${DateFormat('EEE').format(w)} ${clock(w)}';
    if (w.year == n.year) return DateFormat('EEE d MMM').format(w);
    return DateFormat('d MMM yyyy').format(w);
  }

  /// "10:30" before noon, "2:00 pm" after it: the short clock the lists use.
  static String clockShort(DateTime wall) => wall.hour < 12 ? DateFormat('h:mm').format(wall) : clock(wall);

  /// "10:00": the hour and minute alone (By 10:00).
  static String hourMinute(DateTime wall) => DateFormat('h:mm').format(wall);

  /// "Today 10:30", "Today 2:00 pm", "Tomorrow 11:00", "Sat 10:30", "Tue 10 Nov": the short words on a
  /// list row.
  static String whenShort(DateTime moment, {DateTime? now}) {
    final w = wall(moment);
    final n = wall(now ?? DateTime.now());
    final days = daysBetween(n, w);
    if (days == 0) return 'Today ${clockShort(w)}';
    if (days == 1) return 'Tomorrow ${clockShort(w)}';
    if (days == -1) return 'Yesterday ${clockShort(w)}';
    if (days > 1 && days < 7) return '${DateFormat('EEE').format(w)} ${clockShort(w)}';
    if (w.year == n.year) return DateFormat('EEE d MMM').format(w);
    return DateFormat('d MMM yyyy').format(w);
  }

  /// "Friday, 30 October", for a Windows page header.
  static String longDate(DateTime moment) => DateFormat('EEEE, d MMMM').format(wall(moment));

  /// "Fri", the weekday of a day.
  static String weekday(DateTime day) => DateFormat('EEE').format(day);

  /// "Fri 30 Oct": a day with its weekday.
  static String dayWord(DateTime day, {DateTime? now}) {
    final n = wall(now ?? DateTime.now());
    return day.year == n.year ? DateFormat('EEE d MMM').format(day) : DateFormat('EEE d MMM yyyy').format(day);
  }

  /// "3 min ago", "2 h ago", "3 days ago": how long since a moment.
  static String ago(DateTime moment, {DateTime? now}) {
    final n = (now ?? DateTime.now()).toUtc();
    final minutes = n.difference(moment.toUtc()).inMinutes;
    if (minutes < 1) return 'just now';
    if (minutes < 60) return '$minutes min ago';
    final hours = minutes ~/ 60;
    if (hours < 24) return '$hours h ago';
    final days = hours ~/ 24;
    return days == 1 ? '1 day ago' : '$days days ago';
  }

  /// "2 min 10 s", "28 s": how long a call lasted.
  static String length(int seconds) {
    if (seconds < 60) return '$seconds s';
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return s == 0 ? '$m min' : '$m min ${s.toString().padLeft(2, '0')} s';
  }

  /// "Mon 2 Nov, 5:30 pm": a full day and time, for a next step or a visit.
  static String dayAndTime(DateTime moment, {DateTime? now}) {
    final w = wall(moment);
    final n = wall(now ?? DateTime.now());
    final day = w.year == n.year ? DateFormat('EEE d MMM').format(w) : DateFormat('EEE d MMM yyyy').format(w);
    return '$day, ${clock(w)}';
  }

  /// How late a due moment is, or null when it is not due yet: "25 min late", "2 h late", "1 day late".
  static String? late(DateTime due, {DateTime? now}) {
    final n = (now ?? DateTime.now()).toUtc();
    final d = due.toUtc();
    if (!d.isBefore(n)) return null;
    final minutes = n.difference(d).inMinutes;
    if (minutes < 1) return 'Due now';
    if (minutes < 60) return '$minutes min late';
    final hours = minutes ~/ 60;
    if (hours < 24) return '$hours h late';
    final days = hours ~/ 24;
    return days == 1 ? '1 day late' : '$days days late';
  }

  /// The heading over a day of history: "Today", "Yesterday", "Fri 30 Oct".
  static String dayLabel(DateTime moment, {DateTime? now}) {
    final w = wall(moment);
    final n = wall(now ?? DateTime.now());
    final days = daysBetween(w, n);
    if (days == 0) return 'Today';
    if (days == 1) return 'Yesterday';
    return w.year == n.year ? DateFormat('EEE d MMM').format(w) : DateFormat('EEE d MMM yyyy').format(w);
  }

  /// A plain date: "5 Nov" this year, "5 Nov 2027" another year.
  static String date(DateTime day, {DateTime? now}) {
    final n = wall(now ?? DateTime.now());
    return day.year == n.year ? DateFormat('d MMM').format(day) : DateFormat('d MMM yyyy').format(day);
  }

  /// The next working day after a day, with Sunday off (the office's weekly day off).
  static DateTime nextWorkingDay(DateTime day, {List<int> weeklyOff = const [0]}) {
    var d = DateTime(day.year, day.month, day.day + 1);
    for (var i = 0; i < 7 && weeklyOff.contains(d.weekday % 7); i++) {
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return d;
  }
}

/// Rupees with Indian grouping: 185000 is "₹1,85,000".
String rupees(num? amount) {
  if (amount == null) return '';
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

/// A number without a trailing ".0": 3.0 is "3", 3.27 is "3.27".
String plainNumber(num? n) {
  if (n == null) return '';
  if (n == n.roundToDouble()) return n.round().toString();
  return n.toString();
}
