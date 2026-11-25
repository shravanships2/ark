import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data/live.dart';
import '../core/data/offline.dart';
import '../core/theme/theme.dart';
import '../modules/attendance/attendance_models.dart';
import '../modules/attendance/attendance_repository.dart';
import '../modules/calls/arka_notifications.dart';
import '../modules/calls/push_service.dart';
import '../modules/calls/call_tracker.dart';
import '../modules/calls/notify_policy.dart';
import '../modules/calls/phone_calls.dart';
import '../modules/location/location_trail.dart';
import '../modules/my_day/my_day_models.dart';
import '../modules/my_day/my_day_repository.dart';
import '../modules/updates/update_service.dart';
import 'env.dart';
import 'router.dart';

/// The app. On the Android phone it also runs what works across screens: the call tracker (the call log on
/// every open and resume), the database notifications that ring while Arka runs, the visit reminders
/// scheduled on the phone from your day, and a tapped notification opening its page.
///
/// Build 15, on every device with a database: the outbox (note 47) is made at the start with My Day's sender
/// registered, and sends again on every resync of the live feed (the app back in front, the network back);
/// the location trail (note 46, Android) follows the signed-in person and today's check-in; one-tap updates
/// (note 48) look for a new build on opening and when the app comes back after 6 hours.
class ArkaApp extends ConsumerStatefulWidget {
  const ArkaApp({super.key});

  @override
  ConsumerState<ArkaApp> createState() => _ArkaAppState();
}

class _ArkaAppState extends ConsumerState<ArkaApp> with WidgetsBindingObserver {
  StreamSubscription<String>? _taps;
  StreamSubscription<LiveChange>? _resyncs;

  bool get _onPhone => phoneHasCalls && Env.isConfigured;

  bool get _trailHere => trailOnThisDevice && Env.isConfigured;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startUpdates();
    if (Env.isConfigured) _startOffline();
    if (_trailHere) {
      ref.listenManual<AsyncValue<Staff>>(dayMeProvider, (_, __) => _updateTrail(), fireImmediately: true);
      ref.listenManual<AsyncValue<AttendanceDay?>>(todayProvider, (_, __) => _updateTrail(), fireImmediately: true);
    }
    if (!_onPhone) return;
    // Build 16 (G1): push through Firebase, when the build carries its settings
    _push = PushService(onRoute: _go);
    unawaited(_push!.start());
    final notices = ArkaNotifications.instance;
    _taps = notices.taps.listen(_go);
    ref.read(callTrackerProvider);
    ref.read(noticeFeedProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await notices.init();
      final route = notices.takeLaunchRoute();
      if (route != null) _go(route);
    });
  }

  PushService? _push;

  @override
  void dispose() {
    _push?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _taps?.cancel();
    _resyncs?.cancel();
    super.dispose();
  }

  /// One-tap updates: how the last Windows update went, then a look at the latest build.
  void _startUpdates() {
    final updates = ref.read(updateControllerProvider);
    unawaited(updates.readLastResult().then((_) => updates.check()));
  }

  /// The outbox with My Day's sender (Done saved with no network); the jobs module registers its own. On a
  /// resync, the signed-in person is read again when the start found no network.
  void _startOffline() {
    final box = ref.read(outboxProvider);
    registerDaySenders(box, ref.read(myDayRepositoryProvider));
    _resyncs = ref.read(liveHubProvider).changes.where((c) => c.isResync).listen((_) {
      final me = ref.read(meProvider);
      if (me.hasError && isOfflineError(me.error!)) ref.invalidate(meProvider);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(ref.read(updateControllerProvider).check());
  }

  /// A tapped notification opens its page over the one showing, so Back returns there.
  void _go(String route) {
    if (!mounted) return;
    ref.read(routerProvider).push(route);
  }

  /// The visit reminders follow your day: a visit moved, booked or done changes them.
  void _schedule(List<DayTask> tasks) {
    unawaited(ArkaNotifications.instance.scheduleVisits(visitReminders(tasks, DateTime.now())));
  }

  /// The trail follows the signed-in person, whether they are tracked, and today's check-in. With no
  /// network at the start today's row is not known, and the trail keeps what it did today.
  void _updateTrail() {
    final me = ref.read(dayMeProvider);
    final today = ref.read(todayProvider);
    final staff = me.valueOrNull;
    bool? checkedIn;
    DateTime? outAt;
    if (today.hasValue) {
      final d = today.valueOrNull;
      checkedIn = d != null && d.checkedIn && d.checkOutAt == null;
      outAt = d?.checkOutAt;
    } else if (today.hasError && !isOfflineError(today.error!)) {
      checkedIn = false;
    }
    unawaited(ref.read(locationTrailProvider).update(
          staffId: me.hasError && !isOfflineError(me.error!) ? null : staff?.id,
          tracked: staff?.tracked ?? false,
          checkedIn: checkedIn,
          checkedOutAt: outAt,
        ));
  }

  @override
  Widget build(BuildContext context) {
    if (_onPhone) {
      ref.listen<AsyncValue<MyDayData>>(myDayProvider, (_, next) {
        final day = next.valueOrNull;
        if (day != null) _schedule(day.tasks);
      });
    }
    return MaterialApp.router(
      title: 'Arka',
      debugShowCheckedModeBanner: false,
      theme: buildArkaTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
