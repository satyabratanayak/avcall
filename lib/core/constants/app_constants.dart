/// Single source of truth for every hardcoded value in the app.
///
/// All environment values are injected at build time
///   Dev:  --dart-define-from-file=.env.dev
///   Prod: --dart-define-from-file=.env.prod
///
/// Each env file carries its own BASE_URL and API_KEY — no runtime switching.
class AppConstants {
  AppConstants._();

  // ── Network ───────────────────────────────────────────────────────────────

  /// Full server URL injected from the env file.
  /// .env.dev  → http://192.168.x.x:3000/api
  /// .env.prod → https://assess.hipster-dev.com/api
  static const String baseUrl = String.fromEnvironment(
    'BASE_URL',
    defaultValue: '',
  );

  /// API key injected from the env file.
  /// Falls back to empty string so the app fails fast with a clear auth error.
  static const String apiKey = String.fromEnvironment(
    'API_KEY',
    defaultValue: '',
  );

  static const Duration apiTimeout = Duration(seconds: 15);

  // ── Native Flutter ↔ Chime channels ──────────────────────────────────────
  static const String methodChannel = 'com.hipster.chime/method';
  static const String eventChannel = 'com.hipster.chime/events';

  // ── Deep link ─────────────────────────────────────────────────────────────
  static const String deepLinkScheme = 'hipstercall';
  static const String deepLinkHost = 'join';
  static const String deepLinkDataParam = 'data';

  // ── Share link (GitHub Pages redirect) ────────────────────────────────────
  /// Public https:// URL that redirects to hipstercall:// — works as a
  /// tappable link in WhatsApp, iMessage, SMS, Chrome, etc.
  static const String shareBaseUrl = 'https://satyabratanayak.github.io/c/';
}
