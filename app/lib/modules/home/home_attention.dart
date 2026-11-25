import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_repository.dart';
import '../leads/leads_repository.dart';
import '../people/people_repository.dart';

/// Needs attention on Home, in two sides (note 43; docs/build-15.md, 4.2 and 4.3). Leads (needs_attention):
/// the follow-ups and calls that broke their time limit, for the CEO, the Founder and Anjali for the sales
/// team. Jobs (job_attention): late steps, waits past their days and open issues, for the CEO, the Founder,
/// the Operations manager and the Document coordinator. The page itself is /leads/attention (app-leads), with
/// both sides as tabs.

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
  // Build 16: a Hot lead nobody touched for a working day
  ('hot_quiet', 'Hot lead not touched', 'Hot leads not touched'),
  ('outcome_missing', 'call without what happened', 'calls without what happened'),
  ('attempt_overdue', 'follow-up overdue', 'follow-ups overdue'),
  ('survey_unassigned', 'visit not given to anyone', 'visits not given to anyone'),
  // Build 16 (F1): a meeting left open, closed at 8:30 pm with no result given
  ('visit_no_result', 'meeting left open', 'meetings left open'),
  ('quote_late', 'quote late', 'quotes late'),
  // Build 16 (Step 2 C): a quote request on the desk past its due time
  ('quote_request_late', 'quote request late', 'quote requests late'),
  // Build 15 (note 26): a technical check past its limit, in the installer's name
  ('check_late', 'technical check late', 'technical checks late'),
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
  watchLive(ref, {'leads', 'tasks', 'call_records', 'survey_bookings', 'quotes', 'site_checks'}, wait: const Duration(seconds: 2));
  await ref.watch(meProvider.future);
  return _needsAttention();
});

// ---------------------------------------------------------------- the jobs side (job_attention)

/// One row of job_attention: a step late, a wait past its expected days, or an open issue, with whose it is.
class JobAttentionRow {
  const JobAttentionRow({
    required this.kind,
    this.jobId,
    this.jobNo,
    this.customer,
    this.stepId,
    this.stepTitle,
    this.ownerId,
    this.ownerName,
    this.dueAt,
    this.lateDays = 0,
    this.detail,
  });

  factory JobAttentionRow.fromMap(Map<String, dynamic> m) => JobAttentionRow(
        kind: (m['kind'] as String?) ?? 'other',
        jobId: m['job_id'] as String?,
        jobNo: _text(m['job_no']),
        customer: _text(m['customer']),
        stepId: m['step_id'] as String?,
        stepTitle: _text(m['step_title']),
        ownerId: m['owner_id'] as String?,
        ownerName: _text(m['owner_name']),
        dueAt: m['due_at'] is String ? DateTime.tryParse(m['due_at'] as String) : null,
        lateDays: (m['late_days'] as num?)?.toInt() ?? 0,
        detail: _text(m['detail']),
      );

  /// step_late, wait_overdue or issue_open.
  final String kind;
  final String? jobId;
  final String? jobNo;
  final String? customer;
  final String? stepId;
  final String? stepTitle;
  final String? ownerId;
  final String? ownerName;
  final DateTime? dueAt;
  final int lateDays;
  final String? detail;
}

/// The jobs side's kinds in the order Home lists them, with their words for one and for many.
const List<(String, String, String)> jobAttentionKinds = [
  ('step_late', 'step late', 'steps late'),
  ('wait_overdue', 'wait past its days', 'waits past their days'),
  ('issue_open', 'issue open', 'issues open'),
];

/// "2 steps late".
String jobAttentionTitle(String kind, int n) {
  for (final (k, one, many) in jobAttentionKinds) {
    if (k == kind) return '$n ${n == 1 ? one : many}';
  }
  return n == 1 ? '1 thing on a job' : '$n things on jobs';
}

/// The rows by kind, in Home's order, the latest first.
List<(String, int, List<JobAttentionRow>)> jobAttentionGroups(List<JobAttentionRow> rows) {
  final known = {for (final k in jobAttentionKinds) k.$1};
  final kinds = [for (final k in jobAttentionKinds) k.$1, for (final r in rows) if (!known.contains(r.kind)) r.kind];
  final out = <(String, int, List<JobAttentionRow>)>[];
  final seen = <String>{};
  for (final kind in kinds) {
    if (!seen.add(kind)) continue;
    final indexed = [for (final (i, r) in rows.indexed) if (r.kind == kind) (i, r)]
      ..sort((a, b) {
        final c = b.$2.lateDays.compareTo(a.$2.lateDays);
        return c != 0 ? c : a.$1.compareTo(b.$1);
      });
    final list = [for (final (_, r) in indexed) r];
    if (list.isNotEmpty) out.add((kind, list.length, list));
  }
  return out;
}

/// The line under a kind: the first jobs with whose they are, and the latest: "STG-2026-041 Anil Bansal,
/// Akansha · up to 3 days late".
String jobAttentionLine(List<JobAttentionRow> rows) {
  final names = <String>[];
  for (final r in rows) {
    final job = [if (r.jobNo != null) r.jobNo!, if (r.customer != null) r.customer!].join(' ');
    final who = [if (job.isNotEmpty) job, if (r.ownerName != null) r.ownerName!].join(', ');
    if (who.isNotEmpty && !names.contains(who)) names.add(who);
  }
  final shown = names.take(2).join('; ');
  final more = names.length > 2 ? ' and ${names.length - 2} more' : '';
  final worst = rows.fold<int>(0, (m, r) => r.lateDays > m ? r.lateDays : m);
  final late = worst <= 0 ? null : (rows.length == 1 ? '${daysWords(worst)} late' : 'up to ${daysWords(worst)} late');
  return [if (shown.isNotEmpty) '$shown$more', if (late != null) late].join(' · ');
}

/// "1 day", "3 days".
String daysWords(int days) => days == 1 ? '1 day' : '$days days';

Future<List<JobAttentionRow>> _jobAttention() async {
  final rows = await Supabase.instance.client.rpc('job_attention');
  return [
    for (final r in rows as List)
      if (r is Map) JobAttentionRow.fromMap(Map<String, dynamic>.from(r)),
  ];
}

/// The jobs side of Needs attention for its readers. Live on steps, tasks and jobs (issues reach it with a
/// resync, as the issues table is not in the live feed).
final homeJobAttentionProvider = FutureProvider<List<JobAttentionRow>>((ref) async {
  watchLive(ref, {'jobs', 'job_steps', 'tasks'}, wait: const Duration(seconds: 2));
  await ref.watch(meProvider.future);
  return _jobAttention();
});

// ---------------------------------------------------------------- both sides on one card

/// One side of the Needs attention card: how many things, and the kinds in a line ("2 first calls late ·
/// 1 quote late"); null rows while it loads.
class AttentionSide {
  const AttentionSide({required this.count, required this.kinds});

  final int count;
  final List<String> kinds;

  bool get clear => count == 0;

  /// "2 first calls late · 1 quote late", or the words for nothing late.
  String line(String nothing) => kinds.isEmpty ? nothing : kinds.join(' · ');
}

/// The leads side in one line.
AttentionSide leadsSide(List<AttentionRow> rows) {
  final groups = attentionGroups(rows);
  return AttentionSide(
    count: groups.fold(0, (s, g) => s + g.$2),
    kinds: [for (final (kind, n, _) in groups) attentionTitle(kind, n)],
  );
}

/// The jobs side in one line.
AttentionSide jobsSide(List<JobAttentionRow> rows) {
  final groups = jobAttentionGroups(rows);
  return AttentionSide(
    count: rows.length,
    kinds: [for (final (kind, n, _) in groups) jobAttentionTitle(kind, n)],
  );
}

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
