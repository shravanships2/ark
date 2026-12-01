import 'package:go_router/go_router.dart';

import '../quotes/quote_file_screen.dart';
import 'lead_add_screen.dart';
import 'lead_screen.dart';
import 'leads_screen.dart';
import 'needs_attention_screen.dart';
import 'quote_desk_screen.dart';
import 'scorecard_screen.dart';
import 'visits_board_screen.dart';

/// The Leads routes, placed inside the app's ShellRoute (tab bar on phones, sidebar on wide windows):
/// `/leads` the queues, `/leads/new` add a lead, `/leads/attention` Needs attention (`?side=jobs` for its
/// Jobs side), `/leads/:id` the lead
/// page, and `/leads/:id?call=<call record id>` the lead page with that call's outcome sheet open. They
/// nest under `/leads`, so a lead opened from anywhere (other modules link to `/leads/{id}`) goes back to
/// the list.
final List<RouteBase> leadsRoutes = [
  // Build 16 (Step 2 C): the quote desk, on Windows the Quotes page
  GoRoute(path: '/quotes', builder: (context, state) => const QuoteDeskScreen()),
  // Build 16 (Step 2 D): the Windows Visits page, the survey board of a day
  GoRoute(path: '/visits', builder: (context, state) => const VisitsBoardScreen()),
  GoRoute(
    path: '/leads',
    builder: (context, state) => const LeadsScreen(),
    routes: [
      // `?then=quote` from New quote on the Quotes page: the saved lead opens on its quote file
      GoRoute(path: 'new', builder: (context, state) => AddLeadScreen(then: state.uri.queryParameters['then'])),
      // `?side=jobs` opens the Jobs side (note 43)
      GoRoute(path: 'attention', builder: (context, state) => NeedsAttentionScreen(side: state.uri.queryParameters['side'])),
      // Build 18: the Monday scorecard, for the CEO and the watchers (others see their own row)
      GoRoute(path: 'scorecard', builder: (context, state) => const ScorecardScreen()),
      GoRoute(
        path: ':id',
        builder: (context, state) => LeadScreen(
          leadId: state.pathParameters['id'] ?? '',
          callId: state.uri.queryParameters['call'],
          feedbackTask: state.uri.queryParameters['feedback'],
        ),
        routes: [
          // Build 17: the customer's quote file, `?line=<option>` to open one, `?how=visit` from a meeting
          GoRoute(
            path: 'quotes',
            builder: (context, state) => QuoteFileScreen(
              leadId: state.pathParameters['id'] ?? '',
              lineId: state.uri.queryParameters['line'],
              how: state.uri.queryParameters['how'] ?? 'office',
              startNew: state.uri.queryParameters['new'] == '1',
            ),
          ),
        ],
      ),
    ],
  ),
];
