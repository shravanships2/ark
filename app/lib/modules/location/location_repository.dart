import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_repository.dart';
import '../my_day/my_day_time.dart';
import 'live_models.dart';
import 'location_models.dart';

/// What the location trail asks of the database (docs/build-15.md, 4.1): location_sync sends your own
/// closed stops and where you are now, only while you are checked in and tracked; location_day and
/// team_last_seen read them for those who see everyone's attendance or everything.
///
/// Build 20 (piece G, live location): the phone's key (device_key_register), its phone check (location_push with
/// the state), the map's pins (location_latest), a day's points (location_trail), the office phones' setup
/// (office_phones), and the CEO's switch and two-minute request (live_switch, live_watch, live_unwatch).

/// One line of team_last_seen: where a tracked person was last seen today.
class LastSeen {
  const LastSeen({required this.staffId, required this.name, this.lastAt, this.placeName, this.checkedIn = false, this.silent = false});

  factory LastSeen.fromMap(Map<String, dynamic> m) => LastSeen(
        staffId: '${m['staff_id']}',
        name: _text(m['name']) ?? '',
        lastAt: m['last_at'] is String ? DateTime.tryParse(m['last_at'] as String) : null,
        placeName: _text(m['place_name']),
        checkedIn: m['checked_in'] == true,
        silent: m['silent'] == true,
      );

  final String staffId;
  final String name;
  final DateTime? lastAt;
  final String? placeName;
  final bool checkedIn;

  /// Checked in, and the phone has sent nothing for 20 minutes.
  final bool silent;
}

/// One stop of location_day: the place, its kind, when the person came and left.
class DayStop {
  const DayStop({
    required this.arrivedAt,
    this.id,
    this.lat,
    this.lng,
    this.placeName,
    this.placeKind,
    this.leadId,
    this.leftAt,
  });

  factory DayStop.fromMap(Map<String, dynamic> m) => DayStop(
        id: m['id']?.toString(),
        lat: (m['lat'] as num?)?.toDouble(),
        lng: (m['lng'] as num?)?.toDouble(),
        placeName: _text(m['place_name']),
        placeKind: _text(m['place_kind']),
        leadId: m['lead_id'] as String?,
        arrivedAt: DateTime.tryParse('${m['arrived_at']}') ?? DateTime.now(),
        leftAt: m['left_at'] is String ? DateTime.tryParse(m['left_at'] as String) : null,
      );

  final String? id;
  final double? lat;
  final double? lng;
  final String? placeName;

  /// `office`, `discom`, `bank`, `other` (a place Arka knows), or none: a customer's site or the area.
  final String? placeKind;

  /// The lead whose site this was, within 100 m.
  final String? leadId;
  final DateTime arrivedAt;
  final DateTime? leftAt;

  Duration get length => (leftAt ?? arrivedAt).difference(arrivedAt);
}

String? _text(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

class LocationRepository {
  /// The client is looked up when a call is made, so the repository can be made where there is no server
  /// (tests, screenshots).
  LocationRepository([SupabaseClient Function()? db]) : _db = db ?? (() => Supabase.instance.client);

  final SupabaseClient Function() _db;

  /// Sends closed stops and the position now (location_sync); answers how many stops the database kept.
  Future<int> sync(List<TrailStop> stops, {Fix? now}) async {
    final n = await _db().rpc('location_sync', params: {
      'p_stops': [for (final s in stops) s.toJson()],
      'p_now': now == null ? null : {'lat': now.lat, 'lng': now.lng, 'at': now.at.toUtc().toIso8601String()},
    });
    return (n as num?)?.toInt() ?? 0;
  }

  /// A person's stops on an office day (location_day; [day]'s year, month and day), in time order.
  Future<List<DayStop>> day(String staffId, DateTime day) async {
    final rows = await _db().rpc('location_day', params: {'p_staff': staffId, 'p_day': OfficeTime.isoDay(day)});
    final out = [
      for (final r in rows as List)
        if (r is Map) DayStop.fromMap(Map<String, dynamic>.from(r)),
    ]..sort((a, b) => a.arrivedAt.compareTo(b.arrivedAt));
    return out;
  }

  /// Where each tracked person was last seen today (team_last_seen).
  Future<List<LastSeen>> lastSeen() async {
    final rows = await _db().rpc('team_last_seen');
    return [
      for (final r in rows as List)
        if (r is Map) LastSeen.fromMap(Map<String, dynamic>.from(r)),
    ];
  }

  /// Build 20: this phone's key now signs for you (the key made on the phone; only its hash is kept).
  Future<void> registerKey(String key) async {
    await _db().rpc('device_key_register', params: {'p_key': key});
  }

  /// Build 20: what the phone says of itself (location on, allowed all the time, the battery setting, notices).
  Future<void> reportPhone(String key, PhoneCheck check) async {
    await _db().rpc('location_push', params: {'p_key': key, 'p_state': check.toJson()});
  }

  /// Build 20: each office phone's pin (location_latest).
  Future<List<LivePin>> latest() async {
    final rows = await _db().rpc('location_latest');
    return [
      for (final r in rows as List)
        if (r is Map) LivePin.fromMap(Map<String, dynamic>.from(r)),
    ];
  }

  /// Build 20: a person's points of an office day, in order (location_trail).
  Future<List<TrailPoint>> trail(String staffId, DateTime day) async {
    final rows = await _db().rpc('location_trail', params: {'p_staff': staffId, 'p_day': OfficeTime.isoDay(day)});
    return [
      for (final r in rows as List)
        if (r is Map) TrailPoint.fromMap(Map<String, dynamic>.from(r)),
    ]..sort((a, b) => a.at.compareTo(b.at));
  }

  /// Build 20: each tracked person's phone and whether it is set up (office_phones).
  Future<List<OfficePhone>> officePhones() async {
    final rows = await _db().rpc('office_phones');
    return [
      for (final r in rows as List)
        if (r is Map) OfficePhone.fromMap(Map<String, dynamic>.from(r)),
    ];
  }

  /// Build 20: Live location on or off (location.live).
  Future<void> liveSwitch(bool on) async {
    await _db().rpc('live_switch', params: {'p_on': on});
  }

  /// Build 20: the map's request, each minute while it is open: [staffId] (null: every office phone) is watched
  /// two more minutes, and the quiet phones are woken.
  Future<void> liveWatch(String? staffId) async {
    await _db().rpc('live_watch', params: {'p_staff': staffId});
  }

  /// Build 20: the map closed.
  Future<void> liveUnwatch(String? staffId) async {
    await _db().rpc('live_unwatch', params: {'p_staff': staffId});
  }

  /// The database answers with short codes; these are the words people see.
  static String explain(Object error) {
    final text = error is PostgrestException ? error.message : error.toString();
    const words = {
      'not_tracked': 'Location is not kept for this person.',
      'not_checked_in': 'Not checked in now, so nothing is kept.',
      'live_off': 'Live location is off in Settings, Location: the map shows the trail.',
      'invalid_value': 'The phone sent something Arka could not read. It tries again by itself.',
      'not_allowed': 'Your role does not see where the team is.',
      'not_staff': 'This login is not linked to anyone in the team yet. Ask Shravan.',
    };
    for (final e in words.entries) {
      if (text.contains(e.key)) return e.value;
    }
    return 'That did not load. Check the network and try again.';
  }
}

final locationRepositoryProvider = Provider<LocationRepository>((ref) => LocationRepository());

/// Reloads the calling provider every [every] while it is shown: the stops are not in the live feed (the
/// phones send them in batches), so the pages look again by themselves, and on every resync.
void _every(Ref ref, Duration every) {
  final t = Timer(every, ref.invalidateSelf);
  ref.onDispose(t.cancel);
}

/// Where the tracked people were last seen today. Reloads on a check-in or check-out, on a resync and every
/// 2 minutes.
final teamLastSeenProvider = FutureProvider.autoDispose<List<LastSeen>>((ref) async {
  watchLive(ref, {'attendance_days', 'staff'}, wait: const Duration(seconds: 1));
  _every(ref, const Duration(minutes: 2));
  await ref.watch(meProvider.future);
  final rows = await ref.watch(locationRepositoryProvider).lastSeen();
  return rows..sort(lastSeenOrder);
});

/// The silent first (a phone checked in that sent nothing for 20 minutes), then those checked in, the most
/// recently seen first, then the rest by name.
int lastSeenOrder(LastSeen a, LastSeen b) {
  int rank(LastSeen x) => x.silent ? 0 : (x.checkedIn ? 1 : 2);
  final r = rank(a).compareTo(rank(b));
  if (r != 0) return r;
  final at = (b.lastAt ?? DateTime(2000)).compareTo(a.lastAt ?? DateTime(2000));
  if (at != 0 && rank(a) < 2) return at;
  return a.name.compareTo(b.name);
}

/// One person's stops on one office day ("yyyy-mm-dd"). Today's reloads every 2 minutes.
final locationDayProvider = FutureProvider.autoDispose.family<List<DayStop>, ({String staffId, String day})>((ref, key) async {
  watchLive(ref, {'attendance_days'}, where: (c) => c['staff_id'] == key.staffId, wait: const Duration(seconds: 1));
  if (key.day == OfficeTime.isoDay(OfficeTime.dayOf(DateTime.now()))) _every(ref, const Duration(minutes: 2));
  await ref.watch(meProvider.future);
  final day = DateTime.parse(key.day);
  return ref.watch(locationRepositoryProvider).day(key.staffId, day);
});

/// Build 20: each office phone's pin on the map (location_latest), silent first. Reloads as live positions come
/// (only the CEO's, while his map watches), on a check-in or check-out, on a resync and every 2 minutes.
final livePinsProvider = FutureProvider.autoDispose<List<LivePin>>((ref) async {
  watchLive(ref, {'live_positions', 'attendance_days', 'staff'}, wait: const Duration(milliseconds: 700));
  _every(ref, const Duration(minutes: 2));
  await ref.watch(meProvider.future);
  final rows = await ref.watch(locationRepositoryProvider).latest();
  return rows..sort(livePinOrder);
});

/// Build 20: one person's points of one office day ("yyyy-mm-dd"), for the dotted path. Today's reloads every
/// 2 minutes.
final trailPointsProvider = FutureProvider.autoDispose.family<List<TrailPoint>, ({String staffId, String day})>((ref, key) async {
  if (key.day == OfficeTime.isoDay(OfficeTime.dayOf(DateTime.now()))) _every(ref, const Duration(minutes: 2));
  await ref.watch(meProvider.future);
  return ref.watch(locationRepositoryProvider).trail(key.staffId, DateTime.parse(key.day));
});

/// Build 20: the office phones and their setup, for Settings, Location.
final officePhonesProvider = FutureProvider.autoDispose<List<OfficePhone>>((ref) async {
  watchLive(ref, {'staff'});
  await ref.watch(meProvider.future);
  return ref.watch(locationRepositoryProvider).officePhones();
});
