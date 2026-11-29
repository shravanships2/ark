import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/access.dart';
import '../../core/data/live.dart';
import '../../core/data/offline.dart';
import '../attendance/attendance_models.dart';
import '../attendance/attendance_repository.dart';
import '../leads/leads_models.dart' show VisitBooking;
import '../people/people_repository.dart';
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
    this.visits = const {},
    this.savedAt,
  });

  /// The day from what the database sent ([MyDayRaw]); [savedAt] when it is this phone's copy.
  factory MyDayData.fromRaw(MyDayRaw raw, {DateTime? savedAt}) {
    final trying = <String, HelpAsk>{};
    for (final r in raw.trying) {
      final h = HelpAsk.fromMap(r);
      if (h.leadId != null) trying[h.leadId!] = h;
    }
    final all = [for (final r in raw.rows) DayTask.fromMap(r)];
    // Build 16 (F1, solution section 11 B): one visit, one row. The call before leaving rides on the visit's
    // row (it moves through its steps), so its own row goes when the visit is on the same day.
    final visitRows = {for (final t in all) if (t.kind == 'visit' && t.isOpen && t.refId != null) t.refId!};
    return MyDayData(
      tasks: [for (final t in all) if (!(t.kind == 'call_before_visit' && t.refId != null && visitRows.contains(t.refId))) t],
      visits: {for (final r in raw.visits) '${r['id']}': VisitBooking.fromMap(r)},
      help: {for (final r in raw.help) '${r['id']}': HelpAsk.fromMap(r)},
      trying: trying,
      jobs: {for (final r in raw.jobs) '${r['id']}': JobFacts.fromMap(r)},
      names: raw.names,
      savedAt: savedAt,
    );
  }

  final List<DayTask> tasks;

  /// Help requests on this list, by their id (the task's ref_id).
  final Map<String, HelpAsk> help;

  /// The open help request on each lead whose calls are paused, by lead id.
  final Map<String, HelpAsk> trying;
  final Map<String, JobFacts> jobs;

  /// Every staff member's name, by id.
  final Map<String, String> names;

  /// Build 16 (F1): the visits behind the day's visit rows, by booking id, with the lead's name and pin.
  final Map<String, VisitBooking> visits;

  /// When this phone saved the copy shown, when there was no network (note 47); null for a fresh read.
  final DateTime? savedAt;

  bool get fromPhone => savedAt != null;
}

/// The day as the database sent it: the my_day rows, the help requests, the open requests on paused leads,
/// the day's jobs (job_list) and the names. This is what the phone keeps as its copy, so the copy reads back
/// through the same parsing as a fresh day.
class MyDayRaw {
  const MyDayRaw({required this.rows, this.help = const [], this.trying = const [], this.jobs = const [], this.names = const {}, this.visits = const []});

  factory MyDayRaw.fromJson(Map<String, dynamic> m) => MyDayRaw(
        rows: _maps(m['rows']),
        help: _maps(m['help']),
        trying: _maps(m['trying']),
        jobs: _maps(m['jobs']),
        visits: _maps(m['visits']),
        names: {
          if (m['names'] is Map)
            for (final e in (m['names'] as Map).entries) '${e.key}': '${e.value}',
        },
      );

  final List<Map<String, dynamic>> rows;
  final List<Map<String, dynamic>> help;
  final List<Map<String, dynamic>> trying;
  final List<Map<String, dynamic>> jobs;
  final Map<String, String> names;
  final List<Map<String, dynamic>> visits;

  Map<String, dynamic> toJson() => {'rows': rows, 'help': help, 'trying': trying, 'jobs': jobs, 'names': names, 'visits': visits};
}

List<Map<String, dynamic>> _maps(Object? v) => v is List ? [for (final x in v) if (x is Map) Map<String, dynamic>.from(x)] : const [];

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

  /// The signed-in person's My Day (my_day), with the help requests, the helpers trying, the jobs and names;
  /// with [staffId], that person's day, for those who watch the sales team's tasks.
  Future<MyDayData> load({String? staffId}) async => MyDayData.fromRaw(await loadRaw(staffId: staffId));

  /// The day as the database sends it, for [load] and for the phone's copy.
  Future<MyDayRaw> loadRaw({String? staffId}) async {
    final answer = await _db.rpc('my_day', params: staffId == null ? null : {'p_staff': staffId});
    final rows = _maps(answer);
    await _addDueDays(rows);
    final tasks = [for (final r in rows) DayTask.fromMap(r)];
    final helpIds = {for (final t in tasks) if (t.kind == 'help_request' && t.refId != null) t.refId!};
    final pausedLeads = {for (final t in tasks) if (t.paused && t.leadId != null) t.leadId!};
    final jobIds = {for (final t in tasks) if (t.jobId != null) t.jobId!};
    final visitIds = {
      for (final t in tasks)
        if ((t.kind == 'visit' || t.kind == 'call_before_visit') && t.refTable == 'survey_bookings' && t.refId != null) t.refId!,
    };
    final parts = await Future.wait<Object>([
      staffNames(),
      _helpRows(helpIds),
      _openHelpRows(pausedLeads),
      _jobRows(jobIds),
      _visitRows(visitIds),
    ]);
    return MyDayRaw(
      rows: rows,
      names: parts[0] as Map<String, String>,
      help: parts[1] as List<Map<String, dynamic>>,
      trying: parts[2] as List<Map<String, dynamic>>,
      jobs: parts[3] as List<Map<String, dynamic>>,
      visits: parts[4] as List<Map<String, dynamic>>,
    );
  }

  /// Build 18 (solution, section 21): the day each open lead task was due and what it waits on, put on its
  /// row (my_day leaves them out). An older database without them changes nothing.
  Future<void> _addDueDays(List<Map<String, dynamic>> rows) async {
    final ids = [for (final r in rows) if (r['status'] == 'open' && r['lead_id'] != null && r['task_id'] is String) r['task_id'] as String];
    if (ids.isEmpty) return;
    try {
      final extra = await _db.from('tasks').select('id, due_first, waits_on').inFilter('id', ids);
      final byId = {for (final e in extra) e['id'] as String: e};
      for (final r in rows) {
        final e = byId[r['task_id']];
        if (e == null) continue;
        r['due_first'] = e['due_first'];
        r['waits_on'] = e['waits_on'];
      }
    } catch (_) {
      // the columns come with Build 18's database; until then the rows stay as they are
    }
  }

  /// The visits behind the day's visit rows, with the lead's name, area and pin (Build 16, F1).
  Future<List<Map<String, dynamic>>> _visitRows(Set<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await _db.from('survey_bookings').select('*, leads(name, area, lat, lng)').inFilter('id', ids.toList());
    return [for (final r in rows) Map<String, dynamic>.from(r)];
  }

  Future<Map<String, String>> staffNames() async {
    final rows = await _db.from('staff').select('id, name');
    return {for (final r in rows) r['id'] as String: r['name'] as String};
  }

  /// The rights given to one person on their own (staff_rights), such as Watch the sales team's tasks.
  Future<Set<String>> personRights(String staffId) async {
    final rows = await _db.from('staff_rights').select('right_key').eq('staff_id', staffId);
    return {for (final r in rows) if (r['right_key'] is String) r['right_key'] as String};
  }

  Future<List<Map<String, dynamic>>> _helpRows(Set<String> ids) async {
    if (ids.isEmpty) return const [];
    return _db.from('help_requests').select().inFilter('id', ids.toList());
  }

  Future<List<Map<String, dynamic>>> _openHelpRows(Set<String> leadIds) async {
    if (leadIds.isEmpty) return const [];
    return _db.from('help_requests').select().inFilter('lead_id', leadIds.toList()).eq('status', 'open');
  }

  Future<List<Map<String, dynamic>>> _jobRows(Set<String> ids) async {
    if (ids.isEmpty) return const [];
    return _db.from('job_list').select('id, job_no, customer_name, customer_area, stage_label').inFilter('id', ids.toList());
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
  /// Build 16 (Step 2 D): the technical survey's steps and its guided form.
  Future<void> siteCheckLeave(String check, {double? lat, double? lng}) => _db.rpc('site_check_leave', params: {'p_check': check, 'p_lat': lat, 'p_lng': lng});

  Future<void> siteCheckReach(String check, {double? lat, double? lng}) => _db.rpc('site_check_reach', params: {'p_check': check, 'p_lat': lat, 'p_lng': lng});

  Future<void> siteCheckSurvey(String check, Map<String, dynamic> form) => _db.rpc('site_check_survey', params: {'p_check': check, 'p_form': form});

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
    final exact = _words[text.trim()];
    if (exact != null) return exact;
    for (final e in _words.entries) {
      if (text.contains(e.key)) return e.value;
    }
    if (isOfflineError(error)) return 'No network here. Try again when the phone has signal.';
    return 'That did not go through. Check the network and try again.';
  }

  static const Map<String, String> _words = {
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
    'next_step_required': 'Write what the customer said and set the next action.',
    'next_step_in_past': 'The time of the next action has passed. Pick a later time.',
    'lead_closed': 'The lead is closed: Lost, Disqualified or Won.',
    'not_installer': 'That person is not in the installation team.',
    'job_not_active': 'The job is cancelled.',
    // Build 15 (docs/build-15.md, 4.5)
    'issue_open': 'An issue is open on this step. It can be done once the issue is resolved.',
    'next_check_required': 'Pick the date of the next check.',
    'not_a_check_step': 'This step is not a check. Open it on the job.',
    'not_an_outside_task': 'This task is not done at an office, a bank or a portal.',
    'trip_not_open': 'This trip is already done.',
    'stage_unknown': 'That stage is not one of the job stages.',
    'quote_not_found': 'That quote is no longer there. Refresh the lead.',
    'not_a_lead_document': 'That document is not on this lead.',
    'not_tracked': 'Location is not kept for you, so nothing is sent.',
    'not_checked_in': 'You are not checked in now.',
    // what a step sent from the phone's outbox may meet
    'proof_missing': 'Something the step needs is missing. Open the step and add it.',
    'step_not_now': 'The job has not reached this step yet.',
  };
}

final myDayRepositoryProvider = Provider<MyDayRepository>((ref) => MyDayRepository(Supabase.instance.client));

/// The tables a day reads: its tasks and what their rows say (help requests, visits, checks, leads, jobs,
/// names) and the notifications that come with them (a cover, a reminder).
const Set<String> dayTables = {
  'tasks',
  'help_requests',
  'survey_bookings',
  'site_checks',
  'call_records',
  'notifications',
  'leads',
  'jobs',
  'job_steps',
  'staff',
};

/// Which changes reload a day: those on its own tasks, leads and jobs, and new ones for its person ([whose]).
/// Before the day is loaded every change counts. Someone who watches the whole sales team hears about every
/// task, and most of them are not on this day.
bool Function(LiveChange) dayChangeFilter(MyDayData? Function() shown, String? Function() whose) => (c) {
      final d = shown();
      final who = whose();
      if (d == null || who == null) return true;
      bool onDay({String? lead, String? job}) =>
          d.tasks.any((t) => (lead != null && t.leadId == lead) || (job != null && t.jobId == job));
      return switch (c.table) {
        'tasks' => d.tasks.any((t) => t.id == c['id']) || c['owner_id'] == who || c['cover_id'] == who,
        'leads' => onDay(lead: c['id'] as String?),
        'jobs' => onDay(job: c['id'] as String?),
        'job_steps' => onDay(job: c['job_id'] as String?),
        'help_requests' => c['to_staff'] == who || c['from_staff'] == who || onDay(lead: c['lead_id'] as String?),
        'survey_bookings' || 'site_checks' => onDay(lead: c['lead_id'] as String?) || c['installer_id'] == who,
        'call_records' => c['staff_id'] == who,
        'notifications' => c['to_staff'] == who,
        _ => true,
      };
    };

// ------------------------------------------------------------ the phone's copy (note 47)

/// The day from the database, kept on the phone as it comes; with no network (or no answer within
/// [wait]), the copy this phone kept last, with the time it was saved. Without a copy the error stands.
Future<MyDayData> loadDayOrCopy(
  Future<MyDayRaw> Function() fetch,
  OfflineCache cache,
  String key, {
  Duration wait = const Duration(seconds: 15),
}) async {
  try {
    final raw = await fetch().timeout(wait);
    await cache.put(key, raw.toJson());
    return MyDayData.fromRaw(raw);
  } catch (e) {
    if (!isOfflineError(e)) rethrow;
    final kept = await cache.get(key);
    final data = kept?.data;
    if (kept == null || data is! Map) rethrow;
    return MyDayData.fromRaw(MyDayRaw.fromJson(Map<String, dynamic>.from(data)), savedAt: kept.at);
  }
}

/// The signed-in login, for stamping the phone's copies so a shared phone never shows one person's day to
/// another. Null in tests.
String? _login() {
  try {
    return Supabase.instance.client.auth.currentUser?.id;
  } catch (_) {
    return null;
  }
}

/// The copy is the signed-in login's own (or carries no login, as in tests).
bool _sameLogin(Object? stamped) => stamped == null || stamped == _login();

const String _meKey = 'day_me';
const String _rightsKey = 'day_rights';

/// The signed-in person for the day's screens: as meProvider reads them, or, with no network, the copy this
/// phone kept the last time, so My Day and Home open in a basement.
final dayMeProvider = FutureProvider<Staff>((ref) async {
  final cache = ref.watch(offlineCacheProvider);
  try {
    final me = await ref.watch(meProvider.future);
    await cache.put(_meKey, {'id': me.id, 'name': me.name, 'tracked': me.tracked, 'login': _login()});
    return me;
  } catch (e) {
    if (!isOfflineError(e)) rethrow;
    final m = (await cache.get(_meKey))?.data;
    if (m is Map && m['id'] is String && _sameLogin(m['login'])) {
      return Staff(id: m['id'] as String, name: '${m['name'] ?? ''}', tracked: m['tracked'] as bool? ?? true);
    }
    rethrow;
  }
});

/// The signed-in person's My Day. Home and the My Day tab share it. Live: a change on any phone or PC shows
/// within a second (notes 11 and 14); pull to refresh sends a resync. With no network it is this phone's
/// copy, marked with the time it was saved (note 47).
final myDayProvider = FutureProvider<MyDayData>((ref) async {
  MyDayData? shown;
  String? me;
  watchLive(ref, dayTables, where: dayChangeFilter(() => shown, () => me));
  final staff = await ref.watch(dayMeProvider.future);
  me = staff.id;
  final repo = ref.watch(myDayRepositoryProvider);
  final day = await loadDayOrCopy(repo.loadRaw, ref.watch(offlineCacheProvider), 'my_day:${staff.id}');
  shown = day;
  return day;
});

/// Someone else's day, read only, for those who watch the sales team's tasks (tasks.watch), see every lead,
/// or see everything.
final dayOfProvider = FutureProvider.autoDispose.family<MyDayData, String>((ref, staffId) async {
  MyDayData? shown;
  watchLive(ref, dayTables, where: dayChangeFilter(() => shown, () => staffId));
  await ref.watch(meProvider.future);
  final day = await ref.watch(myDayRepositoryProvider).load(staffId: staffId);
  shown = day;
  return day;
});

/// The rights given to you as a person (staff_rights): Watch the sales team's leads and tasks.
final myPersonRightsProvider = FutureProvider<Set<String>>((ref) async {
  String? me;
  watchLive(ref, {'staff_rights'}, where: (c) => me == null || c['staff_id'] == me);
  me = (await ref.watch(meProvider.future)).id;
  return ref.watch(myDayRepositoryProvider).personRights(me);
});

/// Your rights from your roles and those given to you as a person. A database without person rights gives
/// the role rights only. With no network, the rights this phone kept last, so the tabs and the day's cards
/// stay as they were.
final dayRightsProvider = FutureProvider<Set<String>>((ref) async {
  final cache = ref.watch(offlineCacheProvider);
  Set<String> roles;
  try {
    roles = await ref.watch(myRightsProvider.future);
  } catch (e) {
    if (!isOfflineError(e)) rethrow;
    final m = (await cache.get(_rightsKey))?.data;
    if (m is Map && m['rights'] is List && _sameLogin(m['login'])) {
      return {for (final r in m['rights'] as List) '$r'};
    }
    rethrow;
  }
  Set<String> person = const {};
  try {
    person = await ref.watch(myPersonRightsProvider.future);
  } catch (_) {
    // the role rights are enough to show the day
  }
  final all = {...roles, ...person};
  unawaited(cache.put(_rightsKey, {'rights': all.toList(), 'login': _login()}));
  return all;
});

/// Whether these rights may open the sales team's days (and, with View everything, everyone's).
bool watchesTeamTasks(Set<String> rights) =>
    rights.contains('tasks.watch') || rights.contains('leads.all') || rights.contains(viewAllRight);

/// A person whose day a watcher may open.
class TeamMember {
  const TeamMember({required this.id, required this.name, this.role});

  final String id;
  final String name;
  final String? role;
}

/// The rights that make someone work leads, so their day can be watched: Build 14's two, and the old
/// telecaller right while a database still has it.
const Set<String> worksLeadsRights = {'leads.assigned', 'leads.new', 'leads.sales_team'};

/// Everyone who works leads, but you, for "The sales team today" on a watcher's My Day; with [everyone]
/// (View everything), the whole team but you.
List<TeamMember> teamToWatch(List<Person> people, List<Role> roles, {required String me, bool everyone = false}) {
  final byId = {for (final r in roles) r.id: r};
  final out = <TeamMember>[];
  for (final p in people) {
    if (!p.inTeam || p.id == me) continue;
    final held = [for (final id in p.roleIds) if (byId[id] != null) byId[id]!];
    if (!everyone && !held.any((r) => r.rights.any(worksLeadsRights.contains))) continue;
    out.add(TeamMember(id: p.id, name: p.name, role: p.roles.isEmpty ? null : p.roles.first));
  }
  out.sort((a, b) => a.name.compareTo(b.name));
  return out;
}

final teamToWatchProvider = FutureProvider.autoDispose<List<TeamMember>>((ref) async {
  final me = await ref.watch(meProvider.future);
  final rights = await ref.watch(dayRightsProvider.future);
  if (!watchesTeamTasks(rights)) return const [];
  final people = await ref.watch(peopleProvider.future);
  final roles = await ref.watch(rolesProvider.future);
  return teamToWatch(people, roles, me: me.id, everyone: rights.contains(viewAllRight));
});

final siteCheckProvider = FutureProvider.autoDispose.family<SiteCheckView, String>((ref, id) async {
  watchLive(ref, {'site_checks'}, where: (c) => c['id'] == id);
  await ref.watch(meProvider.future);
  return ref.watch(myDayRepositoryProvider).siteCheck(id);
});

final helpRequestProvider = FutureProvider.autoDispose.family<HelpView, String>((ref, id) async {
  String? lead;
  watchLive(ref, {'help_requests', 'timeline'},
      where: (c) => c.table == 'help_requests' ? c['id'] == id : (lead == null || c['lead_id'] == lead));
  await ref.watch(meProvider.future);
  final view = await ref.watch(myDayRepositoryProvider).helpRequest(id);
  lead = view.request.leadId;
  return view;
});

final executivesProvider = FutureProvider.autoDispose<List<Executive>>((ref) async {
  await ref.watch(meProvider.future);
  return ref.watch(myDayRepositoryProvider).executives();
});

// ------------------------------------------------------------ what waits on the phone

/// My Day's own action that can wait on the phone: Done with what happened (task_done) saved with no
/// network. The payload holds `task_id`, `outcome` and `title`.
const String taskDoneKind = 'task_done';

/// Registers how My Day's waiting actions are sent; the app does it once at the start.
void registerDaySenders(Outbox box, MyDayRepository repo) {
  box.register(taskDoneKind, (item) => repo.taskDone('${item.payload['task_id']}', '${item.payload['outcome']}'));
}

/// The tasks done on this phone and waiting to send: My Day's own Done (by task id) and a job step's Done
/// from the job pages (`job_step_done`, by the step's id, which a step task carries as its ref_id).
({Set<String> tasks, Set<String> steps}) savedOnPhone(List<OutboxItem> items) {
  final tasks = <String>{};
  final steps = <String>{};
  for (final i in items) {
    if (i.refused) continue;
    final task = i.payload['task_id'];
    final step = i.payload['step_id'] ?? i.payload['p_step'];
    if (task is String) tasks.add(task);
    if (step is String) steps.add(step);
  }
  return (tasks: tasks, steps: steps);
}

/// Whether [t] was done on this phone and waits to send.
bool isSavedOnPhone(DayTask t, ({Set<String> tasks, Set<String> steps}) saved) =>
    t.isOpen && (saved.tasks.contains(t.id) || (t.kind == 'job_step' && t.refId != null && saved.steps.contains(t.refId)));
