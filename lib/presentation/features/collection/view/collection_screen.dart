import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/mywave_design_tokens.dart';
import '../../../../core/theme/mywave_motion.dart';
import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/entities/album.dart';
import '../../../../domain/entities/artist.dart';
import '../../../../domain/entities/playback_context.dart';
import '../../../../domain/entities/track.dart';
import '../../../../domain/repositories/download_repository.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_components.dart';
import '../../../widgets/mywave_modals.dart';
import '../../player/bloc/audio_player_bloc.dart';
import '../../player/bloc/audio_player_event.dart';
import '../bloc/collection_bloc.dart';
import '../bloc/collection_event.dart';
import '../bloc/collection_state.dart';

enum _CollectionFilter { allTracks, downloaded }

class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  _CollectionFilter _filter = _CollectionFilter.allTracks;
  final Set<String> _removingIds = {};

  Future<void> _removeDownload(BuildContext context, String trackId) async {
    setState(() => _removingIds.add(trackId));
    await Future.delayed(const Duration(milliseconds: 160));
    if (getIt.isRegistered<DownloadRepository>()) {
      await getIt<DownloadRepository>().removeDownloadedTrack(trackId);
    }
    if (context.mounted) {
      context.read<CollectionBloc>().add(LoadCollectionEvent());
    }
    if (mounted) {
      setState(() => _removingIds.remove(trackId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 700;
    final hPad = width >= 1160 ? 44.0 : (width <= 370 ? 16.0 : 20.0);

    return BlocProvider(
      create: (_) => getIt<CollectionBloc>()..add(LoadCollectionEvent()),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  hPad,
                  isDesktop ? 28 : 14,
                  hPad,
                  14,
                ),
                child: Text(
                  'Collection',
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontSize: isDesktop ? 40 : 32,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              // Filter tabs with animated underline (180ms)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                child: Row(
                  children: [
                    _FilterTab(
                      label: 'All tracks',
                      selected: _filter == _CollectionFilter.allTracks,
                      onTap: () =>
                          setState(() => _filter = _CollectionFilter.allTracks),
                    ),
                    const SizedBox(width: 24),
                    _FilterTab(
                      label: 'Downloaded',
                      selected: _filter == _CollectionFilter.downloaded,
                      onTap: () => setState(
                        () => _filter = _CollectionFilter.downloaded,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: BlocBuilder<CollectionBloc, CollectionState>(
                  builder: (context, state) {
                    if (state is CollectionLoading) {
                      return const Center(child: MyWaveLoader());
                    }
                    if (state is CollectionError) {
                      return Center(
                        child: Text(
                          state.message,
                          style: TextStyle(color: mw.danger),
                        ),
                      );
                    }
                    if (state is CollectionLoaded) {
                      final domainTracks = state.savedTracks
                          .map(
                            (local) => Track(
                              id: local.providerId,
                              title: local.title,
                              durationSeconds: local.durationSeconds,
                              isExplicit: local.isExplicit,
                              localPath: local.localFilePath,
                              isDownloaded: true,
                              artist: local.artistId != null
                                  ? Artist(
                                      id: local.artistId!,
                                      name: local.artistName ?? 'Unknown Artist',
                                    )
                                  : null,
                              album: local.albumId != null
                                  ? Album(
                                      id: local.albumId!,
                                      title: local.albumTitle ?? 'Unknown Album',
                                      coverUrl: local.coverUrl,
                                    )
                                  : null,
                            ),
                          )
                          .toList();

                      final visible = _filter == _CollectionFilter.downloaded
                          ? domainTracks.where((t) => t.isDownloaded).toList()
                          : domainTracks;

                      if (visible.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _filter == _CollectionFilter.downloaded
                                      ? Icons.download_done_rounded
                                      : Icons.library_music_outlined,
                                  size: 46,
                                  color: mw.textSecondary.withValues(alpha: 0.5),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _filter == _CollectionFilter.downloaded
                                      ? 'No downloaded tracks yet.\nDownload tracks to listen offline.'
                                      : 'Your collection is empty.\nSave or download tracks from Charts or Search.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyLarge
                                      ?.copyWith(color: mw.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final activeId = context
                          .watch<AudioPlayerBloc>()
                          .state
                          .currentTrack
                          ?.id;

                      return ListView.builder(
                        padding: EdgeInsets.fromLTRB(
                          hPad,
                          4,
                          hPad,
                          isDesktop ? 40 : 176,
                        ),
                        itemCount: visible.length,
                        itemBuilder: (ctx, idx) {
                          final tr = visible[idx];
                          final removing = _removingIds.contains(tr.id);
                          return AnimatedOpacity(
                            duration: const Duration(milliseconds: 140),
                            opacity: removing ? 0.0 : 1.0,
                            child: AnimatedSize(
                              duration: const Duration(milliseconds: 180),
                              child: removing
                                  ? const SizedBox.shrink()
                                  : Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: MyWaveGlassCard(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        child: MyWavePressable(
                                          borderRadius: MyWaveRadius.allMd,
                                          pressScale: 0.99,
                                          enableHoverFill: false,
                                          onTap: () {
                                            context.read<AudioPlayerBloc>().add(
                                              PlayTrackEvent(
                                                track: tr,
                                                initialQueue: visible,
                                                context: const PlaybackContext(
                                                  type: PlaybackContextType
                                                      .collection,
                                                  id: 'local_saved',
                                                ),
                                              ),
                                            );
                                          },
                                          child: Row(
                                            children: [
                                              MyWaveCoverArtwork(
                                                url: tr.album?.coverUrl,
                                                width: 48,
                                                height: 48,
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      tr.title,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: tr.id == activeId
                                                            ? mw.action
                                                            : mw.textPrimary,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 15,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      tr.artist?.name ??
                                                          'Unknown Artist',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: mw.textSecondary,
                                                        fontSize: 13,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (tr.isDownloaded)
                                                Icon(
                                                  Icons.download_done_rounded,
                                                  color: mw.action,
                                                  size: 20,
                                                ),
                                              MyWaveCircleIconButton(
                                                icon: Icons
                                                    .delete_outline_rounded,
                                                iconColor: mw.textSecondary,
                                                iconSize: 20,
                                                size: 40,
                                                semanticLabel:
                                                    'Remove download',
                                                onTap: () =>
                                                    _removeDownload(ctx, tr.id),
                                              ),
                                              MyWaveCircleIconButton(
                                                icon: Icons.more_horiz_rounded,
                                                iconColor: mw.textSecondary,
                                                iconSize: 20,
                                                size: 40,
                                                semanticLabel: 'More options',
                                                onTap: () =>
                                                    showTrackMenuModal(ctx, tr),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          );
                        },
                      );
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return MyWavePressable(
      onTap: onTap,
      borderRadius: MyWaveRadius.allSm,
      semanticSelected: selected,
      semanticLabel: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected ? mw.textPrimary : mw.textSecondary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 6),
            AnimatedContainer(
              duration: MyWaveMotion.resolve(context, MyWaveMotion.micro),
              curve: MyWaveMotion.easeOutFluid,
              width: selected ? 44 : 0,
              height: 2.5,
              decoration: BoxDecoration(
                color: mw.action,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
