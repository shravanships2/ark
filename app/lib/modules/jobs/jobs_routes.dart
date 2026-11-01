import 'package:go_router/go_router.dart';

import 'job_screen.dart';
import 'jobs_list_screen.dart';

/// The Jobs routes, for the app's ShellRoute: '/jobs' is the list and '/jobs/:id' the job page.
final List<RouteBase> jobsRoutes = [
  GoRoute(
    path: '/jobs',
    builder: (context, state) => const JobsListScreen(),
    routes: [
      GoRoute(
        path: ':id',
        builder: (context, state) => JobScreen(id: state.pathParameters['id']!),
      ),
    ],
  ),
];
