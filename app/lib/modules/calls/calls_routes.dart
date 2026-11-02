import 'package:go_router/go_router.dart';

import 'calls_setup_screen.dart';
import 'calls_to_log_screen.dart';

/// The Calls routes, placed inside the app's ShellRoute by router.dart (docs/build-14.md, 5.3):
/// - /calls/setup: Calls on this phone (from More): the permissions, the office SIM, the battery saving
///   exemption and the last look at the call log;
/// - /calls/to-log: your calls with leads waiting for what happened (from My Day and Home); each opens
///   `/leads/<lead id>?call=<call record id>`.
///
/// The module: call_tracker.dart (the contract: dial, pending, takeFor) with call_watch.dart inside it on
/// Android; phone_calls.dart (permissions, the call log, the phone state, what is kept on the phone);
/// calls_models.dart (matching on the last ten digits, redials, the talk line, as plain Dart);
/// calls_repository.dart (my_lead_phones, calls_sync, my_calls_to_log); notify_policy.dart and
/// arka_notifications.dart (the quiet notifications: four kinds ring).
final List<RouteBase> callsRoutes = [
  GoRoute(path: '/calls/setup', builder: (context, state) => const CallsSetupScreen()),
  GoRoute(path: '/calls/to-log', builder: (context, state) => const CallsToLogScreen()),
];
