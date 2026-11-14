import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../core/data/live.dart';
import '../../core/data/offline.dart';
import '../my_day/my_day_time.dart';
import 'location_models.dart';
import 'location_repository.dart';

/// The location trail on the phone (note 46; docs/build-15.md, 5.4). Only for people marked as tracked, only
/// from check-in to check-out, and only stops leave the phone:
///
/// - the geolocator position stream runs as an Android foreground service, with the notification "Arka is
///   sharing your location while you are checked in", and reports a point after about 200 m;
/// - [StopDetector] turns the points (and one confirming fix after 5 quiet minutes) into stops;
/// - closed stops wait on the phone ([OfflineCache], so a restart keeps them) and go with location_sync every
///   15 minutes with the position now, at once when the network returns (a resync of the live feed), and at
///   check-out ([beforeCheckOut]);
/// - check-out (or the server closing the day) stops it all, and the notification goes.
///
/// Windows and the web have no trail. The app tells the trail who is signed in and whether they are checked
/// in ([update]); the shell asks for the location with a short why when Android needs it ([askPermission]).

/// Where the trail stands, for the shell's question.
enum TrailState {
  /// Not running: not tracked, not checked in, or not an Android phone.
  off,

  /// Sharing stops while checked in.
  on,

  /// Checked in, but Arka may not use the location yet: the shell asks, with a short why.
  needsPermission,

  /// The phone's location is turned off.
  serviceOff,

  /// Waiting for Arka to be in front: Android starts a location service only then.
  waiting,
}

/// The foreground notification, word for word (note 46).
const String trailNotificationText = 'Arka is sharing your location while you are checked in';

/// Whether this device keeps a trail: Android phones only.
bool get trailOnThisDevice => !kIsWeb && Platform.isAndroid;

/// The phone's own name for the area of a place (Android's address lookup, no paid map): the sub-locality,
/// else the locality; null when it finds nothing or there is no network.
Future<String?> areaAt(double lat, double lng) async {
  if (!trailOnThisDevice) return null;
  try {
    final marks = await geo.placemarkFromCoordinates(lat, lng).timeout(const Duration(seconds: 6));
    for (final m in marks) {
      final sub = (m.subLocality ?? '').trim();
      if (sub.isNotEmpty) return sub;
      final loc = (m.locality ?? '').trim();
      if (loc.isNotEmpty) return loc;
    }
  } catch (_) {
    // the name is a nicety; the database names the stop from the places it knows
  }
  return null;
}

class LocationTrail with WidgetsBindingObserver {
  /// [device] says whether this device keeps a trail (tests pass false); [changes] is the live feed, whose
  /// resyncs (the app back in front, the network back) send what waits.
  LocationTrail({required this.repo, required this.cache, Stream<LiveChange>? changes, bool? device}) : _device = device ?? trailOnThisDevice {
    if (!_device) return;
    WidgetsBinding.instance.addObserver(this);
    _observing = true;
    _resyncs = changes?.where((c) => c.isResync).listen((_) => unawaited(_sendWaiting()));
  }

  final LocationRepository repo;
  final OfflineCache cache;
  final bool _device;
  bool _observing = false;
  StreamSubscription<LiveChange>? _resyncs;

  /// Where the trail stands now.
  final ValueNotifier<TrailState> state = ValueNotifier(TrailState.off);

  /// Android lets Arka use the location only while it is open, not all the time: the shell offers the
  /// upgrade once a day (the service runs either way, as it starts while Arka is in front).
  final ValueNotifier<bool> onlyWhileOpen = ValueNotifier(false);

  String? _staff;
  bool _want = false;
  bool _on = false;
  bool _wasOn = false;
  Future<void>? _loading;
  bool _starting = false;
  bool _sending = false;
  StreamSubscription<Position>? _positions;
  Timer? _ticker;
  final StopDetector _detector = StopDetector();
  TrailQueue _queue = TrailQueue();
  DateTime? _lastSent;

  String get _key => 'trail:$_staff';

  static String _today() => OfficeTime.isoDay(OfficeTime.dayOf(DateTime.now()));

  /// The stops waiting on the phone (for tests and the waiting words).
  List<TrailStop> get waiting => _queue.stops;

  /// The person signed in, whether they are tracked, and today's check-in as the app knows it. [checkedIn]
  /// null means not known just now (no network at the start): the trail then keeps what it did today.
  /// [checkedOutAt] closes the last stop at the check-out time.
  Future<void> update({required String? staffId, required bool tracked, bool? checkedIn, DateTime? checkedOutAt}) async {
    if (!_device) return;
    if (staffId != _staff) {
      // another person signed in on this phone: the last person's trail stops
      if (_staff != null) await _stop(send: false);
      _staff = staffId;
      _loading = null;
      _wasOn = false;
    }
    if (staffId == null) return;
    await _load();
    final want = tracked && (checkedIn ?? _wasOn);
    if (want) {
      _want = true;
      if (_positions == null) await _start();
    } else if (_want || _positions != null) {
      _want = false;
      await _stop(send: true, at: checkedOutAt);
    }
  }

  /// Check-out is about to be saved: the stop the person is at closes now, and what waits goes while the
  /// database still takes it (it takes stops only while you are checked in). Waits at most [wait].
  Future<void> beforeCheckOut({Duration wait = const Duration(seconds: 8)}) async {
    if (!_device || _staff == null) return;
    final open = _detector.finish(DateTime.now());
    if (open != null) _addStop(open);
    try {
      await _send(force: true).timeout(wait);
    } catch (_) {
      // check-out goes ahead; the stops are the trail's own business
    }
  }

  /// After the person said yes to the short why: Android's own questions (the location, then "all the
  /// time"), then the trail starts.
  Future<void> askPermission() async {
    if (!_device) return;
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
        return;
      }
      if (p == LocationPermission.denied || p == LocationPermission.unableToDetermine) p = await Geolocator.requestPermission();
      // a second request with "while in use" given asks for "all the time" (Android 10 and later)
      if (p == LocationPermission.whileInUse) p = await Geolocator.requestPermission();
      onlyWhileOpen.value = p == LocationPermission.whileInUse;
    } catch (_) {
      // Android said no or showed nothing: the state below says so
    }
    if (_want && _positions == null) await _start();
  }

  /// Whether the shell should ask today for "all the time" (once a day while checked in).
  Future<bool> shouldAskAlways() async {
    if (!_device || !onlyWhileOpen.value || state.value != TrailState.on) return false;
    final asked = (await cache.get('trail_asked'))?.data;
    return asked != _today();
  }

  Future<void> markAsked() => cache.put('trail_asked', _today());

  Future<void> _start() async {
    if (_positions != null || _starting) return;
    _starting = true;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        state.value = TrailState.serviceOff;
        return;
      }
      final p = await Geolocator.checkPermission();
      if (p != LocationPermission.whileInUse && p != LocationPermission.always) {
        state.value = TrailState.needsPermission;
        return;
      }
      onlyWhileOpen.value = p == LocationPermission.whileInUse;
      final life = WidgetsBinding.instance.lifecycleState;
      if (life != null && life != AppLifecycleState.resumed) {
        state.value = TrailState.waiting; // starts on the next resume
        return;
      }
      _positions = Geolocator.getPositionStream(locationSettings: _streamSettings).listen(_onPosition, onError: _onError);
      _ticker ??= Timer.periodic(const Duration(minutes: 1), (_) => unawaited(_tick()));
      _on = true;
      state.value = TrailState.on;
      await _save();
      unawaited(_tick(first: true)); // a first fix to start from, and the first heartbeat
    } catch (_) {
      state.value = TrailState.waiting;
    } finally {
      _starting = false;
    }
  }

  static final LocationSettings _streamSettings = AndroidSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: pointFilterM,
    intervalDuration: const Duration(seconds: 60),
    foregroundNotificationConfig: const ForegroundNotificationConfig(
      notificationTitle: 'Arka',
      notificationText: trailNotificationText,
      notificationChannelName: 'Location while checked in',
      enableWakeLock: true,
      setOngoing: true,
    ),
  );

  Future<void> _stop({required bool send, DateTime? at}) async {
    final positions = _positions;
    _positions = null;
    _ticker?.cancel();
    _ticker = null;
    await positions?.cancel();
    final last = _detector.finish(at ?? DateTime.now());
    if (last != null) _addStop(last);
    _on = false;
    state.value = TrailState.off;
    if (send && !_queue.isEmpty) await _send(force: true);
    await _save();
  }

  void _onPosition(Position p) {
    final closed = _detector.add(Fix(p.latitude, p.longitude, p.timestamp, accuracy: p.accuracy));
    if (closed != null) _addStop(closed);
    unawaited(_save());
  }

  void _onError(Object e) {
    // the service stopped (location turned off, the permission taken back, Android refused to start it):
    // it starts again when Arka comes back to the front
    final positions = _positions;
    _positions = null;
    unawaited(positions?.cancel());
    state.value = e is LocationServiceDisabledException
        ? TrailState.serviceOff
        : (e is PermissionDeniedException ? TrailState.needsPermission : TrailState.waiting);
  }

  void _addStop(TrailStop s) {
    _queue.add(s);
    unawaited(_name(s));
  }

  Future<void> _name(TrailStop s) async {
    final area = await areaAt(s.lat, s.lng);
    if (area == null) return;
    _queue.name(s, area);
    await _save();
  }

  Future<void> _tick({bool first = false}) async {
    if (_positions == null) return;
    final now = DateTime.now();
    if (first || _detector.confirmDue(now)) {
      final f = await _fixNow();
      if (f != null) {
        final closed = _detector.add(f, confirm: true);
        if (closed != null) _addStop(closed);
      }
    }
    await _send();
    await _save();
  }

  /// A fix now: the phone's last one when it is fresh (the stream keeps it so), else a new one.
  Future<Fix?> _fixNow() async {
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null && DateTime.now().difference(last.timestamp) <= const Duration(seconds: 90)) {
        return Fix(last.latitude, last.longitude, last.timestamp, accuracy: last.accuracy);
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(accuracy: LocationAccuracy.high, timeLimit: const Duration(seconds: 30)),
      );
      return Fix(p.latitude, p.longitude, p.timestamp, accuracy: p.accuracy);
    } catch (_) {
      return null; // indoors, no fix in time: the next minute tries again
    }
  }

  /// The network came back or Arka came to the front: send what waits now; with nothing waiting, the
  /// 15-minute heartbeat keeps its time.
  Future<void> _sendWaiting() async {
    if (_staff == null) return;
    if (!_queue.isEmpty) {
      await _send(force: true);
    } else if (_positions != null) {
      await _send();
    }
  }

  /// One batch (or a few, when many stops waited), when one is due: every 15 minutes with the position now
  /// (the heartbeat that keeps a checked-in phone from showing as silent), or at once with [force].
  Future<void> _send({bool force = false}) async {
    if (_sending || _staff == null) return;
    final at = DateTime.now();
    if (!force && !syncDue(now: at, lastSent: _lastSent)) return;
    if (_queue.isEmpty && _positions == null) return; // nothing to say once the trail is off
    _sending = true;
    try {
      var rounds = 0;
      do {
        final batch = _queue.batch();
        await repo.sync(batch, now: _positions == null ? null : _detector.last);
        _queue.sent(batch);
        _lastSent = at;
        rounds++;
      } while (!_queue.isEmpty && rounds < 5);
      await _save();
    } catch (e) {
      if (isOfflineError(e)) return; // they wait on the phone; the next minute or the network's return sends them
      final text = e is PostgrestException ? e.message : '$e';
      if (text.contains('not_checked_in') || text.contains('not_tracked')) {
        // the database no longer takes stops for today (checked out, or no longer tracked)
        _queue = TrailQueue();
      }
      _lastSent = at; // a refusal: try again with the next heartbeat, not every minute
      await _save();
    } finally {
      _sending = false;
    }
  }

  Future<void> _load() => _staff == null ? Future.value() : (_loading ??= _readKept());

  Future<void> _readKept() async {
    final kept = (await cache.get(_key))?.data;
    if (kept is! Map) return;
    final today = _today();
    // stops of earlier days are not sent: the database takes your stops only while you are checked in
    _queue = TrailQueue([
      for (final s in TrailQueue.fromJson(kept['queue']).stops)
        if (OfficeTime.isoDay(OfficeTime.dayOf(s.arrivedAt)) == today) s,
    ]);
    if (kept['day'] == today) {
      _detector.restore(kept['detector']);
      _wasOn = kept['on'] == true;
      _lastSent = DateTime.tryParse('${kept['last_sent']}');
    }
  }

  Future<void> _save() async {
    if (_staff == null) return;
    await cache.put(_key, {
      'day': _today(),
      'on': _on,
      'queue': _queue.toJson(),
      'detector': _detector.toJson(),
      'last_sent': _lastSent?.toUtc().toIso8601String(),
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _want && _positions == null) unawaited(_start());
  }

  void dispose() {
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    _resyncs?.cancel();
    _positions?.cancel();
    _ticker?.cancel();
    state.dispose();
    onlyWhileOpen.dispose();
  }
}

/// The app's trail. The app updates it from the signed-in person and today's check-in (app.dart).
final locationTrailProvider = Provider<LocationTrail>((ref) {
  final trail = LocationTrail(
    repo: ref.watch(locationRepositoryProvider),
    cache: ref.watch(offlineCacheProvider),
    changes: ref.watch(liveHubProvider).changes,
  );
  ref.onDispose(trail.dispose);
  return trail;
});
