import 'package:go_router/go_router.dart';

import 'help_request_screen.dart';
import 'my_day_screen.dart';

/// My Day's routes, for the app's ShellRoute (router.dart puts them in):
/// - /my-day: My Day, every task in time order
/// - /my-day/help/:id: a help request (help_requests.id), for the person asked
final List<RouteBase> myDayRoutes = [
  GoRoute(
    path: '/my-day',
    builder: (context, state) => const MyDayScreen(),
    routes: [
      GoRoute(
        path: 'help/:id',
        builder: (context, state) => HelpRequestScreen(requestId: state.pathParameters['id']!),
      ),
    ],
  ),
];
