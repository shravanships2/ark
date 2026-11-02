import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contact.dart';

/// Calls placed from Arka and read back from the phone (docs/build-14.md, "Calls").
///
/// The public part below is the contract other modules use; the calls module owns how it works inside:
/// - [CallTracker.dial] opens the dialer for a lead's number and remembers the lead and task;
/// - when the person comes back to Arka, the tracker reads the phone's call log (Android, with
///   permission), saves the call with `calls_sync`, and puts a [CallEnded] in [CallTracker.pending];
/// - the lead page of that lead takes it with [CallTracker.takeFor] and opens the outcome sheet; when no
///   lead page takes it, the app opens `/leads/<lead id>?call=<call record id>`.
/// On Windows there is no call: [CallTracker.canDial] is false and the lead page shows the number.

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
  CallTracker();

  /// The call that just ended and waits for its outcome, if any.
  final ValueNotifier<CallEnded?> pending = ValueNotifier<CallEnded?>(null);

  _Dialled? _dialled;
  bool _started = false;

  /// Android phones can place calls; PCs cannot.
  bool get canDial => !kIsWeb && Platform.isAndroid;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
  }

  /// Opens the dialer for [phone] and remembers the call is for [leadId] (and [taskId]). False when the
  /// device cannot place calls; the caller then shows the number to dial from a phone.
  Future<bool> dial({required String phone, required String leadId, String? taskId}) async {
    if (!canDial) return false;
    final ok = await openDialer(phone);
    if (ok) _dialled = _Dialled(leadId: leadId, taskId: taskId, phone: phone, at: DateTime.now());
    return ok;
  }

  /// The waiting call for [leadId], taken off the queue; null when there is none for this lead.
  CallEnded? takeFor(String leadId) {
    final c = pending.value;
    if (c == null || c.leadId != leadId) return null;
    pending.value = null;
    return c;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final d = _dialled;
    if (d == null) return;
    // Back in Arka after dialling: the call is over (or never started). Without the call log nothing more
    // is known; the calls module adds the call log read and calls_sync here.
    if (DateTime.now().difference(d.at) > const Duration(hours: 2)) {
      _dialled = null;
      return;
    }
    _dialled = null;
    pending.value = CallEnded(leadId: d.leadId, taskId: d.taskId, phone: d.phone, startedAt: d.at);
  }

  void dispose() {
    if (_started) WidgetsBinding.instance.removeObserver(this);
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

final callTrackerProvider = Provider<CallTracker>((ref) {
  final tracker = CallTracker()..start();
  ref.onDispose(tracker.dispose);
  return tracker;
});
