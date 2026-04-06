import 'dart:developer' as dev;

import 'package:avcall/core/network/dio_intercepters.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';

/// Singleton Dio instance shared across the app.
class DioClient {
  DioClient._();

  static final Dio instance = _build();

  static Dio _build() {
    final dio = Dio(
      BaseOptions(
        baseUrl: AppConstants.baseUrl,
        connectTimeout: AppConstants.apiTimeout,
        receiveTimeout: AppConstants.apiTimeout,
        sendTimeout: AppConstants.apiTimeout,
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.addAll([
      ApiKeyInterceptor(),
      // Log request/response bodies only in debug builds.
      if (kDebugMode)
        LogInterceptor(
          requestBody: true,
          responseBody: true,
          // Route all Dio logs through dart:developer so they appear in
          // the DevTools log tab with a clear source name.
          logPrint: (object) => dev.log(object.toString(), name: 'DioClient'),
        ),
      KeyExpiryInterceptor(),
      ErrorInterceptor(),
    ]);

    return dio;
  }
}
