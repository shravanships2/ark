import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import 'attendance_models.dart';
import 'attendance_place.dart';
import 'attendance_requests.dart';
import 'attendance_rules.dart';

/// Everything attendance asks of the database. The rules run there; the app only reads and asks.
class AttendanceRepository {
  AttendanceRepository(this._db);

  final SupabaseClient _db;
  static final _day = DateFormat('yyyy-MM-dd');

  Future<Staff> me() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw StateError('not_staff');
    final row = await _db.from('staff').select('id, name, tracked').eq('auth_user_id', uid).maybeSingle();
    if (row == null) throw StateError('not_staff');
    return Staff.fromMap(row);
  }

  Future<AttendanceRules> rules() async {
    final row = await _db.from('settings').select('value').eq('key', 'attendance').maybeSingle();
    final value = row?['value'];
    return value is Map<String, dynamic> ? AttendanceRules.fromSettings(value) : const AttendanceRules();
  }

  Future<AttendanceDay?> today(String staffId) async {
    final row = await _db
        .from('attendance_days')
        .select()
        .eq('staff_id', staffId)
        .eq('day', _day.format(DateTime.now()))
        .maybeSingle();
    return row == null ? null : AttendanceDay.fromMap(row);
  }

  Future<int> onTimeStreak() async {
    final n = await _db.rpc('attendance_on_time_streak');
    return (n as num?)?.toInt() ?? 0;
  }

  /// The person's month so far (the month of [anyDay]): days present, late days and late minutes.
  Future<MonthSummary> month(String staffId, DateTime anyDay) async {
    final first = DateTime(anyDay.year, anyDay.month, 1);
    final next = DateTime(anyDay.year, anyDay.month + 1, 1);
    final rows = await _db
        .from('attendance_days')
        .select('check_in_at, late_counted_minutes, excused')
        .eq('staff_id', staffId)
        .gte('day', _day.format(first))
        .lt('day', _day.format(next));
    var present = 0;
    var lateDays = 0;
    var lateMinutes = 0;
    for (final r in rows) {
      if (r['check_in_at'] != null) present++;
      final late = (r['late_counted_minutes'] as num?)?.toInt() ?? 0;
      if (late > 0 && r['excused'] != true) {
        lateDays++;
        lateMinutes += late;
      }
    }
    return MonthSummary(present: present, lateDays: lateDays, lateMinutes: lateMinutes);
  }

  /// The selfie goes to the person's own private folder (Supabase Storage until the Drive test).
  Future<String> uploadSelfie(String staffId, Uint8List jpeg) async {
    final path = '$staffId/${_day.format(DateTime.now())}.jpg';
    await _db.storage.from('selfies').uploadBinary(
          path,
          jpeg,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
        );
    return path;
  }

  /// [place] is the area name the phone looked up away from the office (see [placeFor]); the database labels
  /// the place itself: the office name at the office, "Away, Sikandra, 2.4 km from the office" away.
  Future<AttendanceDay> checkIn({required double lat, required double lng, required String selfiePath, String? place}) async {
    final row = await _db.rpc('attendance_check_in', params: {
      'p_lat': lat,
      'p_lng': lng,
      'p_place': place,
      'p_selfie_path': selfiePath,
    });
    return AttendanceDay.fromMap(Map<String, dynamic>.from(row as Map));
  }

  /// Without [place] the phone looks up the area itself when it is away from the office.
  Future<AttendanceDay> checkOut({required double lat, required double lng, String? place}) async {
    final row = await _db.rpc('attendance_check_out', params: {'p_lat': lat, 'p_lng': lng, 'p_place': place ?? await placeFor(lat, lng)});
    return AttendanceDay.fromMap(Map<String, dynamic>.from(row as Map));
  }

  /// The area name to send with a check-in or check-out at [lat], [lng]: looked up on the phone (Android) when
  /// it is not at the office; null at the office, on Windows, or when the lookup finds nothing.
  Future<String?> placeFor(double lat, double lng) async {
    try {
      final here = PlaceHere.of((await rules()).office, lat, lng);
      if (here.atOffice) return null;
      return await lookUpArea(lat, lng);
    } catch (_) {
      return null; // the place is a nicety; the check-in or check-out goes ahead without it
    }
  }

  /// Everyone tracked, with today's row if they checked in (needs attendance.view_all).
  Future<List<TeamDay>> teamToday() async {
    final staff = await _db.from('staff').select('id, name').eq('tracked', true).eq('active', true).order('name');
    final days = await _db.from('attendance_days').select().eq('day', _day.format(DateTime.now()));
    final byStaff = {for (final d in days) d['staff_id'] as String: AttendanceDay.fromMap(d)};
    return [for (final s in staff) TeamDay(name: s['name'] as String, day: byStaff[s['id'] as String], staffId: s['id'] as String)];
  }

  /// The requests waiting for a decision, and those decided since [since]: everyone's for a holder of
  /// attendance.view_all, otherwise your own (row security decides).
  Future<AttendanceRequests> requests({required DateTime since}) async {
    const cols = 'id, staff_id, kind, day, at_time, place, reason, status, decided_by, decided_at, created_at';
    final read = await Future.wait<List<Map<String, dynamic>>>([
      _db.from('attendance_requests').select(cols).eq('status', 'pending').order('day').order('created_at'),
      _db
          .from('attendance_requests')
          .select(cols)
          .neq('status', 'pending')
          .gte('decided_at', since.toUtc().toIso8601String())
          .order('decided_at', ascending: false)
          .limit(60),
    ]);
    return AttendanceRequests(
      waiting: sortWaiting([for (final r in read[0]) AttendanceRequest.fromMap(r)]),
      decided: sortDecided([for (final r in read[1]) AttendanceRequest.fromMap(r)]),
    );
  }

  /// Approves or declines a request (attendance.approve; never your own). Returns it as decided.
  Future<AttendanceRequest> decide(String requestId, {required bool approve}) async {
    final row = await _db.rpc('attendance_decide', params: {'p_request': requestId, 'p_approve': approve});
    return AttendanceRequest.fromMap(Map<String, dynamic>.from(row as Map));
  }

  /// Plain words for what stopped a decision.
  static String explainDecision(Object error) {
    final text = error is PostgrestException ? error.message : error.toString();
    if (text.contains('request_not_pending')) return 'Someone has already decided this request. The list shows how.';
    if (text.contains('not_allowed')) return 'Only someone who approves attendance decides a request, and nobody decides their own.';
    return 'That did not go through. Check the network and try again.';
  }

  /// Coming late, leaving early or checking in away; those who approve attendance decide it in the app.
  Future<void> ask({required String staffId, required String kind, required DateTime day, required String reason, String? atTime, String? place}) async {
    await _db.from('attendance_requests').insert({
      'staff_id': staffId,
      'kind': kind,
      'day': _day.format(day),
      'reason': reason,
      'at_time': atTime,
      'place': place,
    });
  }

  /// The database answers with short codes; these are the words people see.
  static String explain(Object error) {
    final text = error.toString();
    const words = {
      'already_checked_in': 'You have already checked in today.',
      'not_tracked': 'Attendance is not kept for you, so there is nothing to check in.',
      'selfie_required': 'The selfie did not save. Please take it again.',
      'location_required': 'The phone did not give its location. Turn location on and try again.',
      'not_checked_in': 'You have not checked in today.',
      'not_staff': 'This login is not linked to anyone in the team yet. Ask the CEO.',
      'TimeoutException': 'The phone could not find its place in time. Step near a window or outside and try again.',
    };
    for (final e in words.entries) {
      if (text.contains(e.key)) return e.value;
    }
    return 'That did not go through. Check the network and try again.';
  }
}

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) => AttendanceRepository(Supabase.instance.client));

/// The signed-in login's id. Whatever belongs to one person reloads when it changes, so after one
/// person logs out and another logs in (a shared office PC) nobody sees the last person's day.
final authUserIdProvider = Provider<String?>((ref) {
  final auth = Supabase.instance.client.auth;
  final current = auth.currentUser?.id;
  final sub = auth.onAuthStateChange.listen((state) {
    if (state.session?.user.id != current) ref.invalidateSelf();
  });
  ref.onDispose(sub.cancel);
  return current;
});

/// The signed-in person. Reloads when their own staff row changes on another device (a new name, check-in
/// turned on or off). A resync alone does not reload it: every screen's own provider reloads on a resync, and
/// they all follow this one.
final meProvider = FutureProvider<Staff>((ref) async {
  ref.watch(authUserIdProvider);
  String? mine;
  final sub = ref.watch(liveHubProvider).changes.where((c) => c.table == 'staff' && mine != null && c['id'] == mine).listen((_) => ref.invalidateSelf());
  ref.onDispose(sub.cancel);
  final me = await ref.watch(attendanceRepositoryProvider).me();
  mine = me.id;
  return me;
});

/// The office rules and the office pin, live: a change in Settings reaches every phone.
final rulesProvider = FutureProvider<AttendanceRules>((ref) {
  watchLive(ref, {'settings'}, where: (c) => c['key'] == 'attendance');
  ref.watch(authUserIdProvider);
  return ref.watch(attendanceRepositoryProvider).rules();
});

/// Today's own row, live.
final todayProvider = FutureProvider<AttendanceDay?>((ref) async {
  String? mine;
  watchLive(ref, {'attendance_days'}, where: (c) => mine == null || c['staff_id'] == mine);
  final me = await ref.watch(meProvider.future);
  mine = me.id;
  return ref.watch(attendanceRepositoryProvider).today(me.id);
});

final streakProvider = FutureProvider<int>((ref) async {
  String? mine;
  watchLive(ref, {'attendance_days'}, where: (c) => mine == null || c['staff_id'] == mine);
  final me = await ref.watch(meProvider.future);
  mine = me.id;
  return ref.watch(attendanceRepositoryProvider).onTimeStreak();
});

/// This month's days present, late days and late hours, for the profile.
final monthProvider = FutureProvider<MonthSummary>((ref) async {
  String? mine;
  watchLive(ref, {'attendance_days'}, where: (c) => mine == null || c['staff_id'] == mine);
  final me = await ref.watch(meProvider.future);
  mine = me.id;
  return ref.watch(attendanceRepositoryProvider).month(me.id, DateTime.now());
});

/// Everyone tracked with today's row, live: a check-in, an approved request or a change of who checks in.
final teamTodayProvider = FutureProvider<List<TeamDay>>((ref) async {
  watchLive(ref, {'attendance_days', 'attendance_requests', 'staff'});
  await ref.watch(meProvider.future);
  return ref.watch(attendanceRepositoryProvider).teamToday();
});

/// The attendance requests waiting and those decided in the last 7 days, live: a new request or a decision on
/// another device shows at once.
final attendanceRequestsProvider = FutureProvider<AttendanceRequests>((ref) async {
  watchLive(ref, {'attendance_requests'});
  await ref.watch(meProvider.future);
  return ref.watch(attendanceRepositoryProvider).requests(since: DateTime.now().subtract(const Duration(days: 7)));
});
