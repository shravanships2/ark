import 'package:intl/intl.dart';

/// Office time. The database sends times in UTC; Arka shows them in Asia/Kolkata (5 hours 30 minutes
/// ahead, no summer time), whatever the phone or the PC is set to, so a day starts and ends where the
/// database says it does.
class OfficeTime {
  OfficeTime._();

  static const Duration offset = Duration(hours: 5, minutes: 30);

  static final DateFormat _clock = DateFormat('h:mm a');
  static final DateFormat _hm = DateFormat('h:mm');
  static final DateFormat _ampm = DateFormat('a');
  static final DateFormat _date = DateFormat('EEE d MMM');
  static final DateFormat _weekday = DateFormat('EEE');
  static final DateFormat _dayMonth = DateFormat('d MMM');
  static final DateFormat _long = DateFormat('EEEE, d MMMM');
  static final DateFormat _iso = DateFormat('yyyy-MM-dd');

  /// The office wall clock of an instant: a UTC DateTime whose fields read as Kolkata time.
  static DateTime wall(DateTime t) => t.toUtc().add(offset);

  /// The office date of an instant, as midnight (UTC fields).
  static DateTime dayOf(DateTime t) {
    final w = wall(t);
    return DateTime.utc(w.year, w.month, w.day);
  }

  /// Whole office days from one instant's date to another's: 0 the same day, 1 the next, -1 the day before.
  static int dayDiff(DateTime from, DateTime to) => dayOf(to).difference(dayOf(from)).inDays;

  /// The instant of an office date (its year, month and day) at a time of day.
  static DateTime at(DateTime officeDay, int hour, int minute) =>
      DateTime.utc(officeDay.year, officeDay.month, officeDay.day, hour, minute).subtract(offset);

  /// The office date n days after an instant's date, at a time of day.
  static DateTime daysLater(DateTime from, int days, int hour, int minute) {
    final d = dayOf(from).add(Duration(days: days));
    return at(d, hour, minute);
  }

  /// "10:15 am"
  static String clock(DateTime t) => _clock.format(wall(t)).toLowerCase();

  /// "Mon 2 Nov"
  static String date(DateTime t) => _date.format(wall(t));

  /// "Monday, 2 November"
  static String longDate(DateTime t) => _long.format(wall(t));

  /// "2026-11-02", the office date as the database takes it.
  static String isoDay(DateTime officeDay) => _iso.format(officeDay);

  /// "Mon 2 Nov, 4:30 pm"
  static String dateTime(DateTime t) => '${date(t)}, ${clock(t)}';

  /// "10:30 am" today, "tomorrow, 10:30 am", "yesterday, 5:30 pm", else "Mon 2 Nov, 4:30 pm".
  static String when(DateTime t, DateTime now) {
    final d = dayDiff(now, t);
    if (d == 0) return clock(t);
    if (d == 1) return 'tomorrow, ${clock(t)}';
    if (d == -1) return 'yesterday, ${clock(t)}';
    return dateTime(t);
  }

  /// "Today, 10:30 am", "Tomorrow, 10:30 am", else "Mon 2 Nov, 4:30 pm": for a field on its own.
  static String whenCapital(DateTime t, DateTime now) {
    final d = dayDiff(now, t);
    if (d == 0) return 'Today, ${clock(t)}';
    if (d == 1) return 'Tomorrow, ${clock(t)}';
    if (d == -1) return 'Yesterday, ${clock(t)}';
    return dateTime(t);
  }

  /// How late: "25 min late", "3 hours late", "1 day late" (a day counts from the office date).
  /// Build 19 (solution, section 23): how late in a word on a row: "32d late", "3h late", "40m late".
  static String lateShort(DateTime due, DateTime now) {
    final days = dayDiff(due, now);
    if (days >= 1) return '${days}d late';
    final mins = now.difference(due).inMinutes;
    if (mins < 60) return '${mins < 1 ? 1 : mins}m late';
    return '${mins ~/ 60}h late';
  }

  static String lateBy(DateTime due, DateTime now) {
    final days = dayDiff(due, now);
    if (days >= 1) return days == 1 ? '1 day late' : '$days days late';
    final mins = now.difference(due).inMinutes;
    if (mins < 60) return '${mins < 1 ? 1 : mins} min late';
    final hours = mins ~/ 60;
    return hours == 1 ? '1 hour late' : '$hours hours late';
  }

  /// How soon: "now", "in 25 min", "in 2 hours".
  static String dueIn(DateTime due, DateTime now) {
    final mins = due.difference(now).inMinutes;
    if (mins < 1) return 'now';
    if (mins < 60) return 'in $mins min';
    final hours = mins ~/ 60;
    return hours == 1 ? 'in 1 hour' : 'in $hours hours';
  }

  /// The two lines of the time column on a row: "10:30" over "am" today and tomorrow, the weekday over
  /// the time within a week, the date over the time further away.
  static (String, String) column(DateTime t, DateTime now) {
    final d = dayDiff(now, t);
    final w = wall(t);
    if (d == 0 || d == 1) return (_hm.format(w), _ampm.format(w).toLowerCase());
    if (d.abs() <= 6) return (_weekday.format(w), clock(t));
    return (_dayMonth.format(w), clock(t));
  }
}
