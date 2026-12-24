import 'dart:math' as math;

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/repositories/audio_player_repository.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_modals.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_event.dart';
import '../bloc/audio_player_state.dart';

/// Shared top bar across all 10 player styles: dismiss, quality pill, track menu.
class PlayerHeaderBar extends StatelessWidget {
  final AudioPlayerState state;
  final VoidCallback onDismiss;
  final VoidCallback onOpenTrackMenu;

  const PlayerHeaderBar({
    super.key,
    required this.state,
    required this.onDismiss,
    required this.onOpenTrackMenu,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final label = state.actualFormat.label;

    return Row(
      children: [
        _CircleHeaderBtn(
          icon: Icons.keyboard_arrow_down_rounded,
          label: 'Close player',
          onTap: onDismiss,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Center(
            child: Semantics(
              button: true,
              label: 'Audio quality $label',
              child: InkWell(
                key: const Key('player_quality_pill'),
                onTap: () => showAudioQualityModal(context),
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.32),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      EqualizerBarsIcon(color: mw.playerAccent, size: 13),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: Colors.white70,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        _CircleHeaderBtn(
          icon: Icons.more_horiz_rounded,
          label: 'Track options',
          onTap: onOpenTrackMenu,
        ),
      ],
    );
  }
}

class _CircleHeaderBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _CircleHeaderBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.28),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

/// Interactive horizontal progress scrubber with 8->14px grab thumb & preview timestamp.
class PlayerScrubber extends StatefulWidget {
  final Duration position;
  final Duration duration;

  const PlayerScrubber({
    super.key,
    required this.position,
    required this.duration,
  });

  @override
  State<PlayerScrubber> createState() => _PlayerScrubberState();
}

class _PlayerScrubberState extends State<PlayerScrubber> {
  double? _dragMs;

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final totalMs = math.max(1, widget.duration.inMilliseconds);
    final currentMs = (_dragMs ?? widget.position.inMilliseconds.toDouble())
        .clamp(0.0, totalMs.toDouble());
    final displayPos = Duration(milliseconds: currentMs.round());

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: RoundSliderThumbShape(
              enabledThumbRadius: _dragMs != null ? 7 : 4.5,
            ),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            activeTrackColor: mw.playerAccent,
            inactiveTrackColor: Colors.white.withValues(alpha: 0.2),
            thumbColor: Colors.white,
          ),
          child: Slider(
            value: currentMs,
            min: 0,
            max: totalMs.toDouble(),
            onChangeStart: (v) => setState(() => _dragMs = v),
            onChanged: (v) => setState(() => _dragMs = v),
            onChangeEnd: (v) {
              setState(() => _dragMs = null);
              context.read<AudioPlayerBloc>().add(
                SeekEvent(Duration(milliseconds: v.round())),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatDuration(displayPos),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                formatDuration(widget.duration),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Interactive waveform scrubber used by Cinema, Cassette, and CD Case styles.
class PlayerWaveformScrubber extends StatefulWidget {
  final String trackId;
  final Duration position;
  final Duration duration;

  const PlayerWaveformScrubber({
    super.key,
    required this.trackId,
    required this.position,
    required this.duration,
  });

  @override
  State<PlayerWaveformScrubber> createState() => _PlayerWaveformScrubberState();
}

class _PlayerWaveformScrubberState extends State<PlayerWaveformScrubber> {
  double? _dragFraction;

  void _seekFromDx(double dx, double width, {required bool commit}) {
    final frac = (dx / math.max(1.0, width)).clamp(0.0, 1.0);
    if (commit) {
      setState(() => _dragFraction = null);
      final targetMs = (widget.duration.inMilliseconds * frac).round();
      context.read<AudioPlayerBloc>().add(
        SeekEvent(Duration(milliseconds: targetMs)),
      );
    } else {
      setState(() => _dragFraction = frac);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final totalMs = math.max(1, widget.duration.inMilliseconds);
    final fraction = _dragFraction ??
        (widget.position.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final displayPos = Duration(milliseconds: (totalMs * fraction).round());

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (ctx, box) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (d) =>
                  _seekFromDx(d.localPosition.dx, box.maxWidth, commit: false),
              onHorizontalDragEnd: (_) {
                if (_dragFraction != null) {
                  _seekFromDx(
                    _dragFraction! * box.maxWidth,
                    box.maxWidth,
                    commit: true,
                  );
                }
              },
              onHorizontalDragCancel: () =>
                  setState(() => _dragFraction = null),
              onTapUp: (d) =>
                  _seekFromDx(d.localPosition.dx, box.maxWidth, commit: true),
              child: RepaintBoundary(
                child: SizedBox(
                  height: 44,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _WaveformBarPainter(
                      seed: widget.trackId.hashCode,
                      progress: fraction,
                      activeColor: mw.playerAccent,
                      inactiveColor: Colors.white.withValues(alpha: 0.25),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              formatDuration(displayPos),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 12,
              ),
            ),
            Text(
              formatDuration(widget.duration),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WaveformBarPainter extends CustomPainter {
  final int seed;
  final double progress;
  final Color activeColor;
  final Color inactiveColor;

  _WaveformBarPainter({
    required this.seed,
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final barCount = (size.width / 8.5).round().clamp(52, 168);
    final step = size.width / barCount;
    final barW = math.max(2.0, step * 0.44);
    final midY = size.height / 2;
    final playheadX = size.width * progress;

    final activePaint = Paint()..color = activeColor;
    final inactivePaint = Paint()..color = inactiveColor;

    for (var i = 0; i < barCount; i++) {
      final x = i * step + (step - barW) / 2;
      final hash = math.sin((i + 1) * 1.7 + (seed % 37) * 0.31) * 0.5 + 0.5;
      final envelope = 0.28 + 0.72 * math.sin((i / barCount) * math.pi);
      final h = (size.height * 0.86 * (0.22 + 0.78 * hash) * envelope)
          .clamp(4.0, size.height);
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x + barW / 2, midY), width: barW, height: h),
        const Radius.circular(2),
      );
      canvas.drawRRect(rect, x <= playheadX ? activePaint : inactivePaint);
    }

    // Playhead cursor line
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(playheadX.clamp(1.5, size.width - 1.5), midY),
          width: 2.4,
          height: size.height,
        ),
        const Radius.circular(2),
      ),
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _WaveformBarPainter old) =>
      old.progress != progress ||
      old.seed != seed ||
      old.activeColor != activeColor;
}

/// Shared 5-button transport row: Repeat, Prev, Play/Pause, Next, Lyrics toggle.
class PlayerTransportRow extends StatelessWidget {
  final AudioPlayerState state;
  final bool lyricsHighlighted;
  final VoidCallback onToggleLyrics;

  const PlayerTransportRow({
    super.key,
    required this.state,
    required this.lyricsHighlighted,
    required this.onToggleLyrics,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: 'Repeat mode',
          onPressed: () =>
              context.read<AudioPlayerBloc>().add(ToggleRepeatEvent()),
          icon: Icon(
            state.repeatMode == RepeatMode.one
                ? Icons.repeat_one_rounded
                : Icons.repeat_rounded,
            color: state.isRepeatEnabled ? mw.playerAccent : Colors.white70,
            size: 23,
          ),
        ),
        IconButton(
          tooltip: 'Previous track',
          onPressed: () =>
              context.read<AudioPlayerBloc>().add(SkipToPreviousEvent()),
          icon: const Icon(
            Icons.skip_previous_rounded,
            color: Colors.white,
            size: 32,
          ),
        ),
        Semantics(
          button: true,
          label: state.isPlaying ? 'Pause' : 'Play',
          child: GestureDetector(
            key: const Key('player_play_pause_button'),
            onTap: () => context.read<AudioPlayerBloc>().add(
              state.isPlaying ? PauseEvent() : ResumeEvent(),
            ),
            child: Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                color: mw.playerAccent,
                shape: BoxShape.circle,
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.92, end: 1.0).animate(anim),
                    child: child,
                  ),
                ),
                child: Icon(
                  state.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  key: ValueKey(state.isPlaying),
                  color: mw.playerOnAccent,
                  size: 34,
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Next track',
          onPressed: () =>
              context.read<AudioPlayerBloc>().add(SkipToNextEvent()),
          icon: const Icon(
            Icons.skip_next_rounded,
            color: Colors.white,
            size: 32,
          ),
        ),
        InkWell(
          key: const Key('player_lyrics_toggle'),
          onTap: onToggleLyrics,
          customBorder: const CircleBorder(),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: lyricsHighlighted
                  ? Colors.white.withValues(alpha: 0.16)
                  : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.chat_bubble_outline_rounded,
              color: lyricsHighlighted ? mw.playerAccent : Colors.white70,
              size: 21,
            ),
          ),
        ),
      ],
    );
  }
}

/// Compact standalone volume slider used in Desktop player control panels.
class PlayerVolumeControl extends StatelessWidget {
  final double volume;
  final double sliderWidth;

  const PlayerVolumeControl({
    super.key,
    required this.volume,
    this.sliderWidth = 148,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.volume_up_rounded, color: Colors.white70, size: 19),
        const SizedBox(width: 4),
        SizedBox(
          width: sliderWidth,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3.5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4.5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
              activeTrackColor: mw.playerAccent,
              inactiveTrackColor: Colors.white24,
              thumbColor: Colors.white,
            ),
            child: Slider(
              value: volume.clamp(0.0, 1.0),
              min: 0,
              max: 1,
              onChanged: (v) =>
                  context.read<AudioPlayerBloc>().add(SetVolumeEvent(v)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Shared bottom volume slider + animated favorite heart.
class PlayerVolumeFavoriteRow extends StatelessWidget {
  final AudioPlayerState state;

  const PlayerVolumeFavoriteRow({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final track = state.currentTrack;
    final isFav = track != null &&
        context.watch<AppSettingsCubit>().isFavorite(track.id);

    return Row(
      children: [
        const Icon(Icons.volume_up_rounded, color: Colors.white70, size: 20),
        const SizedBox(width: 6),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3.5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              activeTrackColor: mw.playerAccent,
              inactiveTrackColor: Colors.white24,
              thumbColor: Colors.white,
            ),
            child: Slider(
              value: state.volume,
              min: 0,
              max: 1,
              onChanged: (v) =>
                  context.read<AudioPlayerBloc>().add(SetVolumeEvent(v)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        PlayerFavoriteHeart(trackId: track?.id, isFavorite: isFav),
      ],
    );
  }
}

class PlayerFavoriteHeart extends StatelessWidget {
  final String? trackId;
  final bool isFavorite;

  const PlayerFavoriteHeart({
    super.key,
    required this.trackId,
    required this.isFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return IconButton(
      tooltip: isFavorite ? 'Remove from favorites' : 'Add to favorites',
      onPressed: trackId == null
          ? null
          : () => context.read<AppSettingsCubit>().toggleFavorite(trackId!),
      icon: AnimatedScale(
        scale: isFavorite ? 1.12 : 1.0,
        duration: const Duration(milliseconds: 180),
        curve: const Cubic(0.2, 0, 0, 1),
        child: Icon(
          isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          color: isFavorite ? mw.playerAccent : Colors.white,
          size: 24,
        ),
      ),
    );
  }
}
