import 'package:dio/dio.dart';

import '../../../core/auth/pkce_helper.dart';
import '../../../core/platform/telegram_web_app.dart';
import '../../../domain/entities/album.dart';
import '../../../domain/entities/app_settings.dart';
import '../../../domain/entities/artist.dart';
import '../../../domain/entities/track.dart';
import '../local/auth_storage.dart';

class SessionResult {
  final String userId;
  final int? telegramId;
  final String username;
  final String avatarUrl;
  final String displayName;
  final String tier;
  final String authProvider;
  final String createdAtIso;
  final bool personalizationEnabled;
  final bool onboardingCompleted;

  const SessionResult({
    this.userId = '',
    this.telegramId,
    this.username = '',
    this.avatarUrl = '',
    required this.displayName,
    required this.tier,
    this.authProvider = 'telegram',
    this.createdAtIso = '',
    this.personalizationEnabled = true,
    this.onboardingCompleted = false,
  });

  factory SessionResult.fromUserJson(Map<String, dynamic>? user) {
    final tierRaw = user?['tier'] as String? ?? 'standard';
    final tierLabel = tierRaw == 'premium' ? 'MyWave Member' : 'Standard';
    return SessionResult(
      userId: user?['id']?.toString() ?? '',
      telegramId: (user?['telegram_id'] as num?)?.toInt(),
      username: user?['username'] as String? ?? '',
      avatarUrl: user?['avatar_url'] as String? ?? '',
      displayName: user?['display_name'] as String? ?? 'MyWave Listener',
      tier: tierLabel,
      authProvider: user?['auth_provider'] as String? ?? 'telegram',
      createdAtIso: user?['created_at'] as String? ?? '',
      personalizationEnabled: user?['personalization_enabled'] as bool? ?? true,
      onboardingCompleted: user?['onboarding_completed'] as bool? ?? false,
    );
  }
}

class TelegramAuthStartResult {
  final String state;
  final String authorizeUrl;
  final String flowType;

  const TelegramAuthStartResult({
    required this.state,
    required this.authorizeUrl,
    required this.flowType,
  });
}

class ActiveDeviceSession {
  final String id;
  final String deviceName;
  final String platform;
  final bool current;
  final String createdAtIso;
  final String lastSeenAtIso;

  const ActiveDeviceSession({
    required this.id,
    required this.deviceName,
    required this.platform,
    required this.current,
    required this.createdAtIso,
    required this.lastSeenAtIso,
  });

  factory ActiveDeviceSession.fromJson(Map<String, dynamic> j) {
    return ActiveDeviceSession(
      id: j['id']?.toString() ?? '',
      deviceName: (j['device_name'] as String?)?.isNotEmpty == true
          ? j['device_name'] as String
          : 'MyWave Session',
      platform: j['platform'] as String? ?? 'unknown',
      current: j['current'] as bool? ?? false,
      createdAtIso: j['created_at'] as String? ?? '',
      lastSeenAtIso: j['last_seen_at'] as String? ?? '',
    );
  }
}

class RecommendationShelfDto {
  final String id;
  final String kind;
  final String title;
  final String subtitle;
  final List<Track> tracks;

  const RecommendationShelfDto({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.tracks,
  });
}

class HomeRecommendationsDto {
  final bool personalizationEnabled;
  final bool onboardingRecommended;
  final bool coldStart;
  final List<Track> myWave;
  final List<RecommendationShelfDto> shelves;

  const HomeRecommendationsDto({
    required this.personalizationEnabled,
    required this.onboardingRecommended,
    required this.coldStart,
    required this.myWave,
    required this.shelves,
  });
}

/// Communicates with the Go API for Telegram authentication, account sync,
/// session management, library sync, behavioral telemetry, and recommendations.
class MyWaveSessionClient {
  final Dio _dio;
  final AuthStorage _authStorage;

  MyWaveSessionClient(this._dio, this._authStorage);

  // ── Telegram Authentication ──────────────────────────────────

  Future<Map<String, dynamic>?> fetchTelegramConfig() async {
    try {
      final resp = await _dio.get<Map<String, dynamic>>('auth/telegram/config');
      return resp.data;
    } catch (_) {
      return null;
    }
  }

  /// Authenticates inside Telegram Mini App using cryptographically signed `initData`.
  Future<SessionResult> signInWithTelegramMiniApp(
    String initData, {
    String? platform,
    String? deviceName,
  }) async {
    final trimmed = initData.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Telegram Mini App initData is unavailable.');
    }
    final resp = await _dio.post<Map<String, dynamic>>(
      'auth/telegram/webapp',
      data: {
        'init_data': trimmed,
        'platform': platform ?? TelegramWebAppBridge.platform,
        'device_name': deviceName ?? 'Telegram Mini App',
      },
    );
    return _persistIssuedSession(resp.data);
  }

  /// Starts standalone Telegram Login (OIDC PKCE or official Telegram Login bridge).
  Future<TelegramAuthStartResult> startTelegramStandaloneLogin({
    required String returnUri,
    String? platform,
    String? deviceName,
  }) async {
    final pkce = PkcePair.generate();
    final resp = await _dio.post<Map<String, dynamic>>(
      'auth/telegram/start',
      data: {
        'code_challenge': pkce.challenge,
        'return_uri': returnUri,
        'platform': platform ?? TelegramWebAppBridge.platform,
        'device_name': deviceName ?? _defaultDeviceLabel(),
      },
    );
    final data = resp.data;
    final state = data?['state'] as String? ?? '';
    final authorizeUrl = data?['authorize_url'] as String? ?? '';
    final flowType = data?['flow_type'] as String? ?? 'telegram_widget_bridge';
    if (state.isEmpty || authorizeUrl.isEmpty) {
      throw const FormatException(
        'Telegram login is not configured on this server yet.',
      );
    }
    await _authStorage.savePendingPkce(state: state, verifier: pkce.verifier);
    return TelegramAuthStartResult(
      state: state,
      authorizeUrl: authorizeUrl,
      flowType: flowType,
    );
  }

  /// Exchanges a single-use server callback code + PKCE verifier for a MyWave session.
  Future<SessionResult> exchangeTelegramCallback({
    required String code,
    required String state,
  }) async {
    final verifier = await _authStorage.consumePendingPkceVerifier(state);
    final resp = await _dio.post<Map<String, dynamic>>(
      'auth/telegram/exchange',
      data: {
        'code': code.trim(),
        if (verifier != null && verifier.isNotEmpty) 'code_verifier': verifier,
      },
    );
    return _persistIssuedSession(resp.data);
  }

  /// Backward-compatible session bootstrap used solely by automated integration tests.
  Future<SessionResult> signInWithToken(
    String accessToken, {
    String displayName = 'MyWave Listener',
  }) async {
    final trimmed = accessToken.trim();
    if (trimmed.length < 4) {
      throw const FormatException('Session token must be at least 4 characters.');
    }
    final resp = await _dio.post<Map<String, dynamic>>(
      'auth/session',
      data: {'access_token': trimmed, 'display_name': displayName},
    );
    return _persistIssuedSession(resp.data);
  }

  Future<SessionResult> _persistIssuedSession(
    Map<String, dynamic>? data,
  ) async {
    if (data == null ||
        data['access_token'] == null ||
        data['refresh_token'] == null) {
      throw const FormatException('Unexpected session response from server.');
    }
    await _authStorage.saveSession(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
    );
    return SessionResult.fromUserJson(data['user'] as Map<String, dynamic>?);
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

  Future<void> deleteAccount() async {
    try {
      await _dio.delete<void>('me');
    } catch (_) {
      // Proceed with local cleanup even if session was already revoked.
    } finally {
      await _authStorage.clearSession();
    }
  }

  // ── Profile, Sessions & Preferences Sync ─────────────────────

  Future<SessionResult?> fetchProfile() async {
    try {
      final resp = await _dio.get<Map<String, dynamic>>('me');
      if (resp.data == null) return null;
      return SessionResult.fromUserJson(resp.data);
    } catch (_) {
      return null;
    }
  }

  Future<SessionResult?> updateProfile({
    String? displayName,
    bool? personalizationEnabled,
  }) async {
    try {
      final resp = await _dio.patch<Map<String, dynamic>>(
        'me',
        data: {
          'display_name': ?displayName,
          'personalization_enabled': ?personalizationEnabled,
        },
      );
      if (resp.data == null) return null;
      return SessionResult.fromUserJson(resp.data);
    } catch (_) {
      return null;
    }
  }

  Future<List<ActiveDeviceSession>> listActiveSessions() async {
    try {
      final resp = await _dio.get<Map<String, dynamic>>('me/sessions');
      final list = resp.data?['sessions'] as List<dynamic>? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(ActiveDeviceSession.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> revokeSession(String sessionId) async {
    try {
      await _dio.delete<void>('me/sessions/$sessionId');
      return true;
    } catch (_) {
      return false;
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

  // ── Library Sync (Favorites, Artists, Albums, Playlists) ─────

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
    } catch (_) {}
  }

  Future<Set<String>?> fetchFollowedArtistIds() async {
    try {
      final resp = await _dio.get<Map<String, dynamic>>('me/artists');
      final data = resp.data?['data'] as List<dynamic>? ?? const [];
      return data
          .map((e) => (e as Map<String, dynamic>)['artist_id'].toString())
          .toSet();
    } catch (_) {
      return null;
    }
  }

  Future<void> setFollowArtist(String artistId, bool follow) async {
    try {
      if (follow) {
        await _dio.put<void>('me/artists/$artistId');
      } else {
        await _dio.delete<void>('me/artists/$artistId');
      }
    } catch (_) {}
  }

  Future<Set<String>?> fetchSavedAlbumIds() async {
    try {
      final resp = await _dio.get<Map<String, dynamic>>('me/albums');
      final data = resp.data?['data'] as List<dynamic>? ?? const [];
      return data
          .map((e) => (e as Map<String, dynamic>)['album_id'].toString())
          .toSet();
    } catch (_) {
      return null;
    }
  }

  Future<void> setSavedAlbum(String albumId, bool saved) async {
    try {
      if (saved) {
        await _dio.put<void>('me/albums/$albumId');
      } else {
        await _dio.delete<void>('me/albums/$albumId');
      }
    } catch (_) {}
  }

  // ── Recommendations & Behavioral Events ──────────────────────

  Future<HomeRecommendationsDto?> fetchHomeRecommendations() async {
    try {
      final resp = await _dio.get<Map<String, dynamic>>('recommendations/home');
      final data = resp.data;
      if (data == null) return null;

      final myWave = _parseTrackList(data['my_wave']);
      final rawShelves = data['shelves'] as List<dynamic>? ?? const [];
      final shelves = <RecommendationShelfDto>[];
      for (final item in rawShelves) {
        if (item is! Map<String, dynamic>) continue;
        final tracks = _parseTrackList(item['tracks']);
        if (tracks.isEmpty) continue;
        shelves.add(
          RecommendationShelfDto(
            id: item['id']?.toString() ?? '',
            kind: item['kind']?.toString() ?? '',
            title: item['title']?.toString() ?? '',
            subtitle: item['subtitle']?.toString() ?? '',
            tracks: tracks,
          ),
        );
      }

      return HomeRecommendationsDto(
        personalizationEnabled: data['personalization_enabled'] as bool? ?? true,
        onboardingRecommended: data['onboarding_recommended'] as bool? ?? false,
        coldStart: data['cold_start'] as bool? ?? true,
        myWave: myWave,
        shelves: shelves,
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<Track>> fetchArtistRadio(String artistId, {int limit = 20}) async {
    try {
      final resp = await _dio.get<Map<String, dynamic>>(
        'recommendations/radio/artist/$artistId',
        queryParameters: {'limit': limit},
      );
      return _parseTrackList(resp.data?['tracks']);
    } catch (_) {
      return const [];
    }
  }

  Future<void> sendBehaviorEvent(Map<String, dynamic> event) async {
    try {
      await _dio.post<void>('events/batch', data: {'events': [event]});
    } catch (_) {
      // Telemetry never blocks playback UX.
    }
  }

  Future<void> sendRecommendationFeedback({
    required String targetType,
    required String targetId,
    required String action,
  }) async {
    try {
      await _dio.post<void>(
        'recommendations/feedback',
        data: {
          'target_type': targetType,
          'target_id': targetId,
          'action': action,
        },
      );
    } catch (_) {}
  }

  Future<bool> resetTasteProfile() async {
    try {
      await _dio.post<void>('recommendations/reset');
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> submitTasteOnboarding({
    required List<String> genres,
    List<String> artistIds = const [],
    bool skipped = false,
  }) async {
    try {
      await _dio.put<void>(
        'recommendations/onboarding',
        data: {
          'genres': genres,
          'artist_ids': artistIds,
          'skipped': skipped,
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchAvailableFormats(
    String trackId,
  ) async {
    try {
      final resp = await _dio.get<Map<String, dynamic>>(
        'track/$trackId/formats',
      );
      final list = resp.data?['available_formats'] as List<dynamic>? ?? const [];
      return list.cast<Map<String, dynamic>>();
    } catch (_) {
      return const [];
    }
  }

  List<Track> _parseTrackList(dynamic raw) {
    if (raw is! List) return const [];
    final tracks = <Track>[];
    for (final item in raw) {
      if (item is! Map<String, dynamic>) continue;
      final artistMap = item['artist'] as Map<String, dynamic>?;
      final albumMap = item['album'] as Map<String, dynamic>?;
      tracks.add(
        Track(
          id: item['id'].toString(),
          title: item['title'] as String? ?? 'Unknown Track',
          durationSeconds: (item['duration'] as num?)?.toInt() ?? 0,
          isExplicit: item['explicit_lyrics'] as bool? ?? false,
          previewUrl: item['preview'] as String?,
          artist: artistMap != null
              ? Artist(
                  id: artistMap['id'].toString(),
                  name: artistMap['name'] as String? ?? 'Unknown Artist',
                  pictureUrl:
                      (artistMap['picture_xl'] ?? artistMap['picture_medium'])
                          as String?,
                  fans: (artistMap['nb_fan'] as num?)?.toInt(),
                )
              : null,
          album: albumMap != null
              ? Album(
                  id: albumMap['id'].toString(),
                  title: albumMap['title'] as String? ?? 'Unknown Album',
                  coverUrl:
                      (albumMap['cover_xl'] ?? albumMap['cover_medium'])
                          as String?,
                  releaseDate: albumMap['release_date'] as String?,
                  trackCount: (albumMap['nb_tracks'] as num?)?.toInt(),
                  isExplicit: albumMap['explicit_lyrics'] as bool? ?? false,
                )
              : null,
        ),
      );
    }
    return tracks;
  }

  String _defaultDeviceLabel() {
    switch (TelegramWebAppBridge.platform) {
      case 'ios':
        return 'MyWave iOS';
      case 'android':
        return 'MyWave Android';
      case 'macos':
        return 'MyWave macOS';
      default:
        return 'MyWave Web';
    }
  }
}
