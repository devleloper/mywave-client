import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/network_module.dart';
import '../../../../domain/entities/album.dart';
import '../../../../domain/entities/artist.dart';
import '../../../../domain/entities/lyrics.dart';
import '../../../../domain/entities/search_result.dart';
import '../../../../domain/entities/track.dart';
import '../../../../domain/repositories/catalog_repository.dart';

class _CachedValue<T> {
  final T value;
  final DateTime expiresAt;

  const _CachedValue(this.value, this.expiresAt);

  bool get isFresh => DateTime.now().isBefore(expiresAt);
}

@LazySingleton(as: CatalogRepository)
class CatalogRepositoryImpl implements CatalogRepository {
  final Dio _dio;

  final Map<String, _CachedValue<dynamic>> _cache = {};
  final Map<String, Future<dynamic>> _inFlight = {};
  static const int _maxCacheEntries = 200;

  CatalogRepositoryImpl(this._dio);

  Future<T> _cachedFetch<T>(
    String key,
    Duration ttl,
    Future<T> Function() loader,
  ) {
    final hit = _cache[key];
    if (hit != null && hit.isFresh) {
      return Future<T>.value(hit.value as T);
    }
    final pending = _inFlight[key];
    if (pending != null) {
      return pending as Future<T>;
    }
    final future = loader().then((result) {
      if (_cache.length >= _maxCacheEntries) {
        _cache.remove(_cache.keys.first);
      }
      _cache[key] = _CachedValue<T>(result, DateTime.now().add(ttl));
      return result;
    }).whenComplete(() {
      _inFlight.remove(key);
    });
    _inFlight[key] = future;
    return future;
  }

  void clearCache() {
    _cache.clear();
  }

  @override
  Future<SearchResult> search(String query) {
    final normalized = query.trim().toLowerCase();
    return _cachedFetch<SearchResult>(
      'search:$normalized',
      const Duration(minutes: 2),
      () async {
        final response =
            await _dio.get('search/', queryParameters: {'q': query});
        final data = response.data as Map<String, dynamic>? ?? const {};

        final tracksList = data['tracks'] as List? ?? const [];
        final albumsList = data['albums'] as List? ?? const [];
        final artistsList = data['artists'] as List? ?? const [];

        final tracks = _mapTracks(tracksList);
        final albums = albumsList
            .whereType<Map<String, dynamic>>()
            .map(_mapAlbum)
            .toList();
        final artists = artistsList
            .whereType<Map<String, dynamic>>()
            .map(_mapArtist)
            .toList();

        return SearchResult(tracks: tracks, albums: albums, artists: artists);
      },
    );
  }

  @override
  Future<Album> getAlbumDetails(String providerId) {
    return _cachedFetch<Album>(
      'album:$providerId',
      const Duration(minutes: 5),
      () async {
        final response = await _dio.get('album/$providerId');
        final data = response.data as Map<String, dynamic>;

        final parentAlbum = _mapAlbum(data);

        List<Track>? tracks;
        final rawTracks = data['tracks'];
        if (rawTracks is Map<String, dynamic> && rawTracks['data'] is List) {
          tracks = _mapTracks(
            rawTracks['data'] as List,
            fallbackAlbum: parentAlbum,
            fallbackArtist: parentAlbum.artist,
          );
        }

        return Album(
          id: parentAlbum.id,
          title: parentAlbum.title,
          coverUrl: parentAlbum.coverUrl,
          artist: parentAlbum.artist,
          trackCount: parentAlbum.trackCount ?? tracks?.length,
          releaseDate: parentAlbum.releaseDate,
          isExplicit: parentAlbum.isExplicit,
          tracks: tracks,
        );
      },
    );
  }

  @override
  Future<Artist> getArtistDetails(String providerId) {
    return _cachedFetch<Artist>(
      'artist:$providerId',
      const Duration(minutes: 5),
      () async {
        final response = await _dio.get('artist/$providerId');
        final data = response.data as Map<String, dynamic>;
        return _mapArtist(data);
      },
    );
  }

  @override
  Future<List<Track>> getArtistTopTracks(String providerId) {
    return _cachedFetch<List<Track>>(
      'artist_top:$providerId',
      const Duration(minutes: 5),
      () async {
        final response = await _dio.get(
          'artist/$providerId/top',
          queryParameters: {'limit': 50},
        );
        final data = response.data as Map<String, dynamic>? ?? const {};
        return _mapTracks(data['data'] as List? ?? const []);
      },
    );
  }

  @override
  Future<List<Album>> getArtistAlbums(String providerId) {
    return _cachedFetch<List<Album>>(
      'artist_albums:$providerId',
      const Duration(minutes: 5),
      () async {
        final response = await _dio.get(
          'artist/$providerId/albums',
          queryParameters: {'limit': 50},
        );
        final data = response.data as Map<String, dynamic>? ?? const {};
        final albumsList = data['data'] as List? ?? const [];
        return albumsList
            .whereType<Map<String, dynamic>>()
            .map(_mapAlbum)
            .toList();
      },
    );
  }

  @override
  Future<List<Track>> getCharts() {
    return _cachedFetch<List<Track>>(
      'charts',
      const Duration(minutes: 2),
      () async {
        final response = await _dio.get('chart');
        final data = response.data as Map<String, dynamic>? ?? const {};
        final tracksObj = data['tracks'] as Map<String, dynamic>? ?? const {};
        return _mapTracks(tracksObj['data'] as List? ?? const []);
      },
    );
  }

  @override
  Future<Lyrics?> getLyrics(Track track) {
    return _cachedFetch<Lyrics?>(
      'lyrics:${track.id}',
      const Duration(minutes: 15),
      () async {
        try {
          final response = await _dio.get(
            'lyrics/${track.id}',
            queryParameters: {
              if (track.title.isNotEmpty) 'track_name': track.title,
              if (track.artist?.name != null) 'artist_name': track.artist!.name,
              if (track.album?.title != null) 'album_name': track.album!.title,
              if (track.durationSeconds > 0) 'duration': track.durationSeconds,
            },
          );

          final data = response.data;
          if (data is Map<String, dynamic> &&
              (data['synced'] != null || data['plain'] != null)) {
            return Lyrics.fromJson(data);
          }
          return null;
        } catch (_) {
          return null;
        }
      },
    );
  }

  static String? _firstNonEmpty(List<dynamic> candidates) {
    for (final c in candidates) {
      if (c is String && c.trim().isNotEmpty) {
        return c.trim();
      }
    }
    return null;
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  Artist _mapArtist(Map<String, dynamic> json) {
    final rawPic = _firstNonEmpty([
      json['picture_xl'],
      json['picture_big'],
      json['picture_medium'],
      json['picture_small'],
      json['picture'],
    ]);
    return Artist(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unknown Artist',
      pictureUrl: NetworkModule.resolveMediaUrl(rawPic),
      fans: _asInt(json['nb_fan']),
    );
  }

  Album _mapAlbum(Map<String, dynamic> json) {
    final rawCover = _firstNonEmpty([
      json['cover_xl'],
      json['cover_big'],
      json['cover_medium'],
      json['cover_small'],
      json['cover'],
    ]);
    final rawArtist = json['artist'];
    return Album(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Unknown Album',
      coverUrl: NetworkModule.resolveMediaUrl(rawCover),
      trackCount: _asInt(json['nb_tracks']),
      isExplicit: json['explicit_lyrics'] == true,
      releaseDate: _firstNonEmpty([json['release_date']]),
      artist: rawArtist is Map<String, dynamic> ? _mapArtist(rawArtist) : null,
    );
  }

  List<Track> _mapTracks(
    List<dynamic> data, {
    Album? fallbackAlbum,
    Artist? fallbackArtist,
  }) {
    return data.whereType<Map<String, dynamic>>().map((json) {
      Artist? artist;
      final rawArtist = json['artist'];
      if (rawArtist is Map<String, dynamic>) {
        final mapped = _mapArtist(rawArtist);
        final pic = mapped.pictureUrl ??
            (fallbackArtist != null && fallbackArtist.id == mapped.id
                ? fallbackArtist.pictureUrl
                : null);
        final fans = mapped.fans ??
            (fallbackArtist != null && fallbackArtist.id == mapped.id
                ? fallbackArtist.fans
                : null);
        artist = Artist(
          id: mapped.id,
          name: mapped.name,
          pictureUrl: pic,
          fans: fans,
        );
      } else {
        artist = fallbackArtist;
      }

      Album? album;
      final rawAlbum = json['album'];
      if (rawAlbum is Map<String, dynamic>) {
        final mapped = _mapAlbum(rawAlbum);
        final cover = mapped.coverUrl ??
            (fallbackAlbum != null && fallbackAlbum.id == mapped.id
                ? fallbackAlbum.coverUrl
                : null);
        album = Album(
          id: mapped.id,
          title: mapped.title,
          coverUrl: cover,
          artist: mapped.artist ?? artist,
          trackCount: mapped.trackCount ?? fallbackAlbum?.trackCount,
          releaseDate: mapped.releaseDate ?? fallbackAlbum?.releaseDate,
          isExplicit: mapped.isExplicit,
        );
      } else if (fallbackAlbum != null) {
        album = Album(
          id: fallbackAlbum.id,
          title: fallbackAlbum.title,
          coverUrl: fallbackAlbum.coverUrl,
          artist: fallbackAlbum.artist ?? artist,
          trackCount: fallbackAlbum.trackCount,
          releaseDate: fallbackAlbum.releaseDate,
          isExplicit: fallbackAlbum.isExplicit,
        );
      }

      return Track(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        durationSeconds: _asInt(json['duration']) ?? 0,
        isExplicit: json['explicit_lyrics'] == true,
        previewUrl: _firstNonEmpty([json['preview']]),
        streamUrl: null,
        artist: artist,
        album: album,
      );
    }).toList();
  }
}
