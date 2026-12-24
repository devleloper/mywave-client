import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mywave/core/services/local_proxy_server.dart';
import 'package:mywave/data/datasources/local/download_service.dart';
import 'package:mywave/data/datasources/remote/catalog_repository_impl.dart';
import 'package:mywave/domain/entities/track.dart';

void main() {
  group('CatalogRepositoryImpl (Deezer contract)', () {
    late HttpServer server;
    late CatalogRepositoryImpl repo;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        req.response.headers.contentType = ContentType.json;
        switch (req.uri.path) {
          case '/api/v1/chart':
            req.response.write(
              jsonEncode({
                'tracks': {
                  'data': [
                    {
                      'id': '3818963601',
                      'title': 'Dracula',
                      'duration': 209,
                      'explicit_lyrics': true,
                      'preview': 'https://cdnt-preview.dzcdn.net/sample.mp3',
                      'artist': {
                        'id': '134790',
                        'name': 'Tame Impala',
                        'picture_xl': 'https://cdn-images.dzcdn.net/art_xl.jpg',
                        'picture_medium':
                            'https://cdn-images.dzcdn.net/art_med.jpg',
                        'nb_fan': 4200000,
                      },
                      'album': {
                        'id': '910510411',
                        'title': 'Dracula Single',
                        'cover_xl': 'https://cdn-images.dzcdn.net/cov_xl.jpg',
                      },
                    },
                  ],
                },
              }),
            );
          case '/api/v1/search/':
            req.response.write(
              jsonEncode({
                'tracks': [
                  {
                    'id': '67238732',
                    'title': 'Instant Crush',
                    'duration': 337,
                    'explicit_lyrics': false,
                    'preview': 'https://cdnt-preview.dzcdn.net/crush.mp3',
                    'artist': {
                      'id': '27',
                      'name': 'Daft Punk',
                      'picture_xl': 'https://cdn-images.dzcdn.net/dp_xl.jpg',
                    },
                    'album': {
                      'id': '6575789',
                      'title': 'Random Access Memories',
                      'cover_xl': 'https://cdn-images.dzcdn.net/ram_xl.jpg',
                    },
                  },
                ],
                'albums': [
                  {
                    'id': '6575789',
                    'title': 'Random Access Memories',
                    'cover_xl': 'https://cdn-images.dzcdn.net/ram_xl.jpg',
                    'nb_tracks': 13,
                    'release_date': '2013-05-17',
                    'explicit_lyrics': false,
                    'artist': {
                      'id': '27',
                      'name': 'Daft Punk',
                      'picture_xl': 'https://cdn-images.dzcdn.net/dp_xl.jpg',
                    },
                  },
                ],
                'artists': [
                  {
                    'id': '27',
                    'name': 'Daft Punk',
                    'picture_xl': 'https://cdn-images.dzcdn.net/dp_xl.jpg',
                    'nb_fan': 5262969,
                  },
                ],
              }),
            );
          case '/api/v1/album/302127':
            req.response.write(
              jsonEncode({
                'id': '302127',
                'title': 'Discovery',
                'cover_xl': 'https://cdn-images.dzcdn.net/disc_xl.jpg',
                'nb_tracks': 14,
                'release_date': '2001-03-07',
                'explicit_lyrics': false,
                'artist': {
                  'id': '27',
                  'name': 'Daft Punk',
                  'picture_xl': 'https://cdn-images.dzcdn.net/dp_xl.jpg',
                },
                'tracks': {
                  'data': [
                    {
                      'id': '3135553',
                      'title': 'One More Time',
                      'duration': 320,
                      'explicit_lyrics': false,
                      'preview': '',
                      'artist': {'id': '27', 'name': 'Daft Punk'},
                    },
                  ],
                },
              }),
            );
          case '/api/v1/artist/27':
            req.response.write(
              jsonEncode({
                'id': '27',
                'name': 'Daft Punk',
                'picture_xl': 'https://cdn-images.dzcdn.net/dp_xl.jpg',
                'nb_fan': 5262969,
              }),
            );
          case '/api/v1/artist/27/top':
            req.response.write(
              jsonEncode({
                'data': [
                  {
                    'id': '67238732',
                    'title': 'Instant Crush',
                    'duration': 337,
                    'preview': 'https://cdnt-preview.dzcdn.net/crush.mp3',
                  },
                ],
              }),
            );
          case '/api/v1/artist/27/albums':
            req.response.write(
              jsonEncode({
                'data': [
                  {
                    'id': '6575789',
                    'title': 'Random Access Memories',
                    'cover_xl': 'https://cdn-images.dzcdn.net/ram_xl.jpg',
                    'nb_tracks': 13,
                    'release_date': '2013-05-17',
                  },
                ],
              }),
            );
          case '/api/v1/lyrics/67238732':
            req.response.write(
              jsonEncode({
                'synced': '[00:10.00] I did not want to be the one to forget',
                'plain': 'I did not want to be the one to forget',
                'source': 'LRCLIB',
              }),
            );
          default:
            req.response.statusCode = HttpStatus.notFound;
        }
        await req.response.close();
      });

      final dio = Dio(
        BaseOptions(baseUrl: 'http://127.0.0.1:${server.port}/api/v1/'),
      );
      repo = CatalogRepositoryImpl(dio);
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('maps chart tracks with XL artwork, artist fans, and preview URL', () async {
      final charts = await repo.getCharts();
      expect(charts, hasLength(1));
      final t = charts.first;
      expect(t.id, '3818963601');
      expect(t.isExplicit, isTrue);
      expect(t.previewUrl, 'https://cdnt-preview.dzcdn.net/sample.mp3');
      expect(t.album?.coverUrl, 'https://cdn-images.dzcdn.net/cov_xl.jpg');
      expect(t.artist?.pictureUrl, 'https://cdn-images.dzcdn.net/art_xl.jpg');
      expect(t.artist?.fans, 4200000);
    });

    test('maps search tracks, enriched albums, and artists', () async {
      final res = await repo.search('Daft Punk');
      expect(res.tracks, hasLength(1));
      expect(res.albums, hasLength(1));
      expect(res.artists, hasLength(1));
      expect(res.albums.first.trackCount, 13);
      expect(res.albums.first.releaseDate, '2013-05-17');
      expect(res.albums.first.artist?.name, 'Daft Punk');
      expect(res.artists.first.fans, 5262969);
    });

    test('inherits album cover and artist portrait onto tracks and normalizes empty preview', () async {
      final album = await repo.getAlbumDetails('302127');
      expect(album.title, 'Discovery');
      expect(album.tracks, hasLength(1));
      final track = album.tracks!.first;
      expect(track.previewUrl, isNull);
      expect(track.album?.coverUrl, 'https://cdn-images.dzcdn.net/disc_xl.jpg');
      expect(track.artist?.pictureUrl, 'https://cdn-images.dzcdn.net/dp_xl.jpg');
    });

    test('fetches artist details, top tracks, albums, and LRCLIB lyrics', () async {
      final artist = await repo.getArtistDetails('27');
      final top = await repo.getArtistTopTracks('27');
      final albums = await repo.getArtistAlbums('27');
      final lyrics = await repo.getLyrics(top.first);

      expect(artist.fans, 5262969);
      expect(top.first.title, 'Instant Crush');
      expect(albums.first.trackCount, 13);
      expect(lyrics?.synced, contains('forget'));
      expect(lyrics?.source, 'LRCLIB');
    });
  });

  group('DownloadServiceImpl.resolveExtension', () {
    const deezerTrack = Track(
      id: '3818963601',
      title: 'Dracula',
      durationSeconds: 209,
      previewUrl: 'https://cdnt-preview.dzcdn.net/sample.mp3',
    );
    const sampleTrack = Track(
      id: 'trk_1001',
      title: 'Lagoon',
      durationSeconds: 45,
    );

    test('picks container extension matching upstream Content-Type', () {
      expect(
        DownloadServiceImpl.resolveExtension(
          contentType: 'audio/mpeg',
          track: deezerTrack,
        ),
        'mp3',
      );
      expect(
        DownloadServiceImpl.resolveExtension(
          contentType: 'audio/flac',
          track: deezerTrack,
        ),
        'flac',
      );
      expect(
        DownloadServiceImpl.resolveExtension(
          contentType: 'audio/wav',
          track: sampleTrack,
        ),
        'wav',
      );
      expect(
        DownloadServiceImpl.resolveExtension(
          contentType: null,
          track: deezerTrack,
        ),
        'mp3',
      );
      expect(
        DownloadServiceImpl.resolveExtension(
          contentType: null,
          track: sampleTrack,
        ),
        'wav',
      );
    });
  });

  group('LocalProxyServer MP3 preview headers', () {
    test('captures MP3 preview X-Audio-Format and preserves Range 206', () async {
      final payload = List<int>.generate(64, (i) => i);
      final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      upstream.listen((req) async {
        req.response.headers.set('accept-ranges', 'bytes');
        req.response.headers.set('content-type', 'audio/mpeg');
        req.response.headers.set(
          'x-audio-format',
          'MP3 - 128 kbps (Deezer Preview)',
        );
        req.response.headers.set('x-audio-quality', 'MP3_128');
        if (req.headers.value('range') == 'bytes=0-15') {
          req.response.statusCode = HttpStatus.partialContent;
          req.response.headers.set('content-range', 'bytes 0-15/64');
          req.response.headers.set('content-length', '16');
          req.response.add(payload.sublist(0, 16));
        } else {
          req.response.statusCode = HttpStatus.ok;
          req.response.headers.set('content-length', '64');
          if (req.method != 'HEAD') {
            req.response.add(payload);
          }
        }
        await req.response.close();
      });

      final proxy = LocalProxyServer();
      await proxy.start();
      try {
        proxy.registerTrack(
          trackId: '3818963601',
          apiKey: '',
          arl: '',
          bearerToken: 'synthetic-bearer-token',
          backendBaseUrl: 'http://127.0.0.1:${upstream.port}/api/v1',
        );

        final uri = Uri.parse(
          proxy.proxyUrlFor('3818963601', extension: 'mp3'),
        );
        final resp = await http.get(uri, headers: {'Range': 'bytes=0-15'});
        expect(resp.statusCode, 206);
        expect(resp.headers['content-type'], 'audio/mpeg');
        expect(resp.bodyBytes.length, 16);
        expect(
          proxy.lastStreamFormat.value.label,
          'MP3 - 128 kbps (Deezer Preview)',
        );
      } finally {
        await proxy.stop();
        await upstream.close(force: true);
      }
    });
  });
}
