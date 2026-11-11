import 'dart:io' show Platform;

import 'package:call_log/call_log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:phone_state/phone_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'calls_models.dart';

/// The phone itself: its permissions, its call log, its call state and the settings kept on it. Android only;
/// on Windows there are no calls, so every read answers "nothing" and nothing is asked.

/// Android phones have calls and a call log; Windows PCs do not.
bool get phoneHasCalls => !kIsWeb && Platform.isAndroid;

/// Whether Arka may use something on this phone.
enum Access {
  /// Allowed.
  allowed,

  /// Not allowed yet: Arka can ask.
  notYet,

  /// Turned down for good: only the phone's Settings can allow it now.
  blocked,

  /// Not on this device (a PC), or the phone does not say.
  none,
}

Access accessOf(PermissionStatus s) {
  if (s.isGranted || s.isLimited) return Access.allowed;
  if (s.isPermanentlyDenied || s.isRestricted) return Access.blocked;
  return Access.notYet;
}

/// One SIM seen in the call log, for "watch the office SIM only".
@immutable
class SimCard {
  const SimCard({required this.id, required this.label});

  /// The SIM's account id on this phone.
  final String id;

  /// Its name on the phone ("Jio", "Airtel"), or "SIM 1" when the phone gives none.
  final String label;

  @override
  bool operator ==(Object other) => other is SimCard && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// What the setup page shows: each permission, the SIMs, the office SIM and the last look at the call log.
@immutable
class PhoneCallsStatus {
  const PhoneCallsStatus({
    required this.hasCalls,
    this.calls = Access.none,
    this.notifications = Access.none,
    this.battery = Access.none,
    this.sims = const [],
    this.officeSim,
    this.lastScan,
    this.lastMatched,
  });

  /// A PC, or a build without the database: no calls on this device.
  static const none = PhoneCallsStatus(hasCalls: false);

  final bool hasCalls;

  /// The call log and the phone state: Android asks them together (the Phone and Call logs questions).
  final Access calls;
  final Access notifications;

  /// The battery saving exemption, so Arka keeps running in the background.
  final Access battery;
  final List<SimCard> sims;

  /// The office SIM's account id; null watches every SIM.
  final String? officeSim;

  /// When the call log was last looked at, and how many calls with leads it found.
  final DateTime? lastScan;
  final int? lastMatched;
}

/// The phone's side of calls. Every method is safe to call on Windows (it does nothing there).
class PhoneCalls {
  PhoneCalls._();

  static const _lastScanKey = 'calls.last_scan';
  static const _lastMatchedKey = 'calls.last_matched';
  static const _officeSimKey = 'calls.office_sim';
  static const _askedKey = 'calls.asked_once';

  // ------------------------------------------------------------ permissions

  static Future<Access> callsAccess() async {
    if (!phoneHasCalls) return Access.none;
    try {
      return accessOf(await Permission.phone.status);
    } catch (_) {
      return Access.none;
    }
  }

  /// Asks for the call log and the phone state (two questions from Android).
  static Future<Access> askCalls() async {
    if (!phoneHasCalls) return Access.none;
    try {
      return accessOf(await Permission.phone.request());
    } catch (_) {
      return Access.none;
    }
  }

  static Future<Access> notificationsAccess() async {
    if (!phoneHasCalls) return Access.none;
    try {
      return accessOf(await Permission.notification.status);
    } catch (_) {
      return Access.none;
    }
  }

  static Future<Access> askNotifications() async {
    if (!phoneHasCalls) return Access.none;
    try {
      return accessOf(await Permission.notification.request());
    } catch (_) {
      return Access.none;
    }
  }

  static Future<Access> batteryAccess() async {
    if (!phoneHasCalls) return Access.none;
    try {
      return accessOf(await Permission.ignoreBatteryOptimizations.status);
    } catch (_) {
      return Access.none;
    }
  }

  /// Opens Android's question to let Arka run without battery saving.
  static Future<Access> askBattery() async {
    if (!phoneHasCalls) return Access.none;
    try {
      return accessOf(await Permission.ignoreBatteryOptimizations.request());
    } catch (_) {
      return Access.none;
    }
  }

  /// The phone's Settings page for Arka, for a permission turned down for good.
  static Future<void> openPhoneSettings() async {
    if (!phoneHasCalls) return;
    try {
      await openAppSettings();
    } catch (_) {
      // nothing more to do: the page says where to look
    }
  }

  // ------------------------------------------------------------ the call log

  /// The call log entries that started after [from], newest first. Ask only when [callsAccess] is allowed:
  /// the call log plugin otherwise puts Android's question up by itself.
  static Future<List<PhoneCall>> readLog({required DateTime from}) async {
    if (!phoneHasCalls) return const [];
    final entries = await CallLog.query(dateFrom: from.millisecondsSinceEpoch);
    final out = <PhoneCall>[];
    for (final e in entries) {
      final c = phoneCallOf(e);
      if (c != null) out.add(c);
    }
    out.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return out;
  }

  /// The SIMs seen in the last 30 days of calls, most used first.
  static Future<List<SimCard>> simsSeen() async {
    if (!phoneHasCalls) return const [];
    final calls = await readLog(from: DateTime.now().subtract(const Duration(days: 30)));
    final count = <String, int>{};
    final label = <String, String>{};
    for (final c in calls) {
      final id = c.accountId;
      if (id == null || id.isEmpty) continue;
      count[id] = (count[id] ?? 0) + 1;
      final name = c.sim?.trim();
      if (name != null && name.isNotEmpty) label[id] = name;
    }
    final ids = count.keys.toList()..sort((a, b) => count[b]!.compareTo(count[a]!));
    return [
      for (var i = 0; i < ids.length; i++) SimCard(id: ids[i], label: label[ids[i]] ?? 'SIM ${i + 1}'),
    ];
  }

  /// Calls ringing, starting and ending, while Arka runs. Null on a PC.
  static Stream<PhoneState>? get states => phoneHasCalls ? PhoneState.stream : null;

  // ------------------------------------------------------------ kept on this phone

  static Future<SharedPreferences?> _prefs() async {
    if (!phoneHasCalls) return null;
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  /// When the call log was last looked at for this person on this phone.
  static Future<DateTime?> lastScan(String staffId) async {
    final ms = (await _prefs())?.getInt('$_lastScanKey.$staffId');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  static Future<int?> lastMatched(String staffId) async => (await _prefs())?.getInt('$_lastMatchedKey.$staffId');

  static Future<void> setLastScan(String staffId, DateTime at, {required int matched}) async {
    final p = await _prefs();
    await p?.setInt('$_lastScanKey.$staffId', at.millisecondsSinceEpoch);
    await p?.setInt('$_lastMatchedKey.$staffId', matched);
  }

  /// The office SIM's account id (a setting of this phone, whoever signs in); null for every SIM.
  static Future<String?> officeSim() async => (await _prefs())?.getString(_officeSimKey);

  static Future<void> setOfficeSim(String? id) async {
    final p = await _prefs();
    if (id == null) {
      await p?.remove(_officeSimKey);
    } else {
      await p?.setString(_officeSimKey, id);
    }
  }

  /// Whether the first-open question about calls was already put (asked once, whatever the answer). A PC
  /// never asks.
  static Future<bool> askedOnce() async {
    final p = await _prefs();
    if (p == null) return true;
    return p.getBool(_askedKey) ?? false;
  }

  static Future<void> setAskedOnce() async {
    final p = await _prefs();
    await p?.setBool(_askedKey, true);
  }

  /// Everything the setup page shows, read fresh.
  static Future<PhoneCallsStatus> status({String? staffId}) async {
    if (!phoneHasCalls) return PhoneCallsStatus.none;
    final calls = await callsAccess();
    final results = await Future.wait<Object?>([
      notificationsAccess(),
      batteryAccess(),
      officeSim(),
      staffId == null ? Future<DateTime?>.value() : lastScan(staffId),
      staffId == null ? Future<int?>.value() : lastMatched(staffId),
      calls == Access.allowed ? simsSeen().catchError((Object _) => const <SimCard>[]) : Future.value(const <SimCard>[]),
    ]);
    return PhoneCallsStatus(
      hasCalls: true,
      calls: calls,
      notifications: results[0] as Access,
      battery: results[1] as Access,
      officeSim: results[2] as String?,
      lastScan: results[3] as DateTime?,
      lastMatched: results[4] as int?,
      sims: results[5] as List<SimCard>,
    );
  }
}

/// A call log entry as Arka reads it; null for kinds Arka does not count (voicemail, blocked, answered on
/// another device) and entries without a number or time.
PhoneCall? phoneCallOf(CallLogEntry e) {
  final id = e.id;
  final number = e.number;
  final at = e.timestamp;
  if (id == null || number == null || at == null) return null;
  final direction = switch (e.callType) {
    CallType.outgoing || CallType.wifiOutgoing => CallDirection.outgoing,
    CallType.incoming || CallType.wifiIncoming => CallDirection.incoming,
    CallType.missed => CallDirection.missed,
    CallType.rejected => CallDirection.rejected,
    _ => null,
  };
  if (direction == null) return null;
  return PhoneCall(
    deviceId: id,
    number: number,
    direction: direction,
    startedAt: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
    seconds: e.duration ?? 0,
    sim: e.simDisplayName,
    accountId: e.phoneAccountId,
  );
}

/// The setup page's status, read again when the page asks (after a permission, a SIM choice, a look).
final phoneCallsStatusProvider = FutureProvider.autoDispose.family<PhoneCallsStatus, String?>((ref, staffId) {
  return PhoneCalls.status(staffId: staffId);
});
