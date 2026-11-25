import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/ui/being_built.dart';
import '../modules/attendance/check_in_screen.dart';
import '../modules/calls/calls_routes.dart';
import '../modules/customers/customers_routes.dart';
import '../modules/auth/login_screen.dart';
import '../modules/auth/set_password_screen.dart';
import '../modules/home/home_feed.dart';
import '../modules/home/home_screen.dart';
import '../modules/jobs/jobs_routes.dart';
import '../modules/leads/leads_routes.dart';
import '../modules/location/location_routes.dart';
import '../modules/my_day/my_day_routes.dart';
import '../modules/outside/outside_routes.dart';
import '../modules/people/people_routes.dart';
import '../modules/people/people_screen.dart';
import '../modules/settings/settings_routes.dart';
import '../modules/shared/more_screen.dart';
import '../modules/shared/not_connected_screen.dart';
import '../modules/updates/updates_routes.dart';
import 'env.dart';
import 'shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  if (!Env.isConfigured) {
    return GoRouter(routes: [GoRoute(path: '/', builder: (context, state) => const NotConnectedScreen())]);
  }
  final auth = Supabase.instance.client.auth;
  final refresh = _AuthRefresh(auth.onAuthStateChange);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final signedIn = auth.currentSession != null;
      final atLogin = state.matchedLocation == '/login';
      final atChoose = state.matchedLocation == '/set-password';
      if (!signedIn) return atLogin ? null : '/login';
      // a temporary password from Shravan: nothing else until they choose their own
      final mustChoose = auth.currentUser?.userMetadata?['temp_password'] == true;
      if (mustChoose) return atChoose ? null : '/set-password';
      if (atLogin || atChoose) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/check-in', builder: (context, state) => const CheckInScreen()),
      GoRoute(path: '/set-password', builder: (context, state) => const SetPasswordScreen(forced: true)),
      ShellRoute(
        builder: (context, state, child) => AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeScreen(),
            routes: [
              // the Today feed (note 44): /home/today, with ?staff=<id> to start on one person
              GoRoute(path: 'today', builder: (context, state) => TodayFeedScreen(staffId: state.uri.queryParameters['staff'])),
            ],
          ),
          ...myDayRoutes,
          ...leadsRoutes,
          ...jobsRoutes,
          ...settingsRoutes,
          ...callsRoutes,
          ...outsideRoutes,
          ...customersRoutes,
          ...locationRoutes,
          ...updatesRoutes,
          GoRoute(
            path: '/more',
            builder: (context, state) => const MoreScreen(),
            routes: [
              GoRoute(
                path: 'people',
                builder: (context, state) => const PeopleScreen(),
                routes: personRoutes(base: '/more/people', backWord: 'People'),
              ),
              moreSettingsRoute,
              GoRoute(path: 'password', builder: (context, state) => const SetPasswordScreen(forced: false)),
              // Build 16 (C1): the profile behind More's first row
              GoRoute(path: 'profile', builder: (context, state) => const MyProfileScreen()),
            ],
          ),
          // the sidebar's pages that are still being built: a plain page each, so nothing crashes
          for (final e in beingBuiltPages.entries)
            GoRoute(
              path: e.key,
              builder: (context, state) => BeingBuiltScreen(title: e.value.title, line: e.value.line, icon: e.value.icon),
            ),
        ],
      ),
    ],
  );
});

/// Re-checks the redirect whenever someone signs in or out.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<AuthState> changes) {
    _sub = changes.listen((_) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
