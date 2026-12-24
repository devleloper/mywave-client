import 'dart:async';

import 'package:dio/dio.dart';

import '../../data/datasources/local/auth_storage.dart';

/// Injects Bearer session tokens (preferred) or legacy stream headers on requests
/// and coordinates single-flight refresh rotation on 401 responses without logging secrets.
class AuthInterceptor extends Interceptor {
  final AuthStorage _authStorage;
  final Dio _refreshDio;
  Completer<String?>? _refreshInFlight;

  AuthInterceptor(this._authStorage, this._refreshDio);

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Auth bootstrap endpoints do not require an active Bearer token.
    if (options.path.contains('auth/session') ||
        options.path.contains('auth/refresh') ||
        options.path.contains('auth/telegram/')) {
      handler.next(options);
      return;
    }

    final access = await _authStorage.getAccessToken();
    if (access != null && access.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $access';
    } else {
      final legacy = await _authStorage.getToken();
      if (legacy != null && legacy.isNotEmpty) {
        options.headers['X-Stream-Auth'] = legacy;
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final status = err.response?.statusCode;
    final req = err.requestOptions;
    final alreadyRetried = req.extra['_retried'] == true;

    if (status == 401 &&
        !alreadyRetried &&
        !req.path.contains('auth/session') &&
        !req.path.contains('auth/refresh') &&
        !req.path.contains('auth/telegram/')) {
      final newAccess = await _refreshSingleFlight();
      if (newAccess != null && newAccess.isNotEmpty) {
        req.extra['_retried'] = true;
        req.headers['Authorization'] = 'Bearer $newAccess';
        try {
          final retried = await _refreshDio.fetch(req);
          handler.resolve(retried);
          return;
        } catch (retryErr) {
          if (retryErr is DioException) {
            handler.next(retryErr);
            return;
          }
        }
      }
    }
    handler.next(err);
  }

  Future<String?> _refreshSingleFlight() async {
    if (_refreshInFlight != null) {
      return _refreshInFlight!.future;
    }
    final completer = Completer<String?>();
    _refreshInFlight = completer;

    try {
      final refresh = await _authStorage.getRefreshToken();
      if (refresh == null || refresh.isEmpty) {
        completer.complete(null);
        return null;
      }
      final resp = await _refreshDio.post<Map<String, dynamic>>(
        'auth/refresh',
        data: {'refresh_token': refresh},
      );
      final data = resp.data;
      final newAccess = data?['access_token'] as String?;
      final newRefresh = data?['refresh_token'] as String?;
      if (newAccess != null && newRefresh != null) {
        await _authStorage.saveSession(
          accessToken: newAccess,
          refreshToken: newRefresh,
        );
        completer.complete(newAccess);
        return newAccess;
      }
      await _authStorage.clearSession();
      completer.complete(null);
      return null;
    } catch (_) {
      completer.complete(null);
      return null;
    } finally {
      _refreshInFlight = null;
    }
  }
}
