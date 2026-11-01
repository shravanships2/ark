import 'package:go_router/go_router.dart';

import 'lead_add_screen.dart';
import 'lead_screen.dart';
import 'leads_screen.dart';

/// The Leads routes, placed inside the app's ShellRoute (tab bar on phones, sidebar on wide windows):
/// '/leads' the list, '/leads/new' add a lead, '/leads/:id' the lead page. They nest under '/leads', so a
/// lead opened from anywhere (other modules link to '/leads/<id>') goes back to the list.
final List<RouteBase> leadsRoutes = [
  GoRoute(
    path: '/leads',
    builder: (context, state) => const LeadsScreen(),
    routes: [
      GoRoute(path: 'new', builder: (context, state) => const AddLeadScreen()),
      GoRoute(path: ':id', builder: (context, state) => LeadScreen(leadId: state.pathParameters['id'] ?? '')),
    ],
  ),
];
