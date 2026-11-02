import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phone_state/phone_state.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_models.dart';
import '../attendance/attendance_repository.dart';
import 'arka_notifications.dart';
import 'call_tracker.dart';
import 'calls_models.dart';
import 'calls_repository.dart';
import 'phone_calls.dart';

/// A call placed from Arka, remembered until the person is back in Arka and the call log shows it.
class DialledCall {
  const DialledCall({required this.leadId, required this.phone, required this.at, this.taskId});

  final String leadId;
  final String? taskId;
  final String phone;
  final DateTime at;
}

/// How the call tracker works inside, on the Android phone (docs/build-14.md, 3.4 and 5.3):
/// - on every open and resume it reads the call log since the last look (kept on the phone), keeps only the
///   calls whose number matches a lead's or a customer's (a cached my_lead_phones, refreshed on open and
///   when leads change on the live feed) and sends those to calls_sync; nothing else leaves the phone;
/// - back in Arka after a call dialled from it, it finds that call (and the redials after it), and puts a
///   CallEnded in CallTracker.pending with the call record, the talk time and whether it was answered;
/// - while Arka runs, the phone state shows who is calling (the caller card), and when a conversation with a
///   lead's number of at least the talk line ends outside Arka it asks "What happened?".
class CallWatch {
  CallWatch(this._ref);

  final Ref _ref;
  CallTracker? _tracker;

  /// The leads' and customers' numbers by key (leadPhonesProvider, live), and whose they are.
  Map<String, LeadPhone> _book = const {};
  String? _bookFor;
  CallRules _rules = const CallRules();
  bool _rulesRead = false;

  StreamSubscription<PhoneState>? _states;
  StreamSubscription<LiveChange>? _live;
  bool _inCall = false;
  bool _foreground = true;

  /// When the phone state last said a call ended: a look soon after it may ask "What happened?".
  DateTime? _endedAt;

  DialledCall? _dialled;
  Future<void>? _running;
  bool _again = false;

  /// What calls_sync answered for each call log entry, and the calls already asked about, this run of the
  /// app (a call is sent once; the next look sends what failed).
  final Map<String, SyncedCall> _saved = {};
  final Set<String> _asked = {};

  CallsRepository get _repo => _ref.read(callsRepositoryProvider);

  void attach(CallTracker tracker) {
    _tracker = tracker;
    _ref.listen<AsyncValue<List<LeadPhone>>>(leadPhonesProvider, (_, next) {
      final phones = next.valueOrNull;
      if (phones != null) _book = phoneBook(phones);
    });
    // someone signing in (or another person on a shared phone) gets a look at once, not at the next resume
    _ref.listen<AsyncValue<Staff>>(meProvider, (previous, next) {
      final id = next.valueOrNull?.id;
      if (id != null && id != previous?.valueOrNull?.id) unawaited(scan());
    });
    _live = _ref.read(liveHubProvider).changes.listen(_onLive);
    unawaited(_open());
  }

  Future<void> _open() async {
    await _listenToPhone();
    await scan();
  }

  void dispose() {
    _states?.cancel();
    _live?.cancel();
  }

  // ------------------------------------------------------------ from the tracker

  void dialled(DialledCall d) => _dialled = d;

  void paused() => _foreground = false;

  /// Back in Arka: look at the call log, unless a call is still going on (its end comes from the phone state).
  void resumed() {
    _foreground = true;
    final d = _dialled;
    if (d != null && DateTime.now().difference(d.at) > const Duration(hours: 2)) _dialled = null;
    unawaited(_listenToPhone());
    if (_inCall) return;
    unawaited(scan());
  }

  // ------------------------------------------------------------ the phone state

  Future<void> _listenToPhone() async {
    if (_states != null) return;
    if (await PhoneCalls.callsAccess() != Access.allowed) return;
    final stream = PhoneCalls.states;
    if (stream == null) return;
    _states = stream.listen(_onPhoneState, onError: (Object _) {
      _states?.cancel();
      _states = null;
    });
  }

  void _onPhoneState(PhoneState s) {
    switch (s.status) {
      case PhoneStateStatus.CALL_INCOMING:
        final key = phoneKey(s.number);
        final who = key == null ? null : _book[key];
        if (who != null) unawaited(ArkaNotifications.instance.caller(who));
      case PhoneStateStatus.CALL_STARTED:
        _inCall = true;
      case PhoneStateStatus.CALL_ENDED:
        _inCall = false;
        _endedAt = DateTime.now();
        unawaited(ArkaNotifications.instance.cancelCaller());
        // the phone writes the call log a moment after the call ends
        Timer(const Duration(milliseconds: 1500), () => unawaited(scan()));
      case PhoneStateStatus.NOTHING:
        break;
    }
  }

  // ------------------------------------------------------------ leads' numbers

  void _onLive(LiveChange c) {
    if (c.isResync || c.table == 'settings') _rulesRead = false;
  }

  /// The numbers as they are now; a different person signed in starts the session's memory again.
  Future<void> _readBook(String me) async {
    if (_bookFor != me) {
      _saved.clear();
      _asked.clear();
      _bookFor = me;
    }
    try {
      _book = phoneBook(await _ref.read(leadPhonesProvider.future));
    } catch (_) {
      // kept as it was; read again at the next look
    }
  }

  Future<void> _readRules() async {
    if (_rulesRead) return;
    try {
      _rules = await _repo.rules();
      _rulesRead = true;
    } catch (_) {
      // the defaults: 20 seconds, 15 minutes
    }
  }

  // ------------------------------------------------------------ looking at the call log

  /// Reads the call log since the last look and saves the calls with leads. One look at a time; a look asked
  /// for while one runs happens right after it.
  Future<void> scan() {
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    final run = _scan().whenComplete(() {
      _running = null;
      if (_again) {
        _again = false;
        unawaited(scan());
      }
    });
    _running = run;
    return run;
  }

  Future<void> _scan() async {
    final String me;
    try {
      me = (await _ref.read(meProvider.future)).id;
    } catch (_) {
      return; // not signed in
    }
    final d = _dialled;
    // a call from Arka is settled once the person is back in Arka and the call is over
    final settleNow = d != null && _foreground && !_inCall;
    if (await PhoneCalls.callsAccess() != Access.allowed) {
      // without the call log the outcome sheet still opens after a call from Arka, not verified
      if (d != null && settleNow) {
        _dialled = null;
        _tracker?.pending.value = CallEnded(leadId: d.leadId, taskId: d.taskId, phone: d.phone, startedAt: d.at);
      }
      return;
    }
    await _readBook(me);
    await _readRules();
    final started = DateTime.now().toUtc();
    final last = await PhoneCalls.lastScan(me) ?? started.subtract(const Duration(hours: 1));
    var from = last.subtract(const Duration(hours: 4));
    if (d != null && d.at.isBefore(from)) from = d.at.subtract(const Duration(minutes: 1));

    List<PhoneCall> log;
    try {
      log = await PhoneCalls.readLog(from: from);
    } catch (_) {
      return;
    }
    var mine = d == null ? null : dialledCall(log, phone: d.phone, dialledAt: d.at);
    // the phone writes the call log a moment after the call ends
    for (var i = 0; d != null && settleNow && mine == null && i < 3; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      try {
        log = await PhoneCalls.readLog(from: from);
      } catch (_) {
        break;
      }
      mine = dialledCall(log, phone: d.phone, dialledAt: d.at);
    }
    final mineId = mine?.deviceId;

    final office = await PhoneCalls.officeSim();
    final matched = matchCalls(log, _book, officeSim: office, endedAfter: last.subtract(const Duration(minutes: 1)));
    final send = [for (final c in matched) if (!_saved.containsKey(c.deviceId)) c];
    if (mine != null && !_saved.containsKey(mineId) && !send.any((c) => c.deviceId == mineId)) send.add(mine);

    var synced = const <SyncedCall>[];
    if (send.isNotEmpty) {
      final payload = [
        for (final c in send) c.deviceId == mineId ? c.toSync(fromArka: true, leadId: d?.leadId, taskId: d?.taskId) : c.toSync(),
      ];
      try {
        synced = await _repo.sync(payload);
      } catch (_) {
        try {
          await Future<void>.delayed(const Duration(seconds: 3));
          synced = await _repo.sync(payload);
        } catch (_) {
          // not saved: the next look sends them again (the time of the last look stays where it was); the
          // outcome sheet still opens, not verified
          if (d != null && mine != null && settleNow) await _settle(d, mine, log);
          return;
        }
      }
      for (final s in synced) {
        _saved[s.deviceId] = s;
      }
    }
    await PhoneCalls.setLastScan(me, started, matched: send.length);

    if (d != null && settleNow) {
      if (mine != null) {
        await _settle(d, mine, log);
      } else {
        _dialled = null; // the dialer opened but no call was placed
      }
    }
    // a call that just ended, whichever look saved it (the end, or coming back to Arka right after)
    final endedAt = _endedAt;
    if (endedAt != null && DateTime.now().difference(endedAt) < const Duration(minutes: 2)) {
      if (!_inCall) _endedAt = null;
      await _askAboutEnded(synced, mineId);
    }
  }

  /// The call from Arka was found: its conversation (with the redials after it) waits for the outcome sheet.
  /// The conversation's first call carries the outcome; when the call joined an earlier conversation, the
  /// database's call to log for the lead does.
  Future<void> _settle(DialledCall d, PhoneCall mine, List<PhoneCall> log) async {
    _dialled = null;
    final same = [for (final c in log) if (c.key == mine.key && !c.startedAt.isBefore(mine.startedAt)) c];
    final talk = groupRedials(same, redial: _rules.redial).firstWhere(
      (cv) => cv.calls.any((c) => c.deviceId == mine.deviceId),
      orElse: () => Conversation([mine]),
    );
    final record = _saved[mine.deviceId];
    var callId = record?.callId;
    if (record != null && record.status == 'grouped') {
      try {
        final waiting = await _repo.toLog();
        callId = waiting.where((w) => w.leadId == d.leadId).firstOrNull?.callId ?? callId;
      } catch (_) {
        // this call's own record opens the sheet
      }
    }
    _tracker?.pending.value = CallEnded(
      leadId: d.leadId,
      taskId: d.taskId,
      callId: callId == null || callId.isEmpty ? null : callId,
      phone: d.phone,
      startedAt: mine.startedAt,
      seconds: talk.seconds,
      answered: talk.answered,
    );
  }

  /// A conversation with a lead's number, at least the talk line long, ended outside Arka: "What happened?".
  /// Unanswered and short calls ask nothing; a call from Arka gets its outcome sheet instead.
  Future<void> _askAboutEnded(List<SyncedCall> synced, String? fromArka) async {
    final now = DateTime.now().toUtc();
    List<CallToLog>? waiting;
    for (final s in synced) {
      final leadId = s.leadId;
      if (s.deviceId == fromArka || leadId == null) continue;
      if (s.direction != CallDirection.outgoing && s.direction != CallDirection.incoming) continue;
      if (!s.waitsForOutcome(_rules)) continue;
      final at = s.startedAt;
      if (at != null && now.difference(at.add(Duration(seconds: s.seconds))) > const Duration(minutes: 15)) continue;
      var callId = s.callId;
      var seconds = s.seconds;
      if (s.status == 'grouped') {
        // the conversation's first call carries the outcome
        try {
          waiting ??= await _repo.toLog();
          final first = waiting.where((w) => w.leadId == leadId).firstOrNull;
          if (first != null) {
            callId = first.callId;
            seconds = first.seconds;
          }
        } catch (_) {
          // this call's own record opens the sheet
        }
      }
      if (callId.isEmpty || !_asked.add(callId)) continue;
      final name = s.leadName ?? _book.values.where((p) => p.leadId == leadId).firstOrNull?.name ?? 'A lead';
      await ArkaNotifications.instance.callOutcome(callId: callId, leadId: leadId, name: name, seconds: seconds);
    }
  }
}
