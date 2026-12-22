import 'package:equatable/equatable.dart';

import '../../../../domain/entities/app_settings.dart';
import '../../../../domain/entities/lyrics.dart';
import '../../../../domain/entities/playback_context.dart';
import '../../../../domain/entities/track.dart';
import '../../../../domain/repositories/audio_player_repository.dart';

class AudioPlayerState extends Equatable {
  final Track? currentTrack;
  final bool isPlaying;
  final bool isShuffleEnabled;
  final RepeatMode repeatMode;
  final Duration position;
  final Duration duration;
  final double volume;
  final List<Track> queue;
  final PlaybackContext? context;
  final DateTime? lastManualPlay;
  final Lyrics? currentLyrics;
  final bool isLoadingLyrics;
  final ActualStreamFormat actualFormat;

  const AudioPlayerState({
    this.currentTrack,
    this.isPlaying = false,
    this.isShuffleEnabled = false,
    this.repeatMode = RepeatMode.off,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume = 0.85,
    this.queue = const [],
    this.context,
    this.lastManualPlay,
    this.currentLyrics,
    this.isLoadingLyrics = false,
    this.actualFormat = ActualStreamFormat.unknown,
  });

  bool get isRepeatEnabled => repeatMode != RepeatMode.off;

  int get currentIndex {
    if (currentTrack == null || queue.isEmpty) return -1;
    return queue.indexWhere((t) => t.id == currentTrack!.id);
  }

  Track? get nextTrack {
    final idx = currentIndex;
    if (idx < 0 || idx + 1 >= queue.length) return null;
    return queue[idx + 1];
  }

  Track? get previousTrack {
    final idx = currentIndex;
    if (idx <= 0) return null;
    return queue[idx - 1];
  }

  AudioPlayerState copyWith({
    Track? currentTrack,
    bool clearTrack = false,
    bool? isPlaying,
    bool? isShuffleEnabled,
    RepeatMode? repeatMode,
    Duration? position,
    Duration? duration,
    double? volume,
    List<Track>? queue,
    PlaybackContext? context,
    DateTime? lastManualPlay,
    Lyrics? currentLyrics,
    bool clearLyrics = false,
    bool? isLoadingLyrics,
    ActualStreamFormat? actualFormat,
  }) {
    return AudioPlayerState(
      currentTrack: clearTrack ? null : (currentTrack ?? this.currentTrack),
      isPlaying: isPlaying ?? this.isPlaying,
      isShuffleEnabled: isShuffleEnabled ?? this.isShuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      volume: volume ?? this.volume,
      queue: queue ?? this.queue,
      context: context ?? this.context,
      lastManualPlay: lastManualPlay ?? this.lastManualPlay,
      currentLyrics: clearLyrics
          ? null
          : (currentLyrics ?? this.currentLyrics),
      isLoadingLyrics: isLoadingLyrics ?? this.isLoadingLyrics,
      actualFormat: actualFormat ?? this.actualFormat,
    );
  }

  @override
  List<Object?> get props => [
    currentTrack,
    isPlaying,
    isShuffleEnabled,
    repeatMode,
    position,
    duration,
    volume,
    queue,
    context,
    lastManualPlay,
    currentLyrics,
    isLoadingLyrics,
    actualFormat,
  ];
}
