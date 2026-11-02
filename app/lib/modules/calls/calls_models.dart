// Calls with leads, as plain Dart, so the tests can check matching, grouping and the talk line with fixed
// values. The phone reads its call log (phone_calls.dart); only the calls whose number matches a lead's or a
// customer's (my_lead_phones) leave the phone, through calls_sync. The database decides each call's status;
// the same rules run here so the phone knows when to ask "What happened?" (docs/build-14.md, 4.2 and 5.3).

import '../../core/contact.dart';
import '../my_day/my_day_time.dart';

/// The key a number is matched on: its last ten digits, so "+91 98370 10015", "098370 10015" and
/// "9837010015" are one number. Null for a shorter number (a service code, a hidden caller).
String? phoneKey(String? number) => number == null ? null : tenDigits(number);

/// One number this person's phone may match (my_lead_phones): an open or Nurture lead they see, or the
/// customer of an active job they see. [line] is the caller card: "Quote sent · with Aryan · decides by Fri".
class LeadPhone {
  const LeadPhone({required this.phone, required this.name, this.leadId, this.jobId, this.line});

  factory LeadPhone.fromMap(Map<String, dynamic> m) => LeadPhone(
        phone: (m['phone'] as String?) ?? '',
        name: _text(m['name']) ?? 'A customer',
        leadId: m['lead_id'] as String?,
        jobId: m['job_id'] as String?,
        line: _text(m['line']),
      );

  final String phone;
  final String name;
  final String? leadId;
  final String? jobId;
  final String? line;

  /// Where a tap on its caller card goes: the lead, else the job.
  String? get route => leadId != null ? '/leads/$leadId' : (jobId != null ? '/jobs/$jobId' : null);
}

/// The numbers by their key. When one number has a lead and a customer's job, the lead is kept: its
/// outcome sheet is where a call ends up.
Map<String, LeadPhone> phoneBook(Iterable<LeadPhone> phones) {
  final out = <String, LeadPhone>{};
  for (final p in phones) {
    final key = phoneKey(p.phone);
    if (key == null) continue;
    final had = out[key];
    if (had == null || (had.leadId == null && p.leadId != null)) out[key] = p;
  }
  return out;
}

/// Which way a call went, in the database's words (call_records.direction).
enum CallDirection { outgoing, incoming, missed, rejected }

CallDirection? directionOf(String? word) => switch (word) {
      'outgoing' => CallDirection.outgoing,
      'incoming' => CallDirection.incoming,
      'missed' => CallDirection.missed,
      'rejected' => CallDirection.rejected,
      _ => null,
    };

/// One entry of the phone's call log, as Arka reads it.
class PhoneCall {
  const PhoneCall({
    required this.deviceId,
    required this.number,
    required this.direction,
    required this.startedAt,
    this.seconds = 0,
    this.sim,
    this.accountId,
  });

  /// The call log entry's own id; with the person it makes the call unique in the database.
  final String deviceId;

  /// The number as the phone wrote it.
  final String number;
  final CallDirection direction;
  final DateTime startedAt;

  /// Talk time; 0 for a call nobody answered.
  final int seconds;

  /// The SIM's name on this phone ("Jio", "SIM 1"), when the phone gives one.
  final String? sim;

  /// The SIM's account id, for "watch the office SIM only".
  final String? accountId;

  String? get key => phoneKey(number);
  DateTime get endedAt => startedAt.add(Duration(seconds: seconds));

  /// Someone talked: an incoming call that was taken, or an outgoing one with talk time.
  bool get answered => switch (direction) {
        CallDirection.incoming => seconds > 0,
        CallDirection.outgoing => seconds > 0,
        _ => false,
      };

  /// The customer called and nobody answered (missed), or the call was turned down (rejected).
  bool get unanswered => direction == CallDirection.missed || direction == CallDirection.rejected;

  /// The entry as calls_sync takes it.
  Map<String, dynamic> toSync({bool fromArka = false, String? leadId, String? taskId}) => {
        'device_id': deviceId,
        'phone': key ?? number,
        'direction': direction.name,
        'started_at': startedAt.toUtc().toIso8601String(),
        'seconds': seconds,
        'sim': sim ?? accountId,
        'from_arka': fromArka,
        'lead_id': leadId,
        'task_id': taskId,
      };
}

/// The calls of the log that may leave the phone: a lead's or a customer's number, on the office SIM when
/// one is set, that ended after [endedAfter]. Every other call stays on the phone.
List<PhoneCall> matchCalls(
  Iterable<PhoneCall> log,
  Map<String, LeadPhone> book, {
  String? officeSim,
  DateTime? endedAfter,
}) {
  final out = <PhoneCall>[];
  for (final c in log) {
    final key = c.key;
    if (key == null || !book.containsKey(key)) continue;
    if (officeSim != null && c.accountId != null && c.accountId != officeSim) continue;
    if (endedAfter != null && !c.endedAt.isAfter(endedAfter)) continue;
    out.add(c);
  }
  out.sort((a, b) => a.startedAt.compareTo(b.startedAt));
  return out;
}

/// The outgoing call placed from Arka: the first one to [phone] that started at or after the moment the
/// dialer opened (a little earlier, for clocks that differ by a few seconds). Null when it was never placed.
PhoneCall? dialledCall(Iterable<PhoneCall> log, {required String phone, required DateTime dialledAt}) {
  final key = phoneKey(phone);
  if (key == null) return null;
  final from = dialledAt.subtract(const Duration(seconds: 30));
  PhoneCall? best;
  for (final c in log) {
    if (c.key != key || c.direction != CallDirection.outgoing || c.startedAt.isBefore(from)) continue;
    if (best == null || c.startedAt.isBefore(best.startedAt)) best = c;
  }
  return best;
}

/// A conversation: a call and the calls with the same number that followed it within the redial time
/// (counted from the end of the call before), as the database groups them. Missed and rejected calls from
/// the customer are never part of one: each stays on its own.
class Conversation {
  Conversation(List<PhoneCall> calls) : calls = List.unmodifiable(calls);

  final List<PhoneCall> calls;

  PhoneCall get first => calls.first;
  PhoneCall get last => calls.last;
  String? get key => first.key;

  /// All the talk time of the conversation.
  int get seconds => calls.fold(0, (sum, c) => sum + c.seconds);
  bool get answered => calls.any((c) => c.answered);
  DateTime get endedAt => last.endedAt;
}

List<Conversation> groupRedials(Iterable<PhoneCall> calls, {Duration redial = const Duration(minutes: 15)}) {
  final sorted = [...calls]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  final open = <String, List<PhoneCall>>{};
  final out = <List<PhoneCall>>[];
  for (final c in sorted) {
    final key = c.key ?? c.number;
    if (c.unanswered) {
      out.add([c]);
      continue;
    }
    final current = open[key];
    if (current != null && !c.startedAt.isAfter(current.last.endedAt.add(redial))) {
      current.add(c);
      continue;
    }
    final fresh = [c];
    open[key] = fresh;
    out.add(fresh);
  }
  final conversations = [for (final list in out) Conversation(list)];
  conversations.sort((a, b) => a.first.startedAt.compareTo(b.first.startedAt));
  return conversations;
}

/// The talk line: a conversation needs its outcome when someone talked at least [minTalkSeconds] in one of
/// its calls. Unanswered and short calls only count as tries.
bool needsOutcome(Conversation c, {int minTalkSeconds = 20}) => c.calls.any((x) => x.answered && x.seconds >= minTalkSeconds);

/// The status calls_sync gives one call before redials are grouped: `to_log` (needs an outcome), `missed`
/// (the customer called and nobody answered) or `try`.
String callStatus(PhoneCall c, {int minTalkSeconds = 20}) {
  if (c.unanswered) return 'missed';
  if (c.answered && c.seconds >= minTalkSeconds) return 'to_log';
  return 'try';
}

/// The rules of calls from Settings (`settings.crm.calls`).
class CallRules {
  const CallRules({this.minTalkSeconds = 20, this.redialMinutes = 15});

  factory CallRules.fromSettings(Object? crm) {
    final calls = crm is Map ? crm['calls'] : null;
    if (calls is! Map) return const CallRules();
    int pick(Object? v, int fallback) => v is num && v >= 0 ? v.toInt() : fallback;
    return CallRules(minTalkSeconds: pick(calls['min_talk_seconds'], 20), redialMinutes: pick(calls['redial_minutes'], 15));
  }

  /// A conversation shorter than this is a try, not a call to log.
  final int minTalkSeconds;

  /// A call within this time after the one before, with the same number, joins its conversation.
  final int redialMinutes;

  Duration get redial => Duration(minutes: redialMinutes);
}

/// One call as calls_sync saved it.
class SyncedCall {
  const SyncedCall({
    required this.deviceId,
    required this.callId,
    required this.status,
    this.leadId,
    this.leadName,
    this.seconds = 0,
    this.direction,
    this.startedAt,
  });

  factory SyncedCall.fromMap(Map<String, dynamic> m) => SyncedCall(
        deviceId: '${m['device_id'] ?? ''}',
        callId: '${m['call_id'] ?? ''}',
        status: (m['status'] as String?) ?? 'try',
        leadId: m['lead_id'] as String?,
        leadName: _text(m['lead_name']),
        seconds: (m['seconds'] as num?)?.toInt() ?? 0,
        direction: directionOf(m['direction'] as String?),
        startedAt: m['started_at'] is String ? DateTime.tryParse(m['started_at'] as String) : null,
      );

  final String deviceId;
  final String callId;

  /// `to_log`, `try`, `missed`, `grouped`, `logged` or `unlogged`.
  final String status;
  final String? leadId;
  final String? leadName;
  final int seconds;
  final CallDirection? direction;
  final DateTime? startedAt;

  /// A conversation that waits for its outcome, carried by this call or by the first call it joined.
  bool waitsForOutcome(CallRules rules) => status == 'to_log' || (status == 'grouped' && seconds >= rules.minTalkSeconds);
}

/// calls_sync's answer, `{"calls": [...]}`, as a list.
List<SyncedCall> syncedCalls(Object? response) {
  final list = response is Map ? response['calls'] : response;
  if (list is! List) return const [];
  return [
    for (final r in list)
      if (r is Map) SyncedCall.fromMap(Map<String, dynamic>.from(r)),
  ];
}

/// A conversation waiting for its outcome (my_calls_to_log).
class CallToLog {
  const CallToLog({
    required this.callId,
    required this.leadId,
    required this.leadName,
    required this.phone,
    required this.startedAt,
    this.direction = CallDirection.outgoing,
    this.seconds = 0,
    this.calls = 1,
  });

  factory CallToLog.fromMap(Map<String, dynamic> m) => CallToLog(
        callId: '${m['call_id']}',
        leadId: '${m['lead_id']}',
        leadName: _text(m['lead_name']) ?? 'A lead',
        phone: (m['phone'] as String?) ?? '',
        direction: directionOf(m['direction'] as String?) ?? CallDirection.outgoing,
        startedAt: DateTime.parse(m['started_at'] as String),
        seconds: (m['seconds'] as num?)?.toInt() ?? 0,
        calls: (m['calls'] as num?)?.toInt() ?? 1,
      );

  final String callId;
  final String leadId;
  final String leadName;
  final String phone;
  final CallDirection direction;
  final DateTime startedAt;
  final int seconds;

  /// The calls in the conversation (a redial joins the first call).
  final int calls;

  /// The lead page with this call's outcome sheet open.
  String get route => '/leads/$leadId?call=$callId';
}

// ---------------------------------------------------------------- words

/// Talk time as a row or a notice says it: "45 s", "6 min".
String talkTime(int seconds) => seconds < 60 ? '$seconds s' : '${(seconds / 60).round()} min';

/// "2 calls to log", the row on My Day.
String callsToLogWords(int n) => n == 1 ? '1 call to log' : '$n calls to log';

/// The title of a call to log, as the CallNotice board writes it: "Ritu Agrawal · 6 min".
String callTitle(CallToLog c) => '${c.leadName} · ${talkTime(c.seconds)}';

/// The line under it: "11:40 am · you called", "yesterday, 5:30 pm · called you, 2 calls".
String callLine(CallToLog c, DateTime now) {
  final who = c.direction == CallDirection.incoming ? 'called you' : 'you called';
  final redials = c.calls > 1 ? ', ${c.calls} calls' : '';
  return '${OfficeTime.when(c.startedAt, now)} · $who$redials';
}

/// The names and talk times of the calls to log, for the row on My Day: "Ritu Agrawal, 6 min · Sandeep
/// Yadav, 2 min", the first three.
String callsToLogLine(List<CallToLog> calls) {
  final shown = [for (final c in calls.take(3)) '${c.leadName}, ${talkTime(c.seconds)}'];
  final more = calls.length > 3 ? ' · ${calls.length - 3} more' : '';
  return '${shown.join(' · ')}$more';
}

/// The title of the "What happened?" notice: "Ritu Agrawal, 6 min".
String outcomeNoticeTitle(String name, int seconds) => '$name, ${talkTime(seconds)}';

const String outcomeNoticeBody = 'What happened? One tap opens the outcome sheet.';

String? _text(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}
