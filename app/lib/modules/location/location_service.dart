import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../app/env.dart';
import 'live_models.dart';
import 'location_models.dart';

/// The office phone's location service (Build 20, piece G; docs/attendance-leave-and-live.md, sections 2 and 3).
///
/// Android only, for tracked people, at any hour (R89). It runs as a foreground service of its own
/// (flutter_foreground_task), in its own Flutter engine, so a swipe from the recent apps does not stop it; it
/// starts again after a restart of the phone, after an Arka update, when Android closed it, and when the server
/// sends a wake (the CEO's live map, or 15 quiet minutes). Android shows its notice, "Arka is sharing this office
/// phone's location", the whole time.
///
/// Each minute it may take the 10-minute point (the trail's step, from Settings), finds the stops while its person
/// is checked in, and calls location_push, signed with the phone's key, not the person's session. While the CEO's
/// map watches it, it sends the position now every 5 s when moving and every 30 s when still. Nothing waits on
/// the screen: the service keeps what it has not sent and sends it when the network returns.

/// The service's notice, word for word (R89).
const String liveNotificationText = "Arka is sharing this office phone's location";

/// Where the phone keeps its key, shared between the screen and the service (the key is made on the phone and
/// never leaves it but to sign in).
const String deviceKeyData = 'arka_device_key';

/// The person the key was last given to (device_key_register); cleared when the database ends the key.
const String keyOwnerData = 'arka_key_owner';

/// Whether notices are allowed, as the screen last read it (the service cannot ask Android itself).
const String noticesData = 'arka_notices';

/// What the service has not sent yet, kept on the phone between its starts.
const String engineData = 'arka_trail_engine';

/// Whether this device runs the service: Android phones only.
bool get serviceOnThisDevice => !kIsWeb && Platform.isAndroid;

/// The phone's own name for the area of a place (Android's address lookup, no paid map): the sub-locality, else
/// the locality; null when it finds nothing or there is no network.
Future<String?> areaAt(double lat, double lng) async {
  if (!serviceOnThisDevice) return null;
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

/// A new key for this phone: 32 random bytes as 64 hex characters.
String newDeviceKey([math.Random? random]) {
  final r = random ?? math.Random.secure();
  return [for (var i = 0; i < 32; i++) r.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
}

/// What the service decides, apart from Android: when a point is due, what goes in a call, and what the
/// database's answer changes. Plain Dart, tested in test/live_test.dart.
class TrailEngine {
  TrailEngine({this.stepMinutes = 10});

  /// The trail's step in minutes, as the database last said (Settings, 5 to 60).
  int stepMinutes;

  /// The 10-minute points not sent yet, as location_push takes them.
  final List<Map<String, dynamic>> points = [];

  /// The stops while checked in, as before.
  final StopDetector detector = StopDetector();
  TrailQueue stops = TrailQueue();

  /// When the last point was taken (the phone's clock).
  DateTime? lastPointAt;

  /// Until when the CEO's map watches this phone; null when it does not.
  DateTime? liveUntil;

  /// Whether the person is checked in, as the database last said.
  bool checkedIn = false;

  /// The phone check last sent, and when.
  String? lastState;
  DateTime? lastStateAt;

  /// At most this many points wait (two weeks at the 10-minute step).
  static const int maxPoints = 2000;

  bool liveAt(DateTime now) => liveUntil != null && now.isBefore(liveUntil!);

  /// A point is due a step after the last one (20 s early, so a minute's tick never skips one).
  bool pointDue(DateTime now) => lastPointAt == null || now.difference(lastPointAt!) >= Duration(minutes: stepMinutes) - const Duration(seconds: 20);

  void addPoint(Map<String, dynamic> point, DateTime now) {
    points.add(point);
    lastPointAt = now;
    if (points.length > maxPoints) points.removeRange(0, points.length - maxPoints);
  }

  /// A position from the stream or a confirming fix: the stops, only while checked in.
  void feed(Fix f, {bool confirm = false}) {
    if (!checkedIn) return;
    final closed = detector.add(f, confirm: confirm);
    if (closed != null) stops.add(closed);
  }

  /// The phone check to send: when it changed, or every 30 minutes; null otherwise.
  Map<String, dynamic>? stateToSend(PhoneCheck check, DateTime now) {
    final json = jsonEncode(check.toJson());
    if (json == lastState && lastStateAt != null && now.difference(lastStateAt!) < const Duration(minutes: 30)) return null;
    return check.toJson();
  }

  /// The body of one location_push call: at most 300 points and 20 stops.
  Map<String, dynamic> body(String key, {Map<String, dynamic>? live, Map<String, dynamic>? state}) => {
        'p_key': key,
        'p_points': points.take(300).toList(),
        'p_stops': [for (final s in stops.batch()) s.toJson()],
        'p_live': live,
        'p_state': state,
      };

  /// The database answered a call that carried [sentPoints] points, [sentStops] and [sentState]: those are
  /// done; the step, the watch and the check-in are as it says. Checked out since: the open stop closes now (the
  /// database cuts it at the check-out).
  void applyReply(Map<String, dynamic> reply, {required int sentPoints, required List<TrailStop> sentStops, Map<String, dynamic>? sentState, required DateTime now}) {
    points.removeRange(0, math.min(sentPoints, points.length));
    stops.sent(sentStops);
    final step = reply['step'];
    if (step is num && step >= 5 && step <= 60) stepMinutes = step.toInt();
    liveUntil = reply['live'] == true ? (DateTime.tryParse('${reply['until']}') ?? now.add(const Duration(minutes: 2))) : null;
    final wasIn = checkedIn;
    checkedIn = reply['checked_in'] == true;
    if (wasIn && !checkedIn) {
      final last = detector.finish(now);
      if (last != null) stops.add(last);
    }
    if (sentState != null) {
      lastState = jsonEncode(sentState);
      lastStateAt = now;
    }
  }

  /// The database refused what waited as malformed: it is dropped, so it never blocks the next calls.
  void dropWaiting({required int sentPoints, required List<TrailStop> sentStops}) {
    points.removeRange(0, math.min(sentPoints, points.length));
    stops.sent(sentStops);
  }

  Map<String, dynamic> toJson() => {
        'step': stepMinutes,
        'points': points,
        'stops': stops.toJson(),
        'detector': detector.toJson(),
        'last_point_at': lastPointAt?.toUtc().toIso8601String(),
        'live_until': liveUntil?.toUtc().toIso8601String(),
        'checked_in': checkedIn,
        'state': lastState,
        'state_at': lastStateAt?.toUtc().toIso8601String(),
      };

  void restore(Object? json) {
    if (json is! Map) return;
    final step = json['step'];
    if (step is num && step >= 5 && step <= 60) stepMinutes = step.toInt();
    points
      ..clear()
      ..addAll([for (final p in (json['points'] is List ? json['points'] as List : const [])) if (p is Map) Map<String, dynamic>.from(p)]);
    stops = TrailQueue.fromJson(json['stops']);
    detector.restore(json['detector']);
    lastPointAt = DateTime.tryParse('${json['last_point_at']}');
    liveUntil = DateTime.tryParse('${json['live_until']}');
    checkedIn = json['checked_in'] == true;
    lastState = json['state'] is String ? json['state'] as String : null;
    lastStateAt = DateTime.tryParse('${json['state_at']}');
  }
}

/// A position as location_push takes it.
Map<String, dynamic> pointOf(Position p, {int? battery}) => {
      'lat': double.parse(p.latitude.toStringAsFixed(6)),
      'lng': double.parse(p.longitude.toStringAsFixed(6)),
      'at': p.timestamp.toUtc().toIso8601String(),
      'acc': double.parse(p.accuracy.toStringAsFixed(1)),
      'speed': p.speed.isFinite && p.speed >= 0 ? double.parse(p.speed.toStringAsFixed(2)) : null,
      'heading': p.heading.isFinite && p.heading >= 0 ? double.parse(p.heading.toStringAsFixed(0)) : null,
      'battery': battery,
      'mocked': p.isMocked,
    };

Fix fixOf(Position p) => Fix(p.latitude, p.longitude, p.timestamp, accuracy: p.accuracy);

/// How the service listens: checked in (as the trail did), not checked in (lighter on the battery), or live
/// while the CEO's map watches (the highest setting).
enum _Mode { rest, work, live }

/// The service's entry point, in its own engine.
@pragma('vm:entry-point')
void arkaLocationTaskStart() {
  FlutterForegroundTask.setTaskHandler(ArkaLocationTask());
}

/// The location service itself (it runs in the service's engine, with the plugins but no screen).
class ArkaLocationTask extends TaskHandler {
  final TrailEngine engine = TrailEngine();
  final Battery _battery = Battery();
  String? _key;
  StreamSubscription<Position>? _stream;
  _Mode? _mode;
  bool _sending = false;
  bool _ticking = false;
  DateTime? _lastLiveSent;
  Position? _last;
  int? _batteryLevel;
  DateTime? _batteryAt;

  /// When the stream last gave a position, and when it was last opened (a live stream silent for 30 s is
  /// opened again: the location plugin answers nothing when it is asked before its own service is bound).
  DateTime? _lastEventAt;
  DateTime? _listenedAt;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    _key = await FlutterForegroundTask.getData<String>(key: deviceKeyData);
    final kept = await FlutterForegroundTask.getData<String>(key: engineData);
    if (kept != null) {
      try {
        engine.restore(jsonDecode(kept));
      } catch (_) {
        // a broken copy: start afresh
      }
    }
    if (_key == null || !Env.isConfigured) {
      await FlutterForegroundTask.stopService();
      return;
    }
    // the location plugin binds its own service when this engine starts: a moment for it before listening
    await Future<void>.delayed(const Duration(seconds: 2));
    await _listen(_modeNow(DateTime.now()));
    unawaited(_tick(first: true));
  }

  @override
  void onRepeatEvent(DateTime timestamp) => unawaited(_tick());

  @override
  void onReceiveData(Object data) {
    // a wake from the server (the CEO's map) or Arka before a check-out: send now, and listen as it answers
    if (data == 'wake' || data == 'flush') unawaited(_send());
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    await _stream?.cancel();
    _stream = null;
    await _save();
  }

  _Mode _modeNow(DateTime now) => engine.liveAt(now) ? _Mode.live : (engine.checkedIn ? _Mode.work : _Mode.rest);

  static LocationSettings _settings(_Mode m) => switch (m) {
        _Mode.live => AndroidSettings(accuracy: LocationAccuracy.best, distanceFilter: 0, intervalDuration: const Duration(seconds: 5)),
        _Mode.work => AndroidSettings(accuracy: LocationAccuracy.high, distanceFilter: pointFilterM, intervalDuration: const Duration(seconds: 60)),
        _Mode.rest => AndroidSettings(accuracy: LocationAccuracy.medium, distanceFilter: pointFilterM, intervalDuration: const Duration(minutes: 2)),
      };

  /// Listens in the way [m] needs; nothing changes when it already does.
  Future<void> _listen(_Mode m, {bool again = false}) async {
    if (m == _mode && _stream != null && !again) return;
    await _stream?.cancel();
    _stream = null;
    _mode = m;
    _listenedAt = DateTime.now();
    try {
      _stream = Geolocator.getPositionStream(locationSettings: _settings(m)).listen(_onPosition, onError: (Object _) {
        // location turned off, or the permission taken back: the next minute tries again, and the phone check says why
        final s = _stream;
        _stream = null;
        unawaited(s?.cancel());
      });
    } catch (_) {
      _stream = null;
    }
  }

  void _onPosition(Position p) {
    _last = p;
    _lastEventAt = DateTime.now();
    engine.feed(fixOf(p));
    if (_mode != _Mode.live) return;
    final now = DateTime.now();
    final gap = p.speed >= movingMetresPerSecond ? const Duration(seconds: 5) : const Duration(seconds: 30);
    final sent = _lastLiveSent;
    if (sent != null && now.difference(sent) < gap - const Duration(milliseconds: 600)) return;
    _lastLiveSent = now;
    unawaited(_withBattery().then((b) => _send(live: pointOf(p, battery: b))));
  }

  Future<int?> _withBattery() async {
    final at = _batteryAt;
    if (at != null && DateTime.now().difference(at) < const Duration(minutes: 5)) return _batteryLevel;
    try {
      _batteryLevel = await _battery.batteryLevel;
      _batteryAt = DateTime.now();
    } catch (_) {
      // some phones do not say
    }
    return _batteryLevel;
  }

  /// A fix now: the stream's last one when fresh, else a new one.
  Future<Position?> _fix() async {
    final last = _last;
    if (last != null && DateTime.now().difference(last.timestamp) <= const Duration(seconds: 90)) return last;
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(accuracy: _mode == _Mode.rest ? LocationAccuracy.medium : LocationAccuracy.high, timeLimit: const Duration(seconds: 30)),
      );
      _last = p;
      return p;
    } catch (_) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null; // indoors or location off: the next minute tries again
      }
    }
  }

  Future<void> _tick({bool first = false}) async {
    if (_ticking) return;
    _ticking = true;
    try {
      final now = DateTime.now();
      if (_stream == null) {
        await _listen(_modeNow(now)); // it stopped: try again
      } else if (_mode == _Mode.live) {
        final heard = _lastEventAt;
        final opened = _listenedAt;
        final quiet = heard == null || now.difference(heard) > const Duration(seconds: 30);
        if (quiet && opened != null && now.difference(opened) > const Duration(seconds: 30)) await _listen(_Mode.live, again: true);
      }
      if (engine.checkedIn && engine.detector.confirmDue(now)) {
        final f = await _fix();
        if (f != null) engine.feed(fixOf(f), confirm: true);
      }
      if (first || engine.pointDue(now)) {
        final f = await _fix();
        if (f != null) {
          engine.addPoint(pointOf(f, battery: await _withBattery()), now);
          engine.feed(fixOf(f)); // the stops hear of it too, if the stream was quiet
        }
      }
      await _nameStops();
      // watched but the stream gave nothing for 30 s: a position now, at least once a minute
      final sent = _lastLiveSent;
      if (_mode == _Mode.live && (sent == null || now.difference(sent) > const Duration(seconds: 30))) {
        final f = await _fix();
        if (f != null) {
          _lastLiveSent = now;
          await _send(live: pointOf(f, battery: await _withBattery()));
          return;
        }
      }
      await _send();
    } finally {
      _ticking = false;
    }
  }

  Future<void> _nameStops() async {
    for (final s in engine.stops.stops.where((s) => s.area == null).take(3)) {
      final area = await areaAt(s.lat, s.lng);
      if (area != null) engine.stops.name(s, area);
    }
  }

  /// What the phone says of itself; notices as the screen last read them.
  Future<PhoneCheck> _check() async {
    var on = true, always = true, battery = true;
    try {
      on = await Geolocator.isLocationServiceEnabled();
    } catch (_) {}
    try {
      always = await Geolocator.checkPermission() == LocationPermission.always;
    } catch (_) {}
    try {
      battery = await FlutterForegroundTask.isIgnoringBatteryOptimizations;
    } catch (_) {}
    final notices = await FlutterForegroundTask.getData<bool>(key: noticesData) ?? true;
    return PhoneCheck(locationOn: on, always: always, batteryOk: battery, notices: notices);
  }

  /// One call to location_push with what waits (and the position now while live).
  Future<void> _send({Map<String, dynamic>? live}) async {
    final key = _key;
    if (_sending || key == null) return;
    _sending = true;
    final now = DateTime.now();
    final state = engine.stateToSend(await _check(), now);
    final sentPoints = math.min(engine.points.length, 300);
    final sentStops = engine.stops.batch();
    try {
      final res = await http
          .post(
            Uri.parse('${Env.supabaseUrl}/rest/v1/rpc/location_push'),
            headers: {'apikey': Env.supabaseKey, 'Content-Type': 'application/json'},
            body: jsonEncode(engine.body(key, live: live, state: state)),
          )
          .timeout(const Duration(seconds: 25));
      if (res.statusCode == 200) {
        final reply = jsonDecode(res.body);
        if (reply is Map) {
          engine.applyReply(Map<String, dynamic>.from(reply), sentPoints: sentPoints, sentStops: sentStops, sentState: state, now: now);
          await _listen(_modeNow(DateTime.now()));
        }
      } else if (res.body.contains('not_allowed') || res.body.contains('not_tracked')) {
        // the key was ended (this person signed in on another phone) or the person is no longer tracked:
        // Arka gives the key again when it is opened here
        await FlutterForegroundTask.removeData(key: keyOwnerData);
        await _save();
        await FlutterForegroundTask.stopService();
        return;
      } else if (res.body.contains('invalid_value')) {
        engine.dropWaiting(sentPoints: sentPoints, sentStops: sentStops);
      }
    } catch (_) {
      // no network: everything waits for the next minute
    } finally {
      _sending = false;
    }
    await _save();
  }

  Future<void> _save() async {
    try {
      await FlutterForegroundTask.saveData(key: engineData, value: jsonEncode(engine.toJson()));
    } catch (_) {}
  }
}

/// What the screen does with the service: start it, stop it, wake it.
class LocationService {
  LocationService._();

  /// The notice's channel and the service's options: a tick every minute, back after a restart and an update,
  /// back when Android closed it, not stopped by a swipe.
  static void init() => FlutterForegroundTask.init(
        androidNotificationOptions: AndroidNotificationOptions(
          channelId: 'arka_location',
          channelName: 'Office phone location',
          channelDescription: "The notice Android shows while Arka shares this office phone's location",
          channelImportance: NotificationChannelImportance.LOW,
          priority: NotificationPriority.LOW,
          onlyAlertOnce: true,
        ),
        iosNotificationOptions: const IOSNotificationOptions(showNotification: false),
        foregroundTaskOptions: ForegroundTaskOptions(
          eventAction: ForegroundTaskEventAction.repeat(60000),
          autoRunOnBoot: true,
          autoRunOnMyPackageReplaced: true,
          allowWakeLock: true,
          allowWifiLock: true,
          allowAutoRestart: true,
          stopWithTask: false,
        ),
      );

  /// This phone's key, made the first time it is asked for.
  static Future<String> deviceKey() async {
    var key = await FlutterForegroundTask.getData<String>(key: deviceKeyData);
    if (key == null || key.length < 32) {
      key = newDeviceKey();
      await FlutterForegroundTask.saveData(key: deviceKeyData, value: key);
    }
    return key;
  }

  /// The person the key was last given to.
  static Future<String?> keyOwner() => FlutterForegroundTask.getData<String>(key: keyOwnerData);

  static Future<void> setKeyOwner(String staffId) => FlutterForegroundTask.saveData(key: keyOwnerData, value: staffId);

  /// Notices allowed, as the screen read it, for the service's phone check.
  static Future<void> setNotices(bool allowed) => FlutterForegroundTask.saveData(key: noticesData, value: allowed);

  static Future<bool> get running => FlutterForegroundTask.isRunningService;

  /// Starts the service; true when it runs.
  static Future<bool> start() async {
    init();
    if (await FlutterForegroundTask.isRunningService) return true;
    final r = await FlutterForegroundTask.startService(
      serviceId: 4710,
      serviceTypes: [ForegroundServiceTypes.location],
      notificationTitle: 'Arka',
      notificationText: liveNotificationText,
      notificationIcon: const NotificationIcon(metaDataName: 'in.stgreenenergy.arka.location_icon'),
      callback: arkaLocationTaskStart,
    );
    return r is ServiceRequestSuccess;
  }

  /// Sends what waits now (before a check-out).
  static void flush() => FlutterForegroundTask.sendDataToTask('flush');

  /// A wake from the server: the running service sends at once; a stopped one starts.
  static Future<void> wake() async {
    if (await FlutterForegroundTask.isRunningService) {
      FlutterForegroundTask.sendDataToTask('wake');
    } else if (await FlutterForegroundTask.getData<String>(key: deviceKeyData) != null) {
      await start();
    }
  }
}
