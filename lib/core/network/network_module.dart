import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:injectable/injectable.dart';

import '../../data/datasources/local/auth_storage.dart';
import 'auth_interceptor.dart';

@module
abstract class NetworkModule {
  static const String _defaultDesktopApiUrl = 'http://127.0.0.1:8000/api/v1';
  static const String _defaultLanApiUrl = 'http://192.168.1.10:8000/api/v1';

  static String resolveApiBaseUrl() {
    const compileBaseUrl = String.fromEnvironment('API_URL', defaultValue: '');
    final envUrl = dotenv.isInitialized ? dotenv.env['API_URL'] : null;
    final defaultUrl = (!kIsWeb && (Platform.isIOS || Platform.isAndroid))
        ? _defaultLanApiUrl
        : _defaultDesktopApiUrl;
    var baseUrl = compileBaseUrl.isNotEmpty
        ? compileBaseUrl
        : ((envUrl != null && envUrl.isNotEmpty) ? envUrl : defaultUrl);
    if (!baseUrl.endsWith('/')) {
      baseUrl += '/';
    }
    return baseUrl;
  }

  static String resolveOriginUrl() {
    final uri = Uri.parse(resolveApiBaseUrl());
    final portPart = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$portPart';
  }

  /// Resolves relative artwork paths like `/api/v1/artwork/alb_201.png`
  /// against the active Go API origin.
  static String? resolveMediaUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      return rawUrl;
    }
    if (rawUrl.startsWith('/')) {
      return '${resolveOriginUrl()}$rawUrl';
    }
    return '${resolveApiBaseUrl()}$rawUrl';
  }

  @lazySingleton
  Dio dio(AuthStorage authStorage) {
    final baseUrl = resolveApiBaseUrl();
    const compileApiKey = String.fromEnvironment('API_KEY', defaultValue: '');
    final envApiKey = dotenv.isInitialized ? (dotenv.env['API_KEY'] ?? '') : '';
    final apiKey = envApiKey.isNotEmpty ? envApiKey : compileApiKey;

    final options = BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 15),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (apiKey.isNotEmpty) 'X-API-Key': apiKey,
      },
    );

    final refreshDio = Dio(options);
    final dio = Dio(options);
    dio.interceptors.add(AuthInterceptor(authStorage, refreshDio));
    return dio;
  }
}
