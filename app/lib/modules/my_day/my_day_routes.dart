import 'package:go_router/go_router.dart';

import 'help_request_screen.dart';
import 'my_day_screen.dart';
import 'site_check_screen.dart';

/// My Day's routes, for the app's ShellRoute (router.dart puts them in):
/// - /my-day: My Day, every task in time order
/// - /my-day/of/:staff?name=: someone else's day, read only, for those who watch the sales team's tasks
/// - /my-day/site-check/:id: one technical site check (site_checks.id), for the installation team
/// - /my-day/help/:id: a help request (help_requests.id), for the person asked
final List<RouteBase> myDayRoutes = [
  GoRoute(
    path: '/my-day',
    builder: (context, state) => const MyDayScreen(),
    routes: [
      GoRoute(
        path: 'of/:staff',
        builder: (context, state) => MyDayScreen(staffId: state.pathParameters['staff'], name: state.uri.queryParameters['name']),
      ),
      GoRoute(
        path: 'site-check/:id',
        builder: (context, state) => SiteCheckScreen(checkId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: 'help/:id',
        builder: (context, state) => HelpRequestScreen(requestId: state.pathParameters['id']!),
      ),
    ],
  ),
];
