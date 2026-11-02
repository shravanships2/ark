import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_repository.dart';
import '../leads/leads_repository.dart';
import '../people/people_repository.dart';

/// Needs attention on Home (docs/build-14.md, 4.2 needs_attention): the follow-ups and calls that broke
/// their time limit, for those who see every lead. The page itself is /leads/attention (the leads queue part).

/// One row of needs_attention.
class AttentionRow {
  const AttentionRow({
    required this.kind,
    this.leadId,
    this.leadName,
    this.taskId,
    this.callId,
    this.ownerId,
    this.ownerName,
    this.dueAt,
    this.lateMinutes = 0,
    this.detail,
  });

  factory AttentionRow.fromMap(Map<String, dynamic> m) => AttentionRow(
        kind: (m['kind'] as String?) ?? 'other',
        leadId: m['lead_id'] as String?,
        leadName: _text(m['lead_name']),
        taskId: m['task_id'] as String?,
        callId: m['call_id'] as String?,
        ownerId: m['owner_id'] as String?,
        ownerName: _text(m['owner_name']),
        dueAt: m['due_at'] is String ? DateTime.tryParse(m['due_at'] as String) : null,
        lateMinutes: (m['late_minutes'] as num?)?.toInt() ?? 0,
        detail: m['detail'],
      );

  /// first_call_late, attempt_overdue, outcome_missing, survey_unassigned, quote_late, no_next_action,
  /// unlogged_calls.
  final String kind;
  final String? leadId;
  final String? leadName;
  final String? taskId;
  final String? callId;
  final String? ownerId;
  final String? ownerName;
  final DateTime? dueAt;
  final int lateMinutes;

  /// More about it; for unlogged_calls the count of the day.
  final Object? detail;

  /// The count an unlogged_calls row carries (in its detail), else 1.
  int get count {
    final d = detail;
    if (d is num) return d.toInt();
    if (d is String) return int.tryParse(d.trim()) ?? 1;
    if (d is Map) {
      for (final k in const ['count', 'calls', 'unlogged']) {
        final v = d[k];
        if (v is num) return v.toInt();
      }
    }
    return 1;
  }
}

/// The kinds in the order Home lists them, with their words for one and for many.
const List<(String, String, String)> attentionKinds = [
  ('first_call_late', 'first call late', 'first calls late'),
  ('outcome_missing', 'call without what happened', 'calls without what happened'),
  ('attempt_overdue', 'follow-up overdue', 'follow-ups overdue'),
  ('survey_unassigned', 'visit not given to anyone', 'visits not given to anyone'),
  ('quote_late', 'quote late', 'quotes late'),
  ('no_next_action', 'lead without a next action', 'leads without a next action'),
  ('unlogged_calls', 'call not logged today', 'calls not logged today'),
];

/// "2 first calls late".
String attentionTitle(String kind, int n) {
  for (final (k, one, many) in attentionKinds) {
    if (k == kind) return '$n ${n == 1 ? one : many}';
  }
  return n == 1 ? '1 thing late' : '$n things late';
}

/// How late, in a few words: "25 min", "2 hours", "3 days".
String lateWords(int minutes) {
  if (minutes < 60) return '${minutes < 1 ? 1 : minutes} min';
  final hours = minutes ~/ 60;
  if (hours < 24) return hours == 1 ? '1 hour' : '$hours hours';
  final days = hours ~/ 24;
  return days == 1 ? '1 day' : '$days days';
}

/// The rows by kind, in Home's order, with the count each line says (unlogged calls count their calls).
List<(String, int, List<AttentionRow>)> attentionGroups(List<AttentionRow> rows) {
  final out = <(String, int, List<AttentionRow>)>[];
  final known = {for (final k in attentionKinds) k.$1};
  final kinds = [for (final k in attentionKinds) k.$1, for (final r in rows) if (!known.contains(r.kind)) r.kind];
  final seen = <String>{};
  for (final kind in kinds) {
    if (!seen.add(kind)) continue;
    // the latest first; rows as late as each other keep the database's order
    final indexed = [for (final (i, r) in rows.indexed) if (r.kind == kind) (i, r)]
      ..sort((a, b) {
        final c = b.$2.lateMinutes.compareTo(a.$2.lateMinutes);
        return c != 0 ? c : a.$1.compareTo(b.$1);
      });
    final list = [for (final (_, r) in indexed) r];
    if (list.isEmpty) continue;
    final n = kind == 'unlogged_calls' ? list.fold<int>(0, (s, r) => s + r.count) : list.length;
    out.add((kind, n, list));
  }
  return out;
}

/// The line under a kind: the first names, whose, and the latest: "Komal Sinha, Vikas Jain · up to 2 hours late".
String attentionLine(List<AttentionRow> rows) {
  final names = <String>[];
  for (final r in rows) {
    final n = r.leadName ?? r.ownerName;
    if (n != null && !names.contains(n)) names.add(n);
  }
  final shown = names.take(2).join(', ');
  final more = names.length > 2 ? ' and ${names.length - 2} more' : '';
  final worst = rows.fold<int>(0, (m, r) => r.lateMinutes > m ? r.lateMinutes : m);
  final late = worst <= 0 ? null : (rows.length == 1 ? '${lateWords(worst)} late' : 'up to ${lateWords(worst)} late');
  return [if (shown.isNotEmpty) '$shown$more', if (late != null) late].join(' · ');
}

/// How many things wait on Needs attention (the red count beside it).
int attentionTotal(List<AttentionRow> rows) => attentionGroups(rows).fold(0, (s, g) => s + g.$2);

Future<List<AttentionRow>> _needsAttention() async {
  final rows = await Supabase.instance.client.rpc('needs_attention');
  return [
    for (final r in rows as List)
      if (r is Map) AttentionRow.fromMap(Map<String, dynamic>.from(r)),
  ];
}

/// Needs attention for the signed-in person (everyone's with Every lead). Live on what breaks a time limit.
final homeAttentionProvider = FutureProvider<List<AttentionRow>>((ref) async {
  watchLive(ref, {'leads', 'tasks', 'call_records', 'survey_bookings', 'quotes'}, wait: const Duration(seconds: 2));
  await ref.watch(meProvider.future);
  return _needsAttention();
});

/// Keeps the pieces Home borrows from other modules live (today's check-in, the streak, the team, the won
/// ladder, the office hours): they reload when their tables change on the live feed, and on a resync.
final homeLiveProvider = Provider<void>((ref) {
  final hub = ref.watch(liveHubProvider);
  final due = <void Function()>{};
  Timer? timer;
  void soon(List<void Function()> what) {
    due.addAll(what);
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 400), () {
      final run = [...due];
      due.clear();
      for (final f in run) {
        f();
      }
    });
  }

  void today() => ref.invalidate(todayProvider);
  void streak() => ref.invalidate(streakProvider);
  void team() => ref.invalidate(teamTodayProvider);
  void won() => ref.invalidate(leadListProvider);
  void rules() => ref.invalidate(rulesProvider);
  void requests() => ref.invalidate(passwordRequestsProvider);
  final sub = hub.changes.listen((c) {
    if (c.isResync) {
      soon([today, streak, team, won, rules, requests]);
      return;
    }
    switch (c.table) {
      case 'attendance_days':
        soon([today, streak, team]);
      case 'attendance_requests':
        soon([today, team]);
      case 'leads':
        if (c['status'] == 'won') soon([won]);
      case 'settings':
        soon([rules]);
      case 'staff':
        soon([team, requests]);
    }
  });
  ref.onDispose(() {
    timer?.cancel();
    sub.cancel();
  });
});

String? _text(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}
