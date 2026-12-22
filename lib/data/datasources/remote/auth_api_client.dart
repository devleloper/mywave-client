import 'package:dio/dio.dart';

import '../../../domain/entities/app_settings.dart';
import '../local/auth_storage.dart';

class SessionResult {
  final String displayName;
  final String tier;
  final bool offlineFallback;

  const SessionResult({
    required this.displayName,
    required this.tier,
    this.offlineFallback = false,
  });
}

/// Communicates with the Go API session, preferences, and user library endpoints.
class MyWaveSessionClient {
  final Dio _dio;
  final AuthStorage _authStorage;

  MyWaveSessionClient(this._dio, this._authStorage);

  Future<SessionResult> signInWithToken(
    String accessToken, {
    String displayName = 'MyWave User',
  }) async {
    final trimmed = accessToken.trim();
    if (trimmed.length < 4) {
      throw const FormatException('Access token must be at least 4 characters.');
    }

    try {
      final resp = await _dio.post<Map<String, dynamic>>(
        'auth/session',
        data: {
          'access_token': trimmed,
          'display_name': displayName,
        },
      );
      final data = resp.data;
      if (data == null ||
          data['access_token'] == null ||
          data['refresh_token'] == null) {
        throw const FormatException('Unexpected session response from server.');
      }

      await _authStorage.saveSession(
        accessToken: data['access_token'] as String,
        refreshToken: data['refresh_token'] as String,
      );

      final user = data['user'] as Map<String, dynamic>?;
      final tierRaw = user?['tier'] as String? ?? 'standard';
      final tierLabel = tierRaw == 'premium'
          ? 'Premium Account'
          : 'Standard Account';
      return SessionResult(
        displayName: user?['display_name'] as String? ?? displayName,
        tier: tierLabel,
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 400 || status == 401 || status == 403) {
        final msg = (e.response?.data is Map<String, dynamic>)
            ? ((e.response!.data['error'] as Map<String, dynamic>?)?['message']
                    as String? ??
                'Invalid access token.')
            : 'Invalid access token.';
        throw FormatException(msg);
      }
      // Legacy backend without /auth/session: preserve compatibility if 404.
      if (status == 404) {
        await _authStorage.saveToken(trimmed);
        return SessionResult(
          displayName: displayName,
          tier: 'Standard Account',
          offlineFallback: true,
        );
      }
      rethrow;
    }
  }

  Future<void> signOut() async {
    try {
      await _dio.post<void>('auth/logout');
    } catch (_) {
      // Always revoke local credentials even if network is offline.
    } finally {
      await _authStorage.clearSession();
    }
  }

  Future<Map<String, dynamic>?> fetchRemotePreferences() async {
    try {
      final resp = await _dio.get<Map<String, dynamic>>('me/preferences');
      return resp.data;
    } catch (_) {
      return null;
    }
  }

  Future<int?> pushRemotePreferences(AppSettings settings) async {
    try {
      final resp = await _dio.put<Map<String, dynamic>>(
        'me/preferences',
        data: {
          'dark_mode': settings.isDarkMode,
          'match_cover_colors': settings.matchCoverColors,
          'player_style': settings.playerStyle.apiValue,
          'quality_preference': settings.qualityPreference.apiValue,
        },
      );
      return resp.data?['version'] as int?;
    } catch (_) {
      return null;
    }
  }

  Future<Set<String>?> fetchRemoteFavoriteIds() async {
    try {
      final resp = await _dio.get<Map<String, dynamic>>(
        'me/favorites',
        queryParameters: {'limit': 100, 'offset': 0},
      );
      final data = resp.data?['data'] as List<dynamic>? ?? const [];
      return data
          .map((e) => (e as Map<String, dynamic>)['id'].toString())
          .toSet();
    } catch (_) {
      return null;
    }
  }

  Future<void> setRemoteFavorite(String trackId, bool isFavorite) async {
    try {
      if (isFavorite) {
        await _dio.put<void>('me/favorites/$trackId');
      } else {
        await _dio.delete<void>('me/favorites/$trackId');
      }
    } catch (_) {
      // Local state remains source of truth when offline.
    }
  }

  Future<List<Map<String, dynamic>>> fetchAvailableFormats(String trackId) async {
    try {
      final resp = await _dio.get<Map<String, dynamic>>('track/$trackId/formats');
      final list = resp.data?['available_formats'] as List<dynamic>? ?? const [];
      return list.cast<Map<String, dynamic>>();
    } catch (_) {
      return const [];
    }
  }
}
