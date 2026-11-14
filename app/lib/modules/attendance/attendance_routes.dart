import 'package:go_router/go_router.dart';

import 'attendance_screen.dart';

/// Attendance: `/attendance`, the requests to approve and today's team (the sidebar's Attendance on Windows,
/// More on the phone). The router takes it through `settingsRoutes`, ahead of the page being built there.
final List<RouteBase> attendanceRoutes = [
  GoRoute(path: '/attendance', builder: (context, state) => const AttendanceScreen()),
];
