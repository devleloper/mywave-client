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
  String? _providerArl;
  String? _pkceState;
  String? _pkceVerifier;

  @override
  Future<void> clearSession() async {
    _token = null;
    _access = null;
    _refresh = null;
    _providerArl = null;
    _pkceState = null;
    _pkceVerifier = null;
  }

  @override
  Future<void> savePendingPkce({
    required String state,
    required String verifier,
  }) async {
    _pkceState = state;
    _pkceVerifier = verifier;
  }

  @override
  Future<String?> consumePendingPkceVerifier(String state) async {
    final ok = _pkceState == state ? _pkceVerifier : null;
    _pkceState = null;
    _pkceVerifier = null;
    return ok;
  }

  @override
  Future<void> clearToken() => clearSession();

  @override
  Future<String?> getAccessToken() async => _access;

  @override
  Future<String?> getRefreshToken() async => _refresh;

  @override
  Future<void> saveProviderArl(String arl) async {
    _providerArl = arl;
  }

  @override
  Future<String?> getProviderArl() async => _providerArl;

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

bool _looksLikeMp3(List<int> bytes) {
  if (bytes.length < 3) return false;
  // ID3v2 tag header ("ID3") or MPEG audio frame sync (0xFF followed by 0xE0..0xFF)
  final hasId3 = bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33;
  final hasSync = bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0;
  return hasId3 || hasSync;
}

void main() {
  final e2eBaseUrl = Platform.environment['E2E_API_URL'];

  test(
    'Full stack E2E: Flutter client -> Go API -> catalog, covers, albums, artists, lyrics, Range streaming & multi-user isolation',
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

      // 2. Fetch charts, search, album, artist, artist top/albums, lyrics
      final charts = await catalogA.getCharts();
      expect(charts.length, greaterThanOrEqualTo(6));

      final first = charts.first;
      final isSampleMode = first.id.startsWith('trk_');

      expect(first.title, isNotEmpty);
      expect(first.album?.coverUrl, isNotNull);
      expect(first.artist?.name, isNotEmpty);

      final search = await catalogA.search(
        isSampleMode ? 'Lagoon' : 'Daft Punk',
      );
      expect(search.tracks, isNotEmpty);
      expect(search.albums, isNotEmpty);
      expect(search.artists, isNotEmpty);
      if (!isSampleMode) {
        expect(search.albums.first.artist?.name, isNotNull);
        expect(search.albums.first.coverUrl, contains('dzcdn.net'));
        expect(search.artists.first.pictureUrl, contains('dzcdn.net'));
      }

      final album = await catalogA.getAlbumDetails(first.album!.id);
      expect(album.title, isNotEmpty);
      expect(album.coverUrl, isNotNull);
      expect(album.tracks, isNotEmpty);

      final artist = await catalogA.getArtistDetails(first.artist!.id);
      expect(artist.name, isNotEmpty);
      expect(artist.pictureUrl, isNotNull);

      final artistTop = await catalogA.getArtistTopTracks(first.artist!.id);
      expect(artistTop, isNotEmpty);

      final artistAlbums = await catalogA.getArtistAlbums(first.artist!.id);
      expect(artistAlbums, isNotEmpty);

      final lyricsTrack = isSampleMode
          ? first
          : search.tracks.firstWhere(
              (t) => t.title.toLowerCase().contains('instant crush'),
              orElse: () => search.tracks.first,
            );
      final lyrics = await catalogA.getLyrics(lyricsTrack);
      if (isSampleMode) {
        expect(lyrics?.synced, isNotNull);
      }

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
      final playableTrack = isSampleMode
          ? first
          : charts.firstWhere(
              (t) => t.previewUrl != null && t.previewUrl!.isNotEmpty,
              orElse: () => first,
            );
      final ext = isSampleMode ? 'wav' : 'mp3';

      final proxy = LocalProxyServer();
      await proxy.start();
      try {
        proxy.registerTrack(
          trackId: playableTrack.id,
          apiKey: '',
          arl: '',
          bearerToken: (await authStorageA.getAccessToken())!,
          backendBaseUrl: base,
          quality: 'AUTOMATIC',
        );

        final proxyUri = Uri.parse(
          proxy.proxyUrlFor(playableTrack.id, extension: ext),
        );

        final headResp = await http.head(proxyUri);
        expect(headResp.statusCode, 200);
        expect(headResp.headers['accept-ranges'], 'bytes');
        if (isSampleMode) {
          expect(proxy.lastStreamFormat.value.label, contains('WAV'));
        } else {
          expect(headResp.headers['content-type'], contains('audio/mpeg'));
          expect(proxy.lastStreamFormat.value.label, contains('MP3'));
        }

        final rangeResp = await http.get(
          proxyUri,
          headers: {'Range': 'bytes=0-2047'},
        );
        expect(rangeResp.statusCode, 206);
        expect(rangeResp.bodyBytes.length, 2048);
        if (isSampleMode) {
          expect(String.fromCharCodes(rangeResp.bodyBytes.take(4)), 'RIFF');
        } else {
          expect(_looksLikeMp3(rangeResp.bodyBytes), isTrue);
        }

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
      } finally {
        await proxy.stop();
      }
    },
  );
}
