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
  const TeamDay({required this.name, required this.day, this.staffId});

  final String name;
  final AttendanceDay? day;

  /// Build 20: whose day it is, for the On leave tag.
  final String? staffId;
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

/// A request about one day (attendance_requests): coming late, leaving early, or checking in away (an away
/// check-in nobody approved in advance becomes one by itself). Those who approve attendance decide it; nobody
/// decides their own.
class AttendanceRequest {
  const AttendanceRequest({
    required this.id,
    required this.staffId,
    required this.kind,
    required this.day,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.atTime,
    this.place,
    this.decidedBy,
    this.decidedAt,
  });

  factory AttendanceRequest.fromMap(Map<String, dynamic> m) {
    DateTime? time(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;
    final d = m['day'];
    final day = d is String ? DateTime.tryParse(d.length >= 10 ? d.substring(0, 10) : d) : null;
    return AttendanceRequest(
      id: m['id'] as String,
      staffId: m['staff_id'] as String,
      kind: m['kind'] as String? ?? 'late',
      day: day == null ? DateTime.utc(1970) : DateTime.utc(day.year, day.month, day.day),
      atTime: m['at_time'] as String?,
      place: m['place'] as String?,
      reason: (m['reason'] as String? ?? '').trim(),
      status: m['status'] as String? ?? 'pending',
      decidedBy: m['decided_by'] as String?,
      decidedAt: time(m['decided_at']),
      createdAt: time(m['created_at']) ?? DateTime.utc(1970),
    );
  }

  final String id;
  final String staffId;

  /// `late`, `early_leave`, `away`.
  final String kind;

  /// The office date it is about (midnight, UTC fields).
  final DateTime day;

  /// Early leave: leaving from; late: the expected arrival ("17:00:00").
  final String? atTime;

  /// Away: where they check in.
  final String? place;
  final String reason;

  /// `pending`, `approved`, `declined`.
  final String status;
  final String? decidedBy;
  final DateTime? decidedAt;
  final DateTime createdAt;

  bool get pending => status == 'pending';
}
