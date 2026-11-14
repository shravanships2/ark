// The Google Drive connection test (sprint 3a, docs/build-15.md 4.1): the `drive` server function holds the
// OAuth secrets of developerstgreen@gmail.com and the folder id (GitHub secrets, set by the team; never in the
// app). `{"action": "status"}` says whether they are set; `{"action": "test"}` uploads a small text file to the
// folder and returns its link. These read its answers, whatever the exact key names, and put its error codes in
// plain words.

/// The first value under any of [keys] that is a [T].
T? _first<T>(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final v = m[k];
    if (v is T) return v;
  }
  return null;
}

/// The secrets the connection needs, in words, by the names the server function reads.
const Map<String, String> driveSecretWords = {
  'GOOGLE_CLIENT_ID': 'The Google client id',
  'GOOGLE_CLIENT_SECRET': 'The Google client secret',
  'GOOGLE_REFRESH_TOKEN': 'The refresh token of developerstgreen@gmail.com',
  'DRIVE_FOLDER_ID': 'The Drive folder',
};

/// What the status answer says.
class DriveStatus {
  const DriveStatus({required this.ready, this.missing = const [], this.folder, this.account});

  /// From the function's JSON: a yes or no (`ready`, `configured`, `connected`, `ok` or `set`), the secrets not
  /// set yet (`missing`, or a `secrets` map of name to yes or no), the folder and the account when it names them.
  factory DriveStatus.fromResponse(Object? data) {
    final m = data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    final missing = <String>[];
    final listed = m['missing'];
    if (listed is List) {
      for (final x in listed) {
        if (x is String && x.trim().isNotEmpty) missing.add(x.trim());
      }
    }
    final secrets = m['secrets'];
    if (secrets is Map) {
      secrets.forEach((k, v) {
        if (v != true && !missing.contains('$k')) missing.add('$k');
      });
    }
    final said = _first<bool>(m, const ['ready', 'configured', 'connected', 'ok', 'set']);
    return DriveStatus(
      ready: (said ?? missing.isEmpty) && missing.isEmpty && m.isNotEmpty,
      missing: missing,
      folder: _first<String>(m, const ['folder_name', 'folder']),
      account: _first<String>(m, const ['account', 'email']),
    );
  }

  final bool ready;
  final List<String> missing;
  final String? folder;
  final String? account;

  /// The line under the status.
  String get line {
    if (ready) {
      return [
        'The secrets are set',
        if (account != null) account!,
        if (folder != null) 'folder $folder',
      ].join(' · ');
    }
    if (missing.isEmpty) return 'The secrets are not set yet. The steps are in docs/ACCOUNTS.md.';
    final names = [for (final s in missing) driveSecretWords[s] ?? s];
    return 'Not set yet: ${names.join(', ')}. The steps are in docs/ACCOUNTS.md.';
  }
}

/// What the test upload gave back: the file's link, its name and id when the function says them.
class DriveTest {
  const DriveTest({this.link, this.name, this.id, required this.at});

  factory DriveTest.fromResponse(Object? data, {required DateTime at}) {
    final m = data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    final file = m['file'] is Map ? Map<String, dynamic>.from(m['file'] as Map) : const <String, dynamic>{};
    const links = ['link', 'url', 'web_view_link', 'webViewLink', 'file_url', 'view_link'];
    return DriveTest(
      link: _first<String>(m, links) ?? _first<String>(file, links),
      name: _first<String>(m, const ['name', 'file_name']) ?? _first<String>(file, const ['name']),
      id: _first<String>(m, const ['id', 'file_id']) ?? _first<String>(file, const ['id']),
      at: at,
    );
  }

  final String? link;
  final String? name;
  final String? id;
  final DateTime at;

  bool get hasLink => link != null && link!.startsWith('http');
}

/// The error code of a server function's answer (`{"error": "code"}`), or null.
String? driveErrorCode(Object? details) {
  if (details is Map) {
    final e = details['error'] ?? details['code'];
    return e is String ? e : null;
  }
  if (details is String && RegExp(r'^[a-z_]+$').hasMatch(details.trim())) return details.trim();
  return null;
}

/// Plain words for what the Drive function answered with.
String driveErrorWords(Object? details, {int? status}) {
  final code = driveErrorCode(details);
  switch (code) {
    case 'not_allowed':
      return 'Only someone with Settings runs the Drive test.';
    case 'not_logged_in':
      return 'Log in again, then try the test.';
    case 'not_configured':
    case 'not_set':
    case 'secrets_missing':
    case 'drive_not_set':
      return 'The Drive secrets are not set yet. The steps are in docs/ACCOUNTS.md.';
    case 'invalid_grant':
    case 'token_invalid':
    case 'auth_failed':
    case 'google_auth_failed':
      return 'Google did not accept the refresh token. Make a new one for developerstgreen@gmail.com and set it again.';
    case 'folder_not_found':
      return 'Google cannot find the Drive folder. Check the folder id, and that the folder is shared with developerstgreen@gmail.com.';
    case 'upload_failed':
      return 'Google refused the upload. Try again in a minute.';
    case 'bad_request':
    case 'unknown_action':
      return 'This build asked the Drive function something it does not know. Update Arka and try again.';
  }
  if (status == 404) return 'The Drive function is not on the server yet.';
  if (code != null) return 'The Drive test did not go through ($code).';
  return 'The Drive test did not go through. Check the network and try again.';
}
