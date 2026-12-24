import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/entities/playback_context.dart';
import '../../../../domain/entities/track.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_modals.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_event.dart';
import '../bloc/audio_player_state.dart';
import '../widgets/shared_player_controls.dart';

bool _isDesktopStage(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 820;

// ── Shared Figma Asset Widgets (SVG + Optical Foil Layers) ───────────────────

/// Figma-accurate vinyl disc using `vinyl_pressed.png` + 62-groove `vinyl_record.svg`
/// with a spinning center album label and stationary specular rim.
class _FigmaVinylRecord extends StatelessWidget {
  final double size;
  final String trackId;
  final String? coverUrl;
  final double angle;
  final bool reduceMotion;

  const _FigmaVinylRecord({
    required this.size,
    required this.trackId,
    required this.coverUrl,
    required this.angle,
    required this.reduceMotion,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: reduceMotion ? 0 : angle,
            child: Stack(
              alignment: Alignment.center,
              children: [
                ClipOval(
                  child: Image.asset(
                    'assets/player/vinyl_pressed.png',
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: size,
                      height: size,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF141518),
                      ),
                    ),
                  ),
                ),
                SvgPicture.asset(
                  'assets/player/vinyl_record.svg',
                  width: size,
                  height: size,
                  fit: BoxFit.contain,
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  child: MyWaveCoverArtwork(
                    key: ValueKey(trackId),
                    url: coverUrl,
                    width: size * 0.34,
                    height: size * 0.34,
                    circular: true,
                  ),
                ),
                // Center spindle rim & hole
                Container(
                  width: size * 0.056,
                  height: size * 0.056,
                  decoration: BoxDecoration(
                    color: const Color(0xFF141517),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.72),
                      width: 2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Stationary specular highlight across the pressed grooves
          IgnorePointer(
            child: ClipOval(
              child: CustomPaint(
                size: Size.square(size),
                painter: _VinylSheenPainter(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Figma-accurate optical compact disc combining the exported SVG data grooves
/// (`cd_disc.svg`) with the optical edge, iridescent foil, matrix, and inner bevel.
class _FigmaCompactDisc extends StatelessWidget {
  final double size;
  final double angle;
  final bool reduceMotion;

  const _FigmaCompactDisc({
    required this.size,
    required this.angle,
    required this.reduceMotion,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: size * 0.08,
            offset: Offset(0, size * 0.03),
          ),
        ],
      ),
      child: ClipOval(
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Metallic silver base + outer edge ring
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  colors: [
                    Color(0xFFD6DDE6),
                    Color(0xFFC4CCD6),
                    Color(0xFF9EA8B5),
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.55),
                  width: 1.4,
                ),
              ),
            ),
            // Lighting-locked Figma iridescent holographic rainbow foil
            Image.asset(
              'assets/player/cd_iridescent_foil.png',
              width: size,
              height: size,
              fit: BoxFit.cover,
            ),
            // Rotating concentric Figma SVG data grooves (4.8s/rev)
            Transform.rotate(
              angle: reduceMotion ? 0 : angle,
              child: SvgPicture.asset(
                'assets/player/cd_disc.svg',
                width: size,
                height: size,
                fit: BoxFit.contain,
              ),
            ),
            // Concentric matrix ring & translucent inner hub bevel
            Image.asset(
              'assets/player/cd_matrix.png',
              width: size * 0.352,
              height: size * 0.352,
              fit: BoxFit.contain,
            ),
            Image.asset(
              'assets/player/cd_inner_bevel.png',
              width: size * 0.24,
              height: size * 0.24,
              fit: BoxFit.contain,
            ),
            // Center spindle cutout
            Container(
              width: size * 0.125,
              height: size * 0.125,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF10131A),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.6),
                  width: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Realistic translucent tilted jewel case with ribbed spine and album art.
class _FigmaJewelCase extends StatelessWidget {
  final double size;
  final String? coverUrl;

  const _FigmaJewelCase({required this.size, required this.coverUrl});

  @override
  Widget build(BuildContext context) {
    final spineW = (size * 0.105).clamp(18.0, 38.0);
    return Container(
      width: size,
      height: size * 0.96,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.45),
          width: 1.6,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.52),
            blurRadius: 34,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Row(
            children: [
              // Ribbed translucent spine with hinges
              Container(
                width: spineW,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.24),
                      Colors.black.withValues(alpha: 0.65),
                      Colors.black.withValues(alpha: 0.48),
                      Colors.white.withValues(alpha: 0.22),
                    ],
                  ),
                  border: Border(
                    right: BorderSide(
                      color: Colors.white.withValues(alpha: 0.32),
                      width: 1.2,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      height: size * 0.09,
                      margin: const EdgeInsets.only(top: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        border: Border.symmetric(
                          horizontal: BorderSide(
                            color: Colors.white.withValues(alpha: 0.3),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _SpineRibsPainter(),
                      ),
                    ),
                    Container(
                      height: size * 0.09,
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        border: Border.symmetric(
                          horizontal: BorderSide(
                            color: Colors.white.withValues(alpha: 0.3),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: MyWaveCoverArtwork(
                  url: coverUrl,
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.zero,
                ),
              ),
            ],
          ),
          // Diagonal plastic glare over jewel case cover
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  stops: const [0.0, 0.36, 0.52, 1.0],
                  colors: [
                    Colors.white.withValues(alpha: 0.16),
                    Colors.white.withValues(alpha: 0.03),
                    Colors.transparent,
                    Colors.white.withValues(alpha: 0.08),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpineRibsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..strokeWidth = 1;
    for (var y = 6.0; y < size.height - 6; y += 4.5) {
      canvas.drawLine(Offset(3, y), Offset(size.width - 3, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Figma-accurate Cassette deck using the exported `cassette_body.svg`
/// (`viewBox 0 0 755 520`) overlaid with physics-accurate spinning sprockets
/// and dynamic tape roll radii in the exact spindle coordinates.
class _FigmaCassetteDeck extends StatelessWidget {
  final double progress;
  final double leftAngle;
  final double rightAngle;
  final bool reduceMotion;

  const _FigmaCassetteDeck({
    required this.progress,
    required this.leftAngle,
    required this.rightAngle,
    required this.reduceMotion,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 755 / 520,
      child: Stack(
        fit: StackFit.expand,
        children: [
          SvgPicture.asset(
            'assets/player/cassette_body.svg',
            fit: BoxFit.contain,
          ),
          // Physics-accurate spinning sprockets & tape spool animation aligned to
          // Figma viewBox centers: left (205.22/755, 237.19/520), right (549.66/755, 237.19/520).
          CustomPaint(
            painter: _CassetteReelsOverlayPainter(
              progress: progress,
              leftAngle: reduceMotion ? 0 : leftAngle,
              rightAngle: reduceMotion ? 0 : rightAngle,
            ),
          ),
        ],
      ),
    );
  }
}

class _CassetteReelsOverlayPainter extends CustomPainter {
  final double progress;
  final double leftAngle;
  final double rightAngle;

  _CassetteReelsOverlayPainter({
    required this.progress,
    required this.leftAngle,
    required this.rightAngle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Exact centers from Figma cassette_body.svg (viewBox 755 x 520)
    final leftCenter = Offset(size.width * (205.219 / 755.0), size.height * (237.188 / 520.0));
    final rightCenter = Offset(size.width * (549.656 / 755.0), size.height * (237.188 / 520.0));
    final spoolOuterR = size.width * (48.47 / 755.0);

    // Subtle dynamic tape spool fill visible inside center window
    final windowRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.37,
        size.height * 0.39,
        size.width * 0.26,
        size.height * 0.14,
      ),
      const Radius.circular(6),
    );
    canvas.save();
    canvas.clipRRect(windowRect);
    final rMin = size.width * 0.11;
    final rMax = size.width * 0.21;
    final rRight = math.sqrt(rMin * rMin + progress * (rMax * rMax - rMin * rMin));
    final rLeft = math.sqrt(rMin * rMin + (1 - progress) * (rMax * rMax - rMin * rMin));
    canvas.drawCircle(leftCenter, rLeft, Paint()..color = const Color(0xFF281D1B));
    canvas.drawCircle(rightCenter, rRight, Paint()..color = const Color(0xFF241B19));
    // Re-draw center calibration ticks
    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 1.2;
    for (var i = 0; i <= 8; i++) {
      final tx = windowRect.left + 12 + (windowRect.width - 24) * (i / 8);
      final th = i == 4 ? 10.0 : 5.5;
      canvas.drawLine(
        Offset(tx, windowRect.bottom - 3),
        Offset(tx, windowRect.bottom - 3 - th),
        tickPaint,
      );
    }
    canvas.restore();

    _drawSprocket(canvas, leftCenter, spoolOuterR, leftAngle);
    _drawSprocket(canvas, rightCenter, spoolOuterR, rightAngle);
  }

  void _drawSprocket(Canvas canvas, Offset c, double r, double angle) {
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFE9E0CB));
    canvas.drawCircle(c, r * 0.785, Paint()..color = const Color(0xFF161514));
    final toothPaint = Paint()..color = const Color(0xFFE9E0CB);
    final toothDist = r * 0.745;
    final toothR = r * 0.157;
    for (var i = 0; i < 6; i++) {
      final a = angle + i * math.pi / 3;
      canvas.drawCircle(
        Offset(c.dx + math.cos(a) * toothDist, c.dy + math.sin(a) * toothDist),
        toothR,
        toothPaint,
      );
    }
    canvas.drawCircle(c, r * 0.468, Paint()..color = const Color(0xFF48433F));
    canvas.drawCircle(c, r * 0.383, Paint()..color = const Color(0xFF101012));
  }

  @override
  bool shouldRepaint(covariant _CassetteReelsOverlayPainter old) =>
      old.leftAngle != leftAngle ||
      old.rightAngle != rightAngle ||
      old.progress != progress;
}

/// Shared right-hand Desktop control block used by Vinyl, Cassette, Halo, Prism, CD Case.
class _DesktopControlColumn extends StatelessWidget {
  final String eyebrow;
  final Track track;
  final AudioPlayerState state;
  final bool isFav;
  final bool useWaveform;
  final bool showMiniCover;
  final VoidCallback onToggleLyrics;

  const _DesktopControlColumn({
    required this.eyebrow,
    required this.track,
    required this.state,
    required this.isFav,
    required this.onToggleLyrics,
    this.useWaveform = false,
    this.showMiniCover = false,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showMiniCover) ...[
          MyWaveCoverArtwork(
            url: track.album?.coverUrl,
            width: 88,
            height: 88,
            borderRadius: BorderRadius.circular(14),
          ),
          const SizedBox(height: 22),
        ] else if (eyebrow.isNotEmpty) ...[
          Text(
            eyebrow,
            style: TextStyle(
              color: mw.playerAccent.withValues(alpha: 0.85),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                track.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.1,
                  height: 1.08,
                ),
              ),
            ),
            const SizedBox(width: 12),
            PlayerFavoriteHeart(trackId: track.id, isFavorite: isFav),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          track.artist?.name ?? 'Unknown Artist',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.72),
            fontSize: 19,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 30),
        if (useWaveform)
          PlayerWaveformScrubber(
            trackId: track.id,
            position: state.position,
            duration: state.duration,
          )
        else
          PlayerScrubber(
            position: state.position,
            duration: state.duration,
          ),
        const SizedBox(height: 26),
        PlayerTransportRow(
          state: state,
          lyricsHighlighted: false,
          onToggleLyrics: onToggleLyrics,
        ),
        const SizedBox(height: 28),
        Center(child: PlayerVolumeControl(volume: state.volume, sliderWidth: 168)),
      ],
    );
  }
}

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
    final isDesktop = _isDesktopStage(context);

    final artworkBackdrop = ClipRect(
      child: AnimatedBuilder(
        animation: _breathController,
        builder: (_, child) {
          final scale = reduce
              ? 1.0
              : 1.0 +
                  0.035 *
                      (0.5 -
                          0.5 *
                              math.cos(
                                _breathController.value * 2 * math.pi,
                              ));
          return Transform.scale(scale: scale, child: child);
        },
        child: MyWaveCoverArtwork(
          url: track.album?.coverUrl,
          fit: BoxFit.cover,
          borderRadius: BorderRadius.zero,
        ),
      ),
    );

    if (isDesktop) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: artworkBackdrop),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.25, 0.62, 0.85, 1.0],
                colors: [
                  Colors.black.withValues(alpha: 0.42),
                  Colors.black.withValues(alpha: 0.08),
                  mw.playerBase.withValues(alpha: 0.72),
                  mw.playerBase.withValues(alpha: 0.96),
                  mw.playerBase,
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(64, 96, 64, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'NOW PLAYING',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.74),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 52,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -1.4,
                                    height: 1.04,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 24),
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  shape: BoxShape.circle,
                                ),
                                child: PlayerFavoriteHeart(
                                  trackId: track.id,
                                  isFavorite: isFav,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            track.artist?.name ?? 'Unknown Artist',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 21,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 32),
                    SizedBox(
                      width: 320,
                      child: InkWell(
                        onTap: () => showQueueModal(context),
                        borderRadius: BorderRadius.circular(18),
                        child: MyWaveGlassCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          color: Colors.black.withValues(alpha: 0.34),
                          borderColor: Colors.white.withValues(alpha: 0.16),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.queue_music_rounded,
                                color: Colors.white70,
                                size: 22,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Up next',
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.65,
                                        ),
                                        fontSize: 12,
                                      ),
                                    ),
                                    Text(
                                      next?.title ?? 'End of queue',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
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
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                PlayerWaveformScrubber(
                  trackId: track.id,
                  position: widget.state.position,
                  duration: widget.state.duration,
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          MyWaveCoverArtwork(
                            url: track.album?.coverUrl,
                            width: 48,
                            height: 48,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          const SizedBox(width: 14),
                          Flexible(
                            child: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 360,
                      child: PlayerTransportRow(
                        state: widget.state,
                        lyricsHighlighted: false,
                        onToggleLyrics: widget.onToggleLyrics,
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: PlayerVolumeControl(
                          volume: widget.state.volume,
                          sliderWidth: 150,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: MediaQuery.sizeOf(context).height * 0.62,
          child: artworkBackdrop,
        ),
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

    if (_isDesktopStage(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(68, 108, 72, 44),
        child: Row(
          children: [
            Expanded(
              flex: 11,
              child: LayoutBuilder(
                builder: (_, box) {
                  final sleeveSize = math
                      .min(box.maxHeight - 56, box.maxWidth * 0.72)
                      .clamp(260.0, 480.0);
                  final discSize = sleeveSize * 0.92;
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: sleeveSize + discSize * 0.38,
                        height: sleeveSize,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.centerLeft,
                          children: [
                            // Spinning vinyl peeking out from behind right side of sleeve
                            Positioned(
                              left: sleeveSize * 0.42,
                              child: RepaintBoundary(
                                child: _FigmaVinylRecord(
                                  size: discSize,
                                  trackId: track.id,
                                  coverUrl: track.album?.coverUrl,
                                  angle: _angle,
                                  reduceMotion: reduce,
                                ),
                              ),
                            ),
                            // Vinyl record sleeve jacket with left crease highlight
                            Container(
                              width: sleeveSize,
                              height: sleeveSize,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.52),
                                    blurRadius: 36,
                                    offset: const Offset(10, 18),
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  MyWaveCoverArtwork(
                                    url: track.album?.coverUrl,
                                    width: sleeveSize,
                                    height: sleeveSize,
                                    borderRadius: BorderRadius.zero,
                                  ),
                                  Positioned(
                                    left: 14,
                                    top: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 2,
                                      color: Colors.white.withValues(
                                        alpha: 0.16,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Text(
                            track.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            track.artist?.name ?? '',
                            style: TextStyle(
                              color: context.mw.playerAccent.withValues(
                                alpha: 0.85,
                              ),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(width: 56),
            Expanded(
              flex: 9,
              child: _DesktopControlColumn(
                eyebrow: 'NOW PLAYING',
                track: track,
                state: widget.state,
                isFav: isFav,
                onToggleLyrics: widget.onToggleLyrics,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 68, 22, 20),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: LayoutBuilder(
                builder: (_, box) {
                  final discSize =
                      math.min(box.maxWidth, box.maxHeight).clamp(180.0, 320.0);
                  return RepaintBoundary(
                    child: _FigmaVinylRecord(
                      size: discSize,
                      trackId: track.id,
                      coverUrl: track.album?.coverUrl,
                      angle: _angle,
                      reduceMotion: reduce,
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
        Colors.white.withValues(alpha: 0.08),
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
    final target = (index * 72.0 - 110.0).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: const Cubic(0.2, 0, 0, 1),
    );
  }

  Widget _buildLyricsContent(
    BuildContext context, {
    required Track track,
    required List<ParsedLyricLine> syncedLines,
    required List<String> plainLines,
    required int activeIdx,
    required bool isDesktop,
  }) {
    final mw = context.mw;
    if (widget.state.isLoadingLyrics) {
      return Center(child: CircularProgressIndicator(color: mw.playerAccent));
    }
    if (syncedLines.isNotEmpty) {
      return Stack(
        children: [
          NotificationListener<UserScrollNotification>(
            onNotification: (_) {
              if (!_manualScroll) setState(() => _manualScroll = true);
              return false;
            },
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(vertical: 32),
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
                    padding: EdgeInsets.symmetric(
                      vertical: isDesktop ? 14 : 11,
                    ),
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 180),
                      style: TextStyle(
                        fontSize: isCurrent
                            ? (isDesktop ? 40 : 25)
                            : (isDesktop ? 26 : 19),
                        fontWeight: isCurrent
                            ? FontWeight.w800
                            : FontWeight.w700,
                        height: 1.22,
                        letterSpacing: isCurrent ? -0.8 : -0.3,
                        color: isCurrent
                            ? Colors.white
                            : (dist == 1
                                ? Colors.white.withValues(alpha: 0.68)
                                : Colors.white.withValues(alpha: 0.34)),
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
      );
    }
    if (plainLines.isNotEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 20),
        itemCount: plainLines.length,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            plainLines[i],
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.84),
              fontSize: isDesktop ? 22 : 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isDesktop) ...[
            MyWaveCoverArtwork(
              url: track.album?.coverUrl,
              width: 140,
              height: 140,
              borderRadius: BorderRadius.circular(18),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            'No lyrics available for this track',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: isDesktop ? 20 : 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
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

    if (_isDesktopStage(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(72, 108, 72, 36),
        child: Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 360,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MyWaveCoverArtwork(
                          url: track.album?.coverUrl,
                          width: 340,
                          height: 340,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        const SizedBox(height: 22),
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
                                  const SizedBox(height: 2),
                                  Text(
                                    track.artist?.name ?? 'Unknown Artist',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.72,
                                      ),
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PlayerFavoriteHeart(
                              trackId: track.id,
                              isFavorite: isFav,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 72),
                  Expanded(
                    child: _buildLyricsContent(
                      context,
                      track: track,
                      syncedLines: syncedLines,
                      plainLines: plainLines,
                      activeIdx: activeIdx,
                      isDesktop: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            PlayerScrubber(
              position: widget.state.position,
              duration: widget.state.duration,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      EqualizerBarsIcon(color: mw.playerAccent, size: 13),
                      const SizedBox(width: 8),
                      Text(
                        syncedLines.isNotEmpty ? 'Synced lyrics' : 'Lyrics',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 360,
                  child: PlayerTransportRow(
                    state: widget.state,
                    lyricsHighlighted: true,
                    onToggleLyrics: widget.onToggleLyrics,
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: PlayerVolumeControl(
                      volume: widget.state.volume,
                      sliderWidth: 150,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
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
            child: _buildLyricsContent(
              context,
              track: track,
              syncedLines: syncedLines,
              plainLines: plainLines,
              activeIdx: activeIdx,
              isDesktop: false,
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
    final isDesktop = _isDesktopStage(context);
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);
    final cardSize = isDesktop
        ? math.min(width * 0.28, 340.0)
        : math.min(width * 0.68, 270.0);

    final carousel = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: (d) {
        final atStart = prev == null && _dragDx + d.delta.dx > 0;
        final atEnd = next == null && _dragDx + d.delta.dx < 0;
        final resistance = (atStart || atEnd) ? 0.25 : 1.0;
        setState(() => _dragDx += d.delta.dx * resistance);
      },
      onHorizontalDragEnd: (d) {
        final vx = d.velocity.pixelsPerSecond.dx;
        final threshold = width * 0.18;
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
              GestureDetector(
                onTap: () => context.read<AudioPlayerBloc>().add(
                  SkipToPreviousEvent(),
                ),
                child: Transform.translate(
                  offset: Offset(
                    -(isDesktop ? cardSize * 1.08 : cardSize * 0.85) +
                        _dragDx * 0.65,
                    12,
                  ),
                  child: Transform.rotate(
                    angle: -8 * math.pi / 180,
                    child: Transform.scale(
                      scale: 0.86,
                      child: Opacity(
                        opacity: 0.78,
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
              ),
            if (next != null)
              GestureDetector(
                onTap: () =>
                    context.read<AudioPlayerBloc>().add(SkipToNextEvent()),
                child: Transform.translate(
                  offset: Offset(
                    (isDesktop ? cardSize * 1.08 : cardSize * 0.85) +
                        _dragDx * 0.65,
                    12,
                  ),
                  child: Transform.rotate(
                    angle: 8 * math.pi / 180,
                    child: Transform.scale(
                      scale: 0.86,
                      child: Opacity(
                        opacity: 0.78,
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
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.48),
                      blurRadius: 34,
                      offset: const Offset(0, 18),
                    ),
                  ],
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
    );

    final dots = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        math.min(5, math.max(1, widget.state.queue.length)),
        (i) {
          final active = i == (widget.state.currentIndex % 5);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: active ? 20 : 6,
            height: 5,
            decoration: BoxDecoration(
              color: active ? Colors.white : Colors.white30,
              borderRadius: BorderRadius.circular(3),
            ),
          );
        },
      ),
    );

    if (isDesktop) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(64, 96, 64, 38),
        child: Column(
          children: [
            Expanded(child: carousel),
            dots,
            const SizedBox(height: 16),
            Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 38,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.9,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              track.artist?.name ?? 'Unknown Artist',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 28),
            // Wide single-row glass transport capsule from Figma 78:181715
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: MyWaveGlassCard(
                borderRadius: BorderRadius.circular(26),
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 16,
                ),
                color: Colors.black.withValues(alpha: 0.28),
                borderColor: Colors.white.withValues(alpha: 0.16),
                child: Row(
                  children: [
                    SizedBox(
                      width: 310,
                      child: PlayerTransportRow(
                        state: widget.state,
                        lyricsHighlighted: false,
                        onToggleLyrics: widget.onToggleLyrics,
                      ),
                    ),
                    const SizedBox(width: 28),
                    Expanded(
                      child: PlayerScrubber(
                        position: widget.state.position,
                        duration: widget.state.duration,
                      ),
                    ),
                    const SizedBox(width: 28),
                    PlayerVolumeControl(
                      volume: widget.state.volume,
                      sliderWidth: 130,
                    ),
                    const SizedBox(width: 12),
                    PlayerFavoriteHeart(trackId: track.id, isFavorite: isFav),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 68, 20, 20),
      child: Column(
        children: [
          Expanded(child: carousel),
          dots,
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
    const rMin = 0.35;
    const rMax = 1.0;
    const rMid = 0.68;
    final p = _progress;
    final rRight = math.sqrt(rMin * rMin + p * (rMax * rMax - rMin * rMin));
    final rLeft =
        math.sqrt(rMin * rMin + (1 - p) * (rMax * rMax - rMin * rMin));

    final baseOmega = 2 * math.pi / 2.4;
    _leftAngle =
        (_leftAngle + dt * baseOmega * (rMid / rLeft) * _speed) % (2 * math.pi);
    _rightAngle =
        (_rightAngle + dt * baseOmega * (rMid / rRight) * _speed) %
        (2 * math.pi);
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

    final deck = RepaintBoundary(
      child: _FigmaCassetteDeck(
        progress: _progress,
        leftAngle: _leftAngle,
        rightAngle: _rightAngle,
        reduceMotion: reduce,
      ),
    );

    if (_isDesktopStage(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(68, 108, 72, 44),
        child: Row(
          children: [
            Expanded(
              flex: 11,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'SIDE A   /   STEREO',
                        style: TextStyle(
                          color: mw.playerAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                        ),
                      ),
                      Text(
                        'C60',
                        style: TextStyle(
                          color: mw.playerAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 420),
                    child: deck,
                  ),
                  const SizedBox(height: 22),
                  InkWell(
                    onTap: () => showQueueModal(context),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Text(
                            'Up next',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.58),
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              next?.title ?? 'End of queue',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 64),
            Expanded(
              flex: 9,
              child: _DesktopControlColumn(
                eyebrow: '',
                track: track,
                state: widget.state,
                isFav: isFav,
                useWaveform: true,
                showMiniCover: true,
                onToggleLyrics: widget.onToggleLyrics,
              ),
            ),
          ],
        ),
      );
    }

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
          Expanded(child: Center(child: deck)),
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
                Icon(Icons.queue_music_rounded,
                    color: mw.playerAccent, size: 18),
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
        _expandController.animateTo(
          1.0,
          duration: const Duration(milliseconds: 120),
        );
      } else {
        _expandController.animateTo(
          0.25,
          duration: const Duration(milliseconds: 220),
        );
      }
    }
  }

  @override
  void dispose() {
    _expandController.dispose();
    super.dispose();
  }

  Widget _buildHaloVisual(Track track, double ringSize, double progress) {
    final mw = context.mw;
    final artSize = ringSize * 0.56;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _expandController,
        builder: (_, child) {
          return CustomPaint(
            size: Size.square(ringSize),
            painter: _HaloRingPainter(
              progress: progress,
              amplitude: _expandController.value,
              accent: mw.playerAccent,
              secondary: const Color(0xFF8D98F8),
              seed: track.id.hashCode,
            ),
            child: SizedBox(
              width: ringSize,
              height: ringSize,
              child: Center(child: child),
            ),
          );
        },
        child: MyWaveCoverArtwork(
          url: track.album?.coverUrl,
          width: artSize,
          height: artSize,
          circular: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);
    final totalMs = math.max(1, widget.state.duration.inMilliseconds);
    final progress =
        (widget.state.position.inMilliseconds / totalMs).clamp(0.0, 1.0);

    if (_isDesktopStage(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(64, 100, 72, 40),
        child: Row(
          children: [
            Expanded(
              flex: 11,
              child: LayoutBuilder(
                builder: (_, box) {
                  final ringSize = math
                      .min(box.maxWidth, box.maxHeight)
                      .clamp(320.0, 520.0);
                  return Center(
                    child: _buildHaloVisual(track, ringSize, progress),
                  );
                },
              ),
            ),
            const SizedBox(width: 56),
            Expanded(
              flex: 9,
              child: _DesktopControlColumn(
                eyebrow: 'NOW PLAYING',
                track: track,
                state: widget.state,
                isFav: isFav,
                onToggleLyrics: widget.onToggleLyrics,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 68, 22, 20),
      child: Column(
        children: [
          Expanded(
            child: Center(child: _buildHaloVisual(track, 310, progress)),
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
    final maxBarLen = size.shortestSide * 0.14;

    // 96 radial bars (static decorative halo when no real FFT signal is provided)
    const count = 96;
    for (var i = 0; i < count; i++) {
      final a = -math.pi / 2 + (i / count) * 2 * math.pi;
      final profile =
          0.25 + 0.75 * (0.5 + 0.5 * math.sin(i * 0.42 + (seed % 19)));
      final barLen = (8.0 + maxBarLen * profile * amplitude);
      final isPassed = (i / count) <= progress;
      final paint = Paint()
        ..color =
            (isPassed ? accent : secondary).withValues(alpha: isPassed ? 0.92 : 0.55)
        ..strokeWidth = (size.shortestSide * 0.0068).clamp(2.0, 3.2)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(c.dx + math.cos(a) * innerR, c.dy + math.sin(a) * innerR),
        Offset(
          c.dx + math.cos(a) * (innerR + barLen),
          c.dy + math.sin(a) * (innerR + barLen),
        ),
        paint,
      );
    }

    // Circular progress track & active arc with playhead dot
    canvas.drawCircle(
      c,
      innerR - 6,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );
    final sweep = progress * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: innerR - 6),
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round,
    );
    final dotAngle = -math.pi / 2 + sweep;
    canvas.drawCircle(
      Offset(
        c.dx + math.cos(dotAngle) * (innerR - 6),
        c.dy + math.sin(dotAngle) * (innerR - 6),
      ),
      5.0,
      Paint()..color = Colors.white,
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

  Widget _buildEqPanel(BuildContext context, Track track, {double height = 132}) {
    final mw = context.mw;
    return RepaintBoundary(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.36),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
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
    );
  }

  Widget _buildQueueList(BuildContext context, List<Track> upcoming) {
    return Material(
      type: MaterialType.transparency,
      child: ListView.builder(
        padding: EdgeInsets.zero,
        itemCount: upcoming.length,
        itemBuilder: (_, idx) {
          final tr = upcoming[idx];
          return ListTile(
          dense: false,
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
          leading: MyWaveCoverArtwork(
            url: tr.album?.coverUrl,
            width: 44,
            height: 44,
            borderRadius: BorderRadius.circular(8),
          ),
          title: Text(
            tr.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          subtitle: Text(
            tr.artist?.name ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.62),
              fontSize: 13,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatDuration(Duration(seconds: tr.durationSeconds)),
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
              const SizedBox(width: 10),
              const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
            ],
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final track = state.currentTrack!;
    final mw = context.mw;
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);
    final upcoming = state.queue
        .where((t) => t.id != track.id)
        .take(8)
        .toList();

    if (_isDesktopStage(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(64, 108, 64, 44),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 10,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      MyWaveCoverArtwork(
                        url: track.album?.coverUrl,
                        width: 144,
                        height: 144,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'NOW PLAYING',
                              style: TextStyle(
                                color: mw.playerAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.4,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              track.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.9,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              track.artist?.name ?? 'Unknown Artist',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.72),
                                fontSize: 17,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                  _buildEqPanel(context, track, height: 170),
                  const SizedBox(height: 24),
                  PlayerScrubber(
                    position: state.position,
                    duration: state.duration,
                  ),
                  const SizedBox(height: 22),
                  PlayerTransportRow(
                    state: state,
                    lyricsHighlighted: false,
                    onToggleLyrics: onToggleLyrics,
                  ),
                  const SizedBox(height: 22),
                  Center(
                    child: PlayerVolumeControl(
                      volume: state.volume,
                      sliderWidth: 168,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 56),
            Expanded(
              flex: 9,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(26, 22, 26, 20),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Up next',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        PlayerFavoriteHeart(
                          trackId: track.id,
                          isFavorite: isFav,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Expanded(child: _buildQueueList(context, upcoming)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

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
          _buildEqPanel(context, track),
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
          Expanded(child: _buildQueueList(context, upcoming)),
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
    final bars = size.width > 420 ? 44 : 32;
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
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            x,
            (size.height - h - 5).clamp(0.0, size.height - 2),
            barW,
            2.2,
          ),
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

  Widget _buildArchVisual(Track track, double archW, double archH, bool reduce) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _sheenController,
        builder: (_, child) {
          final shift = reduce
              ? 0.0
              : math.sin(_sheenController.value * 2 * math.pi) * 3.8;
          return Stack(
            alignment: Alignment.center,
            children: [
              for (var ring = 3; ring >= 1; ring--)
                Transform.translate(
                  offset: Offset(shift * ring * 0.25, 0),
                  child: Container(
                    width: archW + ring * 22,
                    height: archH + ring * 20,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(archW * 0.56 + ring * 12),
                        bottom: const Radius.circular(8),
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(
                          alpha: 0.26 - ring * 0.05,
                        ),
                      ),
                    ),
                  ),
                ),
              ClipRRect(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(archW * 0.54),
                  bottom: const Radius.circular(8),
                ),
                child: Container(
                  width: archW,
                  height: archH,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                  ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final mw = context.mw;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);

    if (_isDesktopStage(context)) {
      return Stack(
        fit: StackFit.expand,
        children: [
          // Left-half fluted glass chamber matching Figma 78:182525
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: MediaQuery.sizeOf(context).width * 0.52,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _FlutedBackgroundPainter(
                    baseColor: mw.playerDeepTone,
                    ribColor: Colors.white.withValues(alpha: 0.065),
                    fullHeight: true,
                  ),
                ),
                IgnorePointer(
                  child: Opacity(
                    opacity: 0.45,
                    child: SvgPicture.asset(
                      'assets/player/prism_chamber.svg',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(56, 92, 64, 44),
            child: Row(
              children: [
                Expanded(
                  flex: 10,
                  child: LayoutBuilder(
                    builder: (_, box) {
                      final archW = math
                          .min(box.maxWidth * 0.66, 380.0)
                          .clamp(240.0, 380.0);
                      final archH = (archW * 1.24).clamp(300.0, box.maxHeight - 60);
                      return _buildArchVisual(track, archW, archH, reduce);
                    },
                  ),
                ),
                const SizedBox(width: 48),
                Expanded(
                  flex: 9,
                  child: Center(
                    child: MyWaveGlassCard(
                      borderRadius: BorderRadius.circular(28),
                      padding: const EdgeInsets.fromLTRB(36, 36, 36, 32),
                      color: Colors.black.withValues(alpha: 0.42),
                      borderColor: Colors.white.withValues(alpha: 0.12),
                      child: _DesktopControlColumn(
                        eyebrow: 'NOW PLAYING',
                        track: track,
                        state: widget.state,
                        isFav: isFav,
                        onToggleLyrics: widget.onToggleLyrics,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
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
                  child: _buildArchVisual(track, 236, 276, reduce),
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
  final bool fullHeight;

  _FlutedBackgroundPainter({
    required this.baseColor,
    required this.ribColor,
    this.fullHeight = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final ribPaint = Paint()..color = ribColor;
    final h = fullHeight ? size.height : size.height * 0.65;
    for (var x = 0.0; x < size.width; x += 14) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 5, h), ribPaint);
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
    _waveA = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
    _waveB = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 11),
    );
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
        _ampController.animateTo(0.16);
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
    final reduce = MediaQuery.disableAnimationsOf(context);
    final isDesktop = _isDesktopStage(context);
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);

    final waveBackdrop = RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_waveA, _waveB, _ampController]),
        builder: (_, child) {
          final amp = reduce ? 2.0 : 12.0 * _ampController.value;
          final dyA = math.sin(_waveA.value * 2 * math.pi) * amp;
          final dyB = math.cos(_waveB.value * 2 * math.pi) * amp * 0.85;
          return Stack(
            fit: StackFit.expand,
            children: [
              Transform.translate(
                offset: Offset(0, dyA),
                child: Opacity(opacity: 0.92, child: child),
              ),
              Transform.translate(
                offset: Offset(0, -dyB),
                child: Transform.flip(
                  flipX: true,
                  child: Opacity(opacity: 0.45, child: child),
                ),
              ),
            ],
          );
        },
        child: SvgPicture.asset(
          'assets/player/echo_waves.svg',
          fit: BoxFit.cover,
        ),
      ),
    );

    if (isDesktop) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 90,
            height: 410,
            child: waveBackdrop,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(64, 112, 64, 42),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.5),
                            blurRadius: 36,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      child: MyWaveCoverArtwork(
                        url: track.album?.coverUrl,
                        width: 248,
                        height: 248,
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(width: 48),
                    Flexible(
                      child: Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 44,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    PlayerFavoriteHeart(trackId: track.id, isFavorite: isFav),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  track.artist?.name ?? 'Unknown Artist',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 24),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: PlayerScrubber(
                    position: widget.state.position,
                    duration: widget.state.duration,
                  ),
                ),
                const SizedBox(height: 18),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: PlayerTransportRow(
                    state: widget.state,
                    lyricsHighlighted: false,
                    onToggleLyrics: widget.onToggleLyrics,
                  ),
                ),
                const SizedBox(height: 18),
                PlayerVolumeControl(
                  volume: widget.state.volume,
                  sliderWidth: 168,
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 90,
          height: 360,
          child: waveBackdrop,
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
    } else if (!widget.state.isPlaying &&
        _speed > 0 &&
        !_spinTicker.isAnimating) {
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

  Widget _buildCDStage(Track track, double caseSize, bool reduce) {
    final discSize = caseSize * 1.02;
    return RepaintBoundary(
      child: SizedBox(
        width: caseSize * 1.56,
        height: caseSize * 1.28,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Sliding iridescent compact disc (extends 30% of diameter up-right)
            AnimatedBuilder(
              animation: _slideController,
              builder: (_, child) {
                final slide = reduce
                    ? 1.0
                    : Curves.easeOutCubic.transform(_slideController.value);
                return Transform.translate(
                  offset: Offset(
                    caseSize * 0.06 + slide * (discSize * 0.30),
                    -caseSize * 0.12 - slide * (discSize * 0.06),
                  ),
                  child: child,
                );
              },
              child: _FigmaCompactDisc(
                size: discSize,
                angle: _angle,
                reduceMotion: reduce,
              ),
            ),
            // Translucent tilted jewel case sleeve in front
            Transform.translate(
              offset: Offset(-caseSize * 0.22, caseSize * 0.08),
              child: Transform.rotate(
                angle: 0.09,
                child: _FigmaJewelCase(
                  size: caseSize,
                  coverUrl: track.album?.coverUrl,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);

    if (_isDesktopStage(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(64, 108, 72, 44),
        child: Row(
          children: [
            Expanded(
              flex: 11,
              child: LayoutBuilder(
                builder: (_, box) {
                  final caseSize = math
                      .min(box.maxWidth * 0.62, box.maxHeight * 0.72)
                      .clamp(240.0, 390.0);
                  return Center(child: _buildCDStage(track, caseSize, reduce));
                },
              ),
            ),
            const SizedBox(width: 48),
            Expanded(
              flex: 9,
              child: _DesktopControlColumn(
                eyebrow: 'COMPACT DISC   /   STEREO',
                track: track,
                state: widget.state,
                isFav: isFav,
                useWaveform: true,
                onToggleLyrics: widget.onToggleLyrics,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 68, 22, 20),
      child: Column(
        children: [
          Expanded(
            child: Center(child: _buildCDStage(track, 212, reduce)),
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
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 15,
            ),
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
