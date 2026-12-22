import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../domain/entities/app_settings.dart';
import '../../../../domain/repositories/audio_player_repository.dart';
import '../../../../domain/repositories/catalog_repository.dart';
import 'audio_player_event.dart';
import 'audio_player_state.dart';

@lazySingleton
class AudioPlayerBloc extends Bloc<AudioPlayerEvent, AudioPlayerState> {
  final AudioPlayerRepository _playerRepo;
  final CatalogRepository _catalogRepo;

  final List<StreamSubscription<dynamic>> _subs = [];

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

    on<TrackChangedInternalEvent>((event, emit) async {
      final isNewTrack = state.currentTrack?.id != event.track?.id;
      final track = event.track;

      if (track == null) {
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

      if (isNewTrack) {
        final lyrics = await _catalogRepo.getLyrics(track);
        if (state.currentTrack?.id == track.id) {
          emit(
            state.copyWith(
              currentLyrics: lyrics,
              clearLyrics: lyrics == null,
              isLoadingLyrics: false,
            ),
          );
        }
      }
    });

    on<IsPlayingChangedInternalEvent>((event, emit) {
      emit(state.copyWith(isPlaying: event.isPlaying));
    });

    on<PositionChangedInternalEvent>((event, emit) {
      emit(state.copyWith(position: event.position));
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

  Future<void> _onSkipToNext(
    SkipToNextEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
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
