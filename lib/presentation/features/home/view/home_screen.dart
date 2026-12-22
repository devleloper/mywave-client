import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/entities/artist.dart';
import '../../../../domain/entities/playback_context.dart';
import '../../../../domain/entities/track.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_modals.dart';
import '../../player/bloc/audio_player_bloc.dart';
import '../../player/bloc/audio_player_event.dart';
import '../../player/bloc/audio_player_state.dart';
import '../../player/view/audio_player_screen.dart';
import '../../profile/view/player_style_screen.dart';
import '../bloc/home_bloc.dart';
import '../bloc/home_event.dart';
import '../bloc/home_state.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.bloc});

  final HomeBloc? bloc;

  @override
  Widget build(BuildContext context) {
    if (bloc != null) {
      return BlocProvider.value(
        value: bloc!,
        child: const _HomeView(),
      );
    }
    return BlocProvider(
      create: (_) => getIt<HomeBloc>()..add(LoadHomeDataEvent()),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  void _openFullPlayer(BuildContext context) {
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 360),
        reverseTransitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, anim, _) => AudioPlayerScreen(routeAnimation: anim),
      ),
    );
  }

  void _openStylePicker(BuildContext context) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => PlayerStyleScreen(
          onStyleApplied: () => _openFullPlayer(context),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 700;
    final hPad = width >= 1160
        ? 44.0
        : (width <= 370 ? 16.0 : 20.0);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<HomeBloc, HomeState>(
          builder: (context, homeState) {
            return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
              builder: (context, playerState) {
                final charts = homeState is HomeLoaded
                    ? homeState.charts
                    : const <Track>[];
                final spotlightTrack = playerState.currentTrack ??
                    (charts.isNotEmpty ? charts.first : null);
                final isSpotlightPlaying =
                    playerState.currentTrack != null && playerState.isPlaying;

                final uniqueArtists = <Artist>[];
                final seenArtist = <String>{};
                for (final t in charts) {
                  if (t.artist != null && seenArtist.add(t.artist!.id)) {
                    uniqueArtists.add(t.artist!);
                  }
                }

                return CustomScrollView(
                  slivers: [
                    // Header row: Home + Search icon
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        hPad,
                        isDesktop ? 28 : 14,
                        hPad,
                        18,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Home',
                                style: Theme.of(context)
                                    .textTheme
                                    .displaySmall
                                    ?.copyWith(
                                      fontSize: isDesktop ? 40 : 32,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ),
                            Semantics(
                              button: true,
                              label: 'Search',
                              child: InkWell(
                                onTap: () => context.go(AppRoutes.search),
                                customBorder: const CircleBorder(),
                                child: SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: Icon(
                                    Icons.search_rounded,
                                    color: mw.textPrimary,
                                    size: 24,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Spotlight hero card
                    if (spotlightTrack != null)
                      SliverPadding(
                        padding: EdgeInsets.symmetric(horizontal: hPad),
                        sliver: SliverToBoxAdapter(
                          child: _NowPlayingSpotlightCard(
                            track: spotlightTrack,
                            isActiveSession: playerState.currentTrack != null,
                            isPlaying: isSpotlightPlaying,
                            isDesktop: isDesktop,
                            onTapCard: () {
                              if (playerState.currentTrack == null) {
                                context.read<AudioPlayerBloc>().add(
                                  PlayTrackEvent(
                                    track: spotlightTrack,
                                    initialQueue: charts.isNotEmpty
                                        ? charts
                                        : [spotlightTrack],
                                    context: const PlaybackContext(
                                      type: PlaybackContextType.chart,
                                      id: 'global_charts',
                                    ),
                                  ),
                                );
                              }
                              _openFullPlayer(context);
                            },
                            onTapPlayPause: () {
                              if (playerState.currentTrack == null) {
                                context.read<AudioPlayerBloc>().add(
                                  PlayTrackEvent(
                                    track: spotlightTrack,
                                    initialQueue: charts.isNotEmpty
                                        ? charts
                                        : [spotlightTrack],
                                    context: const PlaybackContext(
                                      type: PlaybackContextType.chart,
                                      id: 'global_charts',
                                    ),
                                  ),
                                );
                              } else if (playerState.isPlaying) {
                                context
                                    .read<AudioPlayerBloc>()
                                    .add(PauseEvent());
                              } else {
                                context
                                    .read<AudioPlayerBloc>()
                                    .add(ResumeEvent());
                              }
                            },
                          ),
                        ),
                      ),

                    // Body: Global charts (+ Artists column on wide Desktop)
                    if (homeState is HomeLoading)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: CircularProgressIndicator(color: mw.action),
                        ),
                      )
                    else if (homeState is HomeError)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Could not load global charts',
                                style: TextStyle(
                                  color: mw.danger,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton(
                                onPressed: () => context
                                    .read<HomeBloc>()
                                    .add(LoadHomeDataEvent()),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (width >= 1020)
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(hPad, 32, hPad, 40),
                        sliver: SliverToBoxAdapter(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 6,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Global charts',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium,
                                    ),
                                    const SizedBox(height: 16),
                                    for (var i = 0; i < charts.length; i++)
                                      _ChartTrackRow(
                                        index: i,
                                        track: charts[i],
                                        allTracks: charts,
                                        isPlayingRow:
                                            playerState.currentTrack?.id ==
                                                charts[i].id,
                                        showDuration: true,
                                        onOpenMenu: () => showTrackMenuModal(
                                          context,
                                          charts[i],
                                          onOpenPlayer: () =>
                                              _openFullPlayer(context),
                                          onOpenPlayerStyle: () =>
                                              _openStylePicker(context),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 40),
                              Expanded(
                                flex: 4,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Artists',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium,
                                    ),
                                    const SizedBox(height: 18),
                                    Wrap(
                                      spacing: 24,
                                      runSpacing: 20,
                                      children: uniqueArtists.take(4).map((art) {
                                        return InkWell(
                                          onTap: () => context.push(
                                            '/${AppRoutes.artist}/${art.id}',
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          child: SizedBox(
                                            width: 148,
                                            child: Column(
                                              children: [
                                                MyWaveCoverArtwork(
                                                  url: art.pictureUrl,
                                                  width: 140,
                                                  height: 140,
                                                  circular: true,
                                                ),
                                                const SizedBox(height: 12),
                                                Text(
                                                  art.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleSmall,
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(hPad, 22, hPad, 12),
                        sliver: SliverToBoxAdapter(
                          child: Text(
                            'Global charts',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.symmetric(horizontal: hPad),
                        sliver: SliverList.builder(
                          itemCount: charts.length,
                          itemBuilder: (ctx, i) => _ChartTrackRow(
                            index: i,
                            track: charts[i],
                            allTracks: charts,
                            isPlayingRow:
                                playerState.currentTrack?.id == charts[i].id,
                            showDuration: isDesktop,
                            onOpenMenu: () => showTrackMenuModal(
                              context,
                              charts[i],
                              onOpenPlayer: () => _openFullPlayer(context),
                              onOpenPlayerStyle: () =>
                                  _openStylePicker(context),
                            ),
                          ),
                        ),
                      ),
                      // Reserve scroll space so last item rises cleanly above mobile dock + mini-player
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: isDesktop
                              ? 40
                              : (playerState.currentTrack != null ? 176 : 104),
                        ),
                      ),
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _NowPlayingSpotlightCard extends StatelessWidget {
  final Track track;
  final bool isActiveSession;
  final bool isPlaying;
  final bool isDesktop;
  final VoidCallback onTapCard;
  final VoidCallback onTapPlayPause;

  const _NowPlayingSpotlightCard({
    required this.track,
    required this.isActiveSession,
    required this.isPlaying,
    required this.isDesktop,
    required this.onTapCard,
    required this.onTapPlayPause,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final height = isDesktop ? 309.0 : 238.0;

    return GestureDetector(
      onTap: onTapCard,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.14),
            width: 0.8,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (isDesktop)
              Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Container(color: mw.playerDeepTone),
                  ),
                  Expanded(
                    flex: 6,
                    child: MyWaveCoverArtwork(
                      url: track.album?.coverUrl,
                      fit: BoxFit.cover,
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                ],
              )
            else
              MyWaveCoverArtwork(
                url: track.album?.coverUrl,
                fit: BoxFit.cover,
                borderRadius: BorderRadius.zero,
              ),

            // Reading shade gradient for guaranteed text contrast
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: isDesktop
                    ? LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        stops: const [0.0, 0.45, 0.85, 1.0],
                        colors: [
                          mw.playerDeepTone,
                          mw.playerDeepTone.withValues(alpha: 0.90),
                          mw.playerDeepTone.withValues(alpha: 0.18),
                          Colors.transparent,
                        ],
                      )
                    : LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.45, 1.0],
                        colors: [
                          Colors.black.withValues(alpha: 0.12),
                          Colors.black.withValues(alpha: 0.25),
                          Colors.black.withValues(alpha: 0.82),
                        ],
                      ),
              ),
            ),

            Padding(
              padding: EdgeInsets.all(isDesktop ? 36 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.48),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const EqualizerBarsIcon(color: Colors.white, size: 12),
                        const SizedBox(width: 8),
                        Text(
                          isActiveSession ? 'Now playing' : 'Featured release',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (isDesktop) ...[
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.displayMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      track.artist?.name ?? 'Unknown Artist',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        _PlayCircleButton(
                          size: 58,
                          isPlaying: isPlaying,
                          fill: mw.playerAccent,
                          iconColor: mw.playerOnAccent,
                          onTap: onTapPlayPause,
                        ),
                        const SizedBox(width: 18),
                        const Text(
                          'Open player',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white70,
                          size: 20,
                        ),
                      ],
                    ),
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                track.artist?.name ?? 'Unknown Artist',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.82),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _PlayCircleButton(
                          size: 52,
                          isPlaying: isPlaying,
                          fill: mw.playerAccent,
                          iconColor: mw.playerOnAccent,
                          onTap: onTapPlayPause,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayCircleButton extends StatelessWidget {
  final double size;
  final bool isPlaying;
  final Color fill;
  final Color iconColor;
  final VoidCallback onTap;

  const _PlayCircleButton({
    required this.size,
    required this.isPlaying,
    required this.fill,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: isPlaying ? 'Pause' : 'Play',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
          child: Icon(
            isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
            color: iconColor,
            size: size * 0.52,
          ),
        ),
      ),
    );
  }
}

/// Chart row with three independent hit targets (row -> play, artwork -> album, more -> menu).
class _ChartTrackRow extends StatelessWidget {
  final int index;
  final Track track;
  final List<Track> allTracks;
  final bool isPlayingRow;
  final bool showDuration;
  final VoidCallback onOpenMenu;

  const _ChartTrackRow({
    required this.index,
    required this.track,
    required this.allTracks,
    required this.isPlayingRow,
    required this.showDuration,
    required this.onOpenMenu,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final rank = (index + 1).toString().padLeft(2, '0');

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: isPlayingRow
            ? (mw.isDark
                ? Colors.white.withValues(alpha: 0.08)
                : mw.highlight.withValues(alpha: 0.7))
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          // Index + Artwork (separate hit target to open album)
          SizedBox(
            width: 34,
            child: Center(
              child: Text(
                rank,
                style: TextStyle(
                  color: isPlayingRow ? mw.action : mw.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: () {
              if (track.album != null) {
                context.push('/${AppRoutes.album}/${track.album!.id}');
              }
            },
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: MyWaveCoverArtwork(
                url: track.album?.coverUrl,
                width: showDuration ? 48 : 44,
                height: showDuration ? 48 : 44,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Title + Artist (tapping plays track)
          Expanded(
            child: GestureDetector(
              onTap: () {
                context.read<AudioPlayerBloc>().add(
                  PlayTrackEvent(
                    track: track,
                    initialQueue: allTracks,
                    context: const PlaybackContext(
                      type: PlaybackContextType.chart,
                      id: 'global_charts',
                    ),
                  ),
                );
              },
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 15,
                        color: isPlayingRow ? mw.action : mw.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      track.artist?.name ?? 'Unknown Artist',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: mw.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (showDuration) ...[
            const SizedBox(width: 12),
            Text(
              formatDuration(Duration(seconds: track.durationSeconds)),
              style: TextStyle(color: mw.textSecondary, fontSize: 13),
            ),
          ],
          // More menu button (separate hit target, no bubbling)
          Semantics(
            button: true,
            label: 'Track options for ${track.title}',
            child: InkWell(
              onTap: onOpenMenu,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.more_horiz_rounded,
                  color: mw.textSecondary,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
