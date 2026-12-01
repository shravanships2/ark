import 'package:go_router/go_router.dart';

import 'location_screens.dart';

/// The location trail (docs/build-15.md, 5.4), placed inside the app's ShellRoute by router.dart:
/// - /location: where each tracked person was last seen today (team_last_seen), as a list or on the map
///   (Build 20, location_latest); `from=more` when opened from More on the phone
/// - /location/:staff?name=&day=: that person's day with the map and the stops (location_day, location_trail);
///   `day` is the office date, yyyy-mm-dd, today when left out
final List<RouteBase> locationRoutes = [
  GoRoute(
    path: '/location',
    builder: (context, state) => LastSeenScreen(back: state.uri.queryParameters['from'] == 'more' ? 'More' : 'Home'),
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
