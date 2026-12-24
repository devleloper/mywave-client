import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/di/injection.dart';
import '../../../../data/datasources/remote/auth_api_client.dart';
import '../../../../domain/entities/app_settings.dart';
import '../../../../domain/entities/track.dart';
import '../../../../domain/repositories/audio_player_repository.dart';
import '../../../../domain/repositories/catalog_repository.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import 'audio_player_event.dart';
import 'audio_player_state.dart';

@lazySingleton
class AudioPlayerBloc extends Bloc<AudioPlayerEvent, AudioPlayerState> {
  final AudioPlayerRepository _playerRepo;
  final CatalogRepository _catalogRepo;

  final List<StreamSubscription<dynamic>> _subs = [];
  int _lyricsRequestSeq = 0;
  int _telemetrySeq = 0;
  bool _reportedCurrentTrackComplete = false;

  AudioPlayerBloc(this._playerRepo, this._catalogRepo)
      : super(const AudioPlayerState()) {
    on<PlayTrackEvent>(_onPlayTrack);
    on<PauseEvent>(_onPause);
    on<ResumeEvent>(_onResume);
    on<SkipToNextEvent>(_onSkipToNext);
    on<SkipToPreviousEvent>(_onSkipToPrevious);
    on<SeekEvent>(_onSeek);
    on<ToggleShuffleEvent>(_onToggleShuffle);
    on<ToggleRepeatEvent>(_onToggleRepeat);
    on<SetVolumeEvent>(_onSetVolume);
    on<SetQualityPreferenceEvent>(_onSetQualityPreference);
    on<StopSessionEvent>(_onStopSession);

    on<TrackChangedInternalEvent>((event, emit) {
      final isNewTrack = state.currentTrack?.id != event.track?.id;
      final track = event.track;

      if (track == null) {
        _lyricsRequestSeq++;
        emit(
          state.copyWith(
            clearTrack: true,
            clearLyrics: true,
            isPlaying: false,
            position: Duration.zero,
            duration: Duration.zero,
            queue: const [],
            isLoadingLyrics: false,
          ),
        );
        return;
      }

      emit(
        state.copyWith(
          currentTrack: track,
          queue: _playerRepo.currentQueue,
          duration: state.duration == Duration.zero && track.durationSeconds > 0
              ? Duration(seconds: track.durationSeconds)
              : (isNewTrack
                  ? Duration(seconds: track.durationSeconds)
                  : state.duration),
          position: isNewTrack ? Duration.zero : state.position,
          isLoadingLyrics: isNewTrack,
          clearLyrics: isNewTrack,
        ),
      );

      // Fetch lyrics asynchronously outside the sequential event handler so fast
      // track skipping is never blocked by LRCLIB network latency.
      if (isNewTrack) {
        _reportedCurrentTrackComplete = false;
        _reportBehaviorEvent('playback_started', track, source: 'active');
        final seq = ++_lyricsRequestSeq;
        _fetchLyricsNonBlocking(track, seq);
      }
    });

    on<LyricsLoadedInternalEvent>((event, emit) {
      if (event.requestSeq != _lyricsRequestSeq ||
          state.currentTrack?.id != event.trackId) {
        return;
      }
      emit(
        state.copyWith(
          currentLyrics: event.lyrics,
          clearLyrics: event.lyrics == null,
          isLoadingLyrics: false,
        ),
      );
    });

    on<IsPlayingChangedInternalEvent>((event, emit) {
      emit(state.copyWith(isPlaying: event.isPlaying));
    });

    on<PositionChangedInternalEvent>((event, emit) {
      emit(state.copyWith(position: event.position));
      final track = state.currentTrack;
      if (track != null &&
          !_reportedCurrentTrackComplete &&
          state.duration.inSeconds >= 10 &&
          event.position.inMilliseconds >=
              state.duration.inMilliseconds * 0.80) {
        _reportedCurrentTrackComplete = true;
        _reportBehaviorEvent(
          'playback_completed',
          track,
          listenedSec: event.position.inSeconds.toDouble(),
          durationSec: state.duration.inSeconds.toDouble(),
          completionRatio:
              (event.position.inMilliseconds / state.duration.inMilliseconds)
                  .clamp(0.0, 1.0),
        );
      }
    });

    on<DurationChangedInternalEvent>((event, emit) {
      emit(state.copyWith(duration: event.duration));
    });

    on<VolumeChangedInternalEvent>((event, emit) {
      emit(state.copyWith(volume: event.volume));
    });

    on<ActualFormatChangedInternalEvent>((event, emit) {
      emit(state.copyWith(actualFormat: event.format));
    });

    _subs.add(
      _playerRepo.currentTrackStream.listen((track) {
        add(TrackChangedInternalEvent(track));
      }),
    );
    _subs.add(
      _playerRepo.isPlayingStream.listen((isPlaying) {
        add(IsPlayingChangedInternalEvent(isPlaying));
      }),
    );
    _subs.add(
      _playerRepo.positionStream.listen((pos) {
        add(PositionChangedInternalEvent(pos));
      }),
    );
    _subs.add(
      _playerRepo.durationStream.listen((dur) {
        if (dur != null) {
          add(DurationChangedInternalEvent(dur));
        }
      }),
    );
    _subs.add(
      _playerRepo.volumeStream.listen((vol) {
        add(VolumeChangedInternalEvent(vol));
      }),
    );
    _subs.add(
      _playerRepo.actualFormatStream.listen((fmt) {
        add(ActualFormatChangedInternalEvent(fmt));
      }),
    );
  }

  void _fetchLyricsNonBlocking(Track track, int seq) {
    unawaited(
      _catalogRepo.getLyrics(track).then((lyrics) {
        if (isClosed || seq != _lyricsRequestSeq) return;
        add(
          LyricsLoadedInternalEvent(
            trackId: track.id,
            requestSeq: seq,
            lyrics: lyrics,
          ),
        );
      }).catchError((_) {
        if (isClosed || seq != _lyricsRequestSeq) return;
        add(
          LyricsLoadedInternalEvent(
            trackId: track.id,
            requestSeq: seq,
            lyrics: null,
          ),
        );
      }),
    );
  }

  @override
  Future<void> close() async {
    for (final sub in _subs) {
      await sub.cancel();
    }
    return super.close();
  }

  Future<void> _onPlayTrack(
    PlayTrackEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
    emit(
      state.copyWith(
        context: event.context,
        lastManualPlay: DateTime.now(),
      ),
    );
    await _playerRepo.playTrack(
      event.track,
      context: event.context,
      initialQueue: event.initialQueue,
    );
  }

  Future<void> _onPause(
    PauseEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
    await _playerRepo.pause();
    emit(state.copyWith(isPlaying: false));
  }

  Future<void> _onResume(
    ResumeEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
    await _playerRepo.resume();
    emit(state.copyWith(isPlaying: true));
  }

  void _reportBehaviorEvent(
    String eventType,
    Track track, {
    String source = 'active',
    double? listenedSec,
    double? durationSec,
    double? completionRatio,
  }) {
    if (!getIt.isRegistered<MyWaveSessionClient>()) return;
    if (getIt.isRegistered<AppSettingsCubit>() &&
        !getIt<AppSettingsCubit>().state.settings.personalizationEnabled) {
      return;
    }
    final dedupeKey =
        '${eventType}_${track.id}_${++_telemetrySeq}_${DateTime.now().millisecondsSinceEpoch ~/ 2000}';
    unawaited(
      getIt<MyWaveSessionClient>().sendBehaviorEvent({
        'event_type': eventType,
        'track_id': track.id,
        if (track.artist != null) 'artist_id': track.artist!.id,
        if (track.album != null) 'album_id': track.album!.id,
        'source': source,
        'listened_sec': ?listenedSec,
        'duration_sec': ?durationSec,
        'completion_ratio': ?completionRatio,
        'dedupe_key': dedupeKey,
      }),
    );
  }

  Future<void> _onSkipToNext(
    SkipToNextEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
    final prev = state.currentTrack;
    if (prev != null && state.duration.inSeconds > 0) {
      final ratio =
          (state.position.inMilliseconds / state.duration.inMilliseconds).clamp(
            0.0,
            1.0,
          );
      if (ratio < 0.30) {
        _reportBehaviorEvent(
          'early_skip',
          prev,
          listenedSec: state.position.inSeconds.toDouble(),
          durationSec: state.duration.inSeconds.toDouble(),
          completionRatio: ratio,
        );
      } else if (ratio < 0.80) {
        _reportBehaviorEvent(
          'late_skip',
          prev,
          listenedSec: state.position.inSeconds.toDouble(),
          durationSec: state.duration.inSeconds.toDouble(),
          completionRatio: ratio,
        );
      }
    }
    await _playerRepo.skipToNext();
  }

  Future<void> _onSkipToPrevious(
    SkipToPreviousEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
    await _playerRepo.skipToPrevious();
  }

  Future<void> _onSeek(
    SeekEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
    await _playerRepo.seek(event.position);
  }

  Future<void> _onToggleShuffle(
    ToggleShuffleEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
    final newShuffle = !state.isShuffleEnabled;
    await _playerRepo.setShuffleMode(newShuffle);
    emit(state.copyWith(isShuffleEnabled: newShuffle));
  }

  Future<void> _onToggleRepeat(
    ToggleRepeatEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
    final nextMode = switch (state.repeatMode) {
      RepeatMode.off => RepeatMode.all,
      RepeatMode.all => RepeatMode.one,
      RepeatMode.one => RepeatMode.off,
    };
    await _playerRepo.setRepeatMode(nextMode);
    emit(state.copyWith(repeatMode: nextMode));
  }

  Future<void> _onSetVolume(
    SetVolumeEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
    final clamped = event.volume.clamp(0.0, 1.0);
    await _playerRepo.setVolume(clamped);
    emit(state.copyWith(volume: clamped));
  }

  Future<void> _onSetQualityPreference(
    SetQualityPreferenceEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
    await _playerRepo.setQualityPreference(event.quality);
  }

  Future<void> _onStopSession(
    StopSessionEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
    await _playerRepo.stopAndClear();
    emit(
      state.copyWith(
        clearTrack: true,
        clearLyrics: true,
        isPlaying: false,
        position: Duration.zero,
        duration: Duration.zero,
        queue: const [],
        actualFormat: ActualStreamFormat.unknown,
      ),
    );
  }
}
