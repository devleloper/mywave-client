import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/entities/playback_context.dart';
import '../../../widgets/ambient_scaffold.dart';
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
      child: const _ArtistView(),
    );
  }
}

class _ArtistView extends StatelessWidget {
  const _ArtistView();

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 768;
    final hPad = width >= 1160 ? 44.0 : 20.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<ArtistBloc, ArtistState>(
          builder: (context, state) {
            if (state is ArtistLoading) {
              return Center(child: CircularProgressIndicator(color: mw.action));
            }
            if (state is ArtistError) {
              return Center(
                child: Text(state.message, style: TextStyle(color: mw.danger)),
              );
            }
            if (state is ArtistLoaded) {
              final artist = state.artist;
              final tracks = state.topTracks;
              final albums = state.albums;
              final activeId =
                  context.watch<AudioPlayerBloc>().state.currentTrack?.id;

              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 12),
                    sliver: SliverToBoxAdapter(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: Icon(
                            Icons.chevron_left_rounded,
                            color: mw.textPrimary,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(hPad, 6, hPad, 24),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        children: [
                          MyWaveCoverArtwork(
                            url: artist.pictureUrl,
                            width: 156,
                            height: 156,
                            circular: true,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            artist.name,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.displaySmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          if (artist.fans != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              '${artist.fans} listeners',
                              style: TextStyle(
                                color: mw.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: tracks.isEmpty
                                ? null
                                : () {
                                    context.read<AudioPlayerBloc>().add(
                                      PlayTrackEvent(
                                        track: tracks.first,
                                        initialQueue: tracks,
                                        context: PlaybackContext(
                                          type: PlaybackContextType.artist,
                                          id: artist.id,
                                        ),
                                      ),
                                    );
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: mw.action,
                              foregroundColor: mw.onAction,
                              minimumSize: const Size(148, 48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text(
                              'Play top tracks',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (tracks.isNotEmpty) ...[
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 8),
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
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            tileColor: active
                                ? mw.highlight.withValues(alpha: 0.45)
                                : Colors.transparent,
                            leading: MyWaveCoverArtwork(
                              url: tr.album?.coverUrl,
                              width: 44,
                              height: 44,
                            ),
                            title: Text(
                              tr.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: active ? mw.action : mw.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              tr.album?.title ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: mw.textSecondary),
                            ),
                            trailing: IconButton(
                              tooltip: 'Track options',
                              onPressed: () => showTrackMenuModal(ctx, tr),
                              icon: Icon(
                                Icons.more_horiz_rounded,
                                color: mw.textSecondary,
                              ),
                            ),
                            onTap: () {
                              context.read<AudioPlayerBloc>().add(
                                PlayTrackEvent(
                                  track: tr,
                                  initialQueue: tracks,
                                  context: PlaybackContext(
                                    type: PlaybackContextType.artist,
                                    id: artist.id,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                  if (albums.isNotEmpty) ...[
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 12),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          'Albums',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: hPad),
                      sliver: SliverToBoxAdapter(
                        child: SizedBox(
                          height: 174,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: albums.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 14),
                            itemBuilder: (_, idx) {
                              final alb = albums[idx];
                              return InkWell(
                                onTap: () => context.push(
                                  '/${AppRoutes.album}/${alb.id}',
                                ),
                                borderRadius: BorderRadius.circular(14),
                                child: SizedBox(
                                  width: 128,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      MyWaveCoverArtwork(
                                        url: alb.coverUrl,
                                        width: 128,
                                        height: 128,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        alb.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                  SliverToBoxAdapter(
                    child: SizedBox(height: isWide ? 40 : 176),
                  ),
                ],
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }
}
