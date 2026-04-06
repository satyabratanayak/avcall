import 'dart:developer' as dev;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'core/services/secure_key_storage.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── API key resolution (priority chain) ──────────────────────────────────
  // 1. dart-define (--dart-define-from-file)  → use it, persist to storage
  // 2. Secure storage (Android Keystore / iOS Keychain) → use it
  // 3. Neither found → throws MissingApiKeyException with fix instructions
  await SecureKeyStorage.init();

  // ── Global error handlers ────────────────────────────────────────────────
  // 1. Flutter framework errors (widget build failures, render errors, etc.)
  FlutterError.onError = (FlutterErrorDetails details) {
    dev.log(
      'FlutterError: ${details.exceptionAsString()}',
      name: 'GlobalErrorHandler',
      error: details.exception,
      stackTrace: details.stack,
    );
    // Re-surface in debug mode so the red error screen still appears.
    FlutterError.presentError(details);
  };

  // 2. Unhandled async / platform-dispatcher errors — catches Future exceptions
  //    that FlutterError.onError misses (e.g., errors thrown in isolate zones).
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    dev.log(
      'PlatformDispatcher error: $error',
      name: 'GlobalErrorHandler',
      error: error,
      stackTrace: stack,
    );
    return true; // Mark as handled — prevents default crash dialog in release.
  };

  runApp(const HipsterChimeApp());
}

class HipsterChimeApp extends StatelessWidget {
  const HipsterChimeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AVcall',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: const HomeScreen(),
    );
  }
}
