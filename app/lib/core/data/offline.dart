import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Field work without a network (docs/build-15.md, 3.2; testing note 47): on a roof, in a basement or at
/// a bank, the phone still opens the day's work and saves what was done, and sends it when the network
/// returns.
///
/// - [OfflineCache]: the last good copy of a screen's data, kept on the device as JSON, so My Day and the
///   day's job pages open with no network. A provider reads the server first and falls back to the copy.
/// - [Outbox]: actions saved on the device while offline (a step Done with its photos), sent in order when
///   the network returns. Each module registers how one kind is sent, with its own repository.
///
/// The public names here are the contract; the my-day part of Build 15 owns the inside.

/// Whether an error means "no network" (so the action waits in the outbox) rather than a refusal from the
/// database (which is shown to the person at once).
bool isOfflineError(Object error) {
  if (error is SocketException || error is TimeoutException || error is HttpException) return true;
  final text = error.toString();
  return text.contains('SocketException') ||
      text.contains('Failed host lookup') ||
      text.contains('Connection refused') ||
      text.contains('Connection reset') ||
      text.contains('Network is unreachable') ||
      text.contains('ClientException');
}

Future<Directory?> _home() async {
  try {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}arka_offline');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  } catch (_) {
    return null; // tests and screenshots: no folder, everything stays in memory
  }
}

String _safe(String key) => key.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');

/// The last good copy of a screen's data.
class OfflineCache {
  OfflineCache();

  final _memory = <String, Object?>{};

  /// Keeps [json] (anything jsonEncode takes) under [key], such as `my_day` or `job:<id>`.
  Future<void> put(String key, Object? json) async {
    _memory[key] = json;
    final dir = await _home();
    if (dir == null) return;
    try {
      final file = File('${dir.path}${Platform.pathSeparator}cache_${_safe(key)}.json');
      await file.writeAsString(jsonEncode({'at': DateTime.now().toUtc().toIso8601String(), 'data': json}));
    } catch (_) {
      // a full disk must never break a screen
    }
  }

  /// The copy under [key] and when it was saved; null when there is none.
  Future<({Object? data, DateTime at})?> get(String key) async {
    final dir = await _home();
    if (dir == null) {
      return _memory.containsKey(key) ? (data: _memory[key], at: DateTime.now()) : null;
    }
    try {
      final file = File('${dir.path}${Platform.pathSeparator}cache_${_safe(key)}.json');
      if (!await file.exists()) return null;
      final m = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      return (data: m['data'], at: DateTime.tryParse('${m['at']}')?.toLocal() ?? DateTime.now());
    } catch (_) {
      return null;
    }
  }
}

/// One action waiting on the device.
@immutable
class OutboxItem {
  const OutboxItem({
    required this.id,
    required this.kind,
    required this.payload,
    required this.files,
    required this.createdAt,
    this.attempts = 0,
    this.error,
  });

  final String id;

  /// What it is, such as `job_step_done`; its sender is registered with [Outbox.register].
  final String kind;

  /// What the sender needs, as JSON.
  final Map<String, dynamic> payload;

  /// Local files that go with it (photos taken offline), uploaded by the sender before the action.
  final List<String> files;
  final DateTime createdAt;
  final int attempts;

  /// The database's refusal, when it refused (the item then stops waiting and shows the reason).
  final String? error;

  bool get refused => error != null;

  OutboxItem copyWith({int? attempts, String? error}) => OutboxItem(
        id: id,
        kind: kind,
        payload: payload,
        files: files,
        createdAt: createdAt,
        attempts: attempts ?? this.attempts,
        error: error ?? this.error,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'payload': payload,
        'files': files,
        'created_at': createdAt.toUtc().toIso8601String(),
        'attempts': attempts,
        if (error != null) 'error': error,
      };

  static OutboxItem fromJson(Map<String, dynamic> m) => OutboxItem(
        id: '${m['id']}',
        kind: '${m['kind']}',
        payload: Map<String, dynamic>.from(m['payload'] as Map),
        files: [for (final f in (m['files'] as List? ?? const [])) '$f'],
        createdAt: DateTime.tryParse('${m['created_at']}') ?? DateTime.now(),
        attempts: (m['attempts'] as num?)?.toInt() ?? 0,
        error: m['error'] as String?,
      );
}

typedef OutboxSender = Future<void> Function(OutboxItem item);

/// Actions saved while offline, sent in order when the network returns.
class Outbox {
  Outbox();

  final _senders = <String, OutboxSender>{};
  final ValueNotifier<List<OutboxItem>> waiting = ValueNotifier(const []);
  bool _loaded = false;
  Future<void>? _flushing;
  Timer? _retry;

  /// How items of [kind] are sent. A sender throws [isOfflineError] errors to keep the item waiting, and
  /// any other error to mark it refused.
  void register(String kind, OutboxSender send) => _senders[kind] = send;

  /// The folder for files that go with an item (photos taken offline); null in tests.
  Future<Directory?> filesFolder(String itemId) async {
    final dir = await _home();
    if (dir == null) return null;
    final f = Directory('${dir.path}${Platform.pathSeparator}outbox_${_safe(itemId)}');
    if (!await f.exists()) await f.create(recursive: true);
    return f;
  }

  /// Saves an action to send later, and tries to send at once.
  Future<OutboxItem> add(String kind, Map<String, dynamic> payload, {List<String> files = const []}) async {
    await _load();
    final item = OutboxItem(
      id: '${DateTime.now().microsecondsSinceEpoch}',
      kind: kind,
      payload: payload,
      files: files,
      createdAt: DateTime.now(),
    );
    waiting.value = [...waiting.value, item];
    await _save();
    unawaited(flush());
    return item;
  }

  /// Takes a refused item off the list (the person saw why and will redo it).
  Future<void> dismiss(String id) async {
    await _load();
    waiting.value = [for (final i in waiting.value) if (i.id != id) i];
    await _save();
    await _deleteFiles(id);
  }

  /// Sends the waiting items in order; stops at the first one that finds no network.
  Future<void> flush() {
    return _flushing ??= _flush().whenComplete(() => _flushing = null);
  }

  Future<void> _flush() async {
    await _load();
    for (final item in [...waiting.value]) {
      if (item.refused) continue;
      final send = _senders[item.kind];
      if (send == null) continue; // its module has not started yet
      try {
        await send(item);
        waiting.value = [for (final i in waiting.value) if (i.id != item.id) i];
        await _save();
        await _deleteFiles(item.id);
      } catch (e) {
        if (isOfflineError(e)) {
          _replace(item.copyWith(attempts: item.attempts + 1));
          await _save();
          _retry?.cancel();
          _retry = Timer(const Duration(minutes: 1), () => unawaited(flush()));
          return;
        }
        _replace(item.copyWith(attempts: item.attempts + 1, error: '$e'));
        await _save();
      }
    }
  }

  void _replace(OutboxItem item) {
    waiting.value = [for (final i in waiting.value) i.id == item.id ? item : i];
  }

  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    final dir = await _home();
    if (dir == null) return;
    try {
      final file = File('${dir.path}${Platform.pathSeparator}outbox.json');
      if (!await file.exists()) return;
      final list = jsonDecode(await file.readAsString()) as List;
      waiting.value = [for (final m in list) OutboxItem.fromJson(Map<String, dynamic>.from(m as Map))];
    } catch (_) {
      // a damaged file starts an empty outbox rather than blocking the app
    }
  }

  Future<void> _save() async {
    final dir = await _home();
    if (dir == null) return;
    try {
      final file = File('${dir.path}${Platform.pathSeparator}outbox.json');
      await file.writeAsString(jsonEncode([for (final i in waiting.value) i.toJson()]));
    } catch (_) {}
  }

  Future<void> _deleteFiles(String id) async {
    final dir = await _home();
    if (dir == null) return;
    try {
      final f = Directory('${dir.path}${Platform.pathSeparator}outbox_${_safe(id)}');
      if (await f.exists()) await f.delete(recursive: true);
    } catch (_) {}
  }

  void dispose() {
    _retry?.cancel();
    waiting.dispose();
  }
}

final offlineCacheProvider = Provider<OfflineCache>((ref) => OfflineCache());

final outboxProvider = Provider<Outbox>((ref) {
  final box = Outbox();
  ref.onDispose(box.dispose);
  return box;
});
