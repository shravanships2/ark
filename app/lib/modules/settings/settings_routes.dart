import 'package:go_router/go_router.dart';

import '../attendance/attendance_routes.dart';
import '../location/live_screens.dart';
import '../people/people_routes.dart';
import '../people/people_screen.dart';
import '../quotes/quote_settings_screen.dart';
import 'company_screen.dart';
import 'drive_screen.dart';
import 'hours_screen.dart';
import 'office_screen.dart';
import 'places_screen.dart';
import 'role_screen.dart';
import 'sales_settings_screen.dart';
import 'settings_screen.dart';
import 'steps_screen.dart';

/// Roles and Settings on Windows, the sidebar's last page: /settings, its role pages
/// (`/settings/roles/new`, `/settings/roles/:id`), the step recipe (`/settings/steps`), the sales settings
/// (`/settings/sales`), office hours and holidays (`/settings/hours`), the office pin (`/settings/office`),
/// the places (`/settings/places`), the company details (`/settings/company`), Google Drive
/// (`/settings/drive`), Location (`/settings/location`, Build 20: Live location, the trail, the office phones), the Quote Maker (`/settings/quote-maker`, a tab on the phone at
/// `/settings/quote-maker/:tab`) and the people it opens (`/settings/people/:id`). The attendance page (`/attendance`,
/// the sidebar's Attendance and More on the phone) rides along here, as the router takes this list.
final List<RouteBase> settingsRoutes = [
  GoRoute(
    path: '/settings',
    builder: (context, state) => const SettingsScreen(),
    routes: [
      GoRoute(path: 'steps', builder: (context, state) => const StepsScreen()),
      GoRoute(path: 'sales', builder: (context, state) => const SalesSettingsScreen()),
      GoRoute(path: 'hours', builder: (context, state) => const HoursScreen()),
      GoRoute(path: 'office', builder: (context, state) => const OfficeScreen()),
      GoRoute(path: 'places', builder: (context, state) => const PlacesScreen()),
      GoRoute(path: 'company', builder: (context, state) => const CompanyScreen()),
      GoRoute(path: 'drive', builder: (context, state) => const DriveScreen()),
      GoRoute(path: 'location', builder: (context, state) => const LiveSettingsScreen()),
      GoRoute(
        path: 'quote-maker',
        builder: (context, state) => const QuoteMakerSettingsScreen(),
        routes: [
          GoRoute(
            path: ':tab',
            builder: (context, state) => QuoteMakerSettingsScreen(tab: QuoteMakerSettingsScreen.tabOf(state.pathParameters['tab'])),
          ),
        ],
      ),
      GoRoute(path: 'roles/new', builder: (context, state) => const RoleScreen()),
      GoRoute(path: 'roles/:id', builder: (context, state) => RoleScreen(roleId: state.pathParameters['id'])),
      GoRoute(
        path: 'people',
        builder: (context, state) => const PeopleScreen(base: '/settings/people'),
        routes: personRoutes(base: '/settings/people', backWord: 'Roles and Settings', backPath: '/settings'),
      ),
    ],
  ),
  ...attendanceRoutes,
];

/// The same page under Profile on the phone (/more/settings), so the More tab stays lit; its people
/// open in People (`/more/people/:id`).
final GoRoute moreSettingsRoute = GoRoute(
  path: 'settings',
  builder: (context, state) => const SettingsScreen(base: '/more/settings', peopleBase: '/more/people'),
  routes: [
    GoRoute(path: 'steps', builder: (context, state) => const StepsScreen(base: '/more/settings')),
    GoRoute(path: 'sales', builder: (context, state) => const SalesSettingsScreen(base: '/more/settings')),
    GoRoute(path: 'hours', builder: (context, state) => const HoursScreen(base: '/more/settings')),
    GoRoute(path: 'office', builder: (context, state) => const OfficeScreen(base: '/more/settings')),
    GoRoute(path: 'places', builder: (context, state) => const PlacesScreen(base: '/more/settings')),
    GoRoute(path: 'company', builder: (context, state) => const CompanyScreen(base: '/more/settings')),
    GoRoute(path: 'drive', builder: (context, state) => const DriveScreen(base: '/more/settings')),
    GoRoute(path: 'location', builder: (context, state) => const LiveSettingsScreen(base: '/more/settings')),
    GoRoute(
      path: 'quote-maker',
      builder: (context, state) => const QuoteMakerSettingsScreen(base: '/more/settings'),
      routes: [
        GoRoute(
          path: ':tab',
          builder: (context, state) => QuoteMakerSettingsScreen(tab: QuoteMakerSettingsScreen.tabOf(state.pathParameters['tab']), base: '/more/settings'),
        ),
      ],
    ),
    GoRoute(path: 'roles/new', builder: (context, state) => const RoleScreen(base: '/more/settings', peopleBase: '/more/people')),
    GoRoute(
      path: 'roles/:id',
      builder: (context, state) => RoleScreen(roleId: state.pathParameters['id'], base: '/more/settings', peopleBase: '/more/people'),
    ),
  ],
);
