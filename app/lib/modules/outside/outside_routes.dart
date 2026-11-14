import 'package:go_router/go_router.dart';

import 'outside_screen.dart';
import 'trip_screens.dart';

/// Outside work and trips (docs/build-15.md, 5.2), placed inside the app's ShellRoute by router.dart:
/// `/outside` the open outside tasks by place, `/outside/plan` Plan a trip (`?place=<key>&staff=<id>&task=<id>`
/// to start on one), `/outside/trip/:id` one trip with its tasks.
final List<RouteBase> outsideRoutes = [
  GoRoute(
    path: '/outside',
    builder: (context, state) => const OutsideScreen(),
    routes: [
      GoRoute(
        path: 'plan',
        builder: (context, state) => PlanTripScreen(
          place: state.uri.queryParameters['place'],
          staff: state.uri.queryParameters['staff'],
          task: state.uri.queryParameters['task'],
        ),
      ),
      GoRoute(path: 'trip/:id', builder: (context, state) => TripScreen(id: state.pathParameters['id']!)),
    ],
  ),
];
