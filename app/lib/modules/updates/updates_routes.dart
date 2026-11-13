import 'package:go_router/go_router.dart';

import 'update_widgets.dart';

/// One-tap updates (docs/build-15.md, 5.4), placed inside the app's ShellRoute by router.dart:
/// - /updates: this build, the latest test build, and Update now (the strip at the top of the app opens the
///   same sheet)
final List<RouteBase> updatesRoutes = [
  GoRoute(path: '/updates', builder: (context, state) => const UpdatesScreen()),
];
