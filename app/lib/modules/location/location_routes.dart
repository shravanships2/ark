import 'package:go_router/go_router.dart';

import 'location_screens.dart';

/// The location trail (docs/build-15.md, 5.4), placed inside the app's ShellRoute by router.dart:
/// - /location: where each tracked person was last seen today (team_last_seen)
/// - /location/:staff?name=&day=: that person's day as a list of stops (location_day); `day` is the office
///   date, yyyy-mm-dd, today when left out
final List<RouteBase> locationRoutes = [
  GoRoute(
    path: '/location',
    builder: (context, state) => const LastSeenScreen(),
    routes: [
      GoRoute(
        path: ':staff',
        builder: (context, state) => DayStopsScreen(
          staffId: state.pathParameters['staff']!,
          name: state.uri.queryParameters['name'],
          day: state.uri.queryParameters['day'],
        ),
      ),
    ],
  ),
];
