import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/env.dart';
import '../../core/contact.dart';
import '../location/location_service.dart';

/// Build 20 (piece G): a push that arrives while Arka is closed or in the background. Only the wake of live
/// location is handled here (kind `live_wake`, a data push with nothing to see): the office phone's location
/// service sends at once, or starts again when Android stopped it. The notices show as before.
@pragma('vm:entry-point')
Future<void> arkaPushInBackground(RemoteMessage m) async {
  if (m.data['kind'] != 'live_wake') return;
  DartPluginRegistrant.ensureInitialized();
  try {
    await LocationService.wake();
  } catch (_) {
    // the service's own restarts and the server's next wake try again
  }
}

/// Build 16 (G1, note 33): push through Firebase, so the phone rings when Arka is closed. The phone gives
/// its token to the database (push_register) after sign-in and whenever Firebase changes it; the server
/// function push sends what rings (a new lead, a missed call, time to leave, a quote request, Call on the
/// tablet). A tap opens the screen in the push's data; a dial push dials the number. Android only, and only
/// when the build carries the Firebase settings.
class PushService {
  PushService({required this.onRoute});

  /// Opens a route in the app (the router's push).
  final void Function(String route) onRoute;

  StreamSubscription<String>? _tokens;
  StreamSubscription<RemoteMessage>? _opened;
  StreamSubscription<RemoteMessage>? _foreground;
  StreamSubscription<AuthState>? _auth;
  bool _started = false;

  Future<void> start() async {
    if (_started || !Env.firebaseReady) return;
    _started = true;
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: Env.firebaseApiKey,
          appId: Env.firebaseAppId,
          messagingSenderId: Env.firebaseSenderId,
          projectId: Env.firebaseProjectId,
        ),
      );
      final fm = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(arkaPushInBackground);
      await fm.requestPermission();
      _tokens = fm.onTokenRefresh.listen(_register);
      _auth = Supabase.instance.client.auth.onAuthStateChange.listen((s) async {
        if (s.event == AuthChangeEvent.signedIn || s.event == AuthChangeEvent.initialSession) {
          final t = await fm.getToken();
          if (t != null) await _register(t);
        }
      });
      final first = await fm.getToken();
      if (first != null) await _register(first);
      _opened = FirebaseMessaging.onMessageOpenedApp.listen(_tap);
      // in the foreground the phone's own feed rings it (calls/arka_notifications.dart); a dial dials at once
      _foreground = FirebaseMessaging.onMessage.listen((m) {
        if (m.data['kind'] == 'dial') _tap(m);
        // Build 20: the CEO's live map wakes this office phone's location service
        if (m.data['kind'] == 'live_wake') unawaited(LocationService.wake().catchError((Object _) {}));
      });
      final launch = await fm.getInitialMessage();
      if (launch != null) _tap(launch);
    } catch (_) {
      // push stays off on this phone; the in-app notices still ring while Arka is open
    }
  }

  Future<void> _register(String token) async {
    if (Supabase.instance.client.auth.currentSession == null) return;
    try {
      await Supabase.instance.client.rpc('push_register', params: {'p_token': token, 'p_platform': 'android'});
    } catch (_) {
      // tried again on the next start or token change
    }
  }

  void _tap(RemoteMessage m) {
    final phone = m.data['phone'];
    if (m.data['kind'] == 'dial' && phone is String && phone.isNotEmpty) {
      unawaited(openDialer(phone));
      return;
    }
    final route = m.data['route'];
    if (route is String && route.startsWith('/')) onRoute(route);
  }

  void dispose() {
    _tokens?.cancel();
    _opened?.cancel();
    _foreground?.cancel();
    _auth?.cancel();
  }
}
