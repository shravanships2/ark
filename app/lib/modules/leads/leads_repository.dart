import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../../core/data/photos.dart';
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
      // The job line, the survey and the documents are extras: the page still opens when one cannot be
      // read (the documents of a lead need Build 15's lead_id, and only some people see them).
      _rows(() async => await _db.rpc('lead_jobs', params: {'p_lead': id})),
      _rows(() async => await _db.from('surveys').select().eq('lead_id', id).order('done_at', ascending: false)),
      _rows(() async => await _db.from('documents').select().eq('lead_id', id).order('received_at', ascending: false)),
      // Build 20 (section 25): the feedback calls after the visits; an older database has no such table
      _rows(() async => await _db.from('visit_feedback').select().eq('lead_id', id).order('made_at', ascending: false)),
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
      jobs: [for (final m in r[8]) if (m['job_id'] is String || m['id'] is String) JobLink.fromLeadJobs(m)],
      surveys: [for (final m in r[9]) if (m['id'] is String) SurveyFacts.fromMap(m)],
      documents: [for (final m in r[10]) if (m['id'] is String) LeadDocument.fromMap(m)],
      feedback: [for (final m in r[11]) if (m['id'] is String) VisitFeedback.fromMap(m)],
    );
  }

  /// What a customer may know of the job a won lead became (lead_job_status): none when it cannot be read.
  Future<List<LeadJobStatus>> jobStatus(String lead) async {
    final rows = await _rows(() async => await _db.rpc('lead_job_status', params: {'p_lead': lead}));
    return [for (final m in rows) if (m['job_id'] is String) LeadJobStatus.fromMap(m)];
  }

  /// Rows from a read that may fail without failing the page: none when it does.
  static Future<List<Map<String, dynamic>>> _rows(Future<Object?> Function() read) async {
    try {
      final res = await read();
      if (res is! List) return const [];
      return [for (final x in res) if (x is Map) Map<String, dynamic>.from(x)];
    } catch (_) {
      return const [];
    }
  }

  /// One call from the call log (`/leads/<id>?call=<id>`); null when it is not there or not this person's.
  Future<CallRecord?> callRecord(String id) async {
    try {
      final row = await _db.from('call_records').select().eq('id', id).maybeSingle();
      return row == null ? null : CallRecord.fromMap(row);
    } on PostgrestException catch (e) {
      if (e.code == '22P02') return null;
      rethrow;
    }
  }

  /// A signed link to a photo in the lead-files bucket (the bill, the booking receipt), valid for a day.
  Future<String?> photoLink(String path) async {
    final signed = await _db.storage.from('lead-files').createSignedUrl(path, 60 * 60 * 24);
    return signed.isEmpty ? null : signed;
  }

  /// Signed links for several files of lead-files at once (the survey photos); those that fail are left out.
  Future<Map<String, String>> fileLinks(List<String> paths) => signedPhotoUrls('lead-files', paths);

  /// Puts a file in the lead's folder of lead-files (a quote's PDF or photo, a document's photo).
  Future<String> uploadLeadFile(String path, Uint8List bytes, {required String contentType}) async {
    await _db.storage.from('lead-files').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: contentType, upsert: false));
    return path;
  }

  /// A file of lead-files, to share it.
  Future<Uint8List> downloadLeadFile(String path) => _db.storage.from('lead-files').download(path);

  /// Everyone in the team with their role keys and rights, for names and pickers.
  Future<StaffDirectory> staff() async {
    final rows = await _db.from('staff').select('id, name, active, staff_roles(roles(key, name, rights))').order('name');
    return StaffDirectory([for (final r in rows) StaffMember.fromMap(r)]);
  }

  /// The CRM settings with the saved WhatsApp messages, the company's name, the payment plan and the
  /// office pin.
  Future<CrmSettings> settings() async {
    final rows = await _db.from('settings').select('key, value').inFilter('key', ['crm', 'company', 'operations', 'attendance']);
    return CrmSettings.fromSettings({
      for (final r in rows)
        if (r['key'] is String && r['value'] is Map) r['key'] as String: Map<String, dynamic>.from(r['value'] as Map),
    });
  }

  /// The visits on one day that take a slot, with the lead's name and area, for the booking sheet.
  Future<List<VisitBooking>> visitsOn(DateTime day) async {
    final rows = await _db
        .from('survey_bookings')
        .select('*, leads(name, area)')
        .eq('day', OfficeTime.dayKey(day))
        .inFilter('status', ['pencilled', 'confirmed', 'met', 'done'])
        .order('visit_at', ascending: true);
    return [for (final r in rows) VisitBooking.fromMap(r)];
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

  /// Moves a visit and says who asked for it (visit_move): `customer` or `us`, counted apart on the visit.
  Future<VisitBooking> visitMove(String booking, DateTime day, String slot, {String? time, String? executive, String? reason, String by = 'customer'}) async {
    final row = await _call(
      'visit_move',
      {
        'p_booking': booking,
        'p_day': OfficeTime.dayKey(day),
        'p_slot': slot,
        'p_time': time,
        'p_executive': executive,
        'p_reason': reason,
        'p_by': by,
      },
      keepNull: {'p_time', 'p_executive'},
    );
    return VisitBooking.fromMap(row);
  }

  /// The person's visit on the way or in its meeting, with the lead's name and pin: the visit bar's.
  Future<VisitBooking?> myOpenVisit(String me) async {
    final rows = await _db
        .from('survey_bookings')
        .select('*, leads(name, area, lat, lng)')
        .eq('executive_id', me)
        .not('left_at', 'is', null)
        .isFilter('meeting_ended_at', null)
        .inFilter('status', ['pencilled', 'confirmed'])
        .order('left_at', ascending: false)
        .limit(1);
    return rows.isEmpty ? null : VisitBooking.fromMap(rows.first);
  }

  /// The visits behind a day's visit rows, with the lead's name, area and pin (My Day, one row per visit).
  Future<List<VisitBooking>> visitsByIds(Iterable<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await _db.from('survey_bookings').select('*, leads(name, area, lat, lng)').inFilter('id', ids.toSet().toList());
    return [for (final r in rows) VisitBooking.fromMap(r)];
  }

  /// End the meeting (meeting_end): the musts, how ready, what comes next. Returns {survey, quote, request, task}.
  Future<Map<String, dynamic>> meetingEnd(String booking, Map<String, dynamic> data) async {
    final answer = await _db.rpc('meeting_end', params: {'p_booking': booking, 'p_data': data});
    return answer is Map ? Map<String, dynamic>.from(answer) : const {};
  }

  /// The quote desk (Build 16): open requests and those done today, the lead's name and size with each.
  Future<List<QuoteRequest>> quoteRequests() async {
    final since = DateTime.now().toUtc().subtract(const Duration(days: 1)).toIso8601String();
    final rows = await _db
        .from('quote_requests')
        .select('*, leads(name, area, size_wanted_kw, system_type, pay_way)')
        .or('state.in.(asked,making,ready),updated_at.gte.$since')
        .order('due_at', ascending: true);
    return [for (final r in rows) QuoteRequest.fromMap(r)];
  }

  Future<void> quoteRequestAdd(String lead, {String? note, num? budget, bool urgent = false, String sendBy = 'asker'}) => _call('quote_request_add', {
        'p_lead': lead,
        'p_data': {if (note != null && note.trim().isNotEmpty) 'note': note.trim(), if (budget != null) 'budget': budget, 'urgent': urgent, 'send_by': sendBy},
      });

  Future<void> quoteRequestAssign(String request, String to, {DateTime? due, String? note}) =>
      _call('quote_request_assign', {'p_request': request, 'p_to': to, 'p_due': due?.toUtc().toIso8601String(), 'p_note': note});

  Future<void> quoteRequestStart(String request) => _call('quote_request_start', {'p_request': request});

  Future<void> quoteRequestCancel(String request, String reason) => _call('quote_request_cancel', {'p_request': request, 'p_reason': reason});

  /// Build 16 (F3): the site's location from what the customer sent (lead_set_location).
  Future<void> leadSetLocation(String lead, double lat, double lng, {String source = 'pasted', String? text, bool replace = false}) =>
      _call('lead_set_location', {'p_lead': lead, 'p_lat': lat, 'p_lng': lng, 'p_source': source, 'p_text': text, 'p_replace': replace});

  /// Build 16 (G1): Call on the tablet makes her own phone dial (dial_on_phone); false without a phone.
  Future<bool> dialOnPhone(String lead, String phone) async {
    final res = await _db.rpc('dial_on_phone', params: {'p_lead': lead, 'p_phone': phone.replaceAll(RegExp(r'[^0-9+]'), '')});
    return res == true;
  }

  /// The wrong pin moved to where the executive reached (visit_move_pin).
  Future<void> visitMovePin(String booking) => _call('visit_move_pin', {'p_booking': booking});

  /// A short map link opened on the server (maps-link): the pin behind it, or null.
  Future<({double lat, double lng})?> pinOfShortLink(String url) async {
    final res = await _db.functions.invoke('maps-link', body: {'url': url});
    final data = res.data;
    if (data is! Map || data['lat'] is! num || data['lng'] is! num) return null;
    return (lat: (data['lat'] as num).toDouble(), lng: (data['lng'] as num).toDouble());
  }

  /// Build 16 (Step 2 D): the technical surveys of one day, with the lead's name and area (the Visits page).
  Future<List<Map<String, dynamic>>> surveysOn(DateTime day) async {
    final from = OfficeTime.moment(day).toUtc();
    final rows = await _db
        .from('site_checks')
        .select('*, leads(name, area)')
        .gte('check_at', from.toIso8601String())
        .lt('check_at', from.add(const Duration(days: 1)).toIso8601String())
        .neq('status', 'cancelled')
        .order('check_at');
    return [for (final r in rows) Map<String, dynamic>.from(r)];
  }

  /// The visits of the last 7 days the CEO checks: Not verified, without photos, or the pin moved over 1 km.
  Future<List<({VisitBooking visit, String why})>> visitsToCheck() async {
    final since = DateTime.now().toUtc().subtract(const Duration(days: 7)).toIso8601String();
    final rows = await _db
        .from('survey_bookings')
        .select('*, leads(name, area, lat, lng), surveys(no_photos_reason)')
        .gte('meeting_started_at', since)
        .order('meeting_started_at', ascending: false)
        .limit(200);
    final out = <({VisitBooking visit, String why})>[];
    for (final r in rows) {
      final b = VisitBooking.fromMap(r);
      final surveys = r['surveys'];
      final noPhotos = surveys is List && surveys.any((x) => x is Map && x['no_photos_reason'] != null);
      final moved = readInt(r['pin_moved_m']);
      final why = [
        if (b.verified == false) 'Not verified',
        if (noPhotos) 'No photos, the customer did not allow',
        if (moved != null && moved > 1000) 'Pin moved ${(moved / 1000).toStringAsFixed(1)} km at the visit',
      ];
      if (why.isNotEmpty) out.add((visit: b, why: why.join(' · ')));
    }
    return out;
  }

  Future<void> confirmVisit(String booking) => _call('survey_confirm', {'p_booking': booking});

  Future<void> cancelVisit(String booking, String reason) => _call('survey_cancel', {'p_booking': booking, 'p_reason': reason});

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

  // ------------------------------------------------------------------ Build 14: one log, the next action

  /// The one way to record what happened (docs/build-14.md, lead_log): a call (verified with [call]), a
  /// WhatsApp call or chat, a site or office visit, or a note, with the next action in [next] (or a close).
  /// [task] is the task it answers; it closes with the outcome.
  Future<TimelineLine> log(
    String lead, {
    required String kind,
    String? result,
    String? note,
    List<String> tags = const [],
    Map<String, dynamic> details = const {},
    Map<String, dynamic>? next,
    String? task,
    String? call,
  }) async {
    final row = await _call('lead_log', {
      'p_lead': lead,
      'p_kind': kind,
      'p_result': result,
      'p_note': note,
      'p_tags': tags,
      'p_details': details,
      'p_next': next,
      'p_task': task,
      'p_call': call,
    });
    return TimelineLine.fromMap(row);
  }

  /// Build 16 (D2): the first call form. With no [end] it saves the answers as she types; with [end] (kind,
  /// note, tags, said, next, task, call, as [log] takes them) it ends the Connected call. The answers keys
  /// are lead_list's (`monthly_bill`, `size_wanted_kw`, `system_type`, `phase`, `structure`, `own_house`,
  /// `pay_way`, `registry`, `bill_same_name`, `applicant_over_age`, `itr`, `decides_when`, `decider`).
  Future<FirstCallSaved> firstCall(String lead, Map<String, dynamic> answers, {Map<String, dynamic>? end}) async {
    final res = await _db.rpc('lead_first_call', params: {'p_lead': lead, 'p_answers': answers, if (end != null) 'p_end': end});
    return FirstCallSaved.fromMap(res is Map ? Map<String, dynamic>.from(res) : const {});
  }

  /// Build 16 (F1): the visit's steps (visit_confirm, visit_leave, visit_reach, visit_start_without_code,
  /// visit_wait, visit_end, visit_late, visit_hand_over). The place is read only at Start the trip and I have
  /// reached.
  Future<void> visitConfirm(String visit, String result, {DateTime? day, String? slot, String? time, String? reason}) => _call('visit_confirm', {
        'p_booking': visit,
        'p_result': result,
        'p_day': day == null ? null : OfficeTime.dayKey(day),
        'p_slot': slot,
        'p_time': time,
        'p_reason': reason,
      });
  Future<void> visitLeave(String visit, {double? lat, double? lng}) => _call('visit_leave', {'p_booking': visit, 'p_lat': lat, 'p_lng': lng});
  Future<void> visitReach(String visit, {double? lat, double? lng}) => _call('visit_reach', {'p_booking': visit, 'p_lat': lat, 'p_lng': lng});
  Future<void> visitStartWithoutCode(String visit, String reason, String photo) =>
      _call('visit_start_without_code', {'p_booking': visit, 'p_reason': reason, 'p_photo': photo});
  Future<void> visitWait(String visit) => _call('visit_wait', {'p_booking': visit});
  Future<void> visitEnd(String visit, String result, {String? note}) => _call('visit_end', {'p_booking': visit, 'p_result': result, 'p_note': note});
  Future<void> visitLate(String visit, int minutes) => _call('visit_late', {'p_booking': visit, 'p_minutes': minutes});
  Future<void> visitHandOver(String visit, String to, String reason) => _call('visit_hand_over', {'p_booking': visit, 'p_to': to, 'p_reason': reason});

  /// Build 16 (D3): closes the lead with a reason from Settings; the reason decides Lost, Nurture or
  /// Disqualified. [facts] are only those the reason asks (`budget`, `installer`, `price`, `why_bought`,
  /// `until`, `bank`, `paper`, `which`, `what`, `words`, and `closes` for Other).
  Future<void> close(String lead, String reason, {Map<String, dynamic> facts = const {}, String? note}) =>
      _call('lead_close', {'p_lead': lead, 'p_reason': reason, 'p_facts': facts, 'p_note': note});

  /// The installers named before, most named first (close_installers).
  Future<List<String>> installers() async {
    final res = await _db.rpc('close_installers');
    return res is List ? [for (final x in res) if (x != null) x.toString()] : const [];
  }

  /// What the follow-up plan proposes after this outcome (or now, without a result). [said] is the quick
  /// pick after a connected call (note 24): `wants_visit` `thinking` `call_later` `not_interested`.
  Future<NextProposal> nextProposal(String lead, {String? result, String? task, String? said}) async {
    final row = await _call('lead_next_proposal', {'p_lead': lead, 'p_result': result, 'p_task': task, 'p_said': said});
    return NextProposal.fromMap(row);
  }

  /// Moves a follow-up to another time (with the reason), or to another person with leads.assign. [kind]
  /// (Build 18): `customer` `mine` `waiting` `give`; without it the reason picks the kind.
  Future<LeadTask> moveTask(String task, DateTime at, String reason, {String? owner, String? kind}) async {
    final row = await _call('task_move', {
      'p_task': task,
      'p_at': at.toUtc().toIso8601String(),
      'p_reason': reason,
      'p_owner': owner,
      if (kind != null) 'p_kind': kind,
    });
    return LeadTask.fromMap(row);
  }

  /// Build 20 (section 25): the result of the feedback call after a visit (visit_feedback_record). [result]
  /// went_well, concern (with [concern] and an optional [note]), did_not_happen, no_answer; [callId] the call from
  /// the call log, logged with it.
  Future<void> feedbackRecord(String feedback, String result, {String? concern, String? note, String? callId}) =>
      _call('visit_feedback_record', {'p_feedback': feedback, 'p_result': result, 'p_concern': concern, 'p_note': note, 'p_call': callId});

  /// The CEO decides a visit the customer says did not happen (visit_dispute_decide).
  Future<void> disputeDecide(String feedback, {required bool happened, String? note}) =>
      _call('visit_dispute_decide', {'p_feedback': feedback, 'p_happened': happened, 'p_note': note});

  /// Ask for a cover call (cover_ask): the office calls once, by [until], with why; the lead stays his.
  Future<void> coverAsk(String task, String why, DateTime until) =>
      _call('cover_ask', {'p_task': task, 'p_why': why, 'p_until': until.toUtc().toIso8601String()});

  /// Give up the lead (lead_give_up): with the office caller, to give to another executive; the CEO is told.
  Future<void> giveUp(String lead, String reason, {String? note}) => _call('lead_give_up', {'p_lead': lead, 'p_reason': reason, 'p_note': note});

  /// A reminder to whoever owns the next action (once an hour per person and lead).
  Future<void> remind(String lead, {String? note}) => _call('lead_remind', {'p_lead': lead, 'p_note': note});

  /// The bill photo (a path in lead-files); null takes it off.
  Future<void> setBill(String lead, String? path) => _call('lead_set_bill', {'p_lead': lead, 'p_path': path}, keepNull: {'p_path'});

  /// A Lost, Disqualified or Nurture lead opens again, with no owner, back with the telecaller.
  Future<void> reopen(String lead, String reason) => _call('lead_reopen', {'p_lead': lead, 'p_reason': reason});

  // ------------------------------------------------------------------ Build 15 (docs/build-15.md, 4.3)

  /// Records a quote, not sent yet, for a requirement line (note 32): [option] is the letter when two
  /// choices go together, [replaces] the sent quote it changes (note 31; Arka numbers it R2 and writes what
  /// changed). [data] holds `system_kw` `kit` `price` `discount` `net_cost` `note`.
  Future<QuoteRow> addQuote(String lead, Map<String, dynamic> data, {String? line, String? option, String? replaces}) async {
    final row = await _call('quote_add', {'p_lead': lead, 'p_data': data, 'p_line': line, 'p_option': option, 'p_replaces': replaces});
    return QuoteRow.fromMap(row);
  }

  /// The quote's PDF or photo, uploaded first to `lead-files/<lead id>/quotes/` (note 30).
  Future<QuoteRow> attachQuote(String quote, String path) async {
    final row = await _call('quote_attach', {'p_quote': quote, 'p_path': path});
    return QuoteRow.fromMap(row);
  }

  /// The quote went to the customer: `whatsapp` or `by_hand`. It holds from today, and the follow-ups start.
  Future<QuoteRow> markQuoteSent(String quote, {String how = 'by_hand'}) async {
    final row = await _call('quote_mark_sent', {'p_quote': quote, 'p_how': how});
    return QuoteRow.fromMap(row);
  }

  /// A document the customer offered before booking (note 36), uploaded first into the lead's folder.
  Future<LeadDocument> addLeadDocument(String lead, String kind, String path) async {
    final row = await _call('lead_document_add', {'p_lead': lead, 'p_kind': kind, 'p_path': path});
    return LeadDocument.fromMap(row);
  }

  Future<void> removeLeadDocument(String doc) => _call('lead_document_remove', {'p_doc': doc});

  /// Pass a message: the customer's question or complaint, as a task for whoever has the job's step now.
  Future<void> passMessage(String job, String text) => _call('job_message', {'p_job': job, 'p_text': text});

  /// The survey with "How did it go?" (survey_record): [data] holds the surveys columns, the photos'
  /// paths among them; [quoteBy] is `me`, `office` or `none`.
  Future<void> recordSurvey(String booking, Map<String, dynamic> data, {String quoteBy = 'me'}) =>
      _call('survey_record', {'p_booking': booking, 'p_data': data, 'p_quote_by': quoteBy});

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
    // Build 16 (F1): the visit's steps
    'trip_open': 'You are on the way to another visit. Finish that one first.',
    'not_reached': 'Tap I have reached first.',
    'code_off': 'The customer\'s code is not switched on yet. Start the meeting with a photo at the site.',
    'meeting_not_started': 'Start the meeting first.',
    'meeting_started': 'The meeting has started already.',
    'wait_not_over': 'Wait the full time before you leave. Call and send a WhatsApp meanwhile.',
    // Build 16 (F2 and the quote desk)
    'requirement_required': 'Save the requirement first: the size, the kit and the payment way.',
    'photos_required': 'Take the photos (the house front, the roof from two corners, the meter), or say why the customer did not allow them.',
    'request_open': 'This lead already has an open quote request.',
    'request_not_open': 'This quote request is already made, sent or called off.',
    'not_a_maker': 'That person does not make quotes. Give it to someone who does.',
    'no_quote_desk': 'Nobody holds the quote desk. Give the Quote desk right to someone in People.',
    // Build 16 (F3)
    'outside_india': 'That place is outside India. Check what the customer sent.',
    'pin_confirmed': 'The pin was confirmed at the site. Say yes to replace it.',
    // Build 16 (D3): closing with a reason
    'unknown_reason': 'That reason is no longer in the list. Pick another one.',
    // Build 16 (D2): the first call form
    'unknown_answer': 'The form sent an answer Arka does not know. Update Arka and try again.',
    'answers_required': 'Some answers are still a must: the bill, own house, how they pay and when they decide.',
    // Build 15 (docs/build-15.md, 4.5), first: a longer code must match before a shorter one in it
    'quote_not_found': 'That quote is no longer on this lead. Refresh and try again.',
    'not_a_lead_document': 'That document is not on this lead any more: it has joined the job, or it was taken off.',
    'file_required': 'Add the file first.',
    'issue_open': 'An issue is open on this step. It is done once the issue is resolved.',
    'next_check_required': 'Pick the next check date.',
    'not_a_check_step': 'That step is not a wait to check.',
    'not_an_outside_task': 'That task is not one done at a DISCOM office, a bank or a portal.',
    'trip_not_open': 'That trip is already done.',
    'stage_unknown': 'That stage is not one Arka knows.',
    'not_tracked': 'This person is not tracked, so there is no trail.',
    'not_checked_in': 'Check in first.',
    // Build 14 (docs/build-14.md, section 4.6): a longer code must match before a shorter one in it
    'reminded_recently': 'A reminder already went on this lead in the last hour. It is on their My Day.',
    'call_not_yours': 'That call is on someone else\'s phone. Log it from the phone it was made on.',
    'call_logged': 'That call is already logged. Its outcome is on the activity.',
    'lead_not_closed': 'This lead is open or won. Only a Lost, Disqualified or Nurture lead opens again.',
    'backup_self': 'A person cannot be their own backup.',
    'proof_missing': 'The step needs its proof first.',
    'undo_expired': 'Too late to undo. Reopen the step with a reason instead.',
    'undo_blocked': 'Something else changed on the job since, so it cannot be undone. Reopen the step with a reason.',
    'already_on_job': 'That step is already on the job.',
    'locked_field': 'Arka needs that field: it cannot be removed or made optional.',
    'done_by_ledger': 'Arka marks this payment done by itself once the receipts cover it.',
    'payment_due': 'The payments due before dispatch are not in yet.',
    'already_reversed': 'That receipt is already reversed.',
    'refund_over_credit': 'That refund is more than the credit the customer has.',
    'name_mismatch': 'The name typed does not match. Type the name exactly as it shows.',
    'has_history': 'This person has work on record. Archive them instead.',
    'handover_required': 'Pick who takes over their open leads and tasks.',
    'owner_keeps_rights': 'The owner role keeps this right.',
    'radius_invalid': 'The office radius must be from 50 to 1000 metres.',
    'unknown_setting': 'That setting is not one Arka knows.',
    'use_its_action': 'This closes through its own action: book or move the visit with Visit, close a call with its outcome.',
    'result_required': 'Pick how it went.',
    'not_staff': 'This login, or the person picked, is not an active member of the team.',
    'not_allowed': 'Your role does not allow this on this lead.',
    'not_found': 'That is no longer there. Refresh and try again.',
    'invalid_value': 'One of the choices is not on the list. Check the form and try again.',
    'phone_invalid': 'Enter a 10-digit mobile number.',
    'duplicate_phone': 'This number already has an open or Nurture lead.',
    'lead_closed': 'This lead is closed: Lost, Disqualified or Won. Reopen it first.',
    'next_step_required': 'Pick the next action. Every lead has one, or ends Won, Lost, Disqualified or in Nurture.',
    'next_step_in_past': 'That time has passed. Pick a later time.',
    'note_required': 'Write a few words or pick a tag.',
    'reason_required': 'Give the reason.',
    'feedback_done': 'This feedback is saved already.',
    'concern_required': 'Pick the concern.',
    'decided_already': 'This visit is decided already.',
    'covered_already': 'The office is calling this one already.',
    'covers_full': 'Two cover calls are open already. Wait for one to be done.',
    'help_already_open': 'Someone is already helping on this lead. That request has to close first.',
    'help_not_open': 'That help request is already closed.',
    'date_in_past': 'That day or time has passed. Pick a later one.',
    'date_required': 'Pick a date after today.',
    'visit_already_booked': 'This lead already has a visit. Move that one instead.',
    'visit_not_open': 'This visit is done, called off or already met.',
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
    'not_in_queue': 'That quote task is not waiting in the office queue.',
    'job_not_active': 'That job is cancelled.',
    'receipt_required': 'A booking amount needs how it was paid and the receipt photo.',
    'token_required': 'Own funds need a booking amount.',
    'price_required': 'Enter the price, more than 0.',
    'bank_amount_required': 'A loan job needs the bank amount, up to the price.',
    // Build 18 (solution, section 21): follow-ups that cannot be gamed
    'talk_first': 'Only the customer can set a later day or say not now. Log the talk with them first: a Connected call, a visit or their WhatsApp.',
    'nurture_instead': 'That is more than 30 days away. Put the lead in Nurture until then instead.',
    'moved_already': '"My day is full" moves a follow-up once. It stays late from its first day: call, or hand it back.',
    'too_far': 'That is too far: "my day is full" goes to the next working day, and Collect the booking to the next 3 days.',
    'try_instead': 'Not reachable is a try, not a move. Call from Arka on the phone so the call log counts it; the plan sets the next try.',
    'nothing_to_wait_on': 'There is no open quote or technical check on this lead to wait on.',
    'too_far_back': 'A line logged later can go back 24 hours at most.',
    'check_done': 'That spot check is already recorded.',
    // Build 19 (solution, sections 23 and 24): Arka plans, people report
    'too_short': 'That call was too short to be a talk. Log it as No answer or Busy; the plan sets the next try.',
    'plan_decides': 'Arka plans the next step from what the customer said. Use Can\'t today for another day, or hand the lead back.',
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

/// Everyone in the team, reloaded when someone else logs in or the team changes.
final leadStaffProvider = FutureProvider<StaffDirectory>((ref) async {
  watchLive(ref, {'staff', 'staff_roles'});
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).staff();
});

/// Build 16 (D3): the installers named before, the close sheet's picks (read when the sheet opens).
final closeInstallersProvider = FutureProvider.autoDispose<List<String>>((ref) => ref.watch(leadsRepositoryProvider).installers());

final crmSettingsProvider = FutureProvider<CrmSettings>((ref) async {
  watchLive(ref, {'settings'});
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).settings();
});

/// The leads with one status: open, later, lost, not_a_fit or won.
final leadListProvider = FutureProvider.autoDispose.family<List<LeadRow>, String>((ref, status) async {
  watchLive(ref, {'leads', 'tasks', 'survey_bookings', 'quotes'});
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).list(status);
});

/// The tables the lead page shows (docs/build-14.md, 5.1), with the lead's documents (Build 15).
const leadPageTables = {'leads', 'tasks', 'timeline', 'survey_bookings', 'site_checks', 'quotes', 'help_requests', 'call_records', 'documents', 'requirement_lines', 'quote_requests', 'visit_feedback'};

/// One lead with everything on it; null when it is not there or not the person's to see. Live: a change
/// to this lead on any phone or PC reloads it.
final leadPageProvider = FutureProvider.autoDispose.family<LeadPage?, String>((ref, id) async {
  watchLive(ref, leadPageTables, where: (c) => c['lead_id'] == id || (c.table == 'leads' && c['id'] == id));
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).page(id);
});

/// A call from the call log, for the outcome sheet of `/leads/<id>?call=<id>`.
final callRecordProvider = FutureProvider.autoDispose.family<CallRecord?, String>((ref, id) async {
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).callRecord(id);
});

/// Which proposal to ask for: the lead, the call's result (or none), the task it answers, and what the
/// customer said after a connected call (note 24).
typedef ProposalKey = ({String lead, String? result, String? task, String? said});

/// What the follow-up plan proposes next (lead_next_proposal).
final leadProposalProvider = FutureProvider.autoDispose.family<NextProposal, ProposalKey>((ref, key) async {
  return ref.watch(leadsRepositoryProvider).nextProposal(key.lead, result: key.result, task: key.task, said: key.said);
});

/// The status card of a won lead (lead_job_status): live on the job, its steps and its tasks.
final leadJobStatusProvider = FutureProvider.autoDispose.family<List<LeadJobStatus>, String>((ref, leadId) async {
  final jobs = <String>{};
  watchLive(
    ref,
    {'jobs', 'job_steps', 'tasks', 'leads'},
    where: (c) => c['lead_id'] == leadId || jobs.contains(c['job_id']) || (c.table == 'jobs' && jobs.contains(c['id'])),
  );
  await ref.watch(meProvider.future);
  final rows = await ref.watch(leadsRepositoryProvider).jobStatus(leadId);
  jobs.addAll([for (final r in rows) r.jobId]);
  return rows;
});

/// Signed links for files of lead-files, keyed by their paths one per line (a list is not a key).
final leadFileLinksProvider = FutureProvider.autoDispose.family<Map<String, String>, String>((ref, paths) async {
  final list = [for (final p in paths.split('\n')) if (p.trim().isNotEmpty) p.trim()];
  if (list.isEmpty) return const {};
  return ref.watch(leadsRepositoryProvider).fileLinks(list);
});
