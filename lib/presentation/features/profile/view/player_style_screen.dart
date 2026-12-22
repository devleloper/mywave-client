import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/entities/app_settings.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../player/bloc/audio_player_bloc.dart';

/// Picker screen for all 10 player visual styles with static first-frame previews.
class PlayerStyleScreen extends StatelessWidget {
  final VoidCallback? onStyleApplied;

  const PlayerStyleScreen({super.key, this.onStyleApplied});

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final width = MediaQuery.sizeOf(context).width;
    final crossAxisCount = width >= 1160 ? 5 : (width >= 700 ? 3 : 2);
    final hPad = width >= 1160 ? 44.0 : 18.0;

    return Scaffold(
      backgroundColor: mw.background,
      body: MyWaveAmbientBackground(
        child: SafeArea(
          child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
            builder: (context, settingsState) {
              final selectedStyle = settingsState.settings.playerStyle;
              final coverUrl = context
                  .watch<AudioPlayerBloc>()
                  .state
                  .currentTrack
                  ?.album
                  ?.coverUrl;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 6),
                    child: Row(
                      children: [
                        Semantics(
                          button: true,
                          label: 'Back',
                          child: InkWell(
                            onTap: () => Navigator.of(context).pop(),
                            customBorder: const CircleBorder(),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: mw.glassSurface,
                                shape: BoxShape.circle,
                                border: Border.all(color: mw.glassBorder),
                              ),
                              child: Icon(
                                Icons.chevron_left_rounded,
                                color: mw.textPrimary,
                                size: 26,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Player style',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.headlineLarge
                                ?.copyWith(fontSize: 28),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 16),
                    child: Text(
                      'Select a style to open the player.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: mw.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: GridView.builder(
                      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 28),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 1.32,
                      ),
                      itemCount: PlayerStyle.values.length,
                      itemBuilder: (ctx, idx) {
                        final style = PlayerStyle.values[idx];
                        final isSelected = style == selectedStyle;
                        return _PlayerStyleCard(
                          style: style,
                          isSelected: isSelected,
                          coverUrl: coverUrl,
                          onTap: () async {
                            await context
                                .read<AppSettingsCubit>()
                                .setPlayerStyle(style);
                            if (!context.mounted) return;
                            Navigator.of(context).pop();
                            onStyleApplied?.call();
                          },
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PlayerStyleCard extends StatelessWidget {
  final PlayerStyle style;
  final bool isSelected;
  final String? coverUrl;
  final VoidCallback onTap;

  const _PlayerStyleCard({
    required this.style,
    required this.isSelected,
    required this.coverUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return Semantics(
      selected: isSelected,
      button: true,
      label: '${style.displayName} player style',
      child: InkWell(
        key: Key('player_style_card_${style.apiValue}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: mw.glassSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected
                  ? (mw.isDark ? Colors.white.withValues(alpha: 0.85) : mw.action)
                  : mw.glassBorder,
              width: isSelected ? 1.8 : 1,
            ),
          ),
          padding: const EdgeInsets.all(9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: PlayerStyleThumbnail(
                  style: style,
                  coverUrl: coverUrl,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      style.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (isSelected)
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: mw.isDark ? Colors.white : mw.action,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: mw.isDark ? Colors.black : Colors.white,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Static first-frame preview widget reused in both Profile card and the 10-style picker grid.
class PlayerStyleThumbnail extends StatelessWidget {
  final PlayerStyle style;
  final String? coverUrl;

  const PlayerStyleThumbnail({
    super.key,
    required this.style,
    this.coverUrl,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(
        color: mw.playerBase,
        child: switch (style) {
          PlayerStyle.cinema => Stack(
              fit: StackFit.expand,
              children: [
                MyWaveCoverArtwork(
                  url: coverUrl,
                  borderRadius: BorderRadius.zero,
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.55),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          PlayerStyle.vinyl => Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  right: 4,
                  top: 4,
                  bottom: 4,
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: CustomPaint(
                      painter: _MiniVinylPainter(accent: mw.playerAccent),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 68,
                  child: MyWaveCoverArtwork(
                    url: coverUrl,
                    borderRadius: BorderRadius.zero,
                  ),
                ),
              ],
            ),
          PlayerStyle.liveLyrics => Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [mw.playerDeepTone, mw.playerBase],
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'On the tide',
                    style: TextStyle(color: Colors.white54, fontSize: 10),
                  ),
                  Text(
                    'City lights',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'begin to pass',
                    style: TextStyle(color: Colors.white60, fontSize: 10),
                  ),
                ],
              ),
            ),
          PlayerStyle.tides => Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  left: -10,
                  child: Transform.rotate(
                    angle: -0.1,
                    child: Opacity(
                      opacity: 0.65,
                      child: MyWaveCoverArtwork(
                        url: coverUrl,
                        width: 44,
                        height: 48,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: -10,
                  child: Transform.rotate(
                    angle: 0.1,
                    child: Opacity(
                      opacity: 0.65,
                      child: MyWaveCoverArtwork(
                        url: coverUrl,
                        width: 44,
                        height: 48,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                MyWaveCoverArtwork(
                  url: coverUrl,
                  width: 60,
                  height: 60,
                  borderRadius: BorderRadius.circular(8),
                ),
              ],
            ),
          PlayerStyle.cassette => CustomPaint(
              painter: _MiniCassettePainter(accent: mw.playerAccent),
            ),
          PlayerStyle.halo => Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _MiniHaloPainter(accent: mw.playerAccent),
                  ),
                ),
                MyWaveCoverArtwork(
                  url: coverUrl,
                  width: 38,
                  height: 38,
                  circular: true,
                ),
              ],
            ),
          PlayerStyle.studio => Container(
              color: const Color(0xFF0A2B26),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: CustomPaint(
                painter: _MiniStudioPainter(color: const Color(0xFF63F2C5)),
              ),
            ),
          PlayerStyle.prism => Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _MiniFlutedPainter(base: mw.playerDeepTone),
                  ),
                ),
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(32),
                    bottom: Radius.circular(4),
                  ),
                  child: MyWaveCoverArtwork(
                    url: coverUrl,
                    width: 48,
                    height: 54,
                    borderRadius: BorderRadius.zero,
                  ),
                ),
              ],
            ),
          PlayerStyle.echo => Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _MiniEchoPainter(accent: mw.playerAccent),
                  ),
                ),
                MyWaveCoverArtwork(
                  url: coverUrl,
                  width: 44,
                  height: 44,
                  borderRadius: BorderRadius.circular(8),
                ),
              ],
            ),
          PlayerStyle.cdCase => Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  right: 16,
                  child: CustomPaint(
                    size: const Size(48, 48),
                    painter: _MiniCDPainter(),
                  ),
                ),
                Positioned(
                  left: 22,
                  child: Transform.rotate(
                    angle: 0.08,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white54, width: 1.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: MyWaveCoverArtwork(
                        url: coverUrl,
                        width: 46,
                        height: 46,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ],
            ),
        },
      ),
    );
  }
}

class _MiniVinylPainter extends CustomPainter {
  final Color accent;
  _MiniVinylPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF15171A));
    final groove = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (var frac = 0.48; frac < 0.96; frac += 0.1) {
      canvas.drawCircle(c, r * frac, groove);
    }
    canvas.drawCircle(c, r * 0.34, Paint()..color = accent);
    canvas.drawCircle(c, r * 0.1, Paint()..color = const Color(0xFF15171A));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MiniCassettePainter extends CustomPainter {
  final Color accent;
  _MiniCassettePainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final shell = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, 6, size.width - 16, size.height - 12),
      const Radius.circular(8),
    );
    canvas.drawRRect(shell, Paint()..color = const Color(0xFF262628));
    final label = RRect.fromRectAndRadius(
      Rect.fromLTWH(14, 11, size.width - 28, size.height - 26),
      const Radius.circular(4),
    );
    canvas.drawRRect(label, Paint()..color = const Color(0xFFF3E6C8));
    canvas.drawRect(
      Rect.fromLTWH(14, size.height * 0.45, size.width - 28, 8),
      Paint()..color = accent,
    );
    final cy = size.height * 0.52;
    canvas.drawCircle(Offset(size.width * 0.34, cy), 8, Paint()..color = const Color(0xFF161618));
    canvas.drawCircle(Offset(size.width * 0.66, cy), 8, Paint()..color = const Color(0xFF161618));
    canvas.drawCircle(Offset(size.width * 0.34, cy), 3.5, Paint()..color = const Color(0xFFF3E6C8));
    canvas.drawCircle(Offset(size.width * 0.66, cy), 3.5, Paint()..color = const Color(0xFFF3E6C8));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MiniHaloPainter extends CustomPainter {
  final Color accent;
  _MiniHaloPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final baseR = size.shortestSide * 0.30;
    final paint = Paint()
      ..color = accent.withValues(alpha: 0.78)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 48; i++) {
      final a = (i / 48) * math.pi * 2;
      final len = 6.0 + 7.0 * (0.5 + 0.5 * math.sin(i * 0.9));
      final p1 = Offset(c.dx + math.cos(a) * baseR, c.dy + math.sin(a) * baseR);
      final p2 = Offset(
        c.dx + math.cos(a) * (baseR + len),
        c.dy + math.sin(a) * (baseR + len),
      );
      canvas.drawLine(p1, p2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MiniStudioPainter extends CustomPainter {
  final Color color;
  _MiniStudioPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const heights = [0.35, 0.6, 0.45, 0.25, 0.62, 0.78, 0.4, 0.7, 0.55, 0.3, 0.92, 0.68, 0.35, 0.85, 0.48];
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round;
    final step = size.width / heights.length;
    for (var i = 0; i < heights.length; i++) {
      final x = step * i + step / 2;
      final h = size.height * heights[i];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, size.height / 2), width: 3.2, height: h),
          const Radius.circular(2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MiniFlutedPainter extends CustomPainter {
  final Color base;
  _MiniFlutedPainter({required this.base});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    final rib = Paint()..color = Colors.white.withValues(alpha: 0.08);
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 2.5, size.height), rib);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MiniEchoPainter extends CustomPainter {
  final Color accent;
  _MiniEchoPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    for (var w = 0; w < 2; w++) {
      final p = Paint()
        ..color = (w == 0 ? accent : const Color(0xFF7FA6FF)).withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      final path = Path();
      for (var x = 0.0; x <= size.width; x += 4) {
        final y = size.height * (0.45 + 0.12 * w) +
            math.sin(x * 0.07 + w * 2.1) * 10;
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MiniCDPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    final grad = SweepGradient(
      colors: const [
        Color(0xFFD5E1EC),
        Color(0xFFA7F3E5),
        Color(0xFFE9C3F7),
        Color(0xFFFCE2B6),
        Color(0xFFD5E1EC),
      ],
    ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, Paint()..shader = grad);
    canvas.drawCircle(c, r * 0.25, Paint()..color = const Color(0xFF202226));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
