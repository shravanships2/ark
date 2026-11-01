/// Build-time settings, passed by the GitHub build with --dart-define (never typed into the code).
class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// The project's publishable key (older projects call it the anon key). It is safe inside the app:
  /// it only opens what row security allows a signed-in person to see.
  static const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Builds made before the database exists still open, and say so.
  static bool get isConfigured => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;

  /// Staff log in with a phone number; the database needs an email-shaped name, which is never mailed.
  static String loginEmailFor(String phoneDigits) => '$phoneDigits@staff.stgreenenergy.in';
}
