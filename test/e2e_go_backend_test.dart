import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mywave/core/network/auth_interceptor.dart';
import 'package:mywave/core/services/local_proxy_server.dart';
import 'package:mywave/data/datasources/local/auth_storage.dart';
import 'package:mywave/data/datasources/remote/auth_api_client.dart';
import 'package:mywave/data/datasources/remote/catalog_repository_impl.dart';
import 'package:mywave/domain/entities/app_settings.dart';

class _MemAuthStorage implements AuthStorage {
  String? _token;
  String? _access;
  String? _refresh;

  @override
  Future<void> clearSession() async {
    _token = null;
    _access = null;
    _refresh = null;
  }

  @override
  Future<void> clearToken() => clearSession();

  @override
  Future<String?> getAccessToken() async => _access;

  @override
  Future<String?> getRefreshToken() async => _refresh;

  @override
  Future<String?> getToken() async => _access ?? _token;

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
  }) async {
    _access = accessToken;
    _refresh = refreshToken;
    _token = accessToken;
  }

  @override
  Future<void> saveToken(String token) async => _token = token;
}

void main() {
  final e2eBaseUrl = Platform.environment['E2E_API_URL'];

  test(
    'Full stack E2E: Flutter client -> Go API -> catalog, lyrics, preferences, streaming Range & multi-user isolation',
    () async {
      if (e2eBaseUrl == null || e2eBaseUrl.isEmpty) {
        return; // Skipped unless E2E_API_URL is provided
      }

      final base = e2eBaseUrl.endsWith('/') ? e2eBaseUrl : '$e2eBaseUrl/';
      final authStorageA = _MemAuthStorage();
      final opts = BaseOptions(
        baseUrl: base,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );
      final dioA = Dio(opts)
        ..interceptors.add(AuthInterceptor(authStorageA, Dio(opts)));
      final sessionA = MyWaveSessionClient(dioA, authStorageA);
      final catalogA = CatalogRepositoryImpl(dioA);

      // 1. User A signs in through Go API
      final resA = await sessionA.signInWithToken(
        'e2e-user-a-token-secret',
        displayName: 'E2E Alice',
      );
      expect(resA.displayName, 'E2E Alice');
      expect(await authStorageA.getAccessToken(), isNotEmpty);

      // 2. Fetch charts, search, album, artist, lyrics
      final swChart = Stopwatch()..start();
      final charts = await catalogA.getCharts();
      swChart.stop();
      expect(charts.length, greaterThanOrEqualTo(6));

      final search = await catalogA.search('Lagoon');
      expect(search.tracks, isNotEmpty);

      final first = charts.first;
      final album = await catalogA.getAlbumDetails(first.album!.id);
      expect(album.tracks, isNotEmpty);

      final artist = await catalogA.getArtistDetails(first.artist!.id);
      expect(artist.name, isNotEmpty);

      final lyrics = await catalogA.getLyrics(first);
      expect(lyrics?.synced, isNotNull);

      // 3. Push preferences & favorite for User A
      final ver = await sessionA.pushRemotePreferences(
        const AppSettings(
          isDarkMode: false,
          matchCoverColors: false,
          playerStyle: PlayerStyle.vinyl,
          qualityPreference: AudioQualityPreference.lossless,
        ),
      );
      expect(ver, greaterThanOrEqualTo(2));
      await sessionA.setRemoteFavorite(first.id, true);

      // 4. Stream audio through LocalProxyServer -> Go API (HEAD + Range 206 + honest format header)
      final proxy = LocalProxyServer();
      await proxy.start();
      try {
        proxy.registerTrack(
          trackId: first.id,
          apiKey: '',
          arl: '',
          bearerToken: (await authStorageA.getAccessToken())!,
          backendBaseUrl: base,
          quality: 'FLAC',
        );

        final headResp = await http.head(Uri.parse(proxy.proxyUrlFor(first.id)));
        expect(headResp.statusCode, 200);
        expect(headResp.headers['accept-ranges'], 'bytes');
        expect(proxy.lastStreamFormat.value.label, contains('WAV'));

        final swStream = Stopwatch()..start();
        final rangeResp = await http.get(
          Uri.parse(proxy.proxyUrlFor(first.id)),
          headers: {'Range': 'bytes=0-2047'},
        );
        swStream.stop();
        expect(rangeResp.statusCode, 206);
        expect(rangeResp.bodyBytes.length, 2048);
        expect(String.fromCharCodes(rangeResp.bodyBytes.take(4)), 'RIFF');

        // 5. User B signs in and MUST NOT see User A's preferences or favorites
        final authStorageB = _MemAuthStorage();
        final dioB = Dio(opts)
          ..interceptors.add(AuthInterceptor(authStorageB, Dio(opts)));
        final sessionB = MyWaveSessionClient(dioB, authStorageB);
        await sessionB.signInWithToken(
          'e2e-user-b-token-secret',
          displayName: 'E2E Bob',
        );
        final prefsB = await sessionB.fetchRemotePreferences();
        final favsB = await sessionB.fetchRemoteFavoriteIds();
        expect(prefsB?['player_style'], 'cinema');
        expect(favsB, isEmpty);

        // 6. Sign out User A revokes server session
        await sessionA.signOut();
        expect(await authStorageA.getAccessToken(), isNull);
        expect(swChart.elapsedMilliseconds, lessThan(2000));
        expect(swStream.elapsedMilliseconds, lessThan(2000));
      } finally {
        await proxy.stop();
      }
    },
  );
}
