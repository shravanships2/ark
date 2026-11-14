import 'package:go_router/go_router.dart';

import 'cancel_screen.dart';
import 'collect_screen.dart';
import 'dispatch_screen.dart';
import 'installation_screen.dart';
import 'job_screen.dart';
import 'jobs_list_screen.dart';
import 'money_screen.dart';
import 'receipt_screen.dart';
import 'running_job_screen.dart';
import 'serials_screen.dart';
import 'stage_screen.dart';

/// The Jobs routes, for the app's ShellRoute:
/// '/jobs' the list (the Windows Board view at '/jobs?view=board'), '/jobs/:id' the job page,
/// '/jobs/:id/stage/:stage' one stage, '/jobs/:id/installation' installation day,
/// '/jobs/:id/collect/:step' collecting one payment step (a collection task on My Day opens it with
/// the task's ref_id), '/jobs/:id/cancel' the owner's cancel page, '/jobs/:id/dispatch' the dispatch
/// list, '/jobs/:id/serials' the serial scanner, '/jobs/:id/money' the receipts ledger,
/// '/jobs/:id/receipt' Record a receipt (`?step=<payment step id>&kind=<receipt type>` to start on one),
/// and '/jobs/running' Add a running job (the CEO; before ':id', so it is not read as a job id).
final List<RouteBase> jobsRoutes = [
  GoRoute(
    path: '/jobs',
    builder: (context, state) => JobsListScreen(view: state.uri.queryParameters['view'] == 'board' ? JobsView.board : JobsView.list),
    routes: [
      GoRoute(path: 'running', builder: (context, state) => const RunningJobScreen()),
      GoRoute(
        path: ':id',
        builder: (context, state) => JobScreen(
          id: state.pathParameters['id']!,
          openStepId: state.uri.queryParameters['step'],
          openIssueId: state.uri.queryParameters['issue'],
        ),
        routes: [
          GoRoute(
            path: 'stage/:stage',
            builder: (context, state) => StageScreen(id: state.pathParameters['id']!, stage: state.pathParameters['stage']!),
          ),
          GoRoute(path: 'installation', builder: (context, state) => InstallationScreen(id: state.pathParameters['id']!)),
          GoRoute(
            path: 'collect/:step',
            builder: (context, state) => CollectScreen(jobId: state.pathParameters['id']!, stepId: state.pathParameters['step']!),
          ),
          GoRoute(path: 'cancel', builder: (context, state) => CancelScreen(id: state.pathParameters['id']!)),
          GoRoute(path: 'dispatch', builder: (context, state) => DispatchScreen(id: state.pathParameters['id']!)),
          GoRoute(path: 'serials', builder: (context, state) => SerialsScreen(id: state.pathParameters['id']!)),
          GoRoute(path: 'money', builder: (context, state) => MoneyScreen(id: state.pathParameters['id']!)),
          GoRoute(
            path: 'receipt',
            builder: (context, state) => ReceiptScreen(
              jobId: state.pathParameters['id']!,
              stepId: state.uri.queryParameters['step'],
              kind: state.uri.queryParameters['kind'],
            ),
          ),
        ],
      ),
    ],
  ),
];
