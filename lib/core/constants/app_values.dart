/// All numeric / duration constants used across the UI.
class AppValues {
  AppValues._();

  // ── Call reliability ──────────────────────────────────────────────────────
  static const int maxLogEntries = 50;
  static const int maxReconnectAttempts = 3;
  static const Duration joinTimeout = Duration(seconds: 30);
  static const Duration reconnectTimeout = Duration(seconds: 30);
  static const Duration disconnectedPopDelay = Duration(seconds: 2);

  // ── Video ─────────────────────────────────────────────────────────────────
  static const double pipWidth = 90.0;
  static const double pipHeight = 120.0;
  static const double videoAspectRatio = 16 / 9;

  // ── Controls ─────────────────────────────────────────────────────────────
  static const double controlButtonSize = 64.0;
  static const double controlButtonSizeSmall = 48.0;
  static const double controlIconSize = 26.0;
  static const double controlIconSizeSmall = 20.0;
}
