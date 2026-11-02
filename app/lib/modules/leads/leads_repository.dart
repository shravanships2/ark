import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../attendance/attendance_repository.dart';
import 'leads_models.dart';
import 'leads_time.dart';

/// Everything the Leads screens ask of the database. Lists are read from tables and views (row security
/// returns only what the person may see); every change is one of the public functions in SCHEMA.md, which
/// check the rights and use the server's clock.
class LeadsRepository {
  LeadsRepository(this._db);

  final SupabaseClient _db;

  // ------------------------------------------------------------------ reads

  /// Leads with one status, most recently changed first (the screen sorts them for showing).
  Future<List<LeadRow>> list(String status) async {
    final rows = await _db.from('lead_list').select().eq('status', status).order('updated_at', ascending: false).limit(500);
    return [for (final r in rows) LeadRow.fromMap(r)];
  }

  /// The lead page: the lead and everything on it. Null when the lead is not there or not the person's to see.
  Future<LeadPage?> page(String id) async {
    final Map<String, dynamic>? row;
    try {
      row = await _db.from('lead_list').select().eq('id', id).maybeSingle();
    } on PostgrestException catch (e) {
      if (e.code == '22P02') return null; // not a lead id at all
      rethrow;
    }
    if (row == null) return null;
    final r = await Future.wait<List<Map<String, dynamic>>>([
      _db.from('tasks').select().eq('lead_id', id).eq('status', 'open').order('due_at', ascending: true),
      _db.from('survey_bookings').select().eq('lead_id', id).order('visit_at', ascending: false),
      _db.from('site_checks').select().eq('lead_id', id).order('check_at', ascending: false),
      _db.from('requirement_lines').select().eq('lead_id', id).order('made_at', ascending: true),
      _db.from('quotes').select().eq('lead_id', id).order('version', ascending: false),
      _db.from('timeline').select().eq('lead_id', id).order('at', ascending: false).limit(300),
      _db.from('help_requests').select().eq('lead_id', id).order('created_at', ascending: false),
      _db.from('lead_helpers').select('staff_id').eq('lead_id', id),
      _db.from('jobs').select('id, job_no, stage, state').eq('lead_id', id),
      _db.from('surveys').select().eq('lead_id', id).order('done_at', ascending: false),
    ]);
    final timeline = [for (final m in r[5]) TimelineLine.fromMap(m)]..sort(TimelineLine.newestFirst);
    return LeadPage(
      lead: LeadRow.fromMap(row),
      tasks: [for (final m in r[0]) LeadTask.fromMap(m)],
      visits: [for (final m in r[1]) VisitBooking.fromMap(m)],
      checks: [for (final m in r[2]) SiteCheck.fromMap(m)],
      lines: [for (final m in r[3]) RequirementLine.fromMap(m)],
      quotes: [for (final m in r[4]) QuoteRow.fromMap(m)],
      timeline: timeline,
      help: [for (final m in r[6]) HelpRequest.fromMap(m)],
      helperIds: [for (final m in r[7]) if (m['staff_id'] is String) m['staff_id'] as String],
      jobs: [for (final m in r[8]) JobLink.fromMap(m)],
      surveys: [for (final m in r[9]) Survey.fromMap(m)],
    );
  }

  /// The open quotation tasks (and the ones done today, for Sent today) with their leads, requirement lines
  /// and quotes, for the Quotes queue.
  Future<List<QuoteTaskRow>> quoteQueue() async {
    final rows = await _db
        .from('tasks')
        .select('*, leads(*)')
        .eq('kind', 'quote')
        .inFilter('status', ['open', 'done'])
        .order('due_at', ascending: true)
        .limit(200);
    final tasks = <Map<String, dynamic>>[];
    final ids = <String>{};
    for (final r in rows) {
      final lead = r['leads'];
      if (lead is! Map) continue;
      tasks.add(r);
      ids.add(r['lead_id'] as String);
    }
    if (ids.isEmpty) return const [];
    final parts = await Future.wait<List<Map<String, dynamic>>>([
      _db.from('requirement_lines').select().inFilter('lead_id', ids.toList()).order('made_at', ascending: true),
      _db.from('quotes').select().inFilter('lead_id', ids.toList()).order('version', ascending: false),
      _db.from('surveys').select('id, lead_id, booking_id, done_by, done_at, result, keen, notes, roof_design_wanted, photos').inFilter('lead_id', ids.toList()).order('done_at', ascending: false),
    ]);
    final lines = [for (final m in parts[0]) RequirementLine.fromMap(m)];
    final quotes = [for (final m in parts[1]) QuoteRow.fromMap(m)];
    final surveys = [for (final m in parts[2]) Survey.fromMap(m)];
    return [
      for (final t in tasks)
        QuoteTaskRow(
          task: LeadTask.fromMap(t),
          lead: LeadRow.fromMap(Map<String, dynamic>.from(t['leads'] as Map)),
          lines: [for (final l in lines) if (l.raw['lead_id'] == t['lead_id']) l],
          quotes: [for (final q in quotes) if (q.leadId == t['lead_id']) q],
          survey: firstOr(surveys, (s) => s.raw['lead_id'] == t['lead_id']),
        ),
    ];
  }

  /// The job a won lead became, with its steps, payment plan, loan track, people and stage history (each
  /// as far as row security lets the person see), for the won page.
  Future<WonJob?> wonJob(String leadId) async {
    final Map<String, dynamic>? row;
    try {
      row = await _db.from('job_list').select().eq('lead_id', leadId).order('booked_at', ascending: false).limit(1).maybeSingle();
    } on PostgrestException catch (e) {
      if (e.code == '22P02') return null;
      rethrow;
    }
    if (row == null) return null;
    final job = WonJob.fromMap(row);
    Future<List<Map<String, dynamic>>> quiet(Future<List<Map<String, dynamic>>> f) async {
      try {
        return await f;
      } catch (_) {
        return const [];
      }
    }

    final r = await Future.wait<List<Map<String, dynamic>>>([
      quiet(_db.from('job_steps').select().eq('job_id', job.id).order('position', ascending: true)),
      quiet(_db.from('payment_steps').select().eq('job_id', job.id).order('position', ascending: true)),
      quiet(_db.from('loans').select().eq('job_id', job.id)),
      quiet(_db.from('job_people').select().eq('job_id', job.id)),
      quiet(_db.from('job_stage_history').select().eq('job_id', job.id).order('entered_at', ascending: true)),
      quiet(_db.from('surveys').select('photos').eq('lead_id', leadId).order('done_at', ascending: false).limit(1)),
      quiet(_db.from('leads').select('loan_bank').eq('id', leadId)),
    ]);
    final photos = r[5].isEmpty ? null : Survey.fromMap({'id': 'x', ...r[5].first}).houseFront;
    return job.withRows(
      steps: [for (final m in r[0]) JobStepRow.fromMap(m)],
      payments: [for (final m in r[1]) PaymentStepRow.fromMap(m)],
      loan: r[2].isEmpty ? null : LoanRow.fromMap(r[2].first),
      people: [for (final m in r[3]) JobPersonRow.fromMap(m)],
      history: [for (final m in r[4]) StageVisitRow.fromMap(m)],
      housePhoto: photos,
      loanBank: r[6].isEmpty ? null : readText(r[6].first['loan_bank']),
    );
  }

  /// Everyone in the team with their role keys and rights, for names and pickers.
  Future<StaffDirectory> staff() async {
    final rows = await _db.from('staff').select('id, name, active, staff_roles(roles(key, name, rights))').order('name');
    return StaffDirectory([for (final r in rows) StaffMember.fromMap(r)]);
  }

  Future<CrmSettings> settings() async {
    final row = await _db.from('settings').select('value').eq('key', 'crm').maybeSingle();
    final value = row?['value'];
    return value is Map<String, dynamic> ? CrmSettings.fromMap(value) : const CrmSettings();
  }

  /// The visits on one day that take a slot, with the lead's name and area, for the booking sheet.
  Future<List<VisitBooking>> visitsOn(DateTime day) async {
    final rows = await _db
        .from('survey_bookings')
        .select('*, leads(name, area, dots, pay_way, wants)')
        .eq('day', OfficeTime.dayKey(day))
        .inFilter('status', ['pencilled', 'confirmed', 'met', 'done'])
        .order('visit_at', ascending: true);
    return [for (final r in rows) VisitBooking.fromMap(r)];
  }

  /// One visit with its lead, for the visit pages opened from My Day.
  Future<VisitBooking?> visit(String bookingId) async {
    final Map<String, dynamic>? row;
    try {
      row = await _db.from('survey_bookings').select('*, leads(name, area, dots, pay_way, wants)').eq('id', bookingId).maybeSingle();
    } on PostgrestException catch (e) {
      if (e.code == '22P02') return null;
      rethrow;
    }
    return row == null ? null : VisitBooking.fromMap(row);
  }

  /// How many open leads each person has, for the Give to an executive page.
  Future<Map<String, int>> openLeadsByOwner() async {
    final rows = await _db.from('leads').select('owner_id').eq('status', 'open');
    final out = <String, int>{};
    for (final r in rows) {
      final id = r['owner_id'];
      if (id is String) out[id] = (out[id] ?? 0) + 1;
    }
    return out;
  }

  // ------------------------------------------------------------------ actions (public functions)

  Future<Map<String, dynamic>> _call(String fn, Map<String, dynamic> params, {Set<String> keepNull = const {}}) async {
    final clean = <String, dynamic>{
      for (final e in params.entries)
        if (e.value != null || keepNull.contains(e.key)) e.key: e.value,
    };
    final res = await _db.rpc(fn, params: clean);
    return res is Map ? Map<String, dynamic>.from(res) : <String, dynamic>{};
  }

  Future<LeadRow> create({
    required String name,
    required String phone,
    String? area,
    required String source,
    Map<String, dynamic> details = const {},
    String? owner,
  }) async {
    final row = await _call('lead_create', {
      'p_name': name,
      'p_phone': phone,
      'p_area': area,
      'p_source': source,
      'p_details': details,
      'p_owner': owner,
    });
    return LeadRow.fromMap(row);
  }

  Future<void> update(String lead, Map<String, dynamic> details) =>
      _call('lead_update', {'p_lead': lead, 'p_details': details});

  Future<void> assign(String lead, String to, {String? firstTask, String? note}) =>
      _call('lead_assign', {'p_lead': lead, 'p_to': to, 'p_first_task': firstTask, 'p_note': note}, keepNull: {'p_first_task'});

  /// The outcome sheet after a call. For "call again" pass nextAt; any other next step is done first.
  Future<void> logCall(String lead, String result, {String? note, List<String> tags = const [], DateTime? nextAt, String? task}) =>
      _call('lead_log_call', {
        'p_lead': lead,
        'p_result': result,
        'p_note': note,
        'p_tags': tags,
        'p_next_at': nextAt?.toUtc().toIso8601String(),
        'p_task': task,
      });

  Future<void> addNote(String lead, String note, {List<String> tags = const [], DateTime? nextAt}) => _call('lead_add_note', {
        'p_lead': lead,
        'p_note': note,
        'p_tags': tags,
        'p_next_at': nextAt?.toUtc().toIso8601String(),
      });

  Future<void> askHelp(String lead, String message, {List<String> asks = const [], String? to}) =>
      _call('help_ask', {'p_lead': lead, 'p_message': message, 'p_asks': asks, 'p_to': to});

  Future<void> markLost(String lead, String reason, {String? note, String? competitor, num? competitorPrice, bool notAFit = false}) =>
      _call('lead_mark_lost', {
        'p_lead': lead,
        'p_reason': reason,
        'p_note': note,
        'p_competitor': competitor,
        'p_competitor_price': competitorPrice,
        'p_not_a_fit': notAFit,
      });

  Future<void> markLater(String lead, DateTime until, {String? reason}) =>
      _call('lead_mark_later', {'p_lead': lead, 'p_until': OfficeTime.dayKey(until), 'p_reason': reason});

  Future<JobLink> markWon(
    String lead, {
    required num price,
    required String payWay,
    num? token,
    String? tokenMode,
    String? receipt,
    num? bankAmount,
    String? quote,
    String segment = 'residential',
    String variant = 'standard',
  }) async {
    final row = await _call('lead_mark_won', {
      'p_lead': lead,
      'p_price': price,
      'p_pay_way': payWay,
      'p_token': token,
      'p_token_mode': tokenMode,
      'p_receipt_path': receipt,
      'p_bank_amount': bankAmount,
      'p_quote': quote,
      'p_segment': segment,
      'p_variant': variant,
    });
    return JobLink.fromMap(row);
  }

  /// Books the visit; a time is "HH:mm" when the customer gave one.
  Future<VisitBooking> bookVisit(String lead, DateTime day, String slot, {String? time, String? executive, bool confirm = true}) async {
    final row = await _call('survey_book', {
      'p_lead': lead,
      'p_day': OfficeTime.dayKey(day),
      'p_slot': slot,
      'p_time': time,
      'p_executive': executive,
      'p_confirm': confirm,
    });
    return VisitBooking.fromMap(row);
  }

  /// Moves a visit. The executive is passed again to keep him; null leaves the visit without one.
  Future<VisitBooking> moveVisit(String booking, DateTime day, String slot, {String? time, String? executive, String? reason}) async {
    final row = await _call(
      'survey_move',
      {
        'p_booking': booking,
        'p_day': OfficeTime.dayKey(day),
        'p_slot': slot,
        'p_time': time,
        'p_executive': executive,
        'p_reason': reason,
      },
      keepNull: {'p_time', 'p_executive'},
    );
    return VisitBooking.fromMap(row);
  }

  Future<void> confirmVisit(String booking) => _call('survey_confirm', {'p_booking': booking});

  Future<void> cancelVisit(String booking, String reason) => _call('survey_cancel', {'p_booking': booking, 'p_reason': reason});

  /// At the visit: Met, or Couldn't meet with the reason and a next step (visit_log).
  Future<VisitBooking> logVisit(String booking, String result, {String? note, List<String> tags = const [], DateTime? nextAt, double? lat, double? lng}) async {
    final row = await _call('visit_log', {
      'p_booking': booking,
      'p_result': result,
      'p_note': note,
      'p_tags': tags,
      'p_next_at': nextAt?.toUtc().toIso8601String(),
      'p_lat': lat,
      'p_lng': lng,
    });
    return VisitBooking.fromMap(row);
  }

  /// The survey with "How did it go?" (survey_record): the data keys are the surveys columns; the quote task
  /// goes to me, the office queue, or nobody.
  Future<Survey> recordSurvey(String booking, Map<String, dynamic> data, {String quoteBy = 'me', DateTime? nextAt}) async {
    final row = await _call('survey_record', {
      'p_booking': booking,
      'p_data': data,
      'p_quote_by': quoteBy,
      'p_next_at': nextAt?.toUtc().toIso8601String(),
    });
    return Survey.fromMap(row);
  }

  /// A quote that went by WhatsApp or by hand (quote_mark_sent).
  Future<void> markQuoteSent(String quote, {String? quoteNo, String how = 'by_hand'}) =>
      _call('quote_mark_sent', {'p_quote': quote, 'p_quote_no': quoteNo, 'p_how': how});

  /// Records a quote made outside Quote Maker (quote_add): sent, with its number, or not sent yet.
  Future<QuoteRow> addQuote(String lead, Map<String, dynamic> data, {String? line}) async {
    final row = await _call('quote_add', {'p_lead': lead, 'p_data': data, 'p_line': line});
    return QuoteRow.fromMap(row);
  }

  /// Takes a quote task from the office queue (task_take).
  Future<void> takeTask(String task) => _call('task_take', {'p_task': task});

  Future<SiteCheck> askSiteCheck(String lead, DateTime at, List<String> what, {String? note, String? installer, String? booking}) async {
    final row = await _call('site_check_ask', {
      'p_lead': lead,
      'p_check_at': at.toUtc().toIso8601String(),
      'p_what': what,
      'p_note': note,
      'p_photos': const <String>[],
      'p_installer': installer,
      'p_booking': booking,
    });
    return SiteCheck.fromMap(row);
  }

  Future<void> moveSiteCheck(String check, DateTime at, {String? reason}) =>
      _call('site_check_move', {'p_check': check, 'p_check_at': at.toUtc().toIso8601String(), 'p_reason': reason});

  /// A new line (line null) or a change. Data keys are the line's columns, plus name to name it by hand;
  /// a JSON null clears a field.
  Future<RequirementLine> saveRequirement(String lead, Map<String, dynamic> data, {String? line, String how = 'office'}) async {
    final row = await _call('requirement_save', {'p_lead': lead, 'p_line': line, 'p_data': data, 'p_how': how});
    return RequirementLine.fromMap(row);
  }

  /// A quote task: for a person, or for the office queue; due today by 7 pm when no time is given.
  Future<void> addQuoteTask(String lead, {String? owner, bool queue = false, DateTime? dueAt}) => _call('task_add', {
        'p_kind': 'quote',
        'p_title': 'Make the quote',
        'p_due_at': dueAt?.toUtc().toIso8601String(),
        'p_lead': lead,
        'p_owner': owner,
        'p_queue': queue,
      });

  Future<void> taskDone(String task, String outcome) => _call('task_done', {'p_task': task, 'p_outcome': outcome});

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
    'not_found': 'That is no longer there. Refresh and try again.',
    'invalid_value': 'One of the choices is not on the list. Check the form and try again.',
    'phone_invalid': 'Enter a 10-digit mobile number.',
    'duplicate_phone': 'This number already has an open or Later lead.',
    'lead_closed': 'This lead is closed: Lost, Not a fit or Won.',
    'next_step_required': 'Pick what happens next. Every call ends with a next step, or with Later, Lost or Won.',
    'next_step_in_past': 'That next step time has passed. Pick a later time.',
    'note_required': 'Write a few words or pick a tag.',
    'reason_required': 'Give the reason.',
    'help_already_open': 'Someone is already helping on this lead. That request has to close first.',
    'help_not_open': 'That help request is already closed.',
    'date_in_past': 'That day or time has passed. Pick a later one.',
    'date_required': 'Pick a date after today.',
    'visit_already_booked': 'This lead already has a visit. Move that one instead.',
    'visit_not_open': 'This visit is done, called off or already met.',
    'result_required': 'The survey needs its result.',
    'not_installer': 'That person is not in the installation team.',
    'what_required': 'Say what to check, or write it in the note.',
    'check_not_open': 'That technical check is done or cancelled.',
    'changes_required': 'Say what has to change.',
    'discount_over_limit': 'That discount is above your limit. Shravan agrees bigger ones on a call.',
    'quote_not_open': 'That quote was already sent.',
    'lead_or_job_required': 'A task belongs to a lead or a job.',
    'title_required': 'A task needs a title.',
    'due_required': 'Pick when it is due.',
    'task_not_open': 'That task is already done or cancelled.',
    'outcome_required': 'Write how it ended.',
    'use_its_action': 'This task closes through its own action, not by hand.',
    'not_in_queue': 'That quote task is not waiting in the office queue.',
    'job_not_active': 'That job is cancelled.',
    'receipt_required': 'A token needs how it was paid and the receipt.',
    'token_required': 'Own funds need a token.',
    'price_required': 'Enter the price, more than 0.',
    'bank_amount_required': 'A loan job needs the bank amount, up to the price.',
  };

  /// The database answers with short codes (SCHEMA.md, Error codes); these are the words people see.
  static String explain(Object error) {
    if (error is PostgrestException) {
      final exact = _words[error.message.trim()];
      if (exact != null) return exact;
      for (final e in _words.entries) {
        if (error.message.contains(e.key)) return e.value;
      }
      if (error.code == '23514' || error.code == '22P02' || error.code == '23502') {
        return 'One of the values is not allowed. Check the form and try again.';
      }
      if (error.code == '42501') return 'Your role does not allow this.';
      return 'That did not go through. Try again.';
    }
    final text = error.toString();
    if (text.contains('not_staff')) return 'This login is not linked to anyone in the team yet. Ask Shravan.';
    for (final e in _words.entries) {
      if (text.contains(e.key)) return e.value;
    }
    return 'That did not go through. Check the network and try again.';
  }
}

final leadsRepositoryProvider = Provider<LeadsRepository>((ref) => LeadsRepository(Supabase.instance.client));

/// Everyone in the team, reloaded when someone else logs in.
final leadStaffProvider = FutureProvider<StaffDirectory>((ref) async {
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).staff();
});

final crmSettingsProvider = FutureProvider<CrmSettings>((ref) async {
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).settings();
});

/// The leads with one status: open, later, lost, not_a_fit or won.
final leadListProvider = FutureProvider.autoDispose.family<List<LeadRow>, String>((ref, status) async {
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).list(status);
});

/// One lead with everything on it; null when it is not there or not the person's to see.
final leadPageProvider = FutureProvider.autoDispose.family<LeadPage?, String>((ref, id) async {
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).page(id);
});

/// The visits of one office day (the key is yyyy-MM-dd), for the Visits board and the booking page.
final visitsOnProvider = FutureProvider.autoDispose.family<List<VisitBooking>, String>((ref, dayKey) async {
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).visitsOn(DateTime.parse(dayKey));
});

/// One visit with its lead, for a visit page opened on its own.
final visitProvider = FutureProvider.autoDispose.family<VisitBooking?, String>((ref, id) async {
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).visit(id);
});

/// Every open quotation task with its lead, lines and quotes.
final quoteQueueProvider = FutureProvider.autoDispose<List<QuoteTaskRow>>((ref) async {
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).quoteQueue();
});

/// The job a won lead became, for the won page; null when there is none the person may see.
final wonJobProvider = FutureProvider.autoDispose.family<WonJob?, String>((ref, leadId) async {
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).wonJob(leadId);
});
