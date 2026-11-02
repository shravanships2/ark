import 'dart:math' as math;

import 'attendance_place.dart';

/// The office rules from Settings, mirrored from the database so the phone can explain them at once.
/// The database stays the judge (supabase/migrations, private.att_*): these only show what will count.
///
/// Office 10:00 am to 7:00 pm. On time until 10:10. After that a check-in counts 2 hours late,
/// or the real time when someone is more than 2 hours late. Leaving before 7 pm counts the minutes to 7 pm.
class AttendanceRules {
  const AttendanceRules({
    this.officeStartMinutes = 600,
    this.officeEndMinutes = 1140,
    this.graceMinutes = 10,
    this.lateBlockMinutes = 120,
    this.weeklyOff = const [0],
    this.office = const OfficePin(),
  });

  /// From the 'attendance' row in Settings, with the defaults for anything missing.
  factory AttendanceRules.fromSettings(Map<String, dynamic> s) {
    int clock(Object? value, int fallback) {
      if (value is! String || !value.contains(':')) return fallback;
      final parts = value.split(':');
      return int.parse(parts[0]) * 60 + int.parse(parts[1]);
    }

    int number(Object? value, int fallback) => value is num ? value.toInt() : fallback;

    final off = s['weekly_off'];

    return AttendanceRules(
      officeStartMinutes: clock(s['office_start'], 600),
      officeEndMinutes: clock(s['office_end'], 1140),
      graceMinutes: number(s['grace_minutes'], 10),
      lateBlockMinutes: number(s['late_counts_minutes'], 120),
      weeklyOff: off is List ? [for (final d in off) if (d is num) d.toInt()] : const [0],
      office: OfficePin.fromSettings(s['office']),
    );
  }

  final int officeStartMinutes;
  final int officeEndMinutes;
  final int graceMinutes;
  final int lateBlockMinutes;

  /// Weekly days off as the database numbers them: 0 Sunday to 6 Saturday.
  final List<int> weeklyOff;

  /// The office pin, its radius and its name (Settings, Office pin; written by office_set).
  final OfficePin office;

  /// False on a weekly day off, when nothing counts late or early. Holidays are known only to the
  /// database, so on a holiday the phone may still warn; the database does not count it.
  bool isWorkingWeekday(DateTime localDay) => !weeklyOff.contains(localDay.weekday % 7);

  static int _secondsOfDay(DateTime t) => t.hour * 3600 + t.minute * 60 + t.second;

  /// Minutes after office start, never below zero (seconds are dropped, as in the database).
  int actualLateMinutes(DateTime localCheckIn) =>
      math.max(0, ((_secondsOfDay(localCheckIn) - officeStartMinutes * 60) / 60).floor());

  /// What salary counts: nothing within the grace minutes, else the late block or the real time if longer.
  int countedLateMinutes(int actualMinutes) =>
      actualMinutes <= graceMinutes ? 0 : math.max(lateBlockMinutes, actualMinutes);

  /// Minutes before office end at check-out (part minutes round up, as in the database).
  int earlyMinutes(DateTime localCheckOut) =>
      math.max(0, ((officeEndMinutes * 60 - _secondsOfDay(localCheckOut)) / 60).ceil());

  bool isOnTime(DateTime localCheckIn) => countedLateMinutes(actualLateMinutes(localCheckIn)) == 0;

  /// "10:10 am" style, for the on-time line.
  static String clockText(int minutesOfDay) {
    final h = minutesOfDay ~/ 60;
    final m = minutesOfDay % 60;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'am' : 'pm'}';
  }

  String get onTimeUntil => clockText(officeStartMinutes + graceMinutes);
  String get officeHours => '${clockText(officeStartMinutes)} to ${clockText(officeEndMinutes)}';
}
