import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../attendance/attendance_repository.dart';
import 'my_day_models.dart';
import 'my_day_time.dart';

/// Everything My Day reads at once: the tasks, and what the rows need to say about them.
class MyDayData {
  const MyDayData({
    required this.tasks,
    this.help = const {},
    this.trying = const {},
    this.jobs = const {},
    this.names = const {},
  });

  final List<DayTask> tasks;

  /// Help requests on this list, by their id (the task's ref_id).
  final Map<String, HelpAsk> help;

  /// The open help request on each lead whose calls are paused, by lead id.
  final Map<String, HelpAsk> trying;
  final Map<String, JobFacts> jobs;

  /// Every staff member's name, by id.
  final Map<String, String> names;
}

/// A technical check with what its screen shows.
class SiteCheckView {
  const SiteCheckView({required this.check, required this.lead, this.survey, this.names = const {}});

  final SiteCheck check;
  final SiteLead? lead;
  final SurveyFacts? survey;
  final Map<String, String> names;
}

/// A help request with what its screen shows.
class HelpView {
  const HelpView({required this.request, this.lead, this.calls = const [], this.names = const {}});

  final HelpAsk request;
  final SiteLead? lead;
  final List<CallLine> calls;
  final Map<String, String> names;
}

/// What My Day asks of the database. Every change is one of its functions, which check the rights and use
/// the server's clock; the app only reads and asks.
class MyDayRepository {
  MyDayRepository(this._db);

  final SupabaseClient _db;

  /// The signed-in person's My Day (my_day), with the help requests, the helpers trying, the jobs and names.
  Future<MyDayData> load() async {
    final rows = await _db.rpc('my_day');
    final tasks = [for (final r in rows as List) DayTask.fromMap(Map<String, dynamic>.from(r as Map))];
    final helpIds = {for (final t in tasks) if (t.kind == 'help_request' && t.refId != null) t.refId!};
    final pausedLeads = {for (final t in tasks) if (t.paused && t.leadId != null) t.leadId!};
    final jobIds = {for (final t in tasks) if (t.jobId != null) t.jobId!};
    final parts = await Future.wait<Object>([
      staffNames(),
      _helpById(helpIds),
      _openHelpOnLeads(pausedLeads),
      _jobs(jobIds),
    ]);
    return MyDayData(
      tasks: tasks,
      names: parts[0] as Map<String, String>,
      help: parts[1] as Map<String, HelpAsk>,
      trying: parts[2] as Map<String, HelpAsk>,
      jobs: parts[3] as Map<String, JobFacts>,
    );
  }

  Future<Map<String, String>> staffNames() async {
    final rows = await _db.from('staff').select('id, name');
    return {for (final r in rows) r['id'] as String: r['name'] as String};
  }

  Future<Map<String, HelpAsk>> _helpById(Set<String> ids) async {
    if (ids.isEmpty) return const {};
    final rows = await _db.from('help_requests').select().inFilter('id', ids.toList());
    return {for (final r in rows) r['id'] as String: HelpAsk.fromMap(r)};
  }

  Future<Map<String, HelpAsk>> _openHelpOnLeads(Set<String> leadIds) async {
    if (leadIds.isEmpty) return const {};
    final rows = await _db.from('help_requests').select().inFilter('lead_id', leadIds.toList()).eq('status', 'open');
    final out = <String, HelpAsk>{};
    for (final r in rows) {
      final h = HelpAsk.fromMap(r);
      if (h.leadId != null) out[h.leadId!] = h;
    }
    return out;
  }

  Future<Map<String, JobFacts>> _jobs(Set<String> ids) async {
    if (ids.isEmpty) return const {};
    final rows = await _db
        .from('job_list')
        .select('id, job_no, customer_name, customer_area, stage_label')
        .inFilter('id', ids.toList());
    return {for (final r in rows) r['id'] as String: JobFacts.fromMap(r)};
  }

  /// Done, with what happened (task_done). Calls, visits, checks and the like close through their own action.
  Future<void> taskDone(String taskId, String outcome) async {
    await _db.rpc('task_done', params: {'p_task': taskId, 'p_outcome': outcome});
  }

  // ------------------------------------------------------------ technical site checks

  static const _leadColumns = 'id, name, phones, second_contact_name, second_contact_phone, address, area, lat, lng, '
      'pay_way, suggested_kw, roof_type, floors, discom, phase, sanctioned_kw, dots, owner_id';

  Future<SiteCheckView> siteCheck(String id) async {
    final row = await _db.from('site_checks').select().eq('id', id).maybeSingle();
    if (row == null) throw StateError('not_found');
    final check = SiteCheck.fromMap(row);
    final parts = await Future.wait<Object?>([
      _leadRow(check.leadId),
      _db
          .from('surveys')
          .select('done_at, roof_length_ft, roof_width_ft, shadow_free_sqft, floors, building_height_ft, parapet_height_ft, '
              'roof_objects, recommended_kw, panel_count, structure, inverter_spot, cable_route_m, earthing_spot, stairs, '
              'lifting_path, notes')
          .eq('lead_id', check.leadId)
          .order('done_at', ascending: false)
          .limit(1)
          .maybeSingle(),
      staffNames(),
    ]);
    final lead = parts[0] as Map<String, dynamic>?;
    final survey = parts[1] as Map<String, dynamic>?;
    return SiteCheckView(
      check: check,
      lead: lead == null ? null : SiteLead.fromMap(lead),
      survey: survey == null ? null : SurveyFacts.fromMap(survey),
      names: parts[2] as Map<String, String>,
    );
  }

  /// A new time for the check (site_check_move). The installer gives a reason; the other person is told.
  Future<void> moveCheck(String checkId, DateTime at, String? reason) async {
    await _db.rpc('site_check_move', params: {
      'p_check': checkId,
      'p_check_at': at.toUtc().toIso8601String(),
      'p_reason': reason,
    });
  }

  /// The installer's result (site_check_record): feasible, feasible_with_changes (what has to change),
  /// not_feasible (the reason in the note), or couldnt_check (the reason and a new time; it stays open).
  Future<void> recordCheck(
    String checkId, {
    required String result,
    String? changes,
    String? note,
    DateTime? newAt,
    double? lat,
    double? lng,
  }) async {
    await _db.rpc('site_check_record', params: {
      'p_check': checkId,
      'p_result': result,
      'p_changes': changes,
      'p_note': note,
      'p_new_at': newAt?.toUtc().toIso8601String(),
      'p_lat': lat,
      'p_lng': lng,
    });
  }

  // ------------------------------------------------------------ help requests

  Future<HelpView> helpRequest(String id) async {
    final row = await _db.from('help_requests').select().eq('id', id).maybeSingle();
    if (row == null) throw StateError('not_found');
    final request = HelpAsk.fromMap(row);
    final parts = await Future.wait<Object?>([
      _leadRow(request.leadId),
      _calls(request.leadId),
      staffNames(),
    ]);
    final lead = parts[0] as Map<String, dynamic>?;
    return HelpView(
      request: request,
      lead: lead == null ? null : SiteLead.fromMap(lead),
      calls: parts[1] as List<CallLine>,
      names: parts[2] as Map<String, String>,
    );
  }

  Future<Map<String, dynamic>?> _leadRow(String? leadId) async {
    if (leadId == null) return null;
    return _db.from('leads').select(_leadColumns).eq('id', leadId).maybeSingle();
  }

  /// The latest calls on a lead, newest first (the timeline shows them to those who work the lead).
  Future<List<CallLine>> _calls(String? leadId) async {
    if (leadId == null) return const [];
    final rows = await _db
        .from('timeline')
        .select('at, by_staff, result, note')
        .eq('lead_id', leadId)
        .eq('kind', 'call')
        .order('at', ascending: false)
        .limit(8);
    return [for (final r in rows) CallLine.fromMap(r)];
  }

  /// The helper's answer (help_close): back_to_owner (what the customer said and his next call), taken,
  /// reassigned (to someone), later (until a date), lost (the reason), not_reachable, or done (a job).
  Future<void> closeHelp(
    String requestId, {
    required String outcome,
    String? note,
    DateTime? nextAt,
    String? to,
    DateTime? until,
  }) async {
    await _db.rpc('help_close', params: {
      'p_request': requestId,
      'p_outcome': outcome,
      'p_note': note,
      'p_next_at': nextAt?.toUtc().toIso8601String(),
      'p_to': to,
      'p_until': until == null ? null : OfficeTime.isoDay(until),
    });
  }

  /// Everyone who can take a lead (leads.assigned): the sales executives.
  Future<List<Executive>> executives() async {
    final rows = await _db.from('staff').select('id, name, active, staff_roles(roles(rights))').eq('active', true).order('name');
    final out = <Executive>[];
    for (final r in rows) {
      var takesLeads = false;
      final links = r['staff_roles'];
      if (links is List) {
        for (final link in links) {
          final role = link is Map ? link['roles'] : null;
          final rights = role is Map ? role['rights'] : null;
          if (rights is List && rights.contains('leads.assigned')) takesLeads = true;
        }
      }
      if (takesLeads) out.add(Executive(id: r['id'] as String, name: r['name'] as String));
    }
    return out;
  }

  /// The database answers with short codes (SCHEMA.md, Error codes); these are the words people see.
  static String explain(Object error) {
    final text = error is PostgrestException ? error.message : error.toString();
    const words = {
      'not_staff': 'This login is not linked to anyone in the team yet. Ask Shravan.',
      'not_allowed': 'Your role cannot do this here.',
      'not_found': 'This is no longer there. Refresh My Day.',
      'invalid_value': 'That choice is not allowed here.',
      'task_not_open': 'This task is already done or called off.',
      'outcome_required': 'Write what happened first.',
      'use_its_action': 'This one closes from its own page.',
      'check_not_open': 'This technical check is already done or called off.',
      'changes_required': 'Say what has to change.',
      'reason_required': 'Write the reason.',
      'date_in_past': 'Pick a time that has not passed yet.',
      'date_required': 'Pick a new date and time.',
      'help_not_open': 'This help request is already closed.',
      'next_step_required': 'Write what the customer said and set the next step.',
      'next_step_in_past': 'The next step time has passed. Pick a later time.',
      'lead_closed': 'The lead is closed: Lost, Not a fit or Won.',
      'not_installer': 'That person is not in the installation team.',
      'job_not_active': 'The job is cancelled.',
    };
    final exact = words[text.trim()];
    if (exact != null) return exact;
    for (final e in words.entries) {
      if (text.contains(e.key)) return e.value;
    }
    return 'That did not go through. Check the network and try again.';
  }
}

final myDayRepositoryProvider = Provider<MyDayRepository>((ref) => MyDayRepository(Supabase.instance.client));

/// The signed-in person's My Day. Home's summary and the My Day tab share it; both reload it after a change.
final myDayProvider = FutureProvider<MyDayData>((ref) async {
  await ref.watch(meProvider.future);
  return ref.watch(myDayRepositoryProvider).load();
});

final siteCheckProvider = FutureProvider.autoDispose.family<SiteCheckView, String>((ref, id) async {
  await ref.watch(meProvider.future);
  return ref.watch(myDayRepositoryProvider).siteCheck(id);
});

final helpRequestProvider = FutureProvider.autoDispose.family<HelpView, String>((ref, id) async {
  await ref.watch(meProvider.future);
  return ref.watch(myDayRepositoryProvider).helpRequest(id);
});

final executivesProvider = FutureProvider.autoDispose<List<Executive>>((ref) async {
  await ref.watch(meProvider.future);
  return ref.watch(myDayRepositoryProvider).executives();
});
