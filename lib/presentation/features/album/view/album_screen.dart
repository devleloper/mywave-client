import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/mywave_design_tokens.dart';
import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/entities/playback_context.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_components.dart';
import '../../../widgets/mywave_modals.dart';
import '../../player/bloc/audio_player_bloc.dart';
import '../../player/bloc/audio_player_event.dart';
import '../bloc/album_bloc.dart';
import '../bloc/album_event.dart';
import '../bloc/album_state.dart';

class AlbumScreen extends StatelessWidget {
  final String albumId;

  const AlbumScreen({super.key, required this.albumId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<AlbumBloc>()..add(LoadAlbumEvent(albumId)),
      child: _AlbumView(albumId: albumId),
    );
  }
}

class _AlbumView extends StatelessWidget {
  final String albumId;
  const _AlbumView({required this.albumId});

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 768;
    final hPad = MyWaveBreakpoints.horizontalPadding(width);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<AlbumBloc, AlbumState>(
          builder: (context, state) {
            if (state is AlbumLoading) {
              return const Center(child: MyWaveLoader());
            }
            if (state is AlbumError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(state.message, style: TextStyle(color: mw.danger)),
                    const SizedBox(height: 14),
                    MyWaveActionButton(
                      label: 'Retry',
                      variant: MyWaveButtonVariant.secondary,
                      onPressed: () => context.read<AlbumBloc>().add(
                        LoadAlbumEvent(albumId),
                      ),
                    ),
                  ],
                ),
              );
            }
            if (state is AlbumLoaded) {
              final album = state.album;
              final tracks = album.tracks ?? const [];
              final activeId = context
                  .watch<AudioPlayerBloc>()
                  .state
                  .currentTrack
                  ?.id;
              final isSaved = context.watch<AppSettingsCubit>().isSavedAlbum(
                album.id,
              );

              final headerMeta = Column(
                crossAxisAlignment: isWide
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                children: [
                  Text(
                    album.title,
                    textAlign: isWide ? TextAlign.left : TextAlign.center,
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (album.artist != null)
                    MyWavePressable(
                      onTap: () => context.push(
                        '/${AppRoutes.artist}/${album.artist!.id}',
                      ),
                      borderRadius: MyWaveRadius.allSm,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Text(
                        album.artist!.name,
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(color: mw.action),
                      ),
                    ),
                  if (album.releaseDate != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${album.releaseDate} · ${tracks.length} tracks',
                      style: TextStyle(color: mw.textSecondary, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: isWide
                        ? WrapAlignment.start
                        : WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      MyWaveActionButton(
                        label: 'Play album',
                        height: 46,
                        borderRadius: MyWaveRadius.allPill,
                        leading: Icon(
                          Icons.play_arrow_rounded,
                          color: mw.onAction,
                          size: 22,
                        ),
                        onPressed: tracks.isEmpty
                            ? null
                            : () {
                                context.read<AudioPlayerBloc>().add(
                                  PlayTrackEvent(
                                    track: tracks.first,
                                    initialQueue: tracks,
                                    context: PlaybackContext(
                                      type: PlaybackContextType.album,
                                      id: album.id,
                                    ),
                                  ),
                                );
                              },
                      ),
                      MyWaveActionButton(
                        label: isSaved ? 'Saved' : 'Save',
                        variant: MyWaveButtonVariant.secondary,
                        height: 46,
                        borderRadius: MyWaveRadius.allPill,
                        leading: Icon(
                          isSaved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          color: isSaved ? mw.action : mw.textPrimary,
                          size: 19,
                        ),
                        onPressed: () => context
                            .read<AppSettingsCubit>()
                            .toggleSavedAlbum(album.id),
                      ),
                    ],
                  ),
                ],
              );

              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 12),
                    sliver: SliverToBoxAdapter(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: MyWaveCircleIconButton(
                          icon: Icons.chevron_left_rounded,
                          iconSize: 28,
                          semanticLabel: 'Back',
                          backgroundColor: mw.glassSurface,
                          borderColor: mw.glassBorder,
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 24),
                    sliver: SliverToBoxAdapter(
                      child: isWide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                MyWaveCoverArtwork(
                                  url: album.coverUrl,
                                  width: 220,
                                  height: 220,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                const SizedBox(width: 28),
                                Expanded(child: headerMeta),
                              ],
                            )
                          : Column(
                              children: [
                                MyWaveCoverArtwork(
                                  url: album.coverUrl,
                                  width: (width * 0.56).clamp(180, 240),
                                  height: (width * 0.56).clamp(180, 240),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                const SizedBox(height: 18),
                                headerMeta,
                              ],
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
                          leading: SizedBox(
                            width: 28,
                            child: Center(
                              child: Text(
                                '${i + 1}'.padLeft(2, '0'),
                                style: TextStyle(
                                  color: active ? mw.action : mw.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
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
                            tr.artist?.name ?? album.artist?.name ?? '',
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
                              Text(
                                formatDuration(
                                  Duration(seconds: tr.durationSeconds),
                                ),
                                style: TextStyle(
                                  color: mw.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(width: 4),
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
                          onTap: () {
                            context.read<AudioPlayerBloc>().add(
                              PlayTrackEvent(
                                track: tr,
                                initialQueue: tracks,
                                context: PlaybackContext(
                                  type: PlaybackContextType.album,
                                  id: album.id,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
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
