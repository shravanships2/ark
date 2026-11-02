import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/theme.dart';
import '../modules/calls/arka_notifications.dart';
import '../modules/calls/call_tracker.dart';
import '../modules/calls/notify_policy.dart';
import '../modules/calls/phone_calls.dart';
import '../modules/my_day/my_day_models.dart';
import '../modules/my_day/my_day_repository.dart';
import 'env.dart';
import 'router.dart';

/// The app. On the Android phone it also runs what works across screens: the call tracker (the call log on
/// every open and resume), the database notifications that ring while Arka runs, the visit reminders
/// scheduled on the phone from your day, and a tapped notification opening its page.
class ArkaApp extends ConsumerStatefulWidget {
  const ArkaApp({super.key});

  @override
  ConsumerState<ArkaApp> createState() => _ArkaAppState();
}

class _ArkaAppState extends ConsumerState<ArkaApp> {
  StreamSubscription<String>? _taps;

  bool get _onPhone => phoneHasCalls && Env.isConfigured;

  @override
  void initState() {
    super.initState();
    if (!_onPhone) return;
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

  @override
  void dispose() {
    _taps?.cancel();
    super.dispose();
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
