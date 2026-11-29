import 'dart:async';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../../app/env.dart';
import '../../core/data/offline.dart';
import 'update_check.dart';

/// One-tap updates (note 48; docs/build-15.md, 5.4). On opening (and on coming back to the front after 6
/// hours) Arka reads the "Latest test build" release on GitHub; when its "Build N" is newer than Env.build the
/// shell says "New build, tap to update". A tap installs it:
///
/// - Android: ota_update downloads arka-android.apk (checked against GitHub's SHA-256) and hands it to
///   Android's package installer, which asks "Update this app?". A failure is said plainly; a different
///   signing key means the old Arka has to be uninstalled once.
/// - Windows: arka-windows.zip is downloaded and unpacked beside the app's folder (package archive); a small
///   script waits for Arka to close, copies the new build over the app's folder, and starts it.
///
/// A build without a number (made by hand or by a check run) is never offered an update.

/// Where an update stands.
enum UpdateStep {
  /// Not looked yet, or looking.
  idle,

  /// The installed build is the latest.
  upToDate,

  /// A newer build is out: "New build, tap to update".
  ready,

  /// Downloading it ([UpdateState.progress]).
  downloading,

  /// Android's installer has it; it asks the person.
  installing,

  /// Windows: Arka closes and the script starts the new build.
  restarting,

  /// It did not work ([UpdateState.problem] says why).
  failed,
}

@immutable
class UpdateState {
  const UpdateState({this.step = UpdateStep.idle, this.release, this.progress, this.problem, this.signing = false, this.checkedAt, this.lastResult});

  final UpdateStep step;

  /// The latest release, once read.
  final LatestRelease? release;

  /// 0 to 1 while downloading, when the size is known.
  final double? progress;

  /// Why it failed, in plain words.
  final String? problem;

  /// The failure is a different signing key: Android needs the old Arka uninstalled once.
  final bool signing;

  final DateTime? checkedAt;

  /// How the last Windows update went, read once at the start ("Arka is now Build 16").
  final ({bool ok, int? build})? lastResult;

  int? get latest => release?.build;

  bool get offered => step == UpdateStep.ready || step == UpdateStep.failed || step == UpdateStep.downloading || step == UpdateStep.installing || step == UpdateStep.restarting;

  UpdateState copyWith({
    UpdateStep? step,
    LatestRelease? release,
    double? progress,
    bool clearProgress = false,
    String? problem,
    bool clearProblem = false,
    bool? signing,
    DateTime? checkedAt,
    ({bool ok, int? build})? lastResult,
    bool clearResult = false,
  }) =>
      UpdateState(
        step: step ?? this.step,
        release: release ?? this.release,
        progress: clearProgress ? null : (progress ?? this.progress),
        problem: clearProblem ? null : (problem ?? this.problem),
        signing: signing ?? this.signing,
        checkedAt: checkedAt ?? this.checkedAt,
        lastResult: clearResult ? null : (lastResult ?? this.lastResult),
      );
}

/// Whether this device installs updates itself: Android phones and Windows PCs.
bool get updatesOnThisDevice => !kIsWeb && (Platform.isAndroid || Platform.isWindows);

/// Looks again on coming back to the front only this long after the last look.
const Duration recheckAfter = Duration(hours: 6);

class UpdateController {
  /// [installed] is the build number of this app (Env.build); [client] reads GitHub; [device] says whether
  /// this device installs updates itself (tests pass false).
  UpdateController({String? installed, http.Client? client, bool? device})
      : _installed = installedBuild(installed ?? Env.build),
        _client = client,
        _device = device ?? updatesOnThisDevice;

  final int? _installed;
  final http.Client? _client;
  final bool _device;

  final ValueNotifier<UpdateState> state = ValueNotifier(const UpdateState());

  /// The person said Not now: the offer waits until the next opening.
  final ValueNotifier<bool> dismissed = ValueNotifier(false);

  Future<void>? _checking;
  StreamSubscription<OtaEvent>? _ota;

  int? get installed => _installed;

  /// Whether this build can be compared with the latest (it has a number).
  bool get numbered => _installed != null;

  /// Looks at GitHub now ([force]), or when the last look is older than [recheckAfter]. Never while an update
  /// runs. No network or a refusal from GitHub leaves things as they were.
  Future<void> check({bool force = false}) {
    if (!_device || !numbered) return Future.value();
    final s = state.value;
    if (s.step == UpdateStep.downloading || s.step == UpdateStep.installing || s.step == UpdateStep.restarting) return Future.value();
    final at = s.checkedAt;
    if (!force && at != null && DateTime.now().difference(at) < recheckAfter) return Future.value();
    return _checking ??= _look().whenComplete(() => _checking = null);
  }

  /// The release through Arka's server (signed download links), else GitHub's public API.
  Future<LatestRelease> _fetch(http.Client client) {
    String? session;
    try {
      session = Supabase.instance.client.auth.currentSession?.accessToken;
    } catch (_) {
      // Supabase is not started (a test): GitHub only
    }
    return fetchLatestReleaseFor(client, base: Env.supabaseUrl, key: Env.supabaseKey, session: session);
  }

  Future<void> _look() async {
    final client = _client ?? http.Client();
    try {
      final r = await _fetch(client);
      final newer = isNewerBuild(latest: r.build, installed: _installed) && (Platform.isAndroid ? r.apk != null : r.zip != null);
      state.value = state.value.copyWith(
        step: newer ? UpdateStep.ready : UpdateStep.upToDate,
        release: r,
        checkedAt: DateTime.now(),
        clearProblem: true,
        clearProgress: true,
      );
    } catch (_) {
      // no network, or GitHub said no for now: look again on the next opening
    } finally {
      if (_client == null) client.close();
    }
  }

  /// Reads how the last Windows update went (the script's result file), once at the start, and forgets it.
  Future<void> readLastResult() async {
    if (!_device || !Platform.isWindows) return;
    try {
      final f = await _resultFile();
      if (!await f.exists()) return;
      final r = readUpdateResult(await f.readAsString());
      await f.delete();
      if (r != null) state.value = state.value.copyWith(lastResult: r);
    } catch (_) {}
  }

  void forgetLastResult() => state.value = state.value.copyWith(clearResult: true);

  void dismiss() => dismissed.value = true;

  /// Installs the latest build.
  Future<void> install({bool installerScreen = false}) async {
    final last = state.value.release;
    if (last == null || !_device) return;
    var r = last;
    // the download links are signed for a few minutes only: read the release again just before
    final client = _client ?? http.Client();
    try {
      r = await _fetch(client);
      state.value = state.value.copyWith(release: r);
    } catch (_) {
      // keep the links of the last look
    } finally {
      if (_client == null) client.close();
    }
    if (Platform.isAndroid) return _installAndroid(r, packageInstaller: !installerScreen);
    if (Platform.isWindows) return _installWindows(r);
  }

  void _fail(String words, {bool signing = false}) =>
      state.value = state.value.copyWith(step: UpdateStep.failed, problem: words, signing: signing, clearProgress: true);

  // ------------------------------------------------------------ Android

  /// ota_update downloads the APK into Arka's own folder and opens Android's installer. With the package
  /// installer (the default) Android reports back, so a refusal (a different signing key) is said plainly;
  /// [packageInstaller] false uses the installer screen, the older way, for phones where the first fails.
  Future<void> _installAndroid(LatestRelease r, {required bool packageInstaller}) async {
    final apk = r.apk;
    if (apk == null) return _fail('This release has no Android build. Open the download page.');
    await _ota?.cancel();
    state.value = state.value.copyWith(step: UpdateStep.downloading, progress: 0, clearProblem: true, signing: false);
    try {
      _ota = OtaUpdate()
          .execute(
            apk.url,
            destinationFilename: 'arka-build-${r.build ?? 'new'}.apk',
            sha256checksum: apk.sha256,
            usePackageInstaller: packageInstaller,
          )
          .listen(
            (e) => _onOta(e, r),
            onError: (Object e) => _fail('The update did not start: $e'),
          );
    } catch (e) {
      _fail('The update did not start: $e');
    }
  }

  void _onOta(OtaEvent e, LatestRelease r) {
    switch (e.status) {
      case OtaStatus.DOWNLOADING:
        final pct = double.tryParse('${e.value}'.trim());
        state.value = state.value.copyWith(step: UpdateStep.downloading, progress: pct == null ? null : (pct / 100).clamp(0.0, 1.0));
      case OtaStatus.INSTALLING:
        state.value = state.value.copyWith(step: UpdateStep.installing, clearProgress: true);
      case OtaStatus.INSTALLATION_DONE:
        // Android replaces Arka and closes it; this shows only if it has not yet
        state.value = state.value.copyWith(step: UpdateStep.installing, clearProgress: true);
      case OtaStatus.INSTALLATION_ERROR:
        final f = installFailureWords(e.value, build: r.build);
        _fail(f.words, signing: f.signing);
      case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
        _fail('Android did not let Arka install apps. Allow "Install unknown apps" for Arka when Android asks, or in Settings, then tap Update again.');
      case OtaStatus.DOWNLOAD_ERROR:
        _fail('The download stopped. Check the network and tap Update again.');
      case OtaStatus.CHECKSUM_ERROR:
        _fail('The download came damaged. Tap Update to download it again.');
      case OtaStatus.ALREADY_RUNNING_ERROR:
        break; // the first one goes on
      case OtaStatus.CANCELED:
        state.value = state.value.copyWith(step: UpdateStep.ready, clearProgress: true);
      case OtaStatus.INTERNAL_ERROR:
        final f = installFailureWords(e.value, build: r.build);
        _fail(f.signing ? f.words : 'The update did not go through (${e.value ?? 'no reason given'}). Tap Update again, or use the download page.', signing: f.signing);
    }
  }

  // ------------------------------------------------------------ Windows

  Future<File> _resultFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}update_result.txt');
  }

  /// Downloads arka-windows.zip, unpacks it beside the app's folder (or in the temporary folder when that
  /// cannot be written), and hands over to the script, which waits for Arka to close.
  Future<void> _installWindows(LatestRelease r) async {
    final zip = r.zip;
    final build = r.build;
    if (zip == null || build == null) return _fail('This release has no Windows build. Open the download page.');
    state.value = state.value.copyWith(step: UpdateStep.downloading, progress: 0, clearProblem: true, signing: false);
    try {
      final exe = File(Platform.resolvedExecutable);
      final appDir = exe.parent;
      final stage = await _stageFolder(appDir, build);
      final zipFile = File('${stage.path}\\$windowsAsset');
      await _download(zip, zipFile);
      state.value = state.value.copyWith(step: UpdateStep.installing, clearProgress: true);
      final unpacked = Directory('${stage.path}\\unpacked');
      await compute(_unzip, [zipFile.path, unpacked.path]);
      final newExe = await _findExe(unpacked, exe.uri.pathSegments.last);
      if (newExe == null) return _fail('The download has no ${exe.uri.pathSegments.last} in it. Open the download page and unzip it by hand.');
      final result = await _resultFile();
      final script = File('${Directory.systemTemp.path}\\arka-update-$build.cmd');
      await script.writeAsString(
        windowsUpdateScript(
          pid: pid,
          exeName: exe.uri.pathSegments.last,
          from: _bare(newExe.parent.path),
          to: _bare(appDir.path),
          stage: _bare(stage.path),
          result: result.path,
          build: build,
        ),
        flush: true,
      );
      // `call` keeps the script's path whole whatever its folder names hold
      await Process.start('cmd.exe', ['/d', '/c', 'call', script.path], mode: ProcessStartMode.detached, workingDirectory: Directory.systemTemp.path);
      state.value = state.value.copyWith(step: UpdateStep.restarting);
      // the script waits for this Arka to close, then puts the new one in place and starts it
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      exit(0);
    } on FileSystemException catch (e) {
      _fail('Windows did not let Arka write the new build (${e.path ?? e.message}). Open the download page, unzip it and replace the Arka folder by hand this once.');
    } catch (e) {
      _fail(isOfflineError(e) ? 'The download stopped. Check the network and tap Update again.' : 'The update did not go through ($e). Open the download page and unzip it by hand.');
    }
  }

  /// "Arka update 16" beside the app's folder, else in the temporary folder.
  Future<Directory> _stageFolder(Directory appDir, int build) async {
    for (final base in [appDir.parent.path, Directory.systemTemp.path]) {
      final d = Directory('$base\\Arka update $build');
      try {
        if (await d.exists()) await d.delete(recursive: true);
        await d.create(recursive: true);
        final probe = File('${d.path}\\.write');
        await probe.writeAsString('ok');
        await probe.delete();
        return d;
      } catch (_) {
        // not writable here: the next place
      }
    }
    throw const FileSystemException('no folder to unpack into');
  }

  Future<void> _download(ReleaseFile f, File to) async {
    final client = _client ?? http.Client();
    try {
      final res = await client.send(http.Request('GET', Uri.parse(f.url))).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw http.ClientException('GitHub answered ${res.statusCode}', Uri.parse(f.url));
      final total = res.contentLength ?? f.size;
      final sink = to.openWrite();
      var got = 0;
      try {
        await for (final chunk in res.stream.timeout(const Duration(seconds: 60))) {
          sink.add(chunk);
          got += chunk.length;
          if (total != null && total > 0) state.value = state.value.copyWith(progress: (got / total).clamp(0.0, 1.0));
        }
      } finally {
        await sink.close();
      }
      if (f.size != null && got != f.size) throw http.ClientException('the download stopped at $got of ${f.size} bytes', Uri.parse(f.url));
    } finally {
      if (_client == null) client.close();
    }
  }

  /// The new arka.exe in the unpacked folder (the zip holds an Arka folder), two levels down at most.
  Future<File?> _findExe(Directory root, String name) async {
    final want = name.toLowerCase();
    await for (final e in root.list(recursive: true, followLinks: false)) {
      if (e is! File) continue;
      final rel = e.path.substring(root.path.length).split(RegExp(r'[\\/]')).where((s) => s.isNotEmpty).toList();
      if (rel.length <= 2 && rel.last.toLowerCase() == want) return e;
    }
    return null;
  }

  static String _bare(String path) => path.replaceAll(RegExp(r'[\\/]+$'), '');

  void dispose() {
    _ota?.cancel();
    state.dispose();
    dismissed.dispose();
  }
}

/// Unpacks a zip ([paths]: the zip, the folder) away from the screen's isolate, so the page keeps moving.
Future<void> _unzip(List<String> paths) async {
  await extractFileToDisk(paths[0], paths[1]);
}

/// The app's update controller: the shell looks on opening and shows the offer.
final updateControllerProvider = Provider<UpdateController>((ref) {
  final c = UpdateController();
  ref.onDispose(c.dispose);
  return c;
});
