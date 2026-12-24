import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/mywave_design_tokens.dart';
import '../../../../core/theme/mywave_motion.dart';
import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/entities/app_settings.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_components.dart';
import '../../player/bloc/audio_player_bloc.dart';

/// Picker screen for the 6 active player visual styles with static first-frame previews.
class PlayerStyleScreen extends StatelessWidget {
  final VoidCallback? onStyleApplied;

  const PlayerStyleScreen({super.key, this.onStyleApplied});

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final width = MediaQuery.sizeOf(context).width;
    final crossAxisCount = width >= 960 ? 3 : 2;
    final hPad = MyWaveBreakpoints.horizontalPadding(width);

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
                        MyWaveCircleIconButton(
                          icon: Icons.chevron_left_rounded,
                          iconSize: 26,
                          semanticLabel: 'Back',
                          backgroundColor: mw.glassSurface,
                          borderColor: mw.glassBorder,
                          onTap: () => Navigator.of(context).maybePop(),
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
                      'Select a visual presentation for your listening session.',
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: mw.textSecondary),
                    ),
                  ),
                  Expanded(
                    child: GridView.builder(
                      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 28),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        childAspectRatio: width >= 960 ? 1.42 : 1.24,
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
    return MyWavePressable(
      key: Key('player_style_card_${style.apiValue}'),
      onTap: onTap,
      borderRadius: MyWaveRadius.allLg,
      pressScale: 0.97,
      semanticSelected: isSelected,
      semanticLabel: '${style.displayName} player style',
      child: AnimatedContainer(
        duration: MyWaveMotion.resolve(context, MyWaveMotion.micro),
        curve: MyWaveMotion.easeOutFluid,
        decoration: BoxDecoration(
          color: mw.glassSurface,
          borderRadius: MyWaveRadius.allLg,
          border: Border.all(
            color: isSelected
                ? (mw.isDark ? Colors.white.withValues(alpha: 0.85) : mw.action)
                : mw.glassBorder,
            width: isSelected ? 1.8 : 1,
          ),
        ),
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: PlayerStyleThumbnail(style: style, coverUrl: coverUrl),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        style.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        style.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: mw.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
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
    );
  }
}

/// Static first-frame preview widget reused in Profile card and the 6-style picker grid.
class PlayerStyleThumbnail extends StatelessWidget {
  final PlayerStyle style;
  final String? coverUrl;

  const PlayerStyleThumbnail({super.key, required this.style, this.coverUrl});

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
                right: 2,
                top: 3,
                bottom: 3,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    fit: StackFit.expand,
                    alignment: Alignment.center,
                    children: [
                      ClipOval(
                        child: Image.asset(
                          'assets/player/vinyl_pressed.png',
                          fit: BoxFit.cover,
                        ),
                      ),
                      SvgPicture.asset(
                        'assets/player/vinyl_record.svg',
                        fit: BoxFit.contain,
                      ),
                      FractionallySizedBox(
                        widthFactor: 0.34,
                        heightFactor: 0.34,
                        child: MyWaveCoverArtwork(
                          url: coverUrl,
                          circular: true,
                        ),
                      ),
                    ],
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
          PlayerStyle.cassette => Padding(
            padding: const EdgeInsets.all(6),
            child: SvgPicture.asset(
              'assets/player/cassette_body.svg',
              fit: BoxFit.contain,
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
          PlayerStyle.cdCase => Center(
            child: SizedBox(
              width: 96,
              height: 60,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    right: 4,
                    child: ClipOval(
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              'assets/player/cd_iridescent_foil.png',
                              fit: BoxFit.cover,
                            ),
                            SvgPicture.asset(
                              'assets/player/cd_disc.svg',
                              fit: BoxFit.contain,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    child: Transform.rotate(
                      angle: 0.06,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white54, width: 1.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: MyWaveCoverArtwork(
                          url: coverUrl,
                          width: 48,
                          height: 48,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        },
      ),
    );
  }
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
