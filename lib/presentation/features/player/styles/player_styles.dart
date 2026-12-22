import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/entities/playback_context.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_modals.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_event.dart';
import '../bloc/audio_player_state.dart';
import '../widgets/shared_player_controls.dart';

// ── 01 · Cinema ───────────────────────────────────────────────────────────────

class CinemaPlayerScene extends StatefulWidget {
  final AudioPlayerState state;
  final VoidCallback onToggleLyrics;

  const CinemaPlayerScene({
    super.key,
    required this.state,
    required this.onToggleLyrics,
  });

  @override
  State<CinemaPlayerScene> createState() => _CinemaPlayerSceneState();
}

class _CinemaPlayerSceneState extends State<CinemaPlayerScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathController;

  @override
  void initState() {
    super.initState();
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    );
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant CinemaPlayerScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.isPlaying != widget.state.isPlaying) {
      _syncTicker();
    }
  }

  void _syncTicker() {
    if (widget.state.isPlaying) {
      _breathController.repeat();
    } else {
      _breathController.stop(); // Freeze at current scale on pause
    }
  }

  @override
  void dispose() {
    _breathController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final mw = context.mw;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);
    final next = widget.state.nextTrack;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Full-bleed top cover with sinusoidal 1 -> 1.035 -> 1 breathing zoom
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: MediaQuery.sizeOf(context).height * 0.62,
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _breathController,
              builder: (_, child) {
                final scale = reduce
                    ? 1.0
                    : 1.0 +
                        0.035 *
                            (0.5 -
                                0.5 * math.cos(_breathController.value * 2 * math.pi));
                return Transform.scale(scale: scale, child: child);
              },
              child: MyWaveCoverArtwork(
                url: track.album?.coverUrl,
                fit: BoxFit.cover,
                borderRadius: BorderRadius.zero,
              ),
            ),
          ),
        ),
        // Bottom reading shade (text and waveform outside transform)
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.0, 0.34, 0.58, 1.0],
              colors: [
                Colors.black.withValues(alpha: 0.45),
                Colors.transparent,
                mw.playerBase.withValues(alpha: 0.94),
                mw.playerBase,
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 68, 22, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.7,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          track.artist?.name ?? 'Unknown Artist',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PlayerFavoriteHeart(trackId: track.id, isFavorite: isFav),
                ],
              ),
              const SizedBox(height: 18),
              PlayerWaveformScrubber(
                trackId: track.id,
                position: widget.state.position,
                duration: widget.state.duration,
              ),
              const SizedBox(height: 18),
              PlayerTransportRow(
                state: widget.state,
                lyricsHighlighted: false,
                onToggleLyrics: widget.onToggleLyrics,
              ),
              const SizedBox(height: 20),
              InkWell(
                onTap: () => showQueueModal(context),
                borderRadius: BorderRadius.circular(16),
                child: MyWaveGlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  color: Colors.white.withValues(alpha: 0.07),
                  borderColor: Colors.white.withValues(alpha: 0.14),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.queue_music_rounded,
                        color: Colors.white70,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Up next',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.65),
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              next?.title ?? 'End of queue',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white70,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── 02 · Vinyl ────────────────────────────────────────────────────────────────

class VinylPlayerScene extends StatefulWidget {
  final AudioPlayerState state;
  final VoidCallback onToggleLyrics;

  const VinylPlayerScene({
    super.key,
    required this.state,
    required this.onToggleLyrics,
  });

  @override
  State<VinylPlayerScene> createState() => _VinylPlayerSceneState();
}

class _VinylPlayerSceneState extends State<VinylPlayerScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ticker;
  double _angle = 0.0;
  double _speed = 0.0; // 0..1 (1 = 1 rev / 1.8s)
  Duration _lastElapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _speed = widget.state.isPlaying ? 1.0 : 0.0;
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..addListener(_onTick);
    if (widget.state.isPlaying) {
      _ticker.repeat();
    }
  }

  void _onTick() {
    final now = _ticker.lastElapsedDuration ?? Duration.zero;
    final dtSec =
        ((now - _lastElapsed).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastElapsed = now;

    // 420ms spin-up, 320ms brake preserving angle
    if (widget.state.isPlaying) {
      _speed = (_speed + dtSec / 0.42).clamp(0.0, 1.0);
    } else {
      _speed = (_speed - dtSec / 0.32).clamp(0.0, 1.0);
      if (_speed <= 0.001) {
        _ticker.stop();
        return;
      }
    }
    _angle = (_angle + dtSec * (2 * math.pi / 1.8) * _speed) % (2 * math.pi);
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant VinylPlayerScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.isPlaying && !_ticker.isAnimating) {
      _lastElapsed = Duration.zero;
      _ticker.repeat();
    } else if (!widget.state.isPlaying && _speed > 0 && !_ticker.isAnimating) {
      _lastElapsed = Duration.zero;
      _ticker.repeat();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 68, 22, 20),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: LayoutBuilder(
                builder: (_, box) {
                  final discSize = math.min(box.maxWidth, box.maxHeight).clamp(180.0, 310.0);
                  return RepaintBoundary(
                    child: SizedBox(
                      width: discSize,
                      height: discSize,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Transform.rotate(
                            angle: reduce ? 0 : _angle,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CustomPaint(
                                  size: Size.square(discSize),
                                  painter: _VinylDiscPainter(),
                                ),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 240),
                                  child: MyWaveCoverArtwork(
                                    key: ValueKey(track.id),
                                    url: track.album?.coverUrl,
                                    width: discSize * 0.35,
                                    height: discSize * 0.35,
                                    circular: true,
                                  ),
                                ),
                                Container(
                                  width: discSize * 0.06,
                                  height: discSize * 0.06,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF141517),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white70,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Stationary specular reflection
                          IgnorePointer(
                            child: CustomPaint(
                              size: Size.square(discSize),
                              painter: _VinylSheenPainter(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            track.artist?.name ?? 'Unknown Artist',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 16),
          PlayerScrubber(
            position: widget.state.position,
            duration: widget.state.duration,
          ),
          const SizedBox(height: 16),
          PlayerTransportRow(
            state: widget.state,
            lyricsHighlighted: false,
            onToggleLyrics: widget.onToggleLyrics,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              MyWaveCoverArtwork(
                url: track.album?.coverUrl,
                width: 42,
                height: 42,
                borderRadius: BorderRadius.circular(8),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Now playing',
                      style: TextStyle(
                        color: context.mw.playerAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              PlayerFavoriteHeart(trackId: track.id, isFavorite: isFav),
            ],
          ),
        ],
      ),
    );
  }
}

class _VinylDiscPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF1F2124), Color(0xFF0C0D0E), Color(0xFF1A1B1E)],
          stops: [0.35, 0.75, 1.0],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final groove = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    for (var frac = 0.42; frac < 0.97; frac += 0.045) {
      canvas.drawCircle(c, r * frac, groove);
    }
    canvas.drawCircle(
      c,
      r - 0.5,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _VinylSheenPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    final sweep = SweepGradient(
      colors: [
        Colors.transparent,
        Colors.white.withValues(alpha: 0.12),
        Colors.transparent,
        Colors.white.withValues(alpha: 0.09),
        Colors.transparent,
      ],
      stops: const [0.0, 0.18, 0.45, 0.68, 1.0],
    ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, Paint()..shader = sweep);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ── 03 · Live Lyrics ──────────────────────────────────────────────────────────

class ParsedLyricLine {
  final Duration timestamp;
  final String text;
  const ParsedLyricLine(this.timestamp, this.text);
}

List<ParsedLyricLine> parseSyncedLrc(String raw) {
  final regex = RegExp(r'\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\](.*)');
  final out = <ParsedLyricLine>[];
  for (final line in raw.split('\n')) {
    final m = regex.firstMatch(line.trim());
    if (m != null) {
      final min = int.parse(m.group(1)!);
      final sec = int.parse(m.group(2)!);
      final fracRaw = m.group(3) ?? '0';
      final ms = fracRaw.length == 2
          ? int.parse(fracRaw) * 10
          : (fracRaw.length == 1
              ? int.parse(fracRaw) * 100
              : int.parse(fracRaw));
      final text = m.group(4)!.trim();
      if (text.isNotEmpty) {
        out.add(
          ParsedLyricLine(
            Duration(minutes: min, seconds: sec, milliseconds: ms),
            text,
          ),
        );
      }
    }
  }
  out.sort((a, b) => a.timestamp.compareTo(b.timestamp));
  return out;
}

class LiveLyricsPlayerScene extends StatefulWidget {
  final AudioPlayerState state;
  final VoidCallback onToggleLyrics;

  const LiveLyricsPlayerScene({
    super.key,
    required this.state,
    required this.onToggleLyrics,
  });

  @override
  State<LiveLyricsPlayerScene> createState() => _LiveLyricsPlayerSceneState();
}

class _LiveLyricsPlayerSceneState extends State<LiveLyricsPlayerScene> {
  final ScrollController _scrollController = ScrollController();
  bool _manualScroll = false;
  int _lastActiveIndex = -1;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  int _findActiveIndex(List<ParsedLyricLine> lines, Duration pos) {
    var active = 0;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].timestamp <= pos) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  void _scrollToIndex(int index) {
    if (!_scrollController.hasClients) return;
    final target = (index * 62.0 - 90.0).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: const Cubic(0.2, 0, 0, 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final mw = context.mw;
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);
    final lyrics = widget.state.currentLyrics;
    final syncedLines = (lyrics?.synced != null && lyrics!.synced!.isNotEmpty)
        ? parseSyncedLrc(lyrics.synced!)
        : const <ParsedLyricLine>[];
    final plainLines = (lyrics?.plain != null && lyrics!.plain!.isNotEmpty)
        ? lyrics.plain!.split('\n').where((l) => l.trim().isNotEmpty).toList()
        : const <String>[];

    final activeIdx = syncedLines.isNotEmpty
        ? _findActiveIndex(syncedLines, widget.state.position)
        : -1;

    if (activeIdx >= 0 && activeIdx != _lastActiveIndex && !_manualScroll) {
      _lastActiveIndex = activeIdx;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_manualScroll) _scrollToIndex(activeIdx);
      });
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 68, 22, 20),
      child: Column(
        children: [
          Row(
            children: [
              MyWaveCoverArtwork(
                url: track.album?.coverUrl,
                width: 52,
                height: 52,
                borderRadius: BorderRadius.circular(10),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      track.artist?.name ?? 'Unknown Artist',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              PlayerFavoriteHeart(trackId: track.id, isFavorite: isFav),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: widget.state.isLoadingLyrics
                ? Center(
                    child: CircularProgressIndicator(color: mw.playerAccent),
                  )
                : syncedLines.isNotEmpty
                    ? Stack(
                        children: [
                          NotificationListener<UserScrollNotification>(
                            onNotification: (n) {
                              if (!_manualScroll) {
                                setState(() => _manualScroll = true);
                              }
                              return false;
                            },
                            child: ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.symmetric(vertical: 28),
                              itemCount: syncedLines.length,
                              itemBuilder: (_, idx) {
                                final line = syncedLines[idx];
                                final isCurrent = idx == activeIdx;
                                final dist = (idx - activeIdx).abs();
                                return InkWell(
                                  onTap: () {
                                    setState(() => _manualScroll = false);
                                    context.read<AudioPlayerBloc>().add(
                                      SeekEvent(line.timestamp),
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                    child: AnimatedDefaultTextStyle(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      style: TextStyle(
                                        fontSize: isCurrent ? 25 : 19,
                                        fontWeight: isCurrent
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        height: 1.25,
                                        color: isCurrent
                                            ? Colors.white
                                            : (dist == 1
                                                ? Colors.white.withValues(
                                                    alpha: 0.62,
                                                  )
                                                : Colors.white.withValues(
                                                    alpha: 0.32,
                                                  )),
                                      ),
                                      child: Text(line.text),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          if (_manualScroll)
                            Positioned(
                              right: 0,
                              bottom: 8,
                              child: FilledButton.tonal(
                                onPressed: () {
                                  setState(() => _manualScroll = false);
                                  if (activeIdx >= 0) _scrollToIndex(activeIdx);
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: mw.playerAccent,
                                  foregroundColor: mw.playerOnAccent,
                                ),
                                child: const Text('Back to current line'),
                              ),
                            ),
                        ],
                      )
                    : plainLines.isNotEmpty
                        ? ListView.builder(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            itemCount: plainLines.length,
                            itemBuilder: (_, i) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                plainLines[i],
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.84),
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              MyWaveCoverArtwork(
                                url: track.album?.coverUrl,
                                width: 140,
                                height: 140,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No lyrics available for this track',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.72),
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
          ),
          const SizedBox(height: 12),
          PlayerScrubber(
            position: widget.state.position,
            duration: widget.state.duration,
          ),
          const SizedBox(height: 14),
          PlayerTransportRow(
            state: widget.state,
            lyricsHighlighted: true,
            onToggleLyrics: widget.onToggleLyrics,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              EqualizerBarsIcon(color: mw.playerAccent, size: 12),
              const SizedBox(width: 8),
              Text(
                syncedLines.isNotEmpty ? 'Synced lyrics' : 'Lyrics',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── 04 · Tides ────────────────────────────────────────────────────────────────

class TidesPlayerScene extends StatefulWidget {
  final AudioPlayerState state;
  final VoidCallback onToggleLyrics;

  const TidesPlayerScene({
    super.key,
    required this.state,
    required this.onToggleLyrics,
  });

  @override
  State<TidesPlayerScene> createState() => _TidesPlayerSceneState();
}

class _TidesPlayerSceneState extends State<TidesPlayerScene> {
  double _dragDx = 0.0;

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final prev = widget.state.previousTrack;
    final next = widget.state.nextTrack;
    final width = MediaQuery.sizeOf(context).width;
    final cardSize = math.min(width * 0.68, 270.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 68, 20, 20),
      child: Column(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (d) {
                final atStart = prev == null && _dragDx + d.delta.dx > 0;
                final atEnd = next == null && _dragDx + d.delta.dx < 0;
                final resistance = (atStart || atEnd) ? 0.25 : 1.0;
                setState(() => _dragDx += d.delta.dx * resistance);
              },
              onHorizontalDragEnd: (d) {
                final vx = d.velocity.pixelsPerSecond.dx;
                final threshold = width * 0.25;
                if ((_dragDx < -threshold || vx < -650) && next != null) {
                  context.read<AudioPlayerBloc>().add(SkipToNextEvent());
                } else if ((_dragDx > threshold || vx > 650) && prev != null) {
                  context.read<AudioPlayerBloc>().add(SkipToPreviousEvent());
                }
                setState(() => _dragDx = 0.0);
              },
              onHorizontalDragCancel: () => setState(() => _dragDx = 0.0),
              child: Center(
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    if (prev != null)
                      Transform.translate(
                        offset: Offset(-cardSize * 0.85 + _dragDx * 0.65, 10),
                        child: Transform.rotate(
                          angle: -8 * math.pi / 180,
                          child: Transform.scale(
                            scale: 0.86,
                            child: Opacity(
                              opacity: 0.72,
                              child: MyWaveCoverArtwork(
                                url: prev.album?.coverUrl,
                                width: cardSize,
                                height: cardSize,
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (next != null)
                      Transform.translate(
                        offset: Offset(cardSize * 0.85 + _dragDx * 0.65, 10),
                        child: Transform.rotate(
                          angle: 8 * math.pi / 180,
                          child: Transform.scale(
                            scale: 0.86,
                            child: Opacity(
                              opacity: 0.72,
                              child: MyWaveCoverArtwork(
                                url: next.album?.coverUrl,
                                width: cardSize,
                                height: cardSize,
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                          ),
                        ),
                      ),
                    AnimatedContainer(
                      duration: _dragDx == 0
                          ? const Duration(milliseconds: 220)
                          : Duration.zero,
                      curve: const Cubic(0.2, 0, 0, 1),
                      transform: Matrix4.translationValues(_dragDx, 0, 0)
                        ..rotateZ((_dragDx / math.max(1, width)) * 0.14),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: MyWaveCoverArtwork(
                          url: track.album?.coverUrl,
                          width: cardSize,
                          height: cardSize,
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Carousel position dots
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              math.min(5, math.max(1, widget.state.queue.length)),
              (i) {
                final active = i == (widget.state.currentIndex % 5);
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 18 : 6,
                  height: 5,
                  decoration: BoxDecoration(
                    color: active ? Colors.white : Colors.white30,
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            track.artist?.name ?? 'Unknown Artist',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 16),
          MyWaveGlassCard(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            color: Colors.white.withValues(alpha: 0.08),
            borderColor: Colors.white.withValues(alpha: 0.14),
            child: Column(
              children: [
                PlayerScrubber(
                  position: widget.state.position,
                  duration: widget.state.duration,
                ),
                const SizedBox(height: 10),
                PlayerTransportRow(
                  state: widget.state,
                  lyricsHighlighted: false,
                  onToggleLyrics: widget.onToggleLyrics,
                ),
                const SizedBox(height: 6),
                PlayerVolumeFavoriteRow(state: widget.state),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── 05 · Cassette ─────────────────────────────────────────────────────────────

class CassettePlayerScene extends StatefulWidget {
  final AudioPlayerState state;
  final VoidCallback onToggleLyrics;

  const CassettePlayerScene({
    super.key,
    required this.state,
    required this.onToggleLyrics,
  });

  @override
  State<CassettePlayerScene> createState() => _CassettePlayerSceneState();
}

class _CassettePlayerSceneState extends State<CassettePlayerScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ticker;
  double _leftAngle = 0.0;
  double _rightAngle = 0.0;
  double _speed = 0.0;
  Duration _lastElapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _speed = widget.state.isPlaying ? 1.0 : 0.0;
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..addListener(_tick);
    if (widget.state.isPlaying) _ticker.repeat();
  }

  double get _progress {
    final total = widget.state.duration.inMilliseconds;
    if (total <= 0) return 0.3;
    return (widget.state.position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  void _tick() {
    final now = _ticker.lastElapsedDuration ?? Duration.zero;
    final dt = ((now - _lastElapsed).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastElapsed = now;
    if (widget.state.isPlaying) {
      _speed = (_speed + dt / 0.20).clamp(0.0, 1.0);
    } else {
      _speed = (_speed - dt / 0.20).clamp(0.0, 1.0);
      if (_speed <= 0.001) {
        _ticker.stop();
        return;
      }
    }
    // Physics-accurate reel radii: r_right = sqrt(r^2 + p*(R^2 - r^2))
    const rMin = 0.35;
    const rMax = 1.0;
    const rMid = 0.68;
    final p = _progress;
    final rRight = math.sqrt(rMin * rMin + p * (rMax * rMax - rMin * rMin));
    final rLeft = math.sqrt(rMin * rMin + (1 - p) * (rMax * rMax - rMin * rMin));

    // Angular velocity inversely proportional to reel radius (~2.4s/rev for mid reel)
    final baseOmega = 2 * math.pi / 2.4;
    _leftAngle = (_leftAngle + dt * baseOmega * (rMid / rLeft) * _speed) % (2 * math.pi);
    _rightAngle = (_rightAngle + dt * baseOmega * (rMid / rRight) * _speed) % (2 * math.pi);
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant CassettePlayerScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.isPlaying && !_ticker.isAnimating) {
      _lastElapsed = Duration.zero;
      _ticker.repeat();
    } else if (!widget.state.isPlaying && _speed > 0 && !_ticker.isAnimating) {
      _lastElapsed = Duration.zero;
      _ticker.repeat();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final mw = context.mw;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);
    final next = widget.state.nextTrack;

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 68, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'SIDE A   /   STEREO',
                style: TextStyle(
                  color: mw.playerAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
              Text(
                'C60',
                style: TextStyle(
                  color: mw.playerAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Center(
              child: RepaintBoundary(
                child: AspectRatio(
                  aspectRatio: 1.56,
                  child: CustomPaint(
                    painter: _CassetteDeckPainter(
                      progress: _progress,
                      leftAngle: reduce ? 0 : _leftAngle,
                      rightAngle: reduce ? 0 : _rightAngle,
                      accent: mw.playerAccent,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      track.artist?.name ?? 'Unknown Artist',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              PlayerFavoriteHeart(trackId: track.id, isFavorite: isFav),
            ],
          ),
          const SizedBox(height: 16),
          PlayerWaveformScrubber(
            trackId: track.id,
            position: widget.state.position,
            duration: widget.state.duration,
          ),
          const SizedBox(height: 14),
          PlayerTransportRow(
            state: widget.state,
            lyricsHighlighted: false,
            onToggleLyrics: widget.onToggleLyrics,
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: () => showQueueModal(context),
            child: Row(
              children: [
                Icon(Icons.queue_music_rounded, color: mw.playerAccent, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Up next',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        next?.title ?? 'End of queue',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.skip_next_rounded, color: Colors.white70),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CassetteDeckPainter extends CustomPainter {
  final double progress;
  final double leftAngle;
  final double rightAngle;
  final Color accent;

  _CassetteDeckPainter({
    required this.progress,
    required this.leftAngle,
    required this.rightAngle,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(14),
    );
    canvas.drawRRect(outer, Paint()..color = const Color(0xFF202226));
    canvas.drawRRect(
      outer,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Cream vintage label + warm stripes
    final labelRect = Rect.fromLTWH(
      size.width * 0.05,
      size.height * 0.08,
      size.width * 0.90,
      size.height * 0.67,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(labelRect, const Radius.circular(8)),
      Paint()..color = const Color(0xFFF4EBD1),
    );

    final stripeColors = [
      const Color(0xFFF3B041),
      const Color(0xFFE77234),
      const Color(0xFFD63B4D),
      const Color(0xFF9C1F45),
    ];
    final stripeTop = labelRect.top + labelRect.height * 0.36;
    final stripeH = (labelRect.height * 0.56) / stripeColors.length;
    for (var i = 0; i < stripeColors.length; i++) {
      canvas.drawRect(
        Rect.fromLTWH(
          labelRect.left,
          stripeTop + i * stripeH,
          labelRect.width,
          stripeH + 0.5,
        ),
        Paint()..color = stripeColors[i],
      );
    }

    // Center tape housing pill
    final windowRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width * 0.5, size.height * 0.50),
        width: size.width * 0.74,
        height: size.height * 0.28,
      ),
      Radius.circular(size.height * 0.14),
    );
    canvas.drawRRect(windowRect, Paint()..color = const Color(0xFF141416));

    // Left & right tape rolls proportional to sqrt(r^2 + p*(R^2 - r^2))
    final leftCenter = Offset(size.width * 0.24, size.height * 0.50);
    final rightCenter = Offset(size.width * 0.76, size.height * 0.50);
    final rMin = size.height * 0.11;
    final rMax = size.height * 0.20;
    final rRight = math.sqrt(rMin * rMin + progress * (rMax * rMax - rMin * rMin));
    final rLeft = math.sqrt(rMin * rMin + (1 - progress) * (rMax * rMax - rMin * rMin));

    // Tape spool window clip
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.width * 0.5, size.height * 0.50),
          width: size.width * 0.30,
          height: size.height * 0.17,
        ),
        const Radius.circular(6),
      ),
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF8B847A),
    );
    canvas.drawCircle(leftCenter, rLeft * 1.45, Paint()..color = const Color(0xFF281F1C));
    canvas.drawCircle(rightCenter, rRight * 1.45, Paint()..color = const Color(0xFF281F1C));
    canvas.restore();

    _drawSprocket(canvas, leftCenter, rMin * 0.92, leftAngle);
    _drawSprocket(canvas, rightCenter, rMin * 0.92, rightAngle);

    // Bottom trapezoid deck foot
    final foot = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.18,
        size.height * 0.79,
        size.width * 0.64,
        size.height * 0.19,
      ),
      const Radius.circular(6),
    );
    canvas.drawRRect(foot, Paint()..color = const Color(0xFF2E3136));
  }

  void _drawSprocket(Canvas canvas, Offset center, double radius, double angle) {
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFFF3EAD2));
    canvas.drawCircle(center, radius * 0.58, Paint()..color = const Color(0xFF1A1B1E));
    final toothPaint = Paint()
      ..color = const Color(0xFFF3EAD2)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 6; i++) {
      final a = angle + i * math.pi / 3;
      canvas.drawLine(
        Offset(center.dx + math.cos(a) * radius * 0.45, center.dy + math.sin(a) * radius * 0.45),
        Offset(center.dx + math.cos(a) * radius * 0.72, center.dy + math.sin(a) * radius * 0.72),
        toothPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CassetteDeckPainter old) =>
      old.leftAngle != leftAngle ||
      old.rightAngle != rightAngle ||
      old.progress != progress;
}

// ── 06 · Halo ─────────────────────────────────────────────────────────────────

class HaloPlayerScene extends StatefulWidget {
  final AudioPlayerState state;
  final VoidCallback onToggleLyrics;

  const HaloPlayerScene({
    super.key,
    required this.state,
    required this.onToggleLyrics,
  });

  @override
  State<HaloPlayerScene> createState() => _HaloPlayerSceneState();
}

class _HaloPlayerSceneState extends State<HaloPlayerScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _expandController;

  @override
  void initState() {
    super.initState();
    _expandController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: widget.state.isPlaying ? 1.0 : 0.25,
    );
  }

  @override
  void didUpdateWidget(covariant HaloPlayerScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.isPlaying != widget.state.isPlaying) {
      if (widget.state.isPlaying) {
        _expandController.animateTo(1.0, duration: const Duration(milliseconds: 120));
      } else {
        _expandController.animateTo(0.25, duration: const Duration(milliseconds: 220));
      }
    }
  }

  @override
  void dispose() {
    _expandController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final mw = context.mw;
    final totalMs = math.max(1, widget.state.duration.inMilliseconds);
    final progress = (widget.state.position.inMilliseconds / totalMs).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 68, 22, 20),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _expandController,
                  builder: (_, child) {
                    return CustomPaint(
                      size: const Size.square(310),
                      painter: _HaloRingPainter(
                        progress: progress,
                        amplitude: _expandController.value,
                        accent: mw.playerAccent,
                        secondary: const Color(0xFF8D98F8),
                        seed: track.id.hashCode,
                      ),
                      child: SizedBox(
                        width: 310,
                        height: 310,
                        child: Center(child: child),
                      ),
                    );
                  },
                  child: MyWaveCoverArtwork(
                    url: track.album?.coverUrl,
                    width: 176,
                    height: 176,
                    circular: true,
                  ),
                ),
              ),
            ),
          ),
          Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            track.artist?.name ?? 'Unknown Artist',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 15),
          ),
          const SizedBox(height: 16),
          PlayerScrubber(
            position: widget.state.position,
            duration: widget.state.duration,
          ),
          const SizedBox(height: 14),
          PlayerTransportRow(
            state: widget.state,
            lyricsHighlighted: false,
            onToggleLyrics: widget.onToggleLyrics,
          ),
          const SizedBox(height: 10),
          PlayerVolumeFavoriteRow(state: widget.state),
        ],
      ),
    );
  }
}

class _HaloRingPainter extends CustomPainter {
  final double progress;
  final double amplitude;
  final Color accent;
  final Color secondary;
  final int seed;

  _HaloRingPainter({
    required this.progress,
    required this.amplitude,
    required this.accent,
    required this.secondary,
    required this.seed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final innerR = size.shortestSide * 0.34;

    // 96 radial bars (static decorative halo when no real FFT signal is provided)
    const count = 96;
    for (var i = 0; i < count; i++) {
      final a = -math.pi / 2 + (i / count) * 2 * math.pi;
      final profile = 0.25 + 0.75 * (0.5 + 0.5 * math.sin(i * 0.42 + (seed % 19)));
      final barLen = (8.0 + 42.0 * profile * amplitude);
      final isPassed = (i / count) <= progress;
      final paint = Paint()
        ..color = (isPassed ? accent : secondary).withValues(alpha: isPassed ? 0.92 : 0.55)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(c.dx + math.cos(a) * innerR, c.dy + math.sin(a) * innerR),
        Offset(c.dx + math.cos(a) * (innerR + barLen), c.dy + math.sin(a) * (innerR + barLen)),
        paint,
      );
    }

    // Circular progress arc
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: innerR - 6),
      -math.pi / 2,
      progress * 2 * math.pi,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _HaloRingPainter old) =>
      old.progress != progress || old.amplitude != amplitude || old.seed != seed;
}

// ── 07 · Studio ───────────────────────────────────────────────────────────────

class StudioPlayerScene extends StatelessWidget {
  final AudioPlayerState state;
  final VoidCallback onToggleLyrics;

  const StudioPlayerScene({
    super.key,
    required this.state,
    required this.onToggleLyrics,
  });

  @override
  Widget build(BuildContext context) {
    final track = state.currentTrack!;
    final mw = context.mw;
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);
    final upcoming = state.queue
        .where((t) => t.id != track.id)
        .take(5)
        .toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 68, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              MyWaveCoverArtwork(
                url: track.album?.coverUrl,
                width: 82,
                height: 82,
                borderRadius: BorderRadius.circular(14),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NOW PLAYING',
                      style: TextStyle(
                        color: mw.playerAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      track.artist?.name ?? 'Unknown Artist',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Static decorative spectrum panel (no fake microphone spectrum capture)
          RepaintBoundary(
            child: Container(
              height: 132,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.34),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Column(
                children: [
                  Expanded(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _StudioEqPainter(
                        accent: mw.playerAccent,
                        seed: track.id.hashCode,
                        active: state.isPlaying,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('60', style: TextStyle(color: Colors.white54, fontSize: 10)),
                      Text('250', style: TextStyle(color: Colors.white54, fontSize: 10)),
                      Text('1K', style: TextStyle(color: Colors.white54, fontSize: 10)),
                      Text('4K', style: TextStyle(color: Colors.white54, fontSize: 10)),
                      Text('16K', style: TextStyle(color: Colors.white54, fontSize: 10)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          PlayerScrubber(position: state.position, duration: state.duration),
          const SizedBox(height: 10),
          PlayerTransportRow(
            state: state,
            lyricsHighlighted: false,
            onToggleLyrics: onToggleLyrics,
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Up next',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              PlayerFavoriteHeart(trackId: track.id, isFavorite: isFav),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: upcoming.length,
              itemBuilder: (_, idx) {
                final tr = upcoming[idx];
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: MyWaveCoverArtwork(
                    url: tr.album?.coverUrl,
                    width: 40,
                    height: 40,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  title: Text(
                    tr.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    tr.artist?.name ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.65)),
                  ),
                  trailing: Text(
                    formatDuration(Duration(seconds: tr.durationSeconds)),
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  onTap: () => context.read<AudioPlayerBloc>().add(
                    PlayTrackEvent(
                      track: tr,
                      initialQueue: state.queue,
                      context: state.context ??
                          const PlaybackContext(
                            type: PlaybackContextType.chart,
                            id: 'studio_queue',
                          ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StudioEqPainter extends CustomPainter {
  final Color accent;
  final int seed;
  final bool active;

  _StudioEqPainter({
    required this.accent,
    required this.seed,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const bars = 32;
    final step = size.width / bars;
    final barW = math.max(3.0, step * 0.56);
    for (var i = 0; i < bars; i++) {
      final level = active
          ? (0.25 + 0.7 * (0.5 + 0.5 * math.sin(i * 0.85 + (seed % 17))))
          : 0.14;
      final h = size.height * level;
      final x = i * step + (step - barW) / 2;
      final rect = Rect.fromLTWH(x, size.height - h, barW, h);
      final grad = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [accent.withValues(alpha: 0.35), accent],
      ).createShader(rect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2)),
        Paint()..shader = grad,
      );
      // Peak cap
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (size.height - h - 5).clamp(0.0, size.height - 2), barW, 2.2),
          const Radius.circular(1),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StudioEqPainter old) =>
      old.active != active || old.seed != seed;
}

// ── 08 · Prism ────────────────────────────────────────────────────────────────

class PrismPlayerScene extends StatefulWidget {
  final AudioPlayerState state;
  final VoidCallback onToggleLyrics;

  const PrismPlayerScene({
    super.key,
    required this.state,
    required this.onToggleLyrics,
  });

  @override
  State<PrismPlayerScene> createState() => _PrismPlayerSceneState();
}

class _PrismPlayerSceneState extends State<PrismPlayerScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sheenController;

  @override
  void initState() {
    super.initState();
    _sheenController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    if (widget.state.isPlaying) _sheenController.repeat();
  }

  @override
  void didUpdateWidget(covariant PrismPlayerScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.isPlaying != widget.state.isPlaying) {
      if (widget.state.isPlaying) {
        _sheenController.repeat();
      } else {
        _sheenController.stop();
      }
    }
  }

  @override
  void dispose() {
    _sheenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final mw = context.mw;
    final reduce = MediaQuery.disableAnimationsOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Vertical fluted glass ribs behind the arch
        Positioned.fill(
          child: CustomPaint(
            painter: _FlutedBackgroundPainter(
              baseColor: mw.playerDeepTone,
              ribColor: Colors.white.withValues(alpha: 0.06),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 68, 22, 20),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _sheenController,
                      builder: (_, child) {
                        final shift = reduce
                            ? 0.0
                            : math.sin(_sheenController.value * 2 * math.pi) * 3.5;
                        return Stack(
                          alignment: Alignment.center,
                          children: [
                            for (var ring = 3; ring >= 1; ring--)
                              Transform.translate(
                                offset: Offset(shift * ring * 0.25, 0),
                                child: Container(
                                  width: 240.0 + ring * 18,
                                  height: 280.0 + ring * 16,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(130.0 + ring * 10),
                                      bottom: const Radius.circular(8),
                                    ),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.22 - ring * 0.04,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(126),
                                bottom: Radius.circular(8),
                              ),
                              child: SizedBox(
                                width: 236,
                                height: 276,
                                child: child,
                              ),
                            ),
                          ],
                        );
                      },
                      child: MyWaveCoverArtwork(
                        url: track.album?.coverUrl,
                        fit: BoxFit.cover,
                        borderRadius: BorderRadius.zero,
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                track.artist?.name ?? 'Unknown Artist',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 15),
              ),
              const SizedBox(height: 16),
              PlayerScrubber(
                position: widget.state.position,
                duration: widget.state.duration,
              ),
              const SizedBox(height: 14),
              PlayerTransportRow(
                state: widget.state,
                lyricsHighlighted: false,
                onToggleLyrics: widget.onToggleLyrics,
              ),
              const SizedBox(height: 10),
              PlayerVolumeFavoriteRow(state: widget.state),
            ],
          ),
        ),
      ],
    );
  }
}

class _FlutedBackgroundPainter extends CustomPainter {
  final Color baseColor;
  final Color ribColor;

  _FlutedBackgroundPainter({required this.baseColor, required this.ribColor});

  @override
  void paint(Canvas canvas, Size size) {
    final ribPaint = Paint()..color = ribColor;
    for (var x = 0.0; x < size.width; x += 14) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 5, size.height * 0.65), ribPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ── 09 · Echo ─────────────────────────────────────────────────────────────────

class EchoPlayerScene extends StatefulWidget {
  final AudioPlayerState state;
  final VoidCallback onToggleLyrics;

  const EchoPlayerScene({
    super.key,
    required this.state,
    required this.onToggleLyrics,
  });

  @override
  State<EchoPlayerScene> createState() => _EchoPlayerSceneState();
}

class _EchoPlayerSceneState extends State<EchoPlayerScene>
    with TickerProviderStateMixin {
  late final AnimationController _waveA;
  late final AnimationController _waveB;
  late final AnimationController _ampController;

  @override
  void initState() {
    super.initState();
    _waveA = AnimationController(vsync: this, duration: const Duration(seconds: 8));
    _waveB = AnimationController(vsync: this, duration: const Duration(seconds: 11));
    _ampController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: widget.state.isPlaying ? 1.0 : 0.16,
    );
    if (widget.state.isPlaying) {
      _waveA.repeat();
      _waveB.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant EchoPlayerScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.isPlaying != widget.state.isPlaying) {
      if (widget.state.isPlaying) {
        _waveA.repeat();
        _waveB.repeat();
        _ampController.animateTo(1.0);
      } else {
        _waveA.stop();
        _waveB.stop();
        _ampController.animateTo(0.16); // Reduces amplitude from 12px to ~2px
      }
    }
  }

  @override
  void dispose() {
    _waveA.dispose();
    _waveB.dispose();
    _ampController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final mw = context.mw;
    final reduce = MediaQuery.disableAnimationsOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 90,
          height: 360,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: Listenable.merge([_waveA, _waveB, _ampController]),
              builder: (_, _) => CustomPaint(
                painter: _EchoWavesPainter(
                  phaseA: reduce ? 0 : _waveA.value * 2 * math.pi,
                  phaseB: reduce ? 0 : _waveB.value * 2 * math.pi,
                  amplitudePx: reduce ? 2.0 : 12.0 * _ampController.value,
                  accent: mw.playerAccent,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 68, 22, 20),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: MyWaveCoverArtwork(
                    url: track.album?.coverUrl,
                    width: 210,
                    height: 210,
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                track.artist?.name ?? 'Unknown Artist',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 15),
              ),
              const SizedBox(height: 16),
              PlayerScrubber(
                position: widget.state.position,
                duration: widget.state.duration,
              ),
              const SizedBox(height: 14),
              PlayerTransportRow(
                state: widget.state,
                lyricsHighlighted: false,
                onToggleLyrics: widget.onToggleLyrics,
              ),
              const SizedBox(height: 10),
              PlayerVolumeFavoriteRow(state: widget.state),
            ],
          ),
        ),
      ],
    );
  }
}

class _EchoWavesPainter extends CustomPainter {
  final double phaseA;
  final double phaseB;
  final double amplitudePx;
  final Color accent;

  _EchoWavesPainter({
    required this.phaseA,
    required this.phaseB,
    required this.amplitudePx,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (var ribbon = 0; ribbon < 2; ribbon++) {
      final phase = ribbon == 0 ? phaseA : phaseB;
      final baseColor = ribbon == 0 ? accent : const Color(0xFF7CA7FF);
      for (var strand = 0; strand < 7; strand++) {
        final p = Paint()
          ..color = baseColor.withValues(alpha: 0.16 + strand * 0.03)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        final path = Path();
        for (var x = 0.0; x <= size.width; x += 8) {
          final norm = x / size.width;
          final y = size.height * (0.45 + ribbon * 0.14) +
              math.sin(norm * 2 * math.pi + phase + strand * 0.22) *
                  (amplitudePx * 3.2) +
              (strand - 3) * 6.5;
          if (x == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        canvas.drawPath(path, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EchoWavesPainter old) =>
      old.phaseA != phaseA ||
      old.phaseB != phaseB ||
      old.amplitudePx != amplitudePx;
}

// ── 10 · CD Case ──────────────────────────────────────────────────────────────

class CDCasePlayerScene extends StatefulWidget {
  final AudioPlayerState state;
  final VoidCallback onToggleLyrics;

  const CDCasePlayerScene({
    super.key,
    required this.state,
    required this.onToggleLyrics,
  });

  @override
  State<CDCasePlayerScene> createState() => _CDCasePlayerSceneState();
}

class _CDCasePlayerSceneState extends State<CDCasePlayerScene>
    with TickerProviderStateMixin {
  late final AnimationController _slideController;
  late final AnimationController _spinTicker;
  double _angle = 0.0;
  double _speed = 0.0;
  Duration _lastElapsed = Duration.zero;
  String? _displayedTrackId;

  @override
  void initState() {
    super.initState();
    _displayedTrackId = widget.state.currentTrack?.id;
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    )..forward();
    _speed = widget.state.isPlaying ? 1.0 : 0.0;
    _spinTicker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..addListener(_onSpinTick);
    if (widget.state.isPlaying) _spinTicker.repeat();
  }

  void _onSpinTick() {
    final now = _spinTicker.lastElapsedDuration ?? Duration.zero;
    final dt = ((now - _lastElapsed).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastElapsed = now;
    if (widget.state.isPlaying) {
      _speed = (_speed + dt / 0.32).clamp(0.0, 1.0);
    } else {
      _speed = (_speed - dt / 0.32).clamp(0.0, 1.0);
      if (_speed <= 0.001) {
        _spinTicker.stop();
        return;
      }
    }
    // 4.8s per revolution
    _angle = (_angle + dt * (2 * math.pi / 4.8) * _speed) % (2 * math.pi);
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant CDCasePlayerScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newId = widget.state.currentTrack?.id;
    if (newId != _displayedTrackId) {
      // Retract 140ms, swap disc art, extend 240ms
      _slideController
          .animateBack(0.0, duration: const Duration(milliseconds: 140))
          .then((_) {
            if (!mounted) return;
            setState(() => _displayedTrackId = newId);
            _slideController.animateTo(
              1.0,
              duration: const Duration(milliseconds: 240),
              curve: const Cubic(0.2, 0, 0, 1),
            );
          });
    }
    if (widget.state.isPlaying && !_spinTicker.isAnimating) {
      _lastElapsed = Duration.zero;
      _spinTicker.repeat();
    } else if (!widget.state.isPlaying && _speed > 0 && !_spinTicker.isAnimating) {
      _lastElapsed = Duration.zero;
      _spinTicker.repeat();
    }
  }

  @override
  void dispose() {
    _slideController.dispose();
    _spinTicker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final reduce = MediaQuery.disableAnimationsOf(context);
    const caseSize = 212.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 68, 22, 20),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: RepaintBoundary(
                child: SizedBox(
                  width: 320,
                  height: 260,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Sliding iridescent CD disc (extends 30% of its diameter)
                      AnimatedBuilder(
                        animation: _slideController,
                        builder: (_, child) {
                          final slide = reduce
                              ? 1.0
                              : Curves.easeOutCubic.transform(_slideController.value);
                          return Transform.translate(
                            offset: Offset(10 + slide * (caseSize * 0.30), -10),
                            child: child,
                          );
                        },
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Transform.rotate(
                              angle: reduce ? 0 : _angle,
                              child: CustomPaint(
                                size: const Size.square(caseSize * 0.96),
                                painter: _CDDiscPainter(),
                              ),
                            ),
                            // Lighting-locked rainbow specular reflection
                            IgnorePointer(
                              child: CustomPaint(
                                size: const Size.square(caseSize * 0.96),
                                painter: _CDRainbowSheenPainter(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Translucent tilted jewel case sleeve with ribbed spine
                      Transform.translate(
                        offset: const Offset(-40, 8),
                        child: Transform.rotate(
                          angle: 0.085,
                          child: Container(
                            width: caseSize,
                            height: caseSize,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.45),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.48),
                                  blurRadius: 24,
                                  offset: const Offset(0, 14),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Row(
                              children: [
                                Container(
                                  width: 22,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.6),
                                    border: Border(
                                      right: BorderSide(
                                        color: Colors.white.withValues(alpha: 0.28),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: MyWaveCoverArtwork(
                                    url: track.album?.coverUrl,
                                    fit: BoxFit.cover,
                                    borderRadius: BorderRadius.zero,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            track.artist?.name ?? 'Unknown Artist',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 15),
          ),
          const SizedBox(height: 14),
          PlayerWaveformScrubber(
            trackId: track.id,
            position: widget.state.position,
            duration: widget.state.duration,
          ),
          const SizedBox(height: 14),
          PlayerTransportRow(
            state: widget.state,
            lyricsHighlighted: false,
            onToggleLyrics: widget.onToggleLyrics,
          ),
          const SizedBox(height: 8),
          PlayerVolumeFavoriteRow(state: widget.state),
        ],
      ),
    );
  }
}

class _CDDiscPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFE7EDF4), Color(0xFFBFC8D4), Color(0xFFECEFF4)],
          stops: [0.22, 0.72, 1.0],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(c, r * 0.28, Paint()..color = const Color(0xFF42474E));
    canvas.drawCircle(c, r * 0.14, Paint()..color = const Color(0xFF14161A));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CDRainbowSheenPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    final sweep = SweepGradient(
      colors: [
        Colors.transparent,
        const Color(0x667CF5E2),
        const Color(0x66C79BFF),
        const Color(0x66FFD29C),
        Colors.transparent,
        const Color(0x557CF5E2),
        const Color(0x55C79BFF),
        Colors.transparent,
      ],
    ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, Paint()..shader = sweep);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
