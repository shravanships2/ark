import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_repository.dart';
import 'calls_models.dart';

/// What the calls module asks of the database (docs/build-14.md, 4.2). The phone only reads and sends; the
/// database decides each call's status, its conversation and its lead.
class CallsRepository {
  CallsRepository(this._db);

  final SupabaseClient _db;

  /// The numbers this person's phone may match: open and Nurture leads they see, customers of active jobs.
  Future<List<LeadPhone>> leadPhones() async {
    final rows = await _db.rpc('my_lead_phones');
    return [
      for (final r in rows as List)
        if (r is Map) LeadPhone.fromMap(Map<String, dynamic>.from(r)),
    ];
  }

  /// Saves matched call log entries (calls_sync) and returns them as the database saved them.
  Future<List<SyncedCall>> sync(List<Map<String, dynamic>> calls) async {
    if (calls.isEmpty) return const [];
    final answer = await _db.rpc('calls_sync', params: {'p_calls': calls});
    return syncedCalls(answer);
  }

  /// Your conversations waiting for an outcome, newest first (my_calls_to_log).
  Future<List<CallToLog>> toLog() async {
    final rows = await _db.rpc('my_calls_to_log');
    final out = [
      for (final r in rows as List)
        if (r is Map) CallToLog.fromMap(Map<String, dynamic>.from(r)),
    ];
    out.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return out;
  }

  /// The talk line and the redial time (settings.crm.calls).
  Future<CallRules> rules() async {
    final row = await _db.from('settings').select('value').eq('key', 'crm').maybeSingle();
    return CallRules.fromSettings(row?['value']);
  }

  /// The lead (and job) a row points at, for a notification's route.
  Future<({String? leadId, String? jobId})> refOf(String table, String id) async {
    final columns = switch (table) {
      'tasks' => 'lead_id, job_id',
      'call_records' => 'lead_id, job_id',
      'enquiries' => 'lead_id',
      'survey_bookings' => 'lead_id',
      'quotes' => 'lead_id',
      'timeline' => 'lead_id, job_id',
      _ => null,
    };
    if (columns == null) return (leadId: null, jobId: null);
    final row = await _db.from(table).select(columns).eq('id', id).maybeSingle();
    return (leadId: row?['lead_id'] as String?, jobId: row?['job_id'] as String?);
  }

  /// The database answers with short codes; these are the words people see.
  static String explain(Object error) {
    final text = error is PostgrestException ? error.message : error.toString();
    const words = {
      'not_staff': 'This login is not linked to anyone in the team yet. Ask Shravan.',
      'not_allowed': 'Your role cannot do this here.',
      'call_not_yours': 'That call was made on someone else\'s phone.',
      'call_logged': 'What happened on that call is already saved.',
    };
    for (final e in words.entries) {
      if (text.contains(e.key)) return e.value;
    }
    return 'That did not go through. Check the network and try again.';
  }
}

final callsRepositoryProvider = Provider<CallsRepository>((ref) => CallsRepository(Supabase.instance.client));

/// The numbers this person's phone may match (my_lead_phones): the call log is matched against them on the
/// phone, the caller card reads them, and My Day's call buttons dial them. Read on open and again when leads,
/// jobs or new tasks change on the live feed (gathered for a few seconds: leads change often).
final leadPhonesProvider = FutureProvider<List<LeadPhone>>((ref) async {
  watchLive(ref, {'leads', 'jobs', 'tasks'}, where: (c) => c.table != 'tasks' || c.event == 'insert', wait: const Duration(seconds: 4));
  await ref.watch(meProvider.future);
  return ref.watch(callsRepositoryProvider).leadPhones();
});

/// The same numbers by lead, for a call button.
final leadPhoneByLeadProvider = Provider<Map<String, String>>((ref) {
  final phones = ref.watch(leadPhonesProvider).valueOrNull ?? const <LeadPhone>[];
  return {for (final p in phones) if (p.leadId != null) p.leadId!: p.phone};
});

/// Your conversations waiting for an outcome: the row on My Day and Home, and its list. Live on your call
/// records (saving an outcome marks them logged).
final callsToLogProvider = FutureProvider<List<CallToLog>>((ref) async {
  String? me;
  watchLive(ref, {'call_records'}, where: (c) => me == null || c['staff_id'] == me);
  me = (await ref.watch(meProvider.future)).id;
  return ref.watch(callsRepositoryProvider).toLog();
});
