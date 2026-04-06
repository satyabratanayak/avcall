// ── Injects the API key header on every outgoing request ─────────────────────

import 'dart:developer' as dev;

import 'package:avcall/core/services/secure_key_storage.dart';
import 'package:dio/dio.dart';

class ApiKeyInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // Reads from the in-memory cache populated by SecureKeyStorage.init()
    // at app startup — no async overhead on every request.
    options.headers['x-api-key'] = SecureKeyStorage.apiKey;
    handler.next(options);
  }
}

// ── Detects 401 Unauthorized → clears stale key, surfaces clear error ────────

class KeyExpiryInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response?.statusCode == 401) {
      // Clear the stored key so the next app launch re-evaluates the
      // priority chain (dart-define → storage → MissingApiKeyException).
      SecureKeyStorage.clearKey();
      dev.log(
        'API key rejected (401) — stored key cleared. '
        'Rebuild with a valid --dart-define-from-file to recover.',
        name: 'DioClient',
      );
      handler.reject(
        DioException(
          requestOptions: err.requestOptions,
          type: err.type,
          message: 'API key expired or invalid. Please update the app.',
          response: err.response,
        ),
      );
      return;
    }
    handler.next(err);
  }
}

// ── Maps DioException types → human-readable error messages ──────────────────

class ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final msg = switch (err.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'Request timed out. Check your connection.',
      DioExceptionType.connectionError =>
        'We\'re having trouble reaching the server.',
      DioExceptionType.badResponse => _serverMessage(err.response),
      _ => err.message ?? 'An unexpected error occurred.',
    };

    dev.log('[DioClient] Error: $msg', name: 'DioClient', error: err);

    handler.reject(
      DioException(
        requestOptions: err.requestOptions,
        type: err.type,
        message: msg,
        response: err.response,
      ),
    );
  }

  String _serverMessage(Response? res) {
    if (res == null) return 'Empty server response.';
    try {
      final data = res.data as Map<String, dynamic>;
      return data['message'] as String? ?? 'Server error ${res.statusCode}';
    } catch (_) {
      return 'Server error ${res.statusCode}';
    }
  }
}
