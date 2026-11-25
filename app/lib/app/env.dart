/// Build-time settings, passed by the GitHub build with --dart-define (never typed into the code).
class Env {
  // Build 16 (G1): the phone's Firebase settings, from google-services.json at build time; empty leaves
  // push off.
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  static bool get firebaseReady => firebaseAppId.isNotEmpty && firebaseApiKey.isNotEmpty && firebaseSenderId.isNotEmpty && firebaseProjectId.isNotEmpty;

  static const _rawUrl = String.fromEnvironment('SUPABASE_URL');

  /// The project's address only (`https://<ref>.supabase.co`), so a pasted trailing slash or a path such
  /// as /rest/v1 in the secret does not break the app.
  static String get supabaseUrl {
    final uri = Uri.tryParse(_rawUrl.trim());
    return (uri == null || !(uri.isScheme('https') || uri.isScheme('http')) || uri.host.isEmpty) ? '' : uri.origin;
  }

  /// The project's publishable key (older projects call it the anon key). It is safe inside the app:
  /// it only opens what row security allows a signed-in person to see.
  static String get supabaseKey => _rawKey.trim();
  static const _rawKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// The GitHub build number, shown in More so you can tell which build is installed.
  static const build = String.fromEnvironment('ARKA_BUILD');

  /// Builds made before the database exists still open, and say so.
  static bool get isConfigured => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;

  /// Staff log in with a phone number; the database needs an email-shaped name, which is never mailed.
  static String loginEmailFor(String phoneDigits) => '$phoneDigits@staff.stgreenenergy.in';
}
