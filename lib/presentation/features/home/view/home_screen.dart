import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/services/player_navigation_coordinator.dart';
import '../../../../core/theme/mywave_design_tokens.dart';
import '../../../../core/theme/mywave_tokens.dart';
import '../../../../data/datasources/remote/auth_api_client.dart';
import '../../../../domain/entities/artist.dart';
import '../../../../domain/entities/playback_context.dart';
import '../../../../domain/entities/track.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_components.dart';
import '../../../widgets/mywave_modals.dart';
import '../../player/bloc/audio_player_bloc.dart';
import '../../player/bloc/audio_player_event.dart';
import '../../player/bloc/audio_player_state.dart';
import '../bloc/home_bloc.dart';
import '../bloc/home_event.dart';
import '../bloc/home_state.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.bloc});

  final HomeBloc? bloc;

  @override
  Widget build(BuildContext context) {
    if (bloc != null) {
      return BlocProvider.value(value: bloc!, child: const _HomeView());
    }
    return BlocProvider(
      create: (_) => getIt<HomeBloc>()..add(LoadHomeDataEvent()),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatefulWidget {
  const _HomeView();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  HomeRecommendationsDto? _recommendations;

  @override
  void initState() {
    super.initState();
    unawaited(_loadRecommendations());
  }

  Future<void> _loadRecommendations() async {
    if (!getIt.isRegistered<MyWaveSessionClient>()) return;
    final dto = await getIt<MyWaveSessionClient>().fetchHomeRecommendations();
    if (mounted && dto != null) {
      setState(() => _recommendations = dto);
    }
  }

  void _openFullPlayer(BuildContext context) {
    PlayerNavigationCoordinator.openPlayer(context);
  }

  void _openStylePicker(BuildContext context) {
    PlayerNavigationCoordinator.openStylePicker(
      context,
      reopenPlayerOnApply: true,
    );
  }

  void _playMyWave(BuildContext context, List<Track> waveTracks) {
    if (waveTracks.isEmpty) return;
    context.read<AudioPlayerBloc>().add(
      PlayTrackEvent(
        track: waveTracks.first,
        initialQueue: waveTracks,
        context: const PlaybackContext(
          type: PlaybackContextType.chart,
          id: 'my_wave_stream',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 700;
    final hPad = MyWaveBreakpoints.horizontalPadding(width);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<HomeBloc, HomeState>(
          builder: (context, homeState) {
            return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
              buildWhen: (prev, curr) =>
                  prev.currentTrack?.id != curr.currentTrack?.id ||
                  prev.isPlaying != curr.isPlaying ||
                  prev.queue.length != curr.queue.length,
              builder: (context, playerState) {
                final charts = homeState is HomeLoaded
                    ? homeState.charts
                    : const <Track>[];
                final spotlightTrack =
                    playerState.currentTrack ??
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

                final myWaveTracks = _recommendations?.myWave ?? const <Track>[];
                final shelves =
                    _recommendations?.shelves ??
                    const <RecommendationShelfDto>[];

                return CustomScrollView(
                  slivers: [
                    // Header row: Home + My Wave trigger + Search icon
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
                                style: Theme.of(context).textTheme.displaySmall
                                    ?.copyWith(
                                      fontSize: isDesktop ? 40 : 32,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ),
                            if (myWaveTracks.isNotEmpty) ...[
                              MyWaveActionButton(
                                key: const Key('home_my_wave_button'),
                                label: 'My Wave',
                                height: 40,
                                borderRadius: MyWaveRadius.allPill,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                leading: Icon(
                                  Icons.waves_rounded,
                                  color: mw.onAction,
                                  size: 18,
                                ),
                                onPressed: () =>
                                    _playMyWave(context, myWaveTracks),
                              ),
                              const SizedBox(width: 8),
                            ],
                            MyWaveCircleIconButton(
                              icon: Icons.search_rounded,
                              iconSize: 24,
                              semanticLabel: 'Search',
                              onTap: () => context.go(AppRoutes.search),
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
                                context.read<AudioPlayerBloc>().add(
                                  PauseEvent(),
                                );
                              } else {
                                context.read<AudioPlayerBloc>().add(
                                  ResumeEvent(),
                                );
                              }
                            },
                          ),
                        ),
                      ),

                    // Personalized Recommendation Shelves (non-empty only)
                    for (final shelf in shelves)
                      if (shelf.tracks.isNotEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 26),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: hPad,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        shelf.title,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.headlineMedium,
                                      ),
                                      if (shelf.subtitle.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          shelf.subtitle,
                                          style: TextStyle(
                                            color: mw.textSecondary,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 186,
                                  child: ListView.separated(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: hPad,
                                    ),
                                    scrollDirection: Axis.horizontal,
                                    itemCount: shelf.tracks.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 14),
                                    itemBuilder: (ctx, idx) {
                                      final tr = shelf.tracks[idx];
                                      return MyWavePressable(
                                        onTap: () =>
                                            context.read<AudioPlayerBloc>().add(
                                              PlayTrackEvent(
                                                track: tr,
                                                initialQueue: shelf.tracks,
                                                context: PlaybackContext(
                                                  type:
                                                      PlaybackContextType.chart,
                                                  id: shelf.id,
                                                ),
                                              ),
                                            ),
                                        borderRadius: MyWaveRadius.allMd,
                                        child: SizedBox(
                                          width: 134,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              MyWaveCoverArtwork(
                                                url: tr.album?.coverUrl,
                                                width: 134,
                                                height: 134,
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                tr.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(fontSize: 13.5),
                                              ),
                                              Text(
                                                tr.artist?.name ?? '',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: mw.textSecondary,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                    // Body: Global charts (+ Artists column on wide Desktop)
                    if (homeState is HomeLoading)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: MyWaveLoader()),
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
                              MyWaveActionButton(
                                label: 'Retry',
                                variant: MyWaveButtonVariant.secondary,
                                onPressed: () {
                                  context.read<HomeBloc>().add(
                                    LoadHomeDataEvent(),
                                  );
                                  unawaited(_loadRecommendations());
                                },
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
                                      style: Theme.of(
                                        context,
                                      ).textTheme.headlineMedium,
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
                                      style: Theme.of(
                                        context,
                                      ).textTheme.headlineMedium,
                                    ),
                                    const SizedBox(height: 18),
                                    Wrap(
                                      spacing: 24,
                                      runSpacing: 20,
                                      children: uniqueArtists.take(4).map((
                                        art,
                                      ) {
                                        return MyWavePressable(
                                          onTap: () => context.push(
                                            '/${AppRoutes.artist}/${art.id}',
                                          ),
                                          borderRadius: MyWaveRadius.allLg,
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
                                                  style: Theme.of(
                                                    context,
                                                  ).textTheme.titleSmall,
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

    return MyWavePressable(
      onTap: onTapCard,
      borderRadius: MyWaveRadius.allXl,
      pressScale: 0.99,
      enableHoverFill: false,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: MyWaveRadius.allXl,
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
                  Expanded(flex: 4, child: Container(color: mw.playerDeepTone)),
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
                      style: Theme.of(context).textTheme.displayMedium
                          ?.copyWith(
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
    return MyWavePressable(
      onTap: onTap,
      borderRadius: MyWaveRadius.allPill,
      pressScale: 0.92,
      enableHoverFill: false,
      semanticLabel: isPlaying ? 'Pause' : 'Play',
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
    );
  }
}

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
          MyWavePressable(
            onTap: () {
              if (track.album != null) {
                context.push('/${AppRoutes.album}/${track.album!.id}');
              }
            },
            borderRadius: MyWaveRadius.allSm,
            pressScale: 0.95,
            enableHoverFill: false,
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
          Expanded(
            child: MyWavePressable(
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
              borderRadius: MyWaveRadius.allSm,
              pressScale: 0.99,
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
          MyWaveCircleIconButton(
            icon: Icons.more_horiz_rounded,
            iconColor: mw.textSecondary,
            iconSize: 20,
            semanticLabel: 'Track options for ${track.title}',
            onTap: onOpenMenu,
          ),
        ],
      ),
    );
  }
}
