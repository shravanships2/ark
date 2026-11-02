import 'package:go_router/go_router.dart';

import '../people/people_routes.dart';
import '../people/people_screen.dart';
import 'company_screen.dart';
import 'office_screen.dart';
import 'role_screen.dart';
import 'sales_settings_screen.dart';
import 'settings_screen.dart';
import 'steps_screen.dart';

/// Roles and Settings on Windows, the sidebar's last page: /settings, its role pages
/// (`/settings/roles/new`, `/settings/roles/:id`), the step recipe (`/settings/steps`), the sales settings
/// (`/settings/sales`), the office pin (`/settings/office`), the company details (`/settings/company`) and the
/// people it opens (`/settings/people/:id`).
final List<RouteBase> settingsRoutes = [
  GoRoute(
    path: '/settings',
    builder: (context, state) => const SettingsScreen(),
    routes: [
      GoRoute(path: 'steps', builder: (context, state) => const StepsScreen()),
      GoRoute(path: 'sales', builder: (context, state) => const SalesSettingsScreen()),
      GoRoute(path: 'office', builder: (context, state) => const OfficeScreen()),
      GoRoute(path: 'company', builder: (context, state) => const CompanyScreen()),
      GoRoute(path: 'roles/new', builder: (context, state) => const RoleScreen()),
      GoRoute(path: 'roles/:id', builder: (context, state) => RoleScreen(roleId: state.pathParameters['id'])),
      GoRoute(
        path: 'people',
        builder: (context, state) => const PeopleScreen(base: '/settings/people'),
        routes: personRoutes(base: '/settings/people', backWord: 'Roles and Settings', backPath: '/settings'),
      ),
    ],
  ),
];

/// The same page under Profile on the phone (/more/settings), so the More tab stays lit; its people
/// open in People (`/more/people/:id`).
final GoRoute moreSettingsRoute = GoRoute(
  path: 'settings',
  builder: (context, state) => const SettingsScreen(base: '/more/settings', peopleBase: '/more/people'),
  routes: [
    GoRoute(path: 'steps', builder: (context, state) => const StepsScreen(base: '/more/settings')),
    GoRoute(path: 'sales', builder: (context, state) => const SalesSettingsScreen(base: '/more/settings')),
    GoRoute(path: 'office', builder: (context, state) => const OfficeScreen(base: '/more/settings')),
    GoRoute(path: 'company', builder: (context, state) => const CompanyScreen(base: '/more/settings')),
    GoRoute(path: 'roles/new', builder: (context, state) => const RoleScreen(base: '/more/settings', peopleBase: '/more/people')),
    GoRoute(
      path: 'roles/:id',
      builder: (context, state) => RoleScreen(roleId: state.pathParameters['id'], base: '/more/settings', peopleBase: '/more/people'),
    ),
  ],
);
