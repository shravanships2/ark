import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'live.dart';

/// Field work without a network (docs/build-15.md, 3.1; testing note 47): on a roof, in a basement or at
/// a bank, the phone still opens the day's work and saves what was done, and sends it when the network
/// returns.
///
/// - [OfflineCache]: the last good copy of a screen's data, kept on the device as JSON, so My Day and the
///   day's job pages open with no network. A provider reads the server first and falls back to the copy.
/// - [Outbox]: actions saved on the device while offline (a step Done with its photos), sent in order when
///   the network returns. Each module registers how one kind is sent, with its own repository.
///
/// The public names here are the contract; the my-day part of Build 15 owns the inside. Both keep their
/// files in the app's support folder (`arka_offline`), written whole to a temporary file and then renamed,
/// so a phone that dies mid-write keeps the copy before. Tests and screenshots have no folder, so
/// everything stays in memory.
///
/// When the outbox sends: at once when an item is saved or its sender is registered; again when the app
/// comes back to the front and when the live feed reconnects (both are a resync of [liveHubProvider]); and
/// on a timer while items wait after a try that found no network (1 minute, then longer, up to 5).

/// Whether an error means "no network" (so the action waits in the outbox) rather than a refusal from the
/// database (which is shown to the person at once). A server that is busy or down for a moment, and a
/// login that needs refreshing after a long time offline, count as no network too: trying again later
/// sends it, so the person's work is never thrown away for them.
bool isOfflineError(Object error) {
  if (error is SocketException || error is TimeoutException || error is HttpException || error is HandshakeException) return true;
  if (error is PostgrestException && _temporaryCode(error.code)) return true;
  final text = error.toString();
  return _offlineSigns.any(text.contains);
}

/// The words the network errors of dart:io, package:http and Supabase's clients carry.
const List<String> _offlineSigns = [
  'SocketException',
  'Failed host lookup',
  'Connection refused',
  'Connection reset',
  'Connection closed',
  'Connection timed out',
  'Network is unreachable',
  'No address associated',
  'Software caused connection abort',
  'ClientException',
  'HandshakeException',
  'TimeoutException',
  'AuthRetryableFetchException',
  'JWT expired',
];

/// PostgREST and gateway codes that pass by themselves: an expired login (PGRST301), a timeout (408), too
/// many requests (429) and a server error (5xx).
bool _temporaryCode(String? code) {
  if (code == null) return false;
  if (code == 'PGRST301' || code == '408' || code == '429') return true;
  final n = int.tryParse(code);
  return n != null && n >= 500 && n <= 599;
}

Future<Directory?>? _defaultHome;

Future<Directory?> _openHome() async {
  try {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}arka_offline');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  } catch (_) {
    return null; // tests and screenshots: no folder, everything stays in memory
  }
}

/// The folder the copies and the outbox live in: [given] in tests, else the app's support folder (looked
/// up once).
Future<Directory?> _home(Directory? given) => given != null ? Future.value(given) : (_defaultHome ??= _openHome());

String _safe(String key) => key.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');

String _join(Directory dir, String name) => '${dir.path}${Platform.pathSeparator}$name';

/// Writes [text] to [file] in one piece: a temporary file first, then a rename over the old one.
Future<void> _writeWhole(File file, String text) async {
  final tmp = File('${file.path}.tmp');
  await tmp.writeAsString(text, flush: true);
  await tmp.rename(file.path);
}

String? _encodeOrNull(Object? json) {
  try {
    return jsonEncode(json);
  } catch (_) {
    return null;
  }
}

/// The signed-in login on this device, when Supabase is set up; null in tests and when signed out.
String? _currentLogin() {
  try {
    return Supabase.instance.client.auth.currentUser?.id;
  } catch (_) {
    return null;
  }
}

/// Sign-ins and sign-outs on this device; nothing in tests.
Stream<Object?> _loginChanges() {
  try {
    return Supabase.instance.client.auth.onAuthStateChange.map((s) => s.session?.user.id);
  } catch (_) {
    return const Stream.empty();
  }
}

/// The last good copy of a screen's data.
class OfflineCache {
  /// [dir] is for tests; the app keeps its copies in the support folder.
  OfflineCache({Directory? dir}) : _dir = dir;

  final Directory? _dir;
  final _memory = <String, ({Object? data, DateTime at})>{};
  final _writes = <String, Future<void>>{};

  /// Keeps [json] (anything jsonEncode takes) under [key], such as `my_day` or `job:<id>`.
  Future<void> put(String key, Object? json) async {
    final at = DateTime.now();
    _memory[key] = (data: json, at: at);
    final dir = await _home(_dir);
    if (dir == null) return;
    final text = _encodeOrNull({'at': at.toUtc().toIso8601String(), 'data': json});
    if (text == null) return; // not JSON: the copy stays in memory for this run only
    final file = File(_join(dir, 'cache_${_safe(key)}.json'));
    // one write at a time per key, the newest last
    final next = (_writes[key] ?? Future<void>.value()).then((_) async {
      try {
        await _writeWhole(file, text);
      } catch (_) {
        // a full disk must never break a screen
      }
    });
    _writes[key] = next;
    await next;
  }

  /// The copy under [key] and when it was saved; null when there is none.
  Future<({Object? data, DateTime at})?> get(String key) async {
    final kept = _memory[key];
    if (kept != null) return kept;
    final dir = await _home(_dir);
    if (dir == null) return null;
    try {
      final file = File(_join(dir, 'cache_${_safe(key)}.json'));
      if (!await file.exists()) return null;
      final m = jsonDecode(await file.readAsString());
      if (m is! Map) return null;
      final hit = (data: m['data'], at: DateTime.tryParse('${m['at']}')?.toLocal() ?? DateTime.now());
      _memory[key] = hit;
      return hit;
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
    this.owner,
  });

  final String id;

  /// What it is, such as `job_step_done`; its sender is registered with [Outbox.register].
  final String kind;

  /// What the sender needs, as JSON. A `title` in it is what the waiting list shows.
  final Map<String, dynamic> payload;

  /// Local files that go with it (photos taken offline), uploaded by the sender before the action.
  final List<String> files;
  final DateTime createdAt;
  final int attempts;

  /// The database's refusal, when it refused (the item then stops waiting and shows the reason).
  final String? error;

  /// The login that saved it. Only that login sends it, so a shared phone never sends one person's work
  /// as another's.
  final String? owner;

  bool get refused => error != null;

  OutboxItem copyWith({int? attempts, String? error}) => OutboxItem(
        id: id,
        kind: kind,
        payload: payload,
        files: files,
        createdAt: createdAt,
        attempts: attempts ?? this.attempts,
        error: error ?? this.error,
        owner: owner,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'payload': payload,
        'files': files,
        'created_at': createdAt.toUtc().toIso8601String(),
        'attempts': attempts,
        if (error != null) 'error': error,
        if (owner != null) 'owner': owner,
      };

  static OutboxItem fromJson(Map<String, dynamic> m) => OutboxItem(
        id: '${m['id']}',
        kind: '${m['kind']}',
        payload: Map<String, dynamic>.from(m['payload'] as Map),
        files: [for (final f in (m['files'] as List? ?? const [])) '$f'],
        createdAt: DateTime.tryParse('${m['created_at']}')?.toLocal() ?? DateTime.now(),
        attempts: (m['attempts'] as num?)?.toInt() ?? 0,
        error: m['error'] as String?,
        owner: m['owner'] as String?,
      );
}

typedef OutboxSender = Future<void> Function(OutboxItem item);

/// How long to wait before the next round after [attempts] tries that found no network: 1 minute after
/// the first, one more minute each time, 5 minutes at most.
Duration outboxRetryDelay(int attempts, {Duration step = const Duration(minutes: 1)}) {
  final n = attempts < 1 ? 1 : (attempts > 5 ? 5 : attempts);
  return step * n;
}

/// Actions saved while offline, sent in order when the network returns.
///
/// The order: items go in the order they were saved. One that finds no network ends the round, so
/// nothing saved after it overtakes it, and the next round starts on a timer ([outboxRetryDelay]) or at
/// once when the app comes back to the front or the live feed reconnects (the app calls [flush]). A
/// refusal marks that item with the reason and the round goes on. An item whose kind has no sender yet
/// (its module has not started), or that another login saved, keeps its place and waits.
class Outbox {
  /// [dir], [login] and [loginChanges] are for tests: the folder the list is kept in, who is signed in, and
  /// their sign-ins. [retryAfter] is the first wait after a try that found no network.
  Outbox({
    Directory? dir,
    String? Function()? login,
    Stream<Object?>? loginChanges,
    this.retryAfter = const Duration(minutes: 1),
  })  : _dir = dir,
        _login = login ?? _currentLogin {
    // another person signed in on this phone: their own items show and go, the others' wait
    _logins = (loginChanges ?? _loginChanges()).listen((_) {
      _set([...waiting.value]);
      unawaited(flush());
    });
  }

  final Directory? _dir;
  final String? Function() _login;
  StreamSubscription<Object?>? _logins;

  /// How long after a send that found no network the next round starts by itself (then longer, see
  /// [outboxRetryDelay]).
  final Duration retryAfter;

  final _senders = <String, OutboxSender>{};
  final ValueNotifier<List<OutboxItem>> waiting = ValueNotifier(const []);
  Future<void>? _loading;
  Future<void>? _flushing;
  bool _again = false;
  bool _disposed = false;
  Timer? _retry;
  int _seq = 0;

  /// The signed-in login, as items are stamped with it.
  String? get currentOwner => _login();

  /// When the next round starts by itself, while one is set (for tests and the waiting list).
  DateTime? get nextTry => _nextTry;
  DateTime? _nextTry;

  /// The items [owner] may see and send: their own, and any saved without a login (tests).
  List<OutboxItem> waitingFor(String? owner) => [
        for (final i in waiting.value)
          if (i.owner == null || i.owner == owner) i,
      ];

  /// How items of [kind] are sent. A sender throws [isOfflineError] errors to keep the item waiting, and
  /// any other error to mark it refused. Items of that kind saved earlier are sent now.
  void register(String kind, OutboxSender send) {
    _senders[kind] = send;
    unawaited(flush());
  }

  /// The folder for files that go with an item (photos taken offline); null in tests.
  Future<Directory?> filesFolder(String itemId) async {
    final dir = await _home(_dir);
    if (dir == null) return null;
    final f = Directory(_join(dir, 'outbox_${_safe(itemId)}'));
    if (!await f.exists()) await f.create(recursive: true);
    return f;
  }

  /// Saves an action to send later, and tries to send at once.
  Future<OutboxItem> add(String kind, Map<String, dynamic> payload, {List<String> files = const []}) async {
    await _load();
    final item = OutboxItem(
      id: '${DateTime.now().microsecondsSinceEpoch}-${_seq++}',
      kind: kind,
      payload: payload,
      files: files,
      createdAt: DateTime.now(),
      owner: _login(),
    );
    _set([...waiting.value, item]);
    await _save();
    unawaited(flush());
    return item;
  }

  /// Takes a refused item off the list (the person saw why and will redo it).
  Future<void> dismiss(String id) async {
    await _load();
    final gone = [for (final i in waiting.value) if (i.id == id) i];
    _set([for (final i in waiting.value) if (i.id != id) i]);
    await _save();
    for (final i in gone) {
      await _deleteFiles(i);
    }
  }

  /// Sends the waiting items in order; stops at the first one that finds no network. A flush asked for
  /// while one runs makes that one go round once more, so an item saved meanwhile is not left behind.
  Future<void> flush() {
    if (_disposed) return Future.value();
    final running = _flushing;
    if (running != null) {
      _again = true;
      return running;
    }
    final run = _flushAll().whenComplete(() => _flushing = null);
    _flushing = run;
    return run;
  }

  Future<void> _flushAll() async {
    await _load();
    do {
      _again = false;
      await _round();
    } while (_again && !_disposed);
  }

  Future<void> _round() async {
    final tried = <String>{};
    while (!_disposed) {
      final me = _login();
      OutboxItem? next;
      for (final i in waiting.value) {
        if (i.refused || tried.contains(i.id) || !_senders.containsKey(i.kind)) continue;
        if (i.owner != null && i.owner != me) continue;
        next = i;
        break;
      }
      if (next == null) return;
      tried.add(next.id);
      try {
        await _senders[next.kind]!(next);
        _set([for (final i in waiting.value) if (i.id != next.id) i]);
        await _save();
        await _deleteFiles(next);
      } catch (e) {
        if (isOfflineError(e)) {
          final again = next.copyWith(attempts: next.attempts + 1);
          _replace(again);
          await _save();
          _schedule(outboxRetryDelay(again.attempts, step: retryAfter));
          return; // later items wait behind this one
        }
        _replace(next.copyWith(attempts: next.attempts + 1, error: e is PostgrestException ? e.message : '$e'));
        await _save();
      }
    }
  }

  void _schedule(Duration wait) {
    _retry?.cancel();
    if (_disposed) return;
    _nextTry = DateTime.now().add(wait);
    _retry = Timer(wait, () {
      _nextTry = null;
      unawaited(flush());
    });
  }

  void _set(List<OutboxItem> items) {
    if (!_disposed) waiting.value = items;
  }

  void _replace(OutboxItem item) => _set([for (final i in waiting.value) i.id == item.id ? item : i]);

  Future<void> _load() => _loading ??= _readSaved();

  Future<void> _readSaved() async {
    final dir = await _home(_dir);
    if (dir == null) return;
    try {
      final file = File(_join(dir, 'outbox.json'));
      if (!await file.exists()) return;
      final list = jsonDecode(await file.readAsString());
      if (list is! List) return;
      final saved = [for (final m in list) if (m is Map) OutboxItem.fromJson(Map<String, dynamic>.from(m))];
      final ids = {for (final s in saved) s.id};
      // anything saved before the list was read stays after it
      _set([...saved, for (final i in waiting.value) if (!ids.contains(i.id)) i]);
    } catch (_) {
      // a damaged file starts an empty outbox rather than blocking the app
    }
  }

  Future<void> _save() async {
    final dir = await _home(_dir);
    if (dir == null || _disposed) return;
    try {
      await _writeWhole(File(_join(dir, 'outbox.json')), jsonEncode([for (final i in waiting.value) i.toJson()]));
    } catch (_) {}
  }

  /// The item's own folder and the files it listed, once it is sent or taken off the list.
  Future<void> _deleteFiles(OutboxItem item) async {
    final dir = await _home(_dir);
    if (dir == null) return;
    try {
      final own = Directory(_join(dir, 'outbox_${_safe(item.id)}'));
      if (await own.exists()) await own.delete(recursive: true);
      for (final path in item.files) {
        final f = File(path);
        if (!f.path.startsWith(dir.path)) continue; // only what lives in the outbox's own folder
        if (await f.exists()) await f.delete();
        final parent = f.parent;
        if (parent.path != dir.path && await parent.exists() && await parent.list().isEmpty) await parent.delete();
      }
    } catch (_) {}
  }

  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _logins?.cancel();
    waiting.dispose();
  }
}

final offlineCacheProvider = Provider<OfflineCache>((ref) => OfflineCache());

/// The app's outbox. It sends again on every resync of the live feed: the app back in front, and the feed
/// reconnecting when the network returns.
final outboxProvider = Provider<Outbox>((ref) {
  final box = Outbox();
  final resyncs = ref.watch(liveHubProvider).changes.where((c) => c.isResync).listen((_) => unawaited(box.flush()));
  ref.onDispose(() {
    resyncs.cancel();
    box.dispose();
  });
  return box;
});

/// The signed-in person's waiting items, as they change: the "2 waiting to send" mark and its list.
final outboxWaitingProvider = Provider<List<OutboxItem>>((ref) {
  final box = ref.watch(outboxProvider);
  void changed() => ref.invalidateSelf();
  box.waiting.addListener(changed);
  ref.onDispose(() {
    try {
      box.waiting.removeListener(changed);
    } catch (_) {
      // the outbox went first
    }
  });
  return box.waitingFor(box.currentOwner);
});
