import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/contact.dart';
import '../../core/data/live.dart';
import 'calls_models.dart';
import 'calls_repository.dart';
import 'notify_policy.dart';
import 'phone_calls.dart';

/// "Later" on a notice: Android closes the notice by itself and nothing else happens. A notice button that
/// opens no screen needs a function of its own, outside any class, to run in the background.
@pragma('vm:entry-point')
void arkaNoticeInBackground(NotificationResponse response) {}

/// Local notifications on the Android phone (no push service): the four that ring, the silent caller card,
/// and the visit reminders scheduled on the phone. On Windows every call does nothing.
class ArkaNotifications {
  ArkaNotifications._();

  /// One for the app: the plugin underneath is one per app too.
  static final ArkaNotifications instance = ArkaNotifications._();

  static const _ring = AndroidNotificationChannel(
    'arka_ring',
    'Calls and visits',
    description: 'A new lead to call, a missed call from a customer, a visit in 30 minutes, a call waiting for what happened.',
    importance: Importance.high,
  );

  static const _caller = AndroidNotificationChannel(
    'arka_caller',
    'Who is calling',
    description: 'The lead or customer on a ringing call, without a sound (the phone rings already).',
    importance: Importance.high,
    playSound: false,
    enableVibration: false,
  );

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final StreamController<String> _taps = StreamController<String>.broadcast();
  tz.Location? _office;
  bool _ready = false;
  Future<void>? _starting;
  String? _launchRoute;

  /// The route of every notice tapped while Arka runs.
  Stream<String> get taps => _taps.stream;

  /// Sets the plugin and the two channels up once; safe to call again.
  Future<void> init() {
    if (!phoneHasCalls) return Future.value();
    return _starting ??= _init();
  }

  Future<void> _init() async {
    try {
      tzdata.initializeTimeZones();
      _office = tz.getLocation('Asia/Kolkata');
      await _plugin.initialize(
        // Build 16 (B3): the status bar shows the ST Green roof mark, white on clear (tool/app_icons.py)
        const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_arka')),
        onDidReceiveNotificationResponse: _onTap,
        onDidReceiveBackgroundNotificationResponse: arkaNoticeInBackground,
      );
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(_ring);
      await android?.createNotificationChannel(_caller);
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if ((launch?.didNotificationLaunchApp ?? false) && response != null) _launchRoute = _routeOf(response);
      _ready = true;
    } catch (_) {
      // no notifications on this phone; everything still shows in My Day
      _ready = false;
    }
  }

  /// The route of the notice that opened Arka from closed, once.
  String? takeLaunchRoute() {
    final r = _launchRoute;
    _launchRoute = null;
    return r;
  }

  void _onTap(NotificationResponse response) {
    final route = _routeOf(response);
    if (route != null) _taps.add(route);
  }

  /// A notice's payload is its route; a visit reminder's adds its time after a bar. "Later" opens nothing.
  String? _routeOf(NotificationResponse response) {
    if (response.actionId == 'later') return null;
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return null;
    final bar = payload.indexOf('|');
    return bar < 0 ? payload : payload.substring(0, bar);
  }

  Future<bool> _ok() async {
    await init();
    return _ready;
  }

  AndroidNotificationDetails _ringing({List<AndroidNotificationAction>? actions, String? body}) => AndroidNotificationDetails(
        _ring.id,
        _ring.name,
        channelDescription: _ring.description,
        importance: Importance.high,
        priority: Priority.high,
        actions: actions,
        styleInformation: body == null ? null : BigTextStyleInformation(body),
      );

  /// One of the four that ring, opening [route] when tapped.
  Future<void> ring({required int id, required String title, required String body, required String route}) async {
    if (!await _ok()) return;
    try {
      await _plugin.show(id, title, body, NotificationDetails(android: _ringing(body: body)), payload: route);
    } catch (_) {
      // the notice is lost; the work is on My Day
    }
  }

  /// "Ritu Agrawal, 6 min. What happened?": opens the lead with this call's outcome sheet.
  Future<void> callOutcome({required String callId, required String leadId, required String name, required int seconds}) async {
    if (!await _ok()) return;
    const actions = [
      AndroidNotificationAction('add', 'Add the outcome', showsUserInterface: true),
      AndroidNotificationAction('later', 'Later'),
    ];
    try {
      await _plugin.show(
        callNoticeId(callId),
        outcomeNoticeTitle(name, seconds),
        outcomeNoticeBody,
        NotificationDetails(android: _ringing(actions: actions, body: outcomeNoticeBody)),
        payload: '/leads/$leadId?call=$callId',
      );
    } catch (_) {
      // the call still waits on My Day, under Calls to log
    }
  }

  /// The caller card while a lead's or customer's number rings: the name and where things stand. No sound.
  Future<void> caller(LeadPhone who) async {
    if (!await _ok()) return;
    try {
      await _plugin.show(
        callerNoticeId,
        who.name,
        who.line ?? 'A lead on Arka',
        NotificationDetails(
          android: AndroidNotificationDetails(
            _caller.id,
            _caller.name,
            channelDescription: _caller.description,
            importance: Importance.high,
            priority: Priority.high,
            playSound: false,
            enableVibration: false,
            timeoutAfter: 120000,
          ),
        ),
        payload: who.route,
      );
    } catch (_) {
      // the phone shows the number as usual
    }
  }

  Future<void> cancelCaller() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(callerNoticeId);
    } catch (_) {
      // gone already
    }
  }

  /// Schedules the visit reminders on the phone so they come even while Arka is closed: the ones that
  /// changed are set again, the ones no longer wanted are taken off.
  Future<void> scheduleVisits(List<VisitReminder> wanted) async {
    if (!await _ok()) return;
    final office = _office;
    if (office == null) return;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      final have = {for (final p in pending) if (isVisitNoticeId(p.id)) p.id: p.payload};
      final want = {for (final w in wanted) w.id: w};
      for (final id in have.keys) {
        if (!want.containsKey(id)) await _plugin.cancel(id);
      }
      for (final w in wanted) {
        if (have[w.id] == w.payload || !w.at.isAfter(DateTime.now())) continue;
        try {
          await _plugin.zonedSchedule(
            w.id,
            w.title,
            w.body,
            tz.TZDateTime.from(w.at, office),
            NotificationDetails(android: _ringing(body: w.body)),
            uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: w.payload,
          );
        } catch (_) {
          // this one visit is still on My Day; the others are scheduled
        }
      }
    } catch (_) {
      // the visits are still on My Day
    }
  }
}

/// The database notifications addressed to you (table notifications), heard on the live feed while Arka
/// runs. Only the ringing kinds become phone notices; the rest wait in My Day.
class NoticeFeed {
  NoticeFeed(this._ref);

  final Ref _ref;
  StreamSubscription<LiveChange>? _sub;
  final Set<String> _seen = {};

  void start() {
    if (!phoneHasCalls || _sub != null) return;
    _sub = _ref.read(liveHubProvider).changes.listen((c) {
      if (c.table == 'notifications' && c.event == 'insert') unawaited(_onNotice(c.record));
    });
  }

  Future<void> _onNotice(Map<String, dynamic> row) async {
    final id = '${row['id'] ?? ''}';
    final kind = '${row['kind'] ?? ''}';
    final created = row['created_at'] is String ? DateTime.tryParse(row['created_at'] as String) : null;
    if (id.isEmpty || row['read_at'] != null || !_seen.add(id)) return;
    if (!ringsNow(kind, created, DateTime.now())) return;
    // Build 16 (G1): Call on the tablet; the phone dials when it gets the notice, within two minutes
    final phone = '${row['body'] ?? ''}'.trim();
    if (kind == 'dial' && phone.isNotEmpty && created != null && DateTime.now().difference(created) < const Duration(minutes: 2)) {
      await openDialer(phone);
      return;
    }
    final table = row['ref_table'] as String?;
    final refId = row['ref_id'] as String?;
    String? leadId;
    String? jobId;
    if (table != null && refId != null && !const {'leads', 'jobs', 'help_requests', 'site_checks'}.contains(table)) {
      try {
        final ref = await _ref.read(callsRepositoryProvider).refOf(table, refId);
        leadId = ref.leadId;
        jobId = ref.jobId;
      } catch (_) {
        // the notice opens My Day instead
      }
    }
    final title = '${row['title'] ?? ''}'.trim();
    await ArkaNotifications.instance.ring(
      id: databaseNoticeId(id),
      title: title.isEmpty ? 'Arka' : title,
      body: '${row['body'] ?? ''}'.trim(),
      route: routeForNotice(refTable: table, refId: refId, leadId: leadId, jobId: jobId),
    );
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}

final noticeFeedProvider = Provider<NoticeFeed>((ref) {
  final feed = NoticeFeed(ref)..start();
  ref.onDispose(feed.dispose);
  return feed;
});
