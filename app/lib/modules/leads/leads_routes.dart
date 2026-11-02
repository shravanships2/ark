import 'package:go_router/go_router.dart';

import 'lead_add_screen.dart';
import 'lead_screen.dart';
import 'leads_screen.dart';
import 'needs_attention_screen.dart';

/// The Leads routes, placed inside the app's ShellRoute (tab bar on phones, sidebar on wide windows):
/// `/leads` the queues, `/leads/new` add a lead, `/leads/attention` Needs attention, `/leads/:id` the lead
/// page, and `/leads/:id?call=<call record id>` the lead page with that call's outcome sheet open. They
/// nest under `/leads`, so a lead opened from anywhere (other modules link to `/leads/{id}`) goes back to
/// the list.
final List<RouteBase> leadsRoutes = [
  GoRoute(
    path: '/leads',
    builder: (context, state) => const LeadsScreen(),
    routes: [
      GoRoute(path: 'new', builder: (context, state) => const AddLeadScreen()),
      GoRoute(path: 'attention', builder: (context, state) => const NeedsAttentionScreen()),
      GoRoute(
        path: ':id',
        builder: (context, state) => LeadScreen(
          leadId: state.pathParameters['id'] ?? '',
          callId: state.uri.queryParameters['call'],
        ),
      ),
    ],
  ),
];
