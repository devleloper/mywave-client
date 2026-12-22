import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/entities/app_settings.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_modals.dart';
import '../../profile/view/player_style_screen.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_state.dart';
import '../styles/player_styles.dart';
import '../widgets/shared_player_controls.dart';

/// Unified full-screen player hosting all 10 visual styles over a single audio session.
/// Switching styles or temporarily toggling Lyrics never restarts the active track.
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

class _AudioPlayerScreenState extends State<AudioPlayerScreen> {
  bool _temporaryLyricsOverlay = false;
  double _dragOffsetY = 0.0;

  void _toggleTemporaryLyrics(PlayerStyle savedStyle) {
    // If saved style is already Live Lyrics, tapping lyrics does nothing destructive;
    // otherwise toggles temporary Live Lyrics without overwriting saved Profile style.
    if (savedStyle == PlayerStyle.liveLyrics) return;
    setState(() => _temporaryLyricsOverlay = !_temporaryLyricsOverlay);
  }

  void _openStylePicker(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PlayerStyleScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    final screenW = MediaQuery.sizeOf(context).width;
    final reduce = MediaQuery.disableAnimationsOf(context);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).maybePop();
        },
      },
      child: Focus(
        autofocus: true,
        child: GestureDetector(
          onVerticalDragUpdate: (details) {
            // Only drag downward for 1:1 dismiss gesture
            if (_dragOffsetY + details.delta.dy >= 0) {
              setState(() => _dragOffsetY += details.delta.dy);
            }
          },
          onVerticalDragEnd: (details) {
            final vy = details.velocity.pixelsPerSecond.dy;
            if (_dragOffsetY > screenH * 0.30 || vy > 900) {
              Navigator.of(context).pop();
            } else {
              setState(() => _dragOffsetY = 0.0);
            }
          },
          onVerticalDragCancel: () => setState(() => _dragOffsetY = 0.0),
          child: AnimatedContainer(
            duration: _dragOffsetY == 0
                ? const Duration(milliseconds: 220)
                : Duration.zero,
            curve: const Cubic(0.2, 0, 0, 1),
            transform: Matrix4.translationValues(0, _dragOffsetY, 0),
            child: Scaffold(
              backgroundColor: context.mw.playerBase,
              body: MyWaveAmbientBackground(
                forceCoverTint: true,
                child: SafeArea(
                  child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
                    builder: (context, settingsState) {
                      final savedStyle = settingsState.settings.playerStyle;
                      final effectiveStyle = _temporaryLyricsOverlay
                          ? PlayerStyle.liveLyrics
                          : savedStyle;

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
                                  const SizedBox(height: 14),
                                  OutlinedButton(
                                    onPressed: () =>
                                        Navigator.of(context).maybePop(),
                                    child: const Text('Back'),
                                  ),
                                ],
                              ),
                            );
                          }

                          final scene = AnimatedSwitcher(
                            duration: reduce
                                ? const Duration(milliseconds: 100)
                                : const Duration(milliseconds: 280),
                            switchInCurve: const Cubic(0.4, 0, 0.2, 1),
                            switchOutCurve: const Cubic(0.4, 0, 0.2, 1),
                            child: KeyedSubtree(
                              key: ValueKey(effectiveStyle),
                              child: _buildStyleScene(
                                effectiveStyle,
                                playerState,
                                () => _toggleTemporaryLyrics(savedStyle),
                              ),
                            ),
                          );

                          // On wide desktop screens, center the player stage cleanly without stretching awkwardly.
                          final content = screenW >= 900
                              ? Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 560,
                                    ),
                                    child: scene,
                                  ),
                                )
                              : scene;

                          return Stack(
                            children: [
                              Positioned.fill(child: content),
                              Positioned(
                                top: 10,
                                left: 18,
                                right: 18,
                                child: PlayerHeaderBar(
                                  state: playerState,
                                  onDismiss: () => Navigator.of(context).pop(),
                                  onOpenTrackMenu: () => showTrackMenuModal(
                                    context,
                                    track,
                                    onOpenPlayerStyle: () =>
                                        _openStylePicker(context),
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
      PlayerStyle.liveLyrics => LiveLyricsPlayerScene(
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
      PlayerStyle.halo => HaloPlayerScene(
          state: state,
          onToggleLyrics: onToggleLyrics,
        ),
      PlayerStyle.studio => StudioPlayerScene(
          state: state,
          onToggleLyrics: onToggleLyrics,
        ),
      PlayerStyle.prism => PrismPlayerScene(
          state: state,
          onToggleLyrics: onToggleLyrics,
        ),
      PlayerStyle.echo => EchoPlayerScene(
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
