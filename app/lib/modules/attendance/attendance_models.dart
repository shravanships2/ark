/// The signed-in person, as the app needs them.
class Staff {
  const Staff({required this.id, required this.name, required this.tracked});

  factory Staff.fromMap(Map<String, dynamic> m) =>
      Staff(id: m['id'] as String, name: m['name'] as String, tracked: m['tracked'] as bool? ?? true);

  final String id;
  final String name;
  final bool tracked;
}

/// One person's day, read from attendance_days (row security returns only their own).
class AttendanceDay {
  const AttendanceDay({
    required this.checkInAt,
    required this.place,
    required this.away,
    required this.awayStatus,
    required this.lateCountedMinutes,
    required this.excused,
    required this.checkOutAt,
    required this.autoCheckOut,
  });

  factory AttendanceDay.fromMap(Map<String, dynamic> m) => AttendanceDay(
        checkInAt: _time(m['check_in_at']),
        place: m['check_in_place'] as String?,
        away: m['away'] as bool? ?? false,
        awayStatus: m['away_status'] as String?,
        lateCountedMinutes: (m['late_counted_minutes'] as num?)?.toInt() ?? 0,
        excused: m['excused'] as bool? ?? false,
        checkOutAt: _time(m['check_out_at']),
        autoCheckOut: m['auto_check_out'] as bool? ?? false,
      );

  static DateTime? _time(Object? v) => v is String ? DateTime.parse(v).toLocal() : null;

  final DateTime? checkInAt;
  final String? place;
  final bool away;
  final String? awayStatus;
  final int lateCountedMinutes;
  final bool excused;
  final DateTime? checkOutAt;
  final bool autoCheckOut;

  bool get checkedIn => checkInAt != null;
  bool get waitingForApproval => away && awayStatus == 'pending';
}

/// One person's line on Team today.
class TeamDay {
  const TeamDay({required this.name, required this.day});

  final String name;
  final AttendanceDay? day;
}

/// One person's month so far, for the three numbers on the profile.
class MonthSummary {
  const MonthSummary({required this.present, required this.lateDays, required this.lateMinutes});

  final int present;
  final int lateDays;
  final int lateMinutes;

  /// Late hours as the salary sheet counts them, in whole hours (2 hours a late day to start).
  int get lateHours => (lateMinutes / 60).round();
}
