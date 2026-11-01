import 'package:go_router/go_router.dart';

import 'collect_screen.dart';
import 'job_screen.dart';
import 'jobs_list_screen.dart';

/// The Jobs routes, for the app's ShellRoute:
/// '/jobs' the list, '/jobs/:id' the job page, and '/jobs/:id/collect/:step' collecting one payment step
/// (a collection task on My Day can open it with the task's ref_id).
final List<RouteBase> jobsRoutes = [
  GoRoute(
    path: '/jobs',
    builder: (context, state) => const JobsListScreen(),
    routes: [
      GoRoute(
        path: ':id',
        builder: (context, state) => JobScreen(id: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'collect/:step',
            builder: (context, state) => CollectScreen(jobId: state.pathParameters['id']!, stepId: state.pathParameters['step']!),
          ),
        ],
      ),
    ],
  ),
];
