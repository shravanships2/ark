import 'settings_models.dart';
import 'settings_words.dart';

// Office hours and holidays (Build 15): the office day every rule counts in (check-in, late, early leave, the
// follow-up times, the limits in office time), the weekly days off, and the holidays. The hours sit in
// `settings.attendance` and change with settings_update; the holidays are rows of `holidays` (day, name), which
// the database's working-day rule reads.

const _start = ['office_start'];
const _end = ['office_end'];
const _grace = ['grace_minutes'];
const _lateCounts = ['late_counts_minutes'];
const _daysOff = ['weekly_off'];
const _notice = ['notice_after_late_days'];
const _alert = ['alert_after_late_days'];

/// The day names, 0 Sunday to 6 Saturday, as the database numbers them.
const List<String> weekdayNames = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

/// "Sunday", "Saturday and Sunday" (Monday first, as a week reads), "No day off".
String daysOffWords(List<int> days) {
  if (days.isEmpty) return 'No day off';
  final order = [...days]..sort((a, b) => ((a + 6) % 7).compareTo((b + 6) % 7));
  return namesList([for (final d in order) if (d >= 0 && d <= 6) weekdayNames[d]]);
}

/// "10:00 am to 7:00 pm, 9 hours".
String officeHoursWords(SettingValues s) {
  final a = s is AttendanceSettings ? s : AttendanceSettings(s.raw);
  final h = a.officeDayMinutes;
  final length = h % 60 == 0 ? (h == 60 ? '1 hour' : '${h ~/ 60} hours') : '${h ~/ 60} h ${h % 60} min';
  return '${clockWords(a.clock(_start))} to ${clockWords(a.clock(_end))}, $length';
}

/// The office opens before it closes, and the day is at least 4 hours.
String? officeHoursProblem(SettingValues s, Map<List<String>, Object?> edits) {
  String clockAt(List<String> path) {
    final e = edits[path] ?? edits.entries.where((x) => x.key.join('.') == path.join('.')).map((x) => x.value).firstOrNull;
    return e is String ? e : s.clock(path);
  }

  final start = clockMinutes(clockAt(_start));
  final end = clockMinutes(clockAt(_end));
  if (start == null || end == null) return 'Pick the time the office opens and the time it closes.';
  if (end <= start) return 'The office closes after it opens. Pick a later closing time.';
  if (end - start < 240) return 'An office day of less than 4 hours would make every rule odd. Check the two times.';
  return null;
}

/// The alert comes on the notice's late day or after it.
String? lateDaysProblem(SettingValues s, Map<List<String>, Object?> edits) {
  int at(List<String> path) {
    final e = edits.entries.where((x) => x.key.join('.') == path.join('.')).map((x) => x.value).firstOrNull;
    return e is int ? e : s.number(path);
  }

  if (at(_alert) < at(_notice)) return 'The alert comes on the same late day as the notice or after it.';
  return null;
}

/// At least one working day stays in the week (settings_update takes at most 6 days off).
String? daysOffProblem(SettingValues s, Map<List<String>, Object?> edits) {
  final e = edits.entries.where((x) => x.key.join('.') == _daysOff.join('.')).map((x) => x.value).firstOrNull;
  final days = e is List ? e.whereType<int>().toSet() : s.numbers(_daysOff).toSet();
  if (days.length >= 7) return 'Keep at least one working day in the week.';
  return null;
}

/// The office hours page, as a settings sheet changes each line (settings_update into `attendance`).
final List<SettingItem> hoursItems = [
  SettingItem(
    title: 'Office hours',
    help: 'Every rule counts in these hours: on time and late, early leave, the follow-up times and the limits in office time.',
    parts: const [
      SettingPart(_start, 'Opens at', SettingPartKind.clock, ['08:00', '08:30', '09:00', '09:30', '10:00', '10:30', '11:00']),
      SettingPart(_end, 'Closes at', SettingPartKind.clock, ['17:00', '17:30', '18:00', '18:30', '19:00', '19:30', '20:00', '20:30', '21:00']),
    ],
    summary: officeHoursWords,
    check: officeHoursProblem,
  ),
  SettingItem(
    title: 'On time until',
    help: 'A check-in this long after the office opens still counts on time.',
    parts: const [SettingPart(_grace, 'Grace after opening', SettingPartKind.one, [0, 5, 10, 15, 20, 30], unit: 'minutes')],
    summary: (s) {
      final a = s is AttendanceSettings ? s : AttendanceSettings(s.raw);
      final grace = a.number(_grace);
      return grace == 0 ? 'On time only up to ${clockWords(a.clock(_start))}' : '${clockWords(clockOf(a.startMinutes + grace))}, ${minutesWords(grace)} after it opens';
    },
  ),
  SettingItem(
    title: 'A late check-in counts',
    help: 'After the grace, a check-in counts at least this late for salary, or the real time when that is longer. An excused day counts nothing.',
    parts: const [SettingPart(_lateCounts, 'At least', SettingPartKind.one, [30, 60, 90, 120, 180, 240], unit: 'minutes')],
    summary: (s) => 'At least ${minutesWords(s.number(_lateCounts))}, or the real time when longer',
  ),
  SettingItem(
    title: 'Days off',
    help: 'The weekly days off: nothing counts late or early on them, and no follow-up falls on them.',
    parts: const [SettingPart(_daysOff, 'Off every week', SettingPartKind.many, [1, 2, 3, 4, 5, 6, 0], unit: 'weekdays')],
    summary: (s) => daysOffWords(s.numbers(_daysOff)),
    check: daysOffProblem,
    caption: 'Tap a day to add it or take it off. At least one day stays a working day.',
  ),
  SettingItem(
    title: 'Late days in a month',
    help: 'At this late day of a month the person and those who approve attendance get a plain notice; from the alert day on, an alert.',
    parts: const [
      SettingPart(_notice, 'A notice at the', SettingPartKind.one, [2, 3, 4, 5], unit: 'late_day'),
      SettingPart(_alert, 'An alert from the', SettingPartKind.one, [3, 4, 5, 6, 7], unit: 'late_day'),
    ],
    summary: (s) => 'A notice at the ${ordinal(s.number(_notice))} late day, an alert from the ${ordinal(s.number(_alert))}',
    check: lateDaysProblem,
  ),
];

/// "1st", "2nd", "3rd", "5th", "11th", "22nd".
String ordinal(int n) {
  final teen = n % 100 >= 11 && n % 100 <= 13;
  final end = teen ? 'th' : switch (n % 10) { 1 => 'st', 2 => 'nd', 3 => 'rd', _ => 'th' };
  return '$n$end';
}

/// The words of a chip on the hours sheets: a weekday by name, a late day as "5th".
String? hoursChipWords(int n, String unit) => switch (unit) {
      'weekdays' => n >= 0 && n <= 6 ? weekdayNames[n] : null,
      'late_day' => ordinal(n),
      _ => null,
    };

// ----- holidays

/// One holiday: an office date (midnight, UTC fields) and its name.
class Holiday {
  const Holiday({required this.day, required this.name});

  /// From a `holidays` row; null when the day is not a date.
  static Holiday? tryFrom(Map<String, dynamic> m) {
    final d = m['day'];
    final day = d is String ? parseDay(d) : null;
    if (day == null) return null;
    final name = m['name'];
    return Holiday(day: day, name: name is String && name.trim().isNotEmpty ? name.trim() : 'Holiday');
  }

  final DateTime day;
  final String name;
}

/// "2026-11-14" read as an office date, or null.
DateTime? parseDay(String iso) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(iso.trim());
  if (m == null) return null;
  return DateTime.utc(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
}

/// The date as the database takes it: "2026-11-14".
String holidayIso(DateTime day) => '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Sat 14 Nov", with the year when it is not [today]'s year: "Mon 26 Jan 2027".
String holidayWords(DateTime day, DateTime today) {
  final d = DateTime.utc(day.year, day.month, day.day);
  final base = '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
  return d.year == today.year ? base : '$base ${d.year}';
}

/// How far off it is: "Today", "Tomorrow", "In 12 days", "Passed".
String holidayWhen(DateTime day, DateTime today) {
  final t = DateTime.utc(today.year, today.month, today.day);
  final n = DateTime.utc(day.year, day.month, day.day).difference(t).inDays;
  if (n < 0) return 'Passed';
  if (n == 0) return 'Today';
  if (n == 1) return 'Tomorrow';
  return 'In $n days';
}

/// The holidays from [today] on, in date order.
List<Holiday> upcomingHolidays(List<Holiday> all, DateTime today) {
  final t = DateTime.utc(today.year, today.month, today.day);
  return [for (final h in all) if (!h.day.isBefore(t)) h]..sort((a, b) => a.day.compareTo(b.day));
}

/// The holidays of [today]'s year that have passed, the latest first.
List<Holiday> pastHolidays(List<Holiday> all, DateTime today) {
  final t = DateTime.utc(today.year, today.month, today.day);
  return [for (final h in all) if (h.day.isBefore(t) && h.day.year == t.year) h]..sort((a, b) => b.day.compareTo(a.day));
}

/// What is wrong with a holiday about to be added, or null: a day, a name, and not a day already on the list.
/// A past day is allowed (a forgotten holiday still corrects the month's absent days).
String? holidayProblem(DateTime? day, String name, List<Holiday> existing) {
  if (day == null) return 'Pick the day.';
  final n = name.trim();
  if (n.isEmpty) return 'Give it a name, such as Diwali.';
  if (n.length > 60) return 'Keep the name under 60 letters.';
  final d = DateTime.utc(day.year, day.month, day.day);
  if (existing.any((h) => h.day == d)) return 'That day is already on the list.';
  return null;
}

/// The names the holiday sheet offers at a tap, with the date of those that fall on the same day every year.
const List<(String, int?, int?)> holidayNames = [
  ('Republic Day', 1, 26),
  ('Holi', null, null),
  ('Independence Day', 8, 15),
  ('Raksha Bandhan', null, null),
  ('Janmashtami', null, null),
  ('Gandhi Jayanti', 10, 2),
  ('Dussehra', null, null),
  ('Diwali', null, null),
  ('Govardhan Puja', null, null),
  ('Bhai Dooj', null, null),
  ('Eid', null, null),
  ('Christmas', 12, 25),
];

/// The next time [month]/[day] comes, from [today].
DateTime nextDate(int month, int day, DateTime today) {
  final t = DateTime.utc(today.year, today.month, today.day);
  final d = DateTime.utc(t.year, month, day);
  return d.isBefore(t) ? DateTime.utc(t.year + 1, month, day) : d;
}

/// A note for a holiday that falls on a weekly day off: it changes nothing, but may still be listed.
String? holidayNote(DateTime? day, List<int> daysOff) {
  if (day == null) return null;
  final w = DateTime.utc(day.year, day.month, day.day).weekday % 7;
  return daysOff.contains(w) ? 'It is a ${weekdayNames[w]}, a day off every week anyway.' : null;
}
