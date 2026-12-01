import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/data/offline.dart';
import '../my_day/my_day_time.dart';
import 'live_models.dart';
import 'location_repository.dart';
import 'location_service.dart';

export 'location_service.dart' show areaAt, liveNotificationText;

/// The office phone's location, seen from Arka's screen (note 46; Build 20, piece G).
///
/// Since Build 20 the position, the stops and the sending run in the location service of their own
/// (location_service.dart), at any hour, on the phones of tracked people (R89). This class gives the phone's key
/// to the person signed in (device_key_register), starts the service when Android lets it, reports the phone
/// check (location on, allowed all the time, the battery setting, notices), and tells the shell when it should
/// ask for the location. Windows and the web have none. The app tells it who is signed in and whether they are
/// checked in ([update]); the shell asks with a short why when Android needs it ([askPermission]).

/// Where the location stands, for the shell's question.
enum TrailState {
  /// Not running: not tracked, or not an Android phone.
  off,

  /// The service runs.
  on,

  /// Arka may not use the location yet: the shell asks, with a short why.
  needsPermission,

  /// The phone's location is turned off.
  serviceOff,

  /// Waiting for Arka to be in front: Android starts a location service only then.
  waiting,
}

/// The service's notice, word for word (R89).
const String trailNotificationText = liveNotificationText;

/// Whether this device keeps a trail: Android phones only.
bool get trailOnThisDevice => serviceOnThisDevice;

class LocationTrail with WidgetsBindingObserver {
  /// [device] says whether this device runs the service (tests pass false).
  LocationTrail({required this.repo, required this.cache, bool? device}) : _device = device ?? trailOnThisDevice {
    if (!_device) return;
    WidgetsBinding.instance.addObserver(this);
    _observing = true;
  }

  final LocationRepository repo;
  final OfflineCache cache;
  final bool _device;
  bool _observing = false;

  /// Where the location stands now.
  final ValueNotifier<TrailState> state = ValueNotifier(TrailState.off);

  /// Android lets Arka use the location only while it is open, not all the time: the shell offers the upgrade
  /// once a day (the service still runs, but Android may hold its positions while Arka is closed).
  final ValueNotifier<bool> onlyWhileOpen = ValueNotifier(false);

  String? _staff;
  bool _want = false;
  bool _starting = false;
  bool? _checkedIn;
  String? _reported;
  String? _reportedDay;

  static String _today() => OfficeTime.isoDay(OfficeTime.dayOf(DateTime.now()));

  /// The person signed in, whether they are tracked, and today's check-in as the app knows it. Office phones
  /// are tracked at any hour, so the check-in only decides when the phone check is reported (at check-in, the
  /// CEO hears of a phone not ready). Signing out leaves the service running: the phone stays an office phone.
  Future<void> update({required String? staffId, required bool tracked, bool? checkedIn, DateTime? checkedOutAt}) async {
    if (!_device) return;
    final newIn = checkedIn == true && _checkedIn != true;
    _checkedIn = checkedIn ?? _checkedIn;
    if (staffId != _staff) {
      _staff = staffId;
      _reported = null;
    }
    if (staffId == null) return;
    _want = tracked;
    if (!tracked) {
      state.value = TrailState.off;
      return;
    }
    await _start(reportNow: newIn);
  }

  /// Check-out is about to be saved: the service sends what waits now (the database cuts the last stop at the
  /// check-out, so nothing is lost if it comes a little later).
  Future<void> beforeCheckOut({Duration wait = const Duration(seconds: 8)}) async {
    if (!_device || _staff == null) return;
    try {
      if (await LocationService.running) LocationService.flush();
    } catch (_) {
      // check-out goes ahead; the stops are the service's own business
    }
  }

  /// After the person said yes to the short why: Android's own questions (the location, then "all the time",
  /// then no battery limit for Arka), then the service starts.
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
      if (p == LocationPermission.always && !await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
        await FlutterForegroundTask.requestIgnoreBatteryOptimization();
      }
    } catch (_) {
      // Android said no or showed nothing: the state below says so
    }
    if (_want) await _start(reportNow: true);
  }

  /// Whether the shell should ask today for "all the time" (once a day).
  Future<bool> shouldAskAlways() async {
    if (!_device || !onlyWhileOpen.value || state.value != TrailState.on) return false;
    final asked = (await cache.get('trail_asked'))?.data;
    return asked != _today();
  }

  Future<void> markAsked() => cache.put('trail_asked', _today());

  Future<void> _start({bool reportNow = false}) async {
    if (_starting || _staff == null) return;
    _starting = true;
    try {
      final key = await LocationService.deviceKey();
      // the key signs for whoever is signed in here; given again after the database ended it
      if (await LocationService.keyOwner() != _staff) {
        try {
          await repo.registerKey(key);
          await LocationService.setKeyOwner(_staff!);
        } catch (_) {
          // no network: given at the next start; the service still keeps what it finds
        }
      }
      final check = await _check();
      if (!check.locationOn) {
        state.value = TrailState.serviceOff;
      } else {
        final p = await Geolocator.checkPermission();
        if (p != LocationPermission.whileInUse && p != LocationPermission.always) {
          state.value = TrailState.needsPermission;
        } else {
          onlyWhileOpen.value = p == LocationPermission.whileInUse;
          final life = WidgetsBinding.instance.lifecycleState;
          if (life != null && life != AppLifecycleState.resumed && !await LocationService.running) {
            state.value = TrailState.waiting; // starts on the next resume
          } else {
            state.value = await LocationService.start() ? TrailState.on : TrailState.waiting;
          }
        }
      }
      await _report(key, check, force: reportNow);
    } catch (_) {
      state.value = TrailState.waiting;
    } finally {
      _starting = false;
    }
  }

  /// What the phone says of itself, read with Arka in front (notices can be read only here).
  Future<PhoneCheck> _check() async {
    var on = true, always = true, battery = true, notices = true;
    try {
      on = await Geolocator.isLocationServiceEnabled();
    } catch (_) {}
    try {
      always = await Geolocator.checkPermission() == LocationPermission.always;
    } catch (_) {}
    try {
      battery = await FlutterForegroundTask.isIgnoringBatteryOptimizations;
    } catch (_) {}
    try {
      notices = await FlutterForegroundTask.checkNotificationPermission() == NotificationPermission.granted;
      await LocationService.setNotices(notices);
    } catch (_) {}
    return PhoneCheck(locationOn: on, always: always, batteryOk: battery, notices: notices);
  }

  /// The phone check goes to the database when it changed, at check-in ([force]) and once a day.
  Future<void> _report(String key, PhoneCheck check, {bool force = false}) async {
    final json = '${check.toJson()}';
    final today = _today();
    if (!force && json == _reported && today == _reportedDay) return;
    try {
      await repo.reportPhone(key, check);
      _reported = json;
      _reportedDay = today;
    } catch (_) {
      // the service sends it too, within the minute
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _want) unawaited(_start());
  }

  void dispose() {
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    state.dispose();
    onlyWhileOpen.dispose();
  }
}

/// The app's location on this phone. The app updates it from the signed-in person and today's check-in
/// (app.dart).
final locationTrailProvider = Provider<LocationTrail>((ref) {
  final trail = LocationTrail(
    repo: ref.watch(locationRepositoryProvider),
    cache: ref.watch(offlineCacheProvider),
  );
  ref.onDispose(trail.dispose);
  return trail;
});
