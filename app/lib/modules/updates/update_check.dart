import 'dart:convert';

import 'package:http/http.dart' as http;

// One-tap updates (note 48) as plain Dart, so the tests can run it: the "Latest test build" release of the
// repository on GitHub, its build number ("Build N" in the release notes, the run number the build machine
// also gives the app as Env.build), whether it is newer than the build installed, the words for a failed
// install, and the small Windows script that puts a new build in place once Arka has closed.

/// The release every good build on main replaces (.github/workflows/app.yml), read from the public API.
const String latestReleaseApi = 'https://api.github.com/repos/shravanships2/ark/releases/tags/test-latest';

/// The page people open to download a build by hand.
const String latestReleasePage = 'https://github.com/shravanships2/ark/releases/tag/test-latest';

/// The files of a release.
const String androidAsset = 'arka-android.apk';
const String windowsAsset = 'arka-windows.zip';

/// The build number in the release notes: "Build 14, from commit 050a5ae." gives 14.
int? buildInNotes(String? notes) {
  if (notes == null) return null;
  final m = RegExp(r'\bBuild\s+(\d+)\b').firstMatch(notes);
  return m == null ? null : int.tryParse(m.group(1)!);
}

/// The commit in the release notes ("from commit 050a5ae").
String? commitInNotes(String? notes) {
  if (notes == null) return null;
  return RegExp(r'\bcommit\s+([0-9a-f]{7,40})\b').firstMatch(notes)?.group(1);
}

/// The build installed, from Env.build; null for a build without a number (made by hand or by a check run),
/// which is never offered an update.
int? installedBuild(String envBuild) => int.tryParse(envBuild.trim());

/// Whether [latest] is a newer build than [installed]. Unknown on either side is not newer.
bool isNewerBuild({required int? latest, required int? installed}) => latest != null && installed != null && latest > installed;

/// One file of a release.
class ReleaseFile {
  const ReleaseFile({required this.name, required this.url, this.size, this.sha256});

  final String name;
  final String url;

  /// In bytes, as GitHub says.
  final int? size;

  /// The SHA-256 GitHub keeps for the file (its `digest`, "sha256:..."), when it has one.
  final String? sha256;

  static ReleaseFile? fromJson(Object? v) {
    if (v is! Map) return null;
    final name = v['name'];
    final url = v['browser_download_url'];
    if (name is! String || url is! String) return null;
    final digest = v['digest'];
    return ReleaseFile(
      name: name,
      url: url,
      size: (v['size'] as num?)?.toInt(),
      sha256: digest is String && digest.startsWith('sha256:') ? digest.substring(7) : null,
    );
  }
}

/// The latest test build, as the release says it.
class LatestRelease {
  const LatestRelease({required this.build, this.commit, this.publishedAt, this.notes, this.files = const []});

  factory LatestRelease.fromGitHub(Map<String, dynamic> m) {
    final notes = m['body'] as String?;
    return LatestRelease(
      build: buildInNotes(notes),
      commit: commitInNotes(notes),
      publishedAt: DateTime.tryParse('${m['published_at']}'),
      notes: notes,
      files: [
        for (final a in (m['assets'] as List? ?? const []))
          if (ReleaseFile.fromJson(a) case final f?) f,
      ],
    );
  }

  /// "Build N" from the notes; null when the notes have none.
  final int? build;
  final String? commit;
  final DateTime? publishedAt;
  final String? notes;
  final List<ReleaseFile> files;

  ReleaseFile? file(String name) {
    for (final f in files) {
      if (f.name == name) return f;
    }
    return null;
  }

  ReleaseFile? get apk => file(androidAsset);
  ReleaseFile? get zip => file(windowsAsset);
}

/// Reads the latest test build from GitHub. Throws on no network or a refusal (GitHub allows 60 looks an
/// hour from one address without a login).
Future<LatestRelease> fetchLatestRelease(http.Client client, {Uri? url}) async {
  final res = await client.get(url ?? Uri.parse(latestReleaseApi), headers: const {
    'Accept': 'application/vnd.github+json',
    'X-GitHub-Api-Version': '2022-11-28',
  }).timeout(const Duration(seconds: 20));
  if (res.statusCode != 200) throw http.ClientException('GitHub answered ${res.statusCode}', url ?? Uri.parse(latestReleaseApi));
  final body = jsonDecode(res.body);
  if (body is! Map) throw const FormatException('not a release');
  return LatestRelease.fromGitHub(Map<String, dynamic>.from(body));
}

/// The newest build through Arka's own server (Build 19, request R72): the repository is private, so GitHub's
/// public API answers 404 to the app. The `release` function reads the release with a read-only token and sends it
/// in GitHub's shape, with short-lived signed download links. [base] is the Supabase project's address, [key] its
/// publishable key, [session] the signed-in person's access token. When the function is not there yet, GitHub's
/// public API is tried (it works for a public repository).
Future<LatestRelease> fetchLatestReleaseFor(http.Client client, {required String base, required String key, String? session}) async {
  if (base.isNotEmpty && key.isNotEmpty && session != null && session.isNotEmpty) {
    try {
      final res = await client.get(Uri.parse('$base/functions/v1/release'), headers: {'Authorization': 'Bearer $session', 'apikey': key})
          .timeout(const Duration(seconds: 20));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        if (body is Map) return LatestRelease.fromGitHub(Map<String, dynamic>.from(body));
      }
    } catch (_) {
      // not deployed yet, or no network: GitHub below
    }
  }
  return fetchLatestRelease(client);
}

/// What a failed Android install means, in plain words. Android's PackageInstaller says why in its own
/// terms ("INSTALL_FAILED_UPDATE_INCOMPATIBLE: ... signatures do not match ..."); [build] names the new build.
({String words, bool signing}) installFailureWords(String? message, {int? build}) {
  final m = (message ?? '').toUpperCase();
  final name = build == null ? 'the new build' : 'Build $build';
  if (m.contains('UPDATE_INCOMPATIBLE') || m.contains('SIGNATURE') || m.contains('CONFLICT') || m.contains('INCONSISTENT_CERTIFICATES')) {
    return (
      words: 'Android will not put $name over this Arka: the new one is signed with a different key. Uninstall Arka '
          'once (your work is kept on the server; you sign in again after), then install $name from the download page.',
      signing: true,
    );
  }
  if (m.contains('ABORTED') || m.contains('CANCEL') || m.contains('REJECT')) {
    return (words: 'The install was stopped on the phone. Tap Update to try again, and choose Install or Update when Android asks.', signing: false);
  }
  if (m.contains('STORAGE') || m.contains('SPACE')) {
    return (words: 'The phone has not enough free space for $name. Free some space, then try again.', signing: false);
  }
  if (m.contains('DOWNGRADE')) {
    return (words: 'This phone has a newer Arka than $name, so there is nothing to install.', signing: false);
  }
  if (m.contains('BLOCKED') || m.contains('PLAY PROTECT')) {
    return (words: 'Android blocked the install. Open the download page and install $name from there.', signing: false);
  }
  final said = (message ?? '').trim();
  return (
    words: said.isEmpty ? 'Android did not install $name. Try again, or install it from the download page.' : 'Android did not install $name ($said). Try again, or install it from the download page.',
    signing: false,
  );
}

/// The Windows script that puts a new build in place: it waits for this Arka ([pid], [exeName]) to close,
/// copies the unpacked build ([from]) over the app's folder ([to]) with robocopy, starts the new Arka and
/// removes the unpacked copy ([stage]); on failure it starts the old Arka again. Either way it writes
/// "ok N" or "failed N" to [result], which the next Arka reads to say how it went. It shows its own small
/// window while it works, so nobody wonders where Arka went.
String windowsUpdateScript({
  required int pid,
  required String exeName,
  required String from,
  required String to,
  required String stage,
  required String result,
  required int build,
}) {
  // a % in a folder name would read as a variable in a batch file
  String q(String path) => '"${path.replaceAll('%', '%%')}"';
  final exe = '$to\\$exeName';
  return [
    '@echo off',
    'chcp 65001 >NUL',
    'rem Arka update to Build $build: waits for Arka to close, puts the new build in place and starts it.',
    // started without a window: start again in a small window of its own
    'if "%~1"=="run" goto run',
    'start "Arka update" cmd /c ""%~f0" run"',
    'exit /b',
    ':run',
    'title Arka update',
    'echo Arka is updating to Build $build. This window closes by itself.',
    'set n=0',
    ':wait',
    'tasklist /FI "PID eq $pid" /FI "IMAGENAME eq $exeName" 2>NUL | find "$pid" >NUL',
    'if errorlevel 1 goto copy',
    'set /a n+=1',
    'if %n% GEQ 120 goto copy',
    'ping -n 2 127.0.0.1 >NUL',
    'goto wait',
    ':copy',
    'echo Putting Build $build in place...',
    'robocopy ${q(from)} ${q(to)} /E /R:10 /W:1 /NFL /NDL /NJH /NJS /NP >NUL',
    'if errorlevel 8 goto failed',
    '(echo ok $build)>${q(result)}',
    'echo Starting Arka...',
    'start "" ${q(exe)}',
    'rmdir /S /Q ${q(stage)} 2>NUL',
    'exit /b 0',
    ':failed',
    '(echo failed $build)>${q(result)}',
    'echo The new build could not be put in place. Arka starts again as it was.',
    'ping -n 6 127.0.0.1 >NUL',
    'start "" ${q(exe)}',
    'exit /b 1',
    '',
  ].join('\r\n');
}

/// How the last Windows update went, from the script's result file: "ok 16" or "failed 16".
({bool ok, int? build})? readUpdateResult(String? text) {
  if (text == null) return null;
  final m = RegExp(r'^\s*(ok|failed)\s+(\d+)').firstMatch(text);
  if (m == null) return null;
  return (ok: m.group(1) == 'ok', build: int.tryParse(m.group(2)!));
}
