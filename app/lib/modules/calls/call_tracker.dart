import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/env.dart';
import '../../core/contact.dart';
import 'call_watch.dart';

/// Calls placed from Arka and read back from the phone (docs/build-14.md, "Calls").
///
/// The public part below is the contract other modules use; the calls module owns how it works inside:
/// - [CallTracker.dial] opens the dialer for a lead's number and remembers the lead and task;
/// - when the person comes back to Arka, the tracker reads the phone's call log (Android, with
///   permission), saves the call with `calls_sync`, and puts a [CallEnded] in [CallTracker.pending];
/// - the lead page of that lead takes it with [CallTracker.takeFor] and opens the outcome sheet; when no
///   lead page takes it, the app opens `/leads/<lead id>?call=<call record id>`.
/// On Windows there is no call: [CallTracker.canDial] is false and the lead page shows the number.
///
/// Inside, on the Android phone, a [CallWatch] does the work: the call log looks on every open and resume,
/// the phone state while Arka runs (the caller card, "What happened?" after a call outside Arka). Calls
/// are never recorded: only the call log entries (number, time, length) of leads' and customers' numbers
/// are read, matched on the phone.

/// A call that ended and waits for its outcome.
@immutable
class CallEnded {
  const CallEnded({
    required this.leadId,
    required this.phone,
    required this.startedAt,
    this.taskId,
    this.callId,
    this.seconds,
    this.answered,
  });

  final String leadId;

  /// The task the call was for, when it was dialled from one (My Day or the next action card).
  final String? taskId;

  /// `call_records.id`, once the call log was read and the call saved; null without the call log.
  final String? callId;
  final String phone;
  final DateTime startedAt;

  /// Talk time from the call log; null when it could not be read.
  final int? seconds;

  /// Whether the call was answered; null when the call log could not be read.
  final bool? answered;

  @override
  String toString() => 'CallEnded($leadId, call $callId, ${seconds}s)';
}

class CallTracker with WidgetsBindingObserver {
  CallTracker({CallWatch? watch}) : _watch = watch;

  /// The call that just ended and waits for its outcome, if any.
  final ValueNotifier<CallEnded?> pending = ValueNotifier<CallEnded?>(null);

  /// The Android side (call log, phone state); null on a PC and in tests.
  final CallWatch? _watch;
  _Dialled? _dialled;
  bool _started = false;

  /// Android phones can place calls; PCs cannot.
  bool get canDial => !kIsWeb && Platform.isAndroid;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _watch?.attach(this);
  }

  /// Opens the dialer for [phone] and remembers the call is for [leadId] (and [taskId]). False when the
  /// device cannot place calls; the caller then shows the number to dial from a phone.
  Future<bool> dial({required String phone, required String leadId, String? taskId}) async {
    if (!canDial) return false;
    final ok = await openDialer(phone);
    if (ok) {
      final at = DateTime.now();
      final watch = _watch;
      if (watch != null) {
        watch.dialled(DialledCall(leadId: leadId, taskId: taskId, phone: phone, at: at));
      } else {
        _dialled = _Dialled(leadId: leadId, taskId: taskId, phone: phone, at: at);
      }
    }
    return ok;
  }

  /// The waiting call for [leadId], taken off the queue; null when there is none for this lead.
  CallEnded? takeFor(String leadId) {
    final c = pending.value;
    if (c == null || c.leadId != leadId) return null;
    pending.value = null;
    return c;
  }

  /// Looks at the call log now (the setup page's Look now, and after a permission is given).
  Future<void> scanNow() async {
    final watch = _watch;
    if (watch == null) return;
    watch.resumed();
    await watch.scan();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final watch = _watch;
    if (watch != null) {
      if (state == AppLifecycleState.resumed) {
        watch.resumed();
      } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
        watch.paused();
      }
      return;
    }
    if (state != AppLifecycleState.resumed) return;
    final d = _dialled;
    if (d == null) return;
    // Without the call log nothing more is known than the call was dialled: the outcome sheet opens, not
    // verified.
    _dialled = null;
    if (DateTime.now().difference(d.at) > const Duration(hours: 2)) return;
    pending.value = CallEnded(leadId: d.leadId, taskId: d.taskId, phone: d.phone, startedAt: d.at);
  }

  void dispose() {
    if (_started) WidgetsBinding.instance.removeObserver(this);
    _watch?.dispose();
    pending.dispose();
  }
}

class _Dialled {
  const _Dialled({required this.leadId, required this.phone, required this.at, this.taskId});
  final String leadId;
  final String? taskId;
  final String phone;
  final DateTime at;
}

/// Android phones (with the database set up) watch the call log and the phone state; elsewhere the
/// tracker only knows what was dialled.
final callTrackerProvider = Provider<CallTracker>((ref) {
  final watchCalls = !kIsWeb && Platform.isAndroid && Env.isConfigured;
  final tracker = CallTracker(watch: watchCalls ? CallWatch(ref) : null)..start();
  ref.onDispose(tracker.dispose);
  return tracker;
});
