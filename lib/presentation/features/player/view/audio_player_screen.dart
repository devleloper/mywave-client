import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/player_navigation_coordinator.dart';
import '../../../../core/theme/mywave_motion.dart';
import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/entities/app_settings.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_components.dart';
import '../../../widgets/mywave_modals.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_state.dart';
import '../styles/player_styles.dart';
import '../widgets/player_lyrics_overlay.dart';
import '../widgets/shared_player_controls.dart';

/// Unified full-screen player hosting the 6 active visual styles over a single audio session.
/// Switching styles or toggling the temporary Lyrics overlay never restarts playback.
/// Supports interruptible critically-damped spring drag-to-dismiss.
class AudioPlayerScreen extends StatefulWidget {
  final Color? dominantColor;
  final Animation<double>? routeAnimation;

  const AudioPlayerScreen({
    super.key,
    this.dominantColor,
    this.routeAnimation,
  });

  @override
  State<AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends State<AudioPlayerScreen>
    with SingleTickerProviderStateMixin {
  bool _temporaryLyricsOverlay = false;
  late final AnimationController _dragController;

  @override
  void initState() {
    super.initState();
    _dragController = AnimationController.unbounded(vsync: this, value: 0.0);
  }

  @override
  void dispose() {
    _dragController.dispose();
    super.dispose();
  }

  void _toggleTemporaryLyrics() {
    setState(() => _temporaryLyricsOverlay = !_temporaryLyricsOverlay);
  }

  void _animateSnapBack(double velocity) {
    final sim = SpringSimulation(
      MyWaveMotion.springSheet,
      _dragController.value,
      0.0,
      velocity,
    );
    _dragController.animateWith(sim);
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    final reduce = MyWaveMotion.isReduced(context);
    final headerTop =
        (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS)
        ? 48.0
        : 12.0;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).maybePop();
        },
      },
      child: Focus(
        autofocus: true,
        child: GestureDetector(
          onVerticalDragStart: (_) => _dragController.stop(),
          onVerticalDragUpdate: (details) {
            final next = (_dragController.value + details.delta.dy).clamp(
              0.0,
              screenH,
            );
            _dragController.value = next;
          },
          onVerticalDragEnd: (details) {
            final vy = details.velocity.pixelsPerSecond.dy;
            if (_dragController.value > screenH * 0.26 || vy > 820) {
              Navigator.of(context).maybePop();
            } else {
              _animateSnapBack(vy);
            }
          },
          onVerticalDragCancel: () => _animateSnapBack(0.0),
          child: AnimatedBuilder(
            animation: _dragController,
            builder: (context, child) {
              final offset = _dragController.value;
              final progress = (offset / (screenH * 0.65)).clamp(0.0, 1.0);
              final scale = reduce ? 1.0 : (1.0 - progress * 0.045);
              return Transform.translate(
                offset: Offset(0, offset),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.topCenter,
                  child: ClipRRect(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(offset > 2 ? 28.0 : 0.0),
                    ),
                    child: child,
                  ),
                ),
              );
            },
            child: Scaffold(
              backgroundColor: context.mw.playerBase,
              body: MyWaveAmbientBackground(
                forceCoverTint: true,
                child: SafeArea(
                  child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
                    builder: (context, settingsState) {
                      final savedStyle = settingsState.settings.playerStyle;

                      return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
                        builder: (context, playerState) {
                          final track = playerState.currentTrack;
                          if (track == null) {
                            return Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'No track playing',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  MyWaveActionButton(
                                    label: 'Back',
                                    variant: MyWaveButtonVariant.secondary,
                                    onPressed: () =>
                                        Navigator.of(context).maybePop(),
                                  ),
                                ],
                              ),
                            );
                          }

                          final sceneKey = _temporaryLyricsOverlay
                              ? 'lyrics_overlay'
                              : savedStyle.apiValue;

                          final scene = AnimatedSwitcher(
                            duration: reduce
                                ? MyWaveMotion.reduced
                                : MyWaveMotion.component,
                            switchInCurve: MyWaveMotion.easeOutFluid,
                            switchOutCurve: MyWaveMotion.easeInExit,
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: ScaleTransition(
                                scale: Tween<double>(
                                  begin: 0.985,
                                  end: 1.0,
                                ).animate(anim),
                                child: child,
                              ),
                            ),
                            child: KeyedSubtree(
                              key: ValueKey(sceneKey),
                              child: _temporaryLyricsOverlay
                                  ? PlayerLyricsOverlayView(
                                      state: playerState,
                                      onToggleLyrics: _toggleTemporaryLyrics,
                                    )
                                  : _buildStyleScene(
                                      savedStyle,
                                      playerState,
                                      _toggleTemporaryLyrics,
                                    ),
                            ),
                          );

                          return Stack(
                            children: [
                              Positioned.fill(child: scene),
                              Positioned(
                                top: headerTop,
                                left: 22,
                                right: 22,
                                child: PlayerHeaderBar(
                                  state: playerState,
                                  onDismiss: () =>
                                      Navigator.of(context).maybePop(),
                                  onOpenTrackMenu: () => showTrackMenuModal(
                                    context,
                                    track,
                                    onOpenPlayerStyle: () =>
                                        PlayerNavigationCoordinator
                                            .openStylePicker(context),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStyleScene(
    PlayerStyle style,
    AudioPlayerState state,
    VoidCallback onToggleLyrics,
  ) {
    return switch (style) {
      PlayerStyle.cinema => CinemaPlayerScene(
        state: state,
        onToggleLyrics: onToggleLyrics,
      ),
      PlayerStyle.vinyl => VinylPlayerScene(
        state: state,
        onToggleLyrics: onToggleLyrics,
      ),
      PlayerStyle.tides => TidesPlayerScene(
        state: state,
        onToggleLyrics: onToggleLyrics,
      ),
      PlayerStyle.cassette => CassettePlayerScene(
        state: state,
        onToggleLyrics: onToggleLyrics,
      ),
      PlayerStyle.prism => PrismPlayerScene(
        state: state,
        onToggleLyrics: onToggleLyrics,
      ),
      PlayerStyle.cdCase => CDCasePlayerScene(
        state: state,
        onToggleLyrics: onToggleLyrics,
      ),
    };
  }
}
