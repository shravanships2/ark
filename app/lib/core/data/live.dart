import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Live updates: one Supabase Realtime channel for the signed-in person, on the tables screens show.
/// Row security applies to Realtime too, so each person only hears about rows they may read.
///
/// A provider that shows database data calls [watchLive] at the top of its body with the tables it
/// reads; when one of them changes on any phone or PC, the provider reloads itself within a second.
///
/// ```dart
/// final leadPageProvider = FutureProvider.autoDispose.family<LeadPage?, String>((ref, id) async {
///   watchLive(ref, {'leads', 'tasks', 'timeline', 'survey_bookings', 'quotes'},
///       where: (c) => c['lead_id'] == id || (c.table == 'leads' && c['id'] == id));
///   ...
/// });
/// ```
class LiveChange {
  const LiveChange({required this.table, required this.event, this.record = const {}, this.old = const {}});

  /// Matches every listener. Sent when the app comes back to the front and when the feed reconnects,
  /// since changes may have been missed while it was away.
  const LiveChange.resync()
      : table = '*',
        event = 'resync',
        record = const {},
        old = const {};

  /// The table that changed, such as `tasks`.
  final String table;

  /// `insert`, `update`, `delete` or `resync`.
  final String event;

  /// The row after the change (empty for a delete).
  final Map<String, dynamic> record;

  /// The row before the change. Realtime sends only the primary key here unless the table keeps full
  /// replica identity, so filter on [record] values (with `[]`, which falls back to [old]).
  final Map<String, dynamic> old;

  bool get isResync => table == '*';

  /// A column's value on the new row, or on the old row for a delete.
  Object? operator [](String column) => record[column] ?? old[column];

  @override
  String toString() => 'LiveChange($table $event)';
}

/// The tables in the live feed. The database adds each of them to the `supabase_realtime` publication
/// (migration 20261103090000_lead_access.sql; `call_records` and `enquiries` in
/// 20261103100000_calls_and_follow_ups.sql).
const liveTables = <String>[
  'leads',
  'tasks',
  'timeline',
  'survey_bookings',
  'site_checks',
  'quotes',
  'help_requests',
  'jobs',
  'job_steps',
  'payment_steps',
  'collections',
  'documents',
  'loans',
  'call_records',
  'notifications',
  'attendance_days',
  'attendance_requests',
  // Build 20: leave
  'leaves',
  // request R95: the roof designs SuryaX keeps on the leads
  'roof_plans',
  'staff',
  'staff_roles',
  'staff_rights',
  'settings',
  'enquiries',
  'roles',
  'job_step_recipe',
  'job_people',
  'job_cancellations',
  'service_tickets',
  // Build 17: the quote maker (its options, the quote desk's requests, the product list)
  'requirement_lines',
  'quote_requests',
  'product_brands',
  'products',
  'quote_kits',
  'product_aliases',
  // Build 20 (section 25): the feedback calls after the visits
  'visit_feedback',
  // Build 20 (piece G): the live positions, read only with location.live (the CEO), while his map watches
  'live_positions',
];

/// One feed for the app. Opens on sign-in, closes on sign-out, and sends a resync when the app comes back
/// to the front. Inert (sends nothing) when Supabase is not set up, as in tests.
class LiveHub with WidgetsBindingObserver {
  LiveHub._(this._db);

  /// A hub that never sends anything: tests, screenshots, and builds without a server.
  LiveHub.inert() : _db = null;

  factory LiveHub.forApp() {
    try {
      return LiveHub._(Supabase.instance.client);
    } catch (_) {
      return LiveHub.inert();
    }
  }

  final SupabaseClient? _db;
  final _changes = StreamController<LiveChange>.broadcast();
  RealtimeChannel? _channel;
  StreamSubscription<AuthState>? _auth;
  bool _subscribedOnce = false;
  bool _started = false;

  /// Every change the signed-in person may see, as it happens.
  Stream<LiveChange> get changes => _changes.stream;

  void start() {
    final db = _db;
    if (db == null || _started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _auth = db.auth.onAuthStateChange.listen((s) {
      if (s.session == null) {
        _close();
      } else {
        _open();
      }
    });
    if (db.auth.currentSession != null) _open();
  }

  void _open() {
    final db = _db;
    if (db == null || _channel != null) return;
    var channel = db.channel('arka-live-${DateTime.now().microsecondsSinceEpoch}');
    for (final t in liveTables) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: t,
        callback: (p) => _changes.add(LiveChange(
          table: p.table,
          event: p.eventType.name,
          record: p.newRecord,
          old: p.oldRecord,
        )),
      );
    }
    _channel = channel.subscribe((status, [error]) {
      if (status != RealtimeSubscribeStatus.subscribed) return;
      // The first join needs no resync (screens are loading anyway); a rejoin after a drop does.
      if (_subscribedOnce) _changes.add(const LiveChange.resync());
      _subscribedOnce = true;
    });
  }

  void _close() {
    final db = _db;
    final c = _channel;
    _channel = null;
    _subscribedOnce = false;
    if (db != null && c != null) db.removeChannel(c);
  }

  /// Sends a resync now: every live screen reloads. Pull to refresh calls this too.
  void resync() => _changes.add(const LiveChange.resync());

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) resync();
  }

  void dispose() {
    if (_started) WidgetsBinding.instance.removeObserver(this);
    _auth?.cancel();
    _close();
    _changes.close();
  }
}

final liveHubProvider = Provider<LiveHub>((ref) {
  final hub = LiveHub.forApp()..start();
  ref.onDispose(hub.dispose);
  return hub;
});

/// Reloads the calling provider when one of [tables] changes (and on every resync). [where] narrows it to
/// the rows the provider shows, for example one lead's. Changes that come together (one database call
/// often writes several rows) are taken as one reload after [wait].
void watchLive(
  Ref ref,
  Set<String> tables, {
  bool Function(LiveChange change)? where,
  Duration wait = const Duration(milliseconds: 400),
}) {
  final hub = ref.watch(liveHubProvider);
  Timer? timer;
  final sub = hub.changes
      .where((c) => c.isResync || (tables.contains(c.table) && (where == null || where(c))))
      .listen((_) {
    timer?.cancel();
    timer = Timer(wait, ref.invalidateSelf);
  });
  ref.onDispose(() {
    timer?.cancel();
    sub.cancel();
  });
}
