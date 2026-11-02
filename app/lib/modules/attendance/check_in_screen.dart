import 'dart:io' show Platform;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../core/location.dart';
import '../../core/ui/arka_ui.dart';
import '../my_day/my_day_time.dart';
import 'attendance_place.dart';
import 'attendance_repository.dart';
import 'attendance_rules.dart';

/// Check in: one selfie from the front camera (no gallery), the phone's place and the time (CheckIn board).
/// The place shows before the selfie: the office name inside the office radius, the area away from it (the
/// phone's own address lookup, Android). The database decides on time, late or away; this screen only takes
/// the photo, finds the place and asks.
class CheckInScreen extends ConsumerStatefulWidget {
  const CheckInScreen({super.key});

  @override
  ConsumerState<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends ConsumerState<CheckInScreen> with WidgetsBindingObserver {
  CameraController? _camera;
  bool _starting = false;
  String? _error;
  bool _busy = false;

  /// The place found when the screen opened, and where the phone was then.
  PlaceHere? _here;
  ({double lat, double lng})? _hereAt;
  bool _locating = false;
  String? _placeError;

  bool get _onPhone => !kIsWeb && Platform.isAndroid;

  @override
  void initState() {
    super.initState();
    if (_onPhone) {
      WidgetsBinding.instance.addObserver(this);
      _startCamera();
      _locating = true;
      Future.microtask(_locate);
    }
  }

  /// The camera is let go when the app leaves the screen (a permission prompt, the phone's settings)
  /// and opened again on return, as the camera plugin asks.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      final camera = _camera;
      if (camera != null && !_busy) {
        setState(() => _camera = null);
        camera.dispose();
      }
    } else if (state == AppLifecycleState.resumed && _camera == null) {
      _startCamera();
      if (_here == null && !_locating) _locate();
    }
  }

  Future<void> _startCamera() async {
    if (_starting) return;
    _starting = true;
    try {
      final cameras = await availableCameras();
      final front = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => cameras.first);
      final controller = CameraController(front, ResolutionPreset.medium, enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
      await controller.initialize();
      if (!mounted || _camera != null) {
        await controller.dispose();
        return;
      }
      setState(() {
        _camera = controller;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'The camera did not open. Allow camera access for Arka in the phone settings.');
    } finally {
      _starting = false;
    }
  }

  /// Finds the place to show before the selfie: against the office pin, with the area when away.
  Future<void> _locate() async {
    if (!mounted) return;
    setState(() {
      _locating = true;
      _placeError = null;
    });
    try {
      final rules = await ref.read(rulesProvider.future);
      final p = await currentPosition();
      var here = PlaceHere.of(rules.office, p.latitude, p.longitude);
      if (!here.atOffice) here = PlaceHere.of(rules.office, p.latitude, p.longitude, area: await lookUpArea(p.latitude, p.longitude));
      if (!mounted) return;
      setState(() {
        _here = here;
        _hereAt = (lat: p.latitude, lng: p.longitude);
      });
    } catch (e) {
      if (mounted) setState(() => _placeError = AttendanceRepository.explain(e));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  void dispose() {
    if (_onPhone) WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _checkIn() async {
    final camera = _camera;
    if (camera == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    // Taken before any wait: the screen may be closed while the phone works.
    final repo = ref.read(attendanceRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final me = await container.read(meProvider.future);
      final rules = await container.read(rulesProvider.future);
      final shot = await camera.takePicture();
      final jpeg = await shot.readAsBytes();
      final position = await currentPosition();
      // the area found when the screen opened, while the phone is still near there; else a new lookup
      var here = PlaceHere.of(rules.office, position.latitude, position.longitude);
      if (!here.atOffice) {
        final before = _hereAt;
        final near = before != null && distanceMeters(before.lat, before.lng, position.latitude, position.longitude) < 300;
        final area = near && _here?.area != null ? _here!.area : await lookUpArea(position.latitude, position.longitude);
        here = PlaceHere.of(rules.office, position.latitude, position.longitude, area: area);
      }
      final path = await repo.uploadSelfie(me.id, jpeg);
      await repo.checkIn(lat: position.latitude, lng: position.longitude, selfiePath: path, place: here.placeToSend);
      container.invalidate(todayProvider);
      container.invalidate(streakProvider);
      if (mounted) context.go('/home');
    } catch (e) {
      if (mounted) setState(() => _error = AttendanceRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rules = ref.watch(rulesProvider).valueOrNull ?? const AttendanceRules();
    final now = ref.watch(clockProvider)();
    if (!_onPhone) {
      return const Scaffold(
        backgroundColor: ArkaColors.bg,
        appBar: ArkaNavBar(title: 'Check in', back: 'Home'),
        body: ArkaNote(icon: ArkaIcons.camera, text: 'Check in from your office phone: the selfie and the place come from the phone.'),
      );
    }
    final camera = _camera;
    return CheckInBody(
      rules: rules,
      now: now,
      streak: ref.watch(streakProvider).valueOrNull ?? 0,
      place: _here,
      locating: _locating,
      placeError: _placeError,
      error: _error,
      busy: _busy,
      camera: camera != null && camera.value.isInitialized ? CameraPreview(camera) : null,
      onCheckIn: _busy || camera == null ? null : _checkIn,
      onLocate: _locating ? null : _locate,
    );
  }
}

/// The words of the place cell: where the phone is against the office pin.
(String, String) placeCellWords({PlaceHere? place, bool locating = false, String? error}) {
  if (place != null) {
    if (place.atOffice) return (place.words, 'Your place right now, from the phone');
    if (place.away) return (place.words, 'Away from the office: it counts once approved');
    return (place.words, 'The office pin is not set yet, so nobody counts as away');
  }
  if (error != null) return ('Location is off', error);
  return (locating ? 'Finding your place' : 'Your place', 'From the phone, saved with the selfie');
}

/// What the check-in screen shows, apart from the camera itself: the camera card, the place and the time, the
/// streak, and the button. [camera] null shows the dark ground while the camera opens.
class CheckInBody extends StatelessWidget {
  const CheckInBody({
    super.key,
    required this.rules,
    required this.now,
    this.streak = 0,
    this.place,
    this.locating = false,
    this.placeError,
    this.error,
    this.busy = false,
    this.camera,
    this.onCheckIn,
    this.onLocate,
  });

  final AttendanceRules rules;
  final DateTime now;
  final int streak;
  final PlaceHere? place;
  final bool locating;
  final String? placeError;
  final String? error;
  final bool busy;
  final Widget? camera;
  final VoidCallback? onCheckIn;
  final VoidCallback? onLocate;

  @override
  Widget build(BuildContext context) {
    final (placeTitle, placeLine) = placeCellWords(place: place, locating: locating, error: placeError);
    final day = '${DateFormat('EEEE d MMM').format(OfficeTime.wall(now))}, ${OfficeTime.clock(now)}';
    return Scaffold(
      backgroundColor: ArkaColors.bg,
      appBar: const ArkaNavBar(title: 'Check in', back: 'Home'),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(ArkaRadius.sheet),
            child: AspectRatio(
              aspectRatio: 358 / 330,
              child: Stack(fit: StackFit.expand, children: [
                camera == null
                    ? const ColoredBox(color: Color(0xFF0E1A10), child: Center(child: CircularProgressIndicator(color: ArkaColors.gold)))
                    : FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: 330, height: 440, child: camera)),
                const Positioned(left: 12, top: 12, child: ArkaTag('Front camera', status: ArkaStatus.gold)),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14,
                  child: Text('Look at the camera. One photo, no gallery uploads.', textAlign: TextAlign.center, style: ArkaType.small.copyWith(color: Colors.white)),
                ),
              ]),
            ),
          ),
        ),
        const ArkaGap(),
        ArkaGroup(children: [
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.place, color: place != null && place!.away ? ArkaTileColor.softGold : ArkaTileColor.soft),
            title: placeTitle,
            subtitle: placeLine,
            subtitleStyle: placeError != null && place == null ? ArkaType.subOrange : null,
            trailing: place == null && placeError != null && onLocate != null ? ArkaButton('Try again', kind: ArkaButtonKind.tint, small: true, onPressed: onLocate) : null,
          ),
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.soft),
            title: day,
            subtitle: 'Office hours ${rules.officeHours}. On time until ${rules.onTimeUntil}.',
          ),
        ]),
        if (streak > 0 && rules.isWorkingWeekday(OfficeTime.wall(now)) && rules.isOnTime(OfficeTime.wall(now)))
          ArkaNote(
            icon: ArkaIcons.badgeCheck,
            kind: ArkaNoteKind.mint,
            strong: 'On time $streak ${streak == 1 ? 'day' : 'days'} in a row.',
            text: 'Check in by ${rules.onTimeUntil} and it is ${streak + 1}.',
          ),
        if (error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: error!),
        ArkaCaption(
          'The selfie, the place and the time go to Attendance. Away from the office, the check-in waits for approval. '
          'After ${rules.onTimeUntil} a check-in counts ${rules.lateBlockMinutes ~/ 60} hours late, unless the day is excused. '
          'Your location is shared from check-in to check-out only.',
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: ArkaButton(busy ? 'Checking in' : 'Take the selfie and check in', icon: ArkaIcons.camera, block: true, onPressed: onCheckIn),
        ),
      ),
    );
  }
}
