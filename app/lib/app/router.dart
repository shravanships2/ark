import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../modules/attendance/check_in_screen.dart';
import '../modules/auth/login_screen.dart';
import '../modules/auth/set_password_screen.dart';
import '../modules/home/home_screen.dart';
import '../modules/people/people_screen.dart';
import '../modules/shared/coming_screen.dart';
import '../modules/shared/more_screen.dart';
import '../modules/shared/not_connected_screen.dart';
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
          GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
          GoRoute(path: '/my-day', builder: (context, state) => const ComingScreen(title: 'My Day', sprint: '3c')),
          GoRoute(path: '/leads', builder: (context, state) => const ComingScreen(title: 'Leads', sprint: '3b')),
          GoRoute(path: '/jobs', builder: (context, state) => const ComingScreen(title: 'Jobs', sprint: '3c')),
          GoRoute(
            path: '/more',
            builder: (context, state) => const MoreScreen(),
            routes: [
              GoRoute(path: 'people', builder: (context, state) => const PeopleScreen()),
              GoRoute(path: 'password', builder: (context, state) => const SetPasswordScreen(forced: false)),
            ],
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
