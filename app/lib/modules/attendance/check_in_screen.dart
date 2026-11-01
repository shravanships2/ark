import 'dart:io' show Platform;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/location.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import 'attendance_repository.dart';
import 'attendance_rules.dart';

/// Check in: one selfie from the front camera (no gallery), the phone's place and the time.
/// The database decides on time, late or away; this screen only takes the photo and asks.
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

  bool get _onPhone => !kIsWeb && Platform.isAndroid;

  @override
  void initState() {
    super.initState();
    if (_onPhone) {
      WidgetsBinding.instance.addObserver(this);
      _startCamera();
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
      final shot = await camera.takePicture();
      final jpeg = await shot.readAsBytes();
      final position = await currentPosition();
      final path = await repo.uploadSelfie(me.id, jpeg);
      await repo.checkIn(lat: position.latitude, lng: position.longitude, selfiePath: path);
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
    if (!_onPhone) {
      return Scaffold(
        appBar: AppBar(title: const Text('Check in')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text('Check in from your office phone: the selfie and the place come from the phone.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: ArkaColors.ink2)),
          ),
        ),
      );
    }
    final camera = _camera;
    return Scaffold(
      appBar: AppBar(title: const Text('Check in')),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: camera != null && camera.value.isInitialized
                  ? CameraPreview(camera)
                  : const ColoredBox(color: Color(0xFF0E1A10), child: Center(child: CircularProgressIndicator())),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Text('Look at the camera. One photo, no gallery uploads.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: ArkaColors.ink2)),
        ),
        const SizedBox(height: 12),
        Group(children: [
          Cell(
            icon: Icons.schedule,
            title: 'Office hours ${rules.officeHours}',
            subtitle: 'On time until ${rules.onTimeUntil}. After that it counts ${rules.lateBlockMinutes ~/ 60} hours late, unless Shravan excuses the day.',
          ),
          const Cell(
            icon: Icons.place_outlined,
            title: 'Your place is saved with the selfie',
            subtitle: 'Away from the office, the check-in waits for Shravan and counts once he approves.',
          ),
        ]),
        if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _busy || camera == null ? null : _checkIn,
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.photo_camera_outlined),
            label: Text(_busy ? 'Checking in' : 'Take the selfie and check in'),
          ),
        ),
      ),
    );
  }
}
