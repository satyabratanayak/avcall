import 'dart:developer' as dev;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/app_constants.dart';

/// Manages the API key using platform-native encrypted storage.
///
/// **Android** — EncryptedSharedPreferences backed by Android Keystore.
/// **iOS**     — Keychain Services (hardware-backed on devices with Secure Enclave).
///
/// Key resolution priority (evaluated in [init]):
///   1. **dart-define** — if [AppConstants.apiKey] is non-empty, it always
///      takes precedence and is written to secure storage.
///   2. **Secure storage** — key persisted from a previous launch.
///   3. **Neither found** — throws [MissingApiKeyException] at startup.
///      Fix: pass `--dart-define-from-file=.env.dev` (dev) or `.env.prod` (prod).
class SecureKeyStorage {
  SecureKeyStorage._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  static const _kApiKey = 'avcall_api_key';
  static String _cachedKey = '';

  /// Returns the in-memory cached API key.
  static String get apiKey => _cachedKey;

  /// Resolves the API key using the priority chain.
  ///
  /// Must be called once in [main] before [runApp].
  /// Throws [MissingApiKeyException] if no key is found anywhere.
  static Future<void> init() async {
    try {
      // ── Priority 1: dart-define ──────────────────────────────────────────
      const buildTimeKey = AppConstants.apiKey;
      if (buildTimeKey.isNotEmpty) {
        await _storage.write(key: _kApiKey, value: buildTimeKey);
        _cachedKey = buildTimeKey;
        dev.log('API key loaded from dart-define.', name: 'SecureKeyStorage');
        return;
      }

      // ── Priority 2: secure storage ───────────────────────────────────────
      final stored = await _storage.read(key: _kApiKey);
      if (stored != null && stored.isNotEmpty) {
        _cachedKey = stored;
        dev.log(
          'API key loaded from secure storage.',
          name: 'SecureKeyStorage',
        );
        return;
      }

      // ── Priority 3: no key found → hard error ────────────────────────────
      throw const MissingApiKeyException();
    } on MissingApiKeyException {
      rethrow;
    } catch (e, st) {
      // Secure storage failure — fall back to dart-define if available.
      const buildTimeKey = AppConstants.apiKey;
      if (buildTimeKey.isNotEmpty) {
        _cachedKey = buildTimeKey;
        dev.log(
          'Secure storage error — using build-time key as fallback.',
          name: 'SecureKeyStorage',
          error: e,
          stackTrace: st,
        );
        return;
      }
      throw const MissingApiKeyException();
    }
  }

  /// Replaces the stored key (e.g. after key rotation).
  /// Updates both secure storage and the in-memory cache.
  static Future<void> updateKey(String newKey) async {
    await _storage.write(key: _kApiKey, value: newKey);
    _cachedKey = newKey;
    dev.log('API key updated in secure storage.', name: 'SecureKeyStorage');
  }

  /// Clears the stored key. The next [init] will re-evaluate the priority chain.
  static Future<void> clearKey() async {
    await _storage.delete(key: _kApiKey);
    _cachedKey = '';
    dev.log('API key cleared from secure storage.', name: 'SecureKeyStorage');
  }
}

/// Thrown by [SecureKeyStorage.init] when no API key is found via dart-define
/// or secure storage.
///
/// Fix: pass `--dart-define-from-file=.env.dev` or `--dart-define-from-file=.env.prod`
/// when running or building the app.
class MissingApiKeyException implements Exception {
  const MissingApiKeyException();
  @override
  String toString() =>
      'MissingApiKeyException: No API key found.\n'
      'Dev:  flutter run --dart-define-from-file=.env.dev\n'
      'Prod: flutter build apk --dart-define-from-file=.env.prod';
}
