import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:injectable/injectable.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:rxdart/rxdart.dart';

import '../../../core/network/network_module.dart';
import '../../../core/services/local_proxy_server.dart';
import '../../../domain/entities/app_settings.dart';
import '../../../domain/entities/playback_context.dart';
import '../../../domain/entities/track.dart';
import '../../../domain/repositories/audio_player_repository.dart' as domain;
import 'auth_storage.dart';

@LazySingleton(as: domain.AudioPlayerRepository)
class AudioPlayerServiceImpl implements domain.AudioPlayerRepository {
  final ja.AudioPlayer _player;
  final AuthStorage _authStorage;
  final LocalProxyServer _proxyServer;

  List<Track> _currentQueue = [];
  int _currentIndex = -1;
  AudioQualityPreference _quality = AudioQualityPreference.automatic;
  int _qualityChangeSeq = 0;

  final BehaviorSubject<Track?> _currentTrackSubject =
      BehaviorSubject.seeded(null);
  final BehaviorSubject<ActualStreamFormat> _actualFormatSubject =
      BehaviorSubject.seeded(ActualStreamFormat.unknown);

  AudioPlayerServiceImpl(this._authStorage, this._proxyServer)
      : _player = ja.AudioPlayer() {
    _proxyServer.lastStreamFormat.addListener(_onProxyFormatUpdated);

    _player.playbackEventStream.listen(
      (event) {
        debugPrint(
          '[AudioPlayer] PlaybackEvent: state=${event.processingState}'
          ', index=${event.currentIndex}',
        );
      },
      onError: (Object e, StackTrace st) {
        debugPrint('[AudioPlayer] PlaybackEvent error: $e');
      },
    );

    _player.currentIndexStream.listen((index) {
      if (index != null && index >= 0 && index < _currentQueue.length) {
        _currentIndex = index;
        final tr = _currentQueue[index];
        _currentTrackSubject.add(tr);
        if (tr.isDownloaded && tr.localPath != null) {
          final ext = tr.localPath!.split('.').last.toUpperCase();
          _actualFormatSubject.add(
            ActualStreamFormat(
              label: 'Downloaded · $ext',
              qualityCode: ext,
              isLocalFile: true,
            ),
          );
        }
      }
    });
  }

  void _onProxyFormatUpdated() {
    final current = _currentTrackSubject.value;
    if (current != null && current.isDownloaded) return;
    _actualFormatSubject.add(_proxyServer.lastStreamFormat.value);
  }

  @override
  Stream<Track?> get currentTrackStream => _currentTrackSubject.stream;

  @override
  Stream<bool> get isPlayingStream => _player.playingStream;

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<Duration> get bufferedPositionStream => _player.bufferedPositionStream;

  @override
  Stream<Duration?> get durationStream => _player.durationStream;

  @override
  Stream<double> get volumeStream => _player.volumeStream;

  @override
  Stream<ActualStreamFormat> get actualFormatStream =>
      _actualFormatSubject.stream;

  @override
  Track? get currentTrack => _currentTrackSubject.value;

  @override
  List<Track> get currentQueue => List.unmodifiable(_currentQueue);

  @override
  double get volume => _player.volume;

  @override
  ActualStreamFormat get actualFormat => _actualFormatSubject.value;

  @override
  Future<void> playTrack(
    Track track, {
    PlaybackContext? context,
    List<Track>? initialQueue,
  }) async {
    _currentQueue = List<Track>.from(initialQueue ?? [track]);
    final initialIndex = _currentQueue.indexWhere((t) => t.id == track.id);
    _currentIndex = initialIndex >= 0 ? initialIndex : 0;

    if (_currentQueue.isNotEmpty) {
      _currentTrackSubject.add(_currentQueue[_currentIndex]);
    }

    final sources = await _buildSources(_currentQueue);

    try {
      await _player.setAudioSources(
        sources,
        initialIndex: _currentIndex,
        initialPosition: Duration.zero,
      );
      await _player.play();
    } catch (e) {
      debugPrint('[AudioPlayer] Error starting playback: $e');
    }
  }

  @override
  Future<void> addTracksToQueue(List<Track> tracks) async {
    _currentQueue.addAll(tracks);
    final allSources = await _buildSources(_currentQueue);
    try {
      await _player.setAudioSources(
        allSources,
        initialIndex: _currentIndex >= 0 ? _currentIndex : 0,
        initialPosition: _player.position,
      );
    } catch (e) {
      debugPrint('[AudioPlayer] Error adding tracks to queue: $e');
    }
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> resume() => _player.play();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() => _player.seekToNext();

  @override
  Future<void> skipToPrevious() => _player.seekToPrevious();

  @override
  Future<void> setShuffleMode(bool enabled) async {
    await _player.setShuffleModeEnabled(enabled);
    if (enabled) await _player.shuffle();
  }

  @override
  Future<void> setRepeatMode(domain.RepeatMode mode) async {
    switch (mode) {
      case domain.RepeatMode.off:
        await _player.setLoopMode(ja.LoopMode.off);
      case domain.RepeatMode.one:
        await _player.setLoopMode(ja.LoopMode.one);
      case domain.RepeatMode.all:
        await _player.setLoopMode(ja.LoopMode.all);
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    await _player.setVolume(volume.clamp(0.0, 1.0));
  }

  @override
  Future<void> setQualityPreference(AudioQualityPreference quality) async {
    _quality = quality;
    final active = currentTrack;
    if (active == null || active.isDownloaded || _currentQueue.isEmpty) {
      // Downloaded files always play in their real local format without re-downloading.
      return;
    }

    final seq = ++_qualityChangeSeq;
    final savedPos = _player.position;
    final wasPlaying = _player.playing;
    final savedIndex = _currentIndex.clamp(0, _currentQueue.length - 1);

    final sources = await _buildSources(_currentQueue);
    if (seq != _qualityChangeSeq) return; // Superseded by a newer selection

    try {
      await _player.setAudioSources(
        sources,
        initialIndex: savedIndex,
        initialPosition: savedPos,
      );
      if (wasPlaying) {
        await _player.play();
      }
    } catch (e) {
      debugPrint('[AudioPlayer] Quality switch error: $e');
    }
  }

  @override
  Future<void> stopAndClear() async {
    await _player.stop();
    _currentQueue = [];
    _currentIndex = -1;
    _proxyServer.clearCredentials();
    _currentTrackSubject.add(null);
    _actualFormatSubject.add(ActualStreamFormat.unknown);
  }

  Future<List<ja.AudioSource>> _buildSources(List<Track> tracks) async {
    final bearer = await _authStorage.getAccessToken() ?? '';
    final legacy = await _authStorage.getToken() ?? '';
    return tracks
        .map(
          (t) => _createAudioSource(
            t,
            bearerToken: bearer,
            legacyToken: legacy,
          ),
        )
        .toList();
  }

  ja.AudioSource _createAudioSource(
    Track track, {
    required String bearerToken,
    required String legacyToken,
  }) {
    if (!kIsWeb && track.isDownloaded && track.localPath != null) {
      return ja.AudioSource.file(track.localPath!);
    }

    if (track.streamUrl != null && track.streamUrl!.isNotEmpty) {
      return ja.AudioSource.uri(Uri.parse(track.streamUrl!));
    }

    // Web & Telegram Mini App WebView: play licensed HTTPS audio directly without dart:io loopback proxy.
    if (kIsWeb) {
      if (track.previewUrl != null && track.previewUrl!.isNotEmpty) {
        _actualFormatSubject.add(
          const ActualStreamFormat(
            label: 'MP3 · Preview',
            qualityCode: 'MP3_128',
          ),
        );
        return ja.AudioSource.uri(Uri.parse(track.previewUrl!));
      }
      final backendBaseUrl = NetworkModule.resolveApiBaseUrl();
      return ja.AudioSource.uri(
        Uri.parse(
          '${backendBaseUrl}stream/${track.id}.mp3?quality=${_quality.streamQuery}',
        ),
        headers: {
          if (bearerToken.isNotEmpty) 'Authorization': 'Bearer $bearerToken',
        },
      );
    }

    final backendBaseUrl = NetworkModule.resolveApiBaseUrl();
    const compileApiKey = String.fromEnvironment('API_KEY', defaultValue: '');
    final envApiKey = dotenv.isInitialized ? (dotenv.env['API_KEY'] ?? '') : '';
    final apiKey = envApiKey.isNotEmpty ? envApiKey : compileApiKey;

    _proxyServer.registerTrack(
      trackId: track.id,
      apiKey: apiKey,
      arl: legacyToken,
      bearerToken: bearerToken,
      backendBaseUrl: backendBaseUrl,
      quality: _quality.streamQuery,
    );

    final ext = track.id.startsWith('trk_')
        ? 'wav'
        : (_quality == AudioQualityPreference.lossless ? 'flac' : 'mp3');
    final proxyUrl = _proxyServer.proxyUrlFor(track.id, extension: ext);
    return ja.AudioSource.uri(Uri.parse(proxyUrl));
  }
}
