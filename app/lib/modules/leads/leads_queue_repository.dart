import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_repository.dart';
import 'leads_queue_models.dart';

/// What the Leads queues, Add a lead and Needs attention ask of the database (docs/build-14.md, 4 and 5.2).
/// Lists are read from lead_list and the team tables (row security returns only what the person may see);
/// every change is one of the public functions, which check the rights again.
class LeadsQueueRepository {
  LeadsQueueRepository(this._db);

  final SupabaseClient _db;

  /// The lead_list columns the queues show (the rating from Build 16).
  static const leadColumns = 'id, name, phones, area, address, source, pay_way, loan_bank, stage, stage_label, status, dots, '
      'temperature, monthly_bill, suggested_kw, owner_id, owner_name, telecaller_id, telecaller_name, help_open, next_step, '
      'next_step_at, next_step_owner, next_task_id, next_action, next_kind, next_reason, next_is_late, next_cadence, '
      'next_cadence_step, next_cadence_of, next_tries, enquiries, last_source, last_activity_at, visit_id, visit_at, '
      'visit_status, quote_no, quote_valid_until, access, revive_on, close_reason, won_at, created_at, updated_at, '
      'next_owner_name, check_id, check_at, check_owner_name, check_late, rating, visit_state, quote_before_visit, last_talk_at, code';

  static List<Map<String, dynamic>> _rows(Object? res) => res is List
      ? [
          for (final r in res)
            if (r is Map) Map<String, dynamic>.from(r),
        ]
      : const [];

  Future<Map<String, dynamic>> _call(String fn, Map<String, dynamic> params, {Set<String> keepNull = const {}}) async {
    final clean = <String, dynamic>{
      for (final e in params.entries)
        if (e.value != null || keepNull.contains(e.key)) e.key: e.value,
    };
    final res = await _db.rpc(fn, params: clean);
    return res is Map ? Map<String, dynamic>.from(res) : <String, dynamic>{};
  }

  // ------------------------------------------------------------------ reads

  /// Every open and Nurture lead the person sees: their own work and, for watchers, the team's.
  Future<List<QueueLead>> working() async {
    final rows = await _db
        .from('lead_list')
        .select(leadColumns)
        .inFilter('status', const ['open', 'later'])
        .order('next_step_at', ascending: true, nullsFirst: true)
        .limit(1000);
    return [for (final r in rows) QueueLead.fromMap(r)];
  }

  /// Lost, Disqualified and won leads matching the search: by name or area, or by a full number.
  Future<List<QueueLead>> searchClosed(String query) async {
    final q = query.replaceAll(RegExp(r'[,()*%"\\]'), ' ').trim();
    if (q.length < 2) return const [];
    final digits = q.replaceAll(RegExp(r'\D'), '');
    var filter = _db.from('lead_list').select(leadColumns).inFilter('status', const ['lost', 'not_a_fit', 'won']);
    final compact = q.replaceAll(RegExp(r'[\s-]'), '');
    if (RegExp(r'^[A-Za-z]{0,3}\d{3,6}$').hasMatch(compact)) {
      // a lead code (Build 20, note 151): AG1042, or its number alone
      filter = filter.ilike('code', '%$digits');
    } else if (digits.length >= 10) {
      filter = filter.contains('phones', [digits.substring(digits.length - 10)]);
    } else if (digits.length == q.replaceAll(RegExp(r'[\s+-]'), '').length) {
      return const []; // part of a number: only the leads on the phone can be searched by part
    } else {
      // a value with a dot or a colon in it ("R.K. Sharma") is quoted, as PostgREST wants
      final v = q.contains('.') || q.contains(':') ? '"*$q*"' : '*$q*';
      filter = filter.or('name.ilike.$v,area.ilike.$v');
    }
    final rows = await filter.order('updated_at', ascending: false).limit(30);
    return [for (final r in rows) QueueLead.fromMap(r)];
  }

  /// The person's rights: those of their roles and those given to them as a person (staff_rights).
  Future<Set<String>> myRights(String staffId) async {
    final out = <String>{};
    final roles = await _db.from('staff_roles').select('roles(rights)').eq('staff_id', staffId);
    for (final r in roles) {
      final role = r['roles'];
      final rights = role is Map ? role['rights'] : null;
      if (rights is List) {
        for (final x in rights) {
          if (x is String) out.add(x);
        }
      }
    }
    try {
      final own = await _db.from('staff_rights').select('right_key').eq('staff_id', staffId);
      for (final r in own) {
        final key = r['right_key'];
        if (key is String) out.add(key);
      }
    } on PostgrestException {
      // a database before Build 14 has no person rights yet
    }
    return out;
  }

  /// Everyone in the team with their role rights, for names and the Give to picker.
  Future<List<QueueStaff>> staff() async {
    final rows = await _db.from('staff').select('id, name, active, staff_roles(roles(rights))').order('name');
    return [for (final r in rows) QueueStaff.fromMap(r)];
  }

  /// Every lead with this number (the last 10 digits), newest first, for the duplicate card.
  Future<List<PhoneMatch>> findByPhone(String phone) async {
    final res = await _db.rpc('lead_find_by_phone', params: {'p_phone': phone});
    return [for (final r in _rows(res)) PhoneMatch.fromMap(r)];
  }

  /// Needs attention: what broke its time limit, for everyone the person may see.
  Future<List<AttentionItem>> needsAttention({String? staff}) async {
    final res = await _db.rpc('needs_attention', params: {if (staff != null) 'p_staff': staff});
    return [for (final r in _rows(res)) AttentionItem.fromMap(r)];
  }

  /// The jobs side of Needs attention (job_attention): late steps, waits past their days, open issues.
  Future<List<JobAttentionItem>> jobAttention() async {
    final res = await _db.rpc('job_attention');
    return [for (final r in _rows(res)) JobAttentionItem.fromMap(r)];
  }

  /// The person's conversations waiting for an outcome.
  Future<List<CallToLog>> callsToLog() async {
    final res = await _db.rpc('my_calls_to_log');
    return [for (final r in _rows(res)) CallToLog.fromMap(r)];
  }

  // ------------------------------------------------------------------ changes (public functions)

  /// A new lead. It lands with the telecaller (note 21); the referrer of a Referral is in [details].
  Future<NewLead> create({required String name, required String phone, String? area, required String source, Map<String, dynamic> details = const {}}) async {
    final row = await _call('lead_create', {
      'p_name': name,
      'p_phone': phone,
      'p_area': area,
      'p_source': source,
      'p_details': details,
    });
    return NewLead.fromMap(row);
  }

  /// A repeat enquiry joins its lead (open or Nurture): its next action's owner is asked to call back.
  Future<void> addEnquiry(String lead, {required String source, Map<String, dynamic> details = const {}, String? note}) =>
      _call('lead_add_enquiry', {'p_lead': lead, 'p_source': source, 'p_details': details, 'p_note': note});

  /// A Nurture, Lost or Disqualified lead opens again with the telecaller and a first call.
  Future<void> reopen(String lead, {required String reason, String? source}) =>
      _call('lead_reopen', {'p_lead': lead, 'p_reason': reason, 'p_source': source});

  /// Gives a lead to someone, with the first task (null: none).
  Future<void> assign(String lead, String to, {String? firstTask = 'understand_call', String? note}) =>
      _call('lead_assign', {'p_lead': lead, 'p_to': to, 'p_first_task': firstTask, 'p_note': note}, keepNull: {'p_first_task'});

  // ------------------------------------------------------------------ words for errors

  /// The open lead that already has this number, from a duplicate_phone error.
  static String? duplicateLeadId(Object error) {
    if (error is PostgrestException && error.message.contains('duplicate_phone')) {
      final d = error.details;
      if (d is String && d.isNotEmpty) return d;
    }
    return null;
  }

  static const _words = {
    'not_staff': 'This login, or the person picked, is not an active member of the team.',
    'not_allowed': 'Your role does not allow this on this lead.',
    'not_found': 'That lead is no longer there. Refresh and try again.',
    'invalid_value': 'One of the choices is not on the list. Check it and try again.',
    'phone_invalid': 'Enter a 10-digit mobile number. It starts with 6, 7, 8 or 9.',
    'duplicate_phone': 'This number already has an open or Nurture lead. Add the enquiry to it instead.',
    'lead_closed': 'That lead is closed. Reopen it to add this enquiry.',
    'lead_not_closed': 'That lead is open or won, so there is nothing to reopen.',
    'reason_required': 'Give the reason.',
    'name_required': 'Enter the name.',
    'next_step_required': 'This lead needs a next action. Pick a first task.',
    'next_step_in_past': 'That time has passed. Pick a later one.',
    'date_in_past': 'That time has passed. Pick a later one.',
    'call_not_yours': 'That call was made from someone else\'s phone.',
    'call_logged': 'That call already has its outcome.',
    'reminded_recently': 'They were reminded in the last hour. Try again later.',
    'issue_open': 'An issue is open on that step. It is done once the issue is resolved.',
    'next_check_required': 'Pick the next check date.',
    'stage_unknown': 'That stage is not one Arka knows.',
  };

  /// The database answers with short codes (docs/build-14.md, 4.6); these are the words people see.
  static String explain(Object error) {
    if (error is PostgrestException) {
      final message = error.message.trim();
      final exact = _words[message];
      if (exact != null) return exact;
      for (final e in _words.entries) {
        if (message.contains(e.key)) return e.value;
      }
      switch (error.code) {
        case '42501':
          return 'Your role does not allow this.';
        case 'PGRST202':
        case 'PGRST204':
        case '42883':
        case '42703':
          return 'This needs the newest database update. Tell Shravan, then try again.';
        case '23514':
        case '22P02':
        case '23502':
          return 'One of the values is not allowed. Check it and try again.';
      }
      return 'That did not go through. Try again.';
    }
    final text = error.toString();
    for (final e in _words.entries) {
      if (text.contains(e.key)) return e.value;
    }
    return 'That did not go through. Check the network and try again.';
  }
}

/// The lead lead_create made: enough to know whether the person may open it.
class NewLead {
  const NewLead({required this.id, this.ownerId, this.telecallerId});

  factory NewLead.fromMap(Map<String, dynamic> m) => NewLead(
        id: (m['id'] ?? '') as String,
        ownerId: m['owner_id'] is String ? m['owner_id'] as String : null,
        telecallerId: m['telecaller_id'] is String ? m['telecaller_id'] as String : null,
      );

  final String id;
  final String? ownerId;
  final String? telecallerId;
}

final leadsQueueRepositoryProvider = Provider<LeadsQueueRepository>((ref) => LeadsQueueRepository(Supabase.instance.client));

/// The signed-in person's rights, role rights and person rights together, reloaded when they change.
final queueRightsProvider = FutureProvider<QueueRights>((ref) async {
  watchLive(ref, {'staff_roles', 'staff_rights'});
  final me = await ref.watch(meProvider.future);
  return QueueRights(await ref.watch(leadsQueueRepositoryProvider).myRights(me.id));
});

/// The open and Nurture leads the person sees, live.
final queueLeadsProvider = FutureProvider.autoDispose<List<QueueLead>>((ref) async {
  watchLive(ref, {'leads', 'tasks', 'survey_bookings', 'quotes'});
  await ref.watch(meProvider.future);
  return ref.watch(leadsQueueRepositoryProvider).working();
});

/// Closed leads matching a search (Lost, Disqualified, Won).
final queueSearchProvider = FutureProvider.autoDispose.family<List<QueueLead>, String>((ref, query) async {
  watchLive(ref, {'leads'});
  await ref.watch(meProvider.future);
  return ref.watch(leadsQueueRepositoryProvider).searchClosed(query);
});

/// Everyone in the team, for names and the Give to picker.
final queueStaffProvider = FutureProvider<List<QueueStaff>>((ref) async {
  watchLive(ref, {'staff', 'staff_roles'});
  await ref.watch(meProvider.future);
  return ref.watch(leadsQueueRepositoryProvider).staff();
});

/// The leads with a typed number, for the duplicate card on Add a lead.
final phoneMatchesProvider = FutureProvider.autoDispose.family<List<PhoneMatch>, String>((ref, phone) async {
  watchLive(ref, {'leads'});
  await ref.watch(meProvider.future);
  return ref.watch(leadsQueueRepositoryProvider).findByPhone(phone);
});

/// Needs attention, live, and read again every five minutes (a first call becomes late by the clock alone).
final needsAttentionProvider = FutureProvider.autoDispose<List<AttentionItem>>((ref) async {
  watchLive(ref, {'leads', 'tasks', 'survey_bookings', 'quotes', 'call_records'});
  final timer = Timer(const Duration(minutes: 5), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  await ref.watch(meProvider.future);
  return ref.watch(leadsQueueRepositoryProvider).needsAttention();
});

/// The jobs side of Needs attention (note 43), for jobs.all, view.all and tasks.give: live on jobs, steps,
/// tasks and issues, and read again every five minutes, since a step becomes late by the clock alone.
final jobAttentionProvider = FutureProvider.autoDispose<List<JobAttentionItem>>((ref) async {
  watchLive(ref, {'jobs', 'job_steps', 'tasks', 'issues'});
  final timer = Timer(const Duration(minutes: 5), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  await ref.watch(meProvider.future);
  return ref.watch(leadsQueueRepositoryProvider).jobAttention();
});

/// How many things are on Needs attention, for the red count in the sidebar and the card on Home; null
/// while it loads or when it cannot.
final needsAttentionCountProvider = Provider.autoDispose<int?>((ref) => ref.watch(needsAttentionProvider).valueOrNull?.length);

/// The person's calls waiting for an outcome (phones only), live.
final callsToLogProvider = FutureProvider.autoDispose<List<CallToLog>>((ref) async {
  watchLive(ref, {'call_records'});
  await ref.watch(meProvider.future);
  return ref.watch(leadsQueueRepositoryProvider).callsToLog();
});
