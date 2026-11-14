import 'package:go_router/go_router.dart';

import 'customer_screen.dart';
import 'customers_screen.dart';

/// Customers (docs/build-15.md, 5.3): `/customers`, the list (More on the phone), and `/customers/:id`, one
/// customer by the id of their won lead. Placed inside the app's ShellRoute by router.dart.
final List<RouteBase> customersRoutes = [
  GoRoute(
    path: '/customers',
    builder: (context, state) => const CustomersScreen(),
    routes: [
      GoRoute(path: ':id', builder: (context, state) => CustomerScreen(leadId: state.pathParameters['id']!)),
    ],
  ),
];
