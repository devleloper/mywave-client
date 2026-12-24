import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/mywave_design_tokens.dart';
import '../../../../core/theme/mywave_motion.dart';
import '../../../../core/theme/mywave_tokens.dart';
import '../../../../data/datasources/remote/auth_api_client.dart';
import '../../../../domain/entities/album.dart';
import '../../../../domain/entities/artist.dart';
import '../../../../domain/entities/playback_context.dart';
import '../../../../domain/entities/track.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_components.dart';
import '../../../widgets/mywave_modals.dart';
import '../../player/bloc/audio_player_bloc.dart';
import '../../player/bloc/audio_player_event.dart';
import '../bloc/artist_bloc.dart';
import '../bloc/artist_event.dart';
import '../bloc/artist_state.dart';

class ArtistScreen extends StatelessWidget {
  final String artistId;

  const ArtistScreen({super.key, required this.artistId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<ArtistBloc>()..add(LoadArtistEvent(artistId)),
      child: _ArtistView(artistId: artistId),
    );
  }
}

class _ArtistView extends StatefulWidget {
  final String artistId;
  const _ArtistView({required this.artistId});

  @override
  State<_ArtistView> createState() => _ArtistViewState();
}

class _ArtistViewState extends State<_ArtistView> {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0.0);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      _scrollOffset.value = _scrollController.offset.clamp(0.0, 500.0);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _scrollOffset.dispose();
    super.dispose();
  }

  void _playTracks(
    BuildContext context,
    Artist artist,
    List<Track> tracks, {
    bool shuffle = false,
  }) {
    if (tracks.isEmpty) return;
    final queue = List<Track>.from(tracks);
    if (shuffle && queue.length > 1) {
      queue.shuffle(math.Random());
    }
    context.read<AudioPlayerBloc>().add(
      PlayTrackEvent(
        track: queue.first,
        initialQueue: queue,
        context: PlaybackContext(
          type: PlaybackContextType.artist,
          id: artist.id,
        ),
      ),
    );
  }

  Future<void> _startArtistRadio(BuildContext context, Artist artist) async {
    if (!getIt.isRegistered<MyWaveSessionClient>()) return;
    final radio = await getIt<MyWaveSessionClient>().fetchArtistRadio(artist.id);
    if (!context.mounted) return;
    if (radio.isEmpty) {
      MyWaveToast.show(context, 'Could not build artist radio right now');
      return;
    }
    context.read<AudioPlayerBloc>().add(
      PlayTrackEvent(
        track: radio.first,
        initialQueue: radio,
        context: PlaybackContext(
          type: PlaybackContextType.artist,
          id: 'radio_${artist.id}',
        ),
      ),
    );
    MyWaveToast.show(
      context,
      'Playing ${artist.name} Radio',
      icon: Icons.radio_rounded,
    );
  }

  void _showArtistMoreMenu(BuildContext context, Artist artist) {
    final isFollowing = context.read<AppSettingsCubit>().isFollowingArtist(
      artist.id,
    );
    showMyWaveAdaptiveModal<void>(
      context: context,
      desktopMaxWidth: 400,
      builder: (ctx) {
        final mw = ctx.mw;
        return Container(
          decoration: BoxDecoration(
            color: mw.surface,
            borderRadius: MyWaveRadius.allXl,
            border: Border.all(color: mw.glassBorder),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    _ArtistAvatar(
                      url: artist.pictureUrl,
                      name: artist.name,
                      size: 46,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        artist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                    ),
                    MyWaveCircleIconButton(
                      icon: Icons.close_rounded,
                      iconSize: 20,
                      semanticLabel: 'Close',
                      backgroundColor: mw.nestedSurface,
                      onTap: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(color: mw.border.withValues(alpha: 0.45), height: 1),
                const SizedBox(height: 8),
                MyWaveTile(
                  leading: Icon(Icons.radio_rounded, color: mw.action),
                  title: const Text('Start Artist Radio'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _startArtistRadio(context, artist);
                  },
                ),
                MyWaveTile(
                  leading: Icon(
                    isFollowing
                        ? Icons.person_remove_outlined
                        : Icons.person_add_outlined,
                    color: mw.textPrimary,
                  ),
                  title: Text(isFollowing ? 'Unfollow artist' : 'Follow artist'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    context.read<AppSettingsCubit>().toggleFollowArtist(
                      artist.id,
                    );
                  },
                ),
                MyWaveTile(
                  leading: Icon(Icons.block_rounded, color: mw.danger),
                  title: Text(
                    'Do not recommend ${artist.name}',
                    style: TextStyle(color: mw.danger),
                  ),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    if (getIt.isRegistered<MyWaveSessionClient>()) {
                      await getIt<MyWaveSessionClient>()
                          .sendRecommendationFeedback(
                            targetType: 'artist',
                            targetId: artist.id,
                            action: 'block_artist',
                          );
                    }
                    if (context.mounted) {
                      MyWaveToast.show(
                        context,
                        '${artist.name} excluded from recommendations',
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatFans(int fans) {
    if (fans >= 1000000) {
      return '${(fans / 1000000).toStringAsFixed(1)}M followers';
    }
    if (fans >= 1000) {
      return '${(fans / 1000).toStringAsFixed(1)}K followers';
    }
    return '$fans followers';
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 840;
    final hPad = MyWaveBreakpoints.horizontalPadding(width);
    final topPad = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BlocBuilder<ArtistBloc, ArtistState>(
        builder: (context, state) {
          if (state is ArtistLoading) {
            return _ArtistLoadingSkeleton(hPad: hPad, topPad: topPad);
          }
          if (state is ArtistError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.wifi_off_rounded,
                      color: mw.textSecondary,
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      state.message,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: mw.danger, fontSize: 15),
                    ),
                    const SizedBox(height: 16),
                    MyWaveActionButton(
                      label: 'Retry',
                      variant: MyWaveButtonVariant.secondary,
                      onPressed: () => context.read<ArtistBloc>().add(
                        LoadArtistEvent(widget.artistId),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          if (state is! ArtistLoaded) {
            return const SizedBox.shrink();
          }

          final artist = state.artist;
          final tracks = state.topTracks;
          final allAlbums = state.albums;
          final activeId = context
              .watch<AudioPlayerBloc>()
              .state
              .currentTrack
              ?.id;
          final isFollowing = context
              .watch<AppSettingsCubit>()
              .isFollowingArtist(artist.id);

          // Split real discography cleanly into Latest Release, Albums, and Singles & EPs
          final sortedByDate = List<Album>.from(allAlbums)
            ..sort(
              (a, b) => (b.releaseDate ?? '').compareTo(a.releaseDate ?? ''),
            );
          final latestRelease =
              sortedByDate.isNotEmpty &&
                  (sortedByDate.first.releaseDate?.isNotEmpty ?? false)
              ? sortedByDate.first
              : null;
          final fullAlbums = allAlbums
              .where((a) => a.trackCount == null || a.trackCount! >= 5)
              .toList();
          final singlesAndEps = allAlbums
              .where((a) => a.trackCount != null && a.trackCount! < 5)
              .toList();

          final secondaryParts = <String>[
            if (artist.fans != null && artist.fans! > 0)
              _formatFans(artist.fans!),
            if (allAlbums.isNotEmpty)
              '${allAlbums.length} ${allAlbums.length == 1 ? 'release' : 'releases'}',
          ];

          final heroHeight = isWide ? 360.0 : 420.0;

          return Stack(
            children: [
              CustomScrollView(
                controller: _scrollController,
                slivers: [
                  // Atmospheric blurred portrait Hero with parallax & centered circular avatar
                  SliverToBoxAdapter(
                    child: Stack(
                      children: [
                        // Parallax enlarged blurred artist photo backdrop
                        Positioned.fill(
                          child: ValueListenableBuilder<double>(
                            valueListenable: _scrollOffset,
                            builder: (_, offset, child) {
                              final reduce = MyWaveMotion.isReduced(context);
                              final dy = reduce ? 0.0 : -offset * 0.24;
                              final scale = reduce
                                  ? 1.08
                                  : (1.08 + (offset / 900).clamp(0.0, 0.12));
                              return ClipRect(
                                child: Transform.translate(
                                  offset: Offset(0, dy),
                                  child: Transform.scale(
                                    scale: scale,
                                    child: child,
                                  ),
                                ),
                              );
                            },
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (artist.pictureUrl != null &&
                                    artist.pictureUrl!.isNotEmpty)
                                  ImageFiltered(
                                    imageFilter: ImageFilter.blur(
                                      sigmaX: MyWaveBlur.hero,
                                      sigmaY: MyWaveBlur.hero,
                                    ),
                                    child: MyWaveCoverArtwork(
                                      url: artist.pictureUrl,
                                      fit: BoxFit.cover,
                                      borderRadius: BorderRadius.zero,
                                    ),
                                  )
                                else
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          mw.playerDeepTone,
                                          mw.background,
                                        ],
                                      ),
                                    ),
                                  ),
                                // Soft contrast scrim + seamless dissolve into page background
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      stops: const [0.0, 0.42, 0.78, 1.0],
                                      colors: [
                                        Colors.black.withValues(
                                          alpha: mw.isDark ? 0.34 : 0.14,
                                        ),
                                        mw.background.withValues(alpha: 0.45),
                                        mw.background.withValues(alpha: 0.88),
                                        mw.background,
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Foreground Hero Composition (adapts height gracefully for long names & font scaling)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: heroHeight + topPad,
                          ),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              hPad,
                              topPad + 64,
                              hPad,
                              24,
                            ),
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: isWide
                                  ? Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        _ArtistAvatar(
                                          url: artist.pictureUrl,
                                          name: artist.name,
                                          size: 204,
                                          elevated: true,
                                        ),
                                        const SizedBox(width: 32),
                                        Expanded(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                artist.name,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .displayLarge
                                                    ?.copyWith(
                                                      fontSize: 48,
                                                      height: 1.05,
                                                      letterSpacing: -1.4,
                                                    ),
                                              ),
                                              if (secondaryParts
                                                  .isNotEmpty) ...[
                                                const SizedBox(height: 8),
                                                Text(
                                                  secondaryParts.join(' · '),
                                                  style: TextStyle(
                                                    color: mw.textSecondary,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                              const SizedBox(height: 20),
                                              _ArtistActionRow(
                                                hasTracks: tracks.isNotEmpty,
                                                isFollowing: isFollowing,
                                                centered: false,
                                                onPlay: () => _playTracks(
                                                  context,
                                                  artist,
                                                  tracks,
                                                ),
                                                onShuffle: () => _playTracks(
                                                  context,
                                                  artist,
                                                  tracks,
                                                  shuffle: true,
                                                ),
                                                onToggleFollow: () => context
                                                    .read<AppSettingsCubit>()
                                                    .toggleFollowArtist(
                                                      artist.id,
                                                    ),
                                                onMore: () =>
                                                    _showArtistMoreMenu(
                                                      context,
                                                      artist,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    )
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        ValueListenableBuilder<double>(
                                          valueListenable: _scrollOffset,
                                          builder: (_, offset, child) {
                                            final shrink =
                                                (1.0 - (offset / 420)).clamp(
                                                  0.84,
                                                  1.0,
                                                );
                                            return Transform.scale(
                                              scale: MyWaveMotion.isReduced(
                                                    context,
                                                  )
                                                  ? 1.0
                                                  : shrink,
                                              child: child,
                                            );
                                          },
                                          child: _ArtistAvatar(
                                            url: artist.pictureUrl,
                                            name: artist.name,
                                            size: 156,
                                            elevated: true,
                                          ),
                                        ),
                                        const SizedBox(height: 18),
                                        Text(
                                          artist.name,
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .displaySmall
                                              ?.copyWith(
                                                fontSize: 30,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -0.9,
                                                height: 1.08,
                                              ),
                                        ),
                                        if (secondaryParts.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            secondaryParts.join(' · '),
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: mw.textSecondary,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 18),
                                        _ArtistActionRow(
                                          hasTracks: tracks.isNotEmpty,
                                          isFollowing: isFollowing,
                                          centered: true,
                                          onPlay: () => _playTracks(
                                            context,
                                            artist,
                                            tracks,
                                          ),
                                          onShuffle: () => _playTracks(
                                            context,
                                            artist,
                                            tracks,
                                            shuffle: true,
                                          ),
                                          onToggleFollow: () => context
                                              .read<AppSettingsCubit>()
                                              .toggleFollowArtist(artist.id),
                                          onMore: () => _showArtistMoreMenu(
                                            context,
                                            artist,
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

                  // Latest Release highlight (only when real release date exists)
                  if (latestRelease != null) ...[
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 10),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          'Latest release',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: hPad),
                      sliver: SliverToBoxAdapter(
                        child: MyWavePressable(
                          onTap: () => context.push(
                            '/${AppRoutes.album}/${latestRelease.id}',
                          ),
                          borderRadius: MyWaveRadius.allLg,
                          child: MyWaveGlassCard(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                MyWaveCoverArtwork(
                                  url: latestRelease.coverUrl,
                                  width: 72,
                                  height: 72,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        latestRelease.releaseDate ?? '',
                                        style: TextStyle(
                                          color: mw.action,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        latestRelease.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                      if (latestRelease.trackCount != null)
                                        Text(
                                          '${latestRelease.trackCount} tracks',
                                          style: TextStyle(
                                            color: mw.textSecondary,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: mw.textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],

                  // Popular Tracks
                  if (tracks.isNotEmpty) ...[
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 10),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          'Popular tracks',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: hPad),
                      sliver: SliverList.builder(
                        itemCount: tracks.length,
                        itemBuilder: (ctx, i) {
                          final tr = tracks[i];
                          final active = tr.id == activeId;
                          return MyWaveTile(
                            highlighted: active,
                            leading: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 24,
                                  child: Text(
                                    '${i + 1}'.padLeft(2, '0'),
                                    style: TextStyle(
                                      color: active
                                          ? mw.action
                                          : mw.textSecondary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                MyWaveCoverArtwork(
                                  url: tr.album?.coverUrl,
                                  width: 44,
                                  height: 44,
                                ),
                              ],
                            ),
                            title: Text(
                              tr.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: active ? mw.action : mw.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            subtitle: Text(
                              tr.album?.title ?? artist.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: mw.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isWide && tr.durationSeconds > 0) ...[
                                  Text(
                                    formatDuration(
                                      Duration(seconds: tr.durationSeconds),
                                    ),
                                    style: TextStyle(
                                      color: mw.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                MyWaveCircleIconButton(
                                  icon: Icons.more_horiz_rounded,
                                  iconColor: mw.textSecondary,
                                  iconSize: 20,
                                  size: 40,
                                  semanticLabel: 'Track options',
                                  onTap: () => showTrackMenuModal(ctx, tr),
                                ),
                              ],
                            ),
                            onTap: () => context.read<AudioPlayerBloc>().add(
                              PlayTrackEvent(
                                track: tr,
                                initialQueue: tracks,
                                context: PlaybackContext(
                                  type: PlaybackContextType.artist,
                                  id: artist.id,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],

                  // Albums
                  if (fullAlbums.isNotEmpty)
                    _buildDiscographyShelf(
                      context,
                      title: 'Albums',
                      albums: fullAlbums,
                      hPad: hPad,
                    ),

                  // Singles & EPs
                  if (singlesAndEps.isNotEmpty)
                    _buildDiscographyShelf(
                      context,
                      title: 'Singles & EPs',
                      albums: singlesAndEps,
                      hPad: hPad,
                    ),

                  if (tracks.isEmpty && allAlbums.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(hPad, 32, hPad, 32),
                      sliver: SliverToBoxAdapter(
                        child: Center(
                          child: Text(
                            'No discography available for this artist yet.',
                            style: TextStyle(color: mw.textSecondary),
                          ),
                        ),
                      ),
                    ),

                  SliverToBoxAdapter(
                    child: SizedBox(height: isWide ? 48 : 176),
                  ),
                ],
              ),

              // Collapsing pinned top bar with smooth title reveal on scroll
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ValueListenableBuilder<double>(
                  valueListenable: _scrollOffset,
                  builder: (_, offset, _) {
                    final t = ((offset - (heroHeight * 0.48)) / 90).clamp(
                      0.0,
                      1.0,
                    );
                    return Container(
                      padding: EdgeInsets.fromLTRB(
                        hPad,
                        topPad + 10,
                        hPad,
                        10,
                      ),
                      decoration: BoxDecoration(
                        color: mw.background.withValues(alpha: t * 0.92),
                        border: t > 0.6
                            ? Border(
                                bottom: BorderSide(
                                  color: mw.glassBorder.withValues(alpha: t),
                                  width: 0.6,
                                ),
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          MyWaveCircleIconButton(
                            icon: Icons.chevron_left_rounded,
                            iconSize: 26,
                            semanticLabel: 'Back',
                            backgroundColor: Colors.black.withValues(
                              alpha: (1 - t) * 0.32,
                            ),
                            iconColor: t > 0.5 ? mw.textPrimary : Colors.white,
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Opacity(
                              opacity: t,
                              child: Text(
                                artist.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                          ),
                          if (t > 0.65 && tracks.isNotEmpty)
                            MyWaveCircleIconButton(
                              icon: Icons.play_arrow_rounded,
                              iconSize: 24,
                              size: 40,
                              semanticLabel: 'Play',
                              backgroundColor: mw.action,
                              iconColor: mw.onAction,
                              onTap: () => _playTracks(context, artist, tracks),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDiscographyShelf(
    BuildContext context, {
    required String title,
    required List<Album> albums,
    required double hPad,
  }) {
    final mw = context.mw;
    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, 26, hPad, 12),
          sliver: SliverToBoxAdapter(
            child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 196,
            child: ListView.separated(
              padding: EdgeInsets.symmetric(horizontal: hPad),
              scrollDirection: Axis.horizontal,
              itemCount: albums.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (_, idx) {
                final alb = albums[idx];
                final year = (alb.releaseDate?.length ?? 0) >= 4
                    ? alb.releaseDate!.substring(0, 4)
                    : '';
                return MyWavePressable(
                  onTap: () => context.push('/${AppRoutes.album}/${alb.id}'),
                  borderRadius: MyWaveRadius.allMd,
                  child: SizedBox(
                    width: 140,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MyWaveCoverArtwork(
                          url: alb.coverUrl,
                          width: 140,
                          height: 140,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          alb.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(
                            context,
                          ).textTheme.titleSmall?.copyWith(fontSize: 13.5),
                        ),
                        if (year.isNotEmpty)
                          Text(
                            year,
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
        ),
      ],
    );
  }
}

class _ArtistAvatar extends StatelessWidget {
  final String? url;
  final String name;
  final double size;
  final bool elevated;

  const _ArtistAvatar({
    required this.url,
    required this.name,
    required this.size,
    this.elevated = false,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.24),
          width: elevated ? 2.2 : 1.2,
        ),
        boxShadow: elevated ? MyWaveElevation.hero(mw.isDark) : null,
      ),
      child: ClipOval(
        child: (url != null && url!.isNotEmpty)
            ? MyWaveCoverArtwork(
                url: url,
                width: size,
                height: size,
                circular: true,
              )
            : Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [mw.playerLight, mw.playerDeepTone],
                  ),
                ),
                child: Center(
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: size * 0.36,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _ArtistActionRow extends StatelessWidget {
  final bool hasTracks;
  final bool isFollowing;
  final bool centered;
  final VoidCallback onPlay;
  final VoidCallback onShuffle;
  final VoidCallback onToggleFollow;
  final VoidCallback onMore;

  const _ArtistActionRow({
    required this.hasTracks,
    required this.isFollowing,
    required this.centered,
    required this.onPlay,
    required this.onShuffle,
    required this.onToggleFollow,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return Wrap(
      alignment: centered ? WrapAlignment.center : WrapAlignment.start,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        MyWaveActionButton(
          key: const Key('artist_play_button'),
          label: 'Play',
          height: 44,
          borderRadius: MyWaveRadius.allPill,
          leading: Icon(Icons.play_arrow_rounded, color: mw.onAction, size: 22),
          onPressed: hasTracks ? onPlay : null,
        ),
        MyWaveActionButton(
          key: const Key('artist_shuffle_button'),
          label: 'Shuffle',
          variant: MyWaveButtonVariant.secondary,
          height: 44,
          borderRadius: MyWaveRadius.allPill,
          leading: Icon(Icons.shuffle_rounded, color: mw.textPrimary, size: 18),
          onPressed: hasTracks ? onShuffle : null,
        ),
        MyWaveActionButton(
          key: const Key('artist_follow_button'),
          label: isFollowing ? 'Following' : 'Follow',
          variant: MyWaveButtonVariant.secondary,
          height: 44,
          borderRadius: MyWaveRadius.allPill,
          leading: Icon(
            isFollowing ? Icons.check_rounded : Icons.add_rounded,
            color: isFollowing ? mw.action : mw.textPrimary,
            size: 18,
          ),
          onPressed: onToggleFollow,
        ),
        MyWaveCircleIconButton(
          key: const Key('artist_more_button'),
          icon: Icons.more_horiz_rounded,
          semanticLabel: 'More artist actions',
          size: 44,
          backgroundColor: mw.glassSurface,
          borderColor: mw.glassBorder,
          onTap: onMore,
        ),
      ],
    );
  }
}

class _ArtistLoadingSkeleton extends StatelessWidget {
  final double hPad;
  final double topPad;

  const _ArtistLoadingSkeleton({required this.hPad, required this.topPad});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, topPad + 72, hPad, 24),
      child: Column(
        children: [
          MyWaveSkeleton(
            width: 164,
            height: 164,
            borderRadius: MyWaveRadius.allPill,
          ),
          const SizedBox(height: 20),
          const MyWaveSkeleton(width: 210, height: 28),
          const SizedBox(height: 10),
          const MyWaveSkeleton(width: 120, height: 14),
          const SizedBox(height: 28),
          for (var i = 0; i < 4; i++) ...[
            const MyWaveSkeleton(width: double.infinity, height: 54),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
