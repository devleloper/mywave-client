import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/mywave_design_tokens.dart';
import '../../../../core/theme/mywave_motion.dart';
import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/entities/track.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_components.dart';
import '../bloc/audio_player_bloc.dart';
import '../bloc/audio_player_event.dart';
import '../bloc/audio_player_state.dart';
import 'shared_player_controls.dart';

class ParsedLyricLine {
  final Duration timestamp;
  final String text;
  const ParsedLyricLine(this.timestamp, this.text);
}

List<ParsedLyricLine> parseSyncedLrc(String raw) {
  final regex = RegExp(r'\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\](.*)');
  final out = <ParsedLyricLine>[];
  for (final line in raw.split('\n')) {
    final m = regex.firstMatch(line.trim());
    if (m != null) {
      final min = int.parse(m.group(1)!);
      final sec = int.parse(m.group(2)!);
      final fracRaw = m.group(3) ?? '0';
      final ms = fracRaw.length == 2
          ? int.parse(fracRaw) * 10
          : (fracRaw.length == 1
                ? int.parse(fracRaw) * 100
                : int.parse(fracRaw));
      final text = m.group(4)!.trim();
      if (text.isNotEmpty) {
        out.add(
          ParsedLyricLine(
            Duration(minutes: min, seconds: sec, milliseconds: ms),
            text,
          ),
        );
      }
    }
  }
  out.sort((a, b) => a.timestamp.compareTo(b.timestamp));
  return out;
}

/// Temporary synced/plain lyrics overlay toggled from any of the 6 active player styles.
/// Shares the active audio session without interrupting playback or changing saved style.
class PlayerLyricsOverlayView extends StatefulWidget {
  final AudioPlayerState state;
  final VoidCallback onToggleLyrics;

  const PlayerLyricsOverlayView({
    super.key,
    required this.state,
    required this.onToggleLyrics,
  });

  @override
  State<PlayerLyricsOverlayView> createState() =>
      _PlayerLyricsOverlayViewState();
}

class _PlayerLyricsOverlayViewState extends State<PlayerLyricsOverlayView> {
  final ScrollController _scrollController = ScrollController();
  bool _manualScroll = false;
  int _lastActiveIndex = -1;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  int _findActiveIndex(List<ParsedLyricLine> lines, Duration pos) {
    var active = 0;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].timestamp <= pos) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  void _scrollToIndex(int index, bool reduceMotion) {
    if (!_scrollController.hasClients) return;
    final target = (index * 72.0 - 110.0).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    if (reduceMotion) {
      _scrollController.jumpTo(target);
      return;
    }
    _scrollController.animateTo(
      target,
      duration: MyWaveMotion.component,
      curve: MyWaveMotion.easeOutFluid,
    );
  }

  Widget _buildLyricsContent(
    BuildContext context, {
    required Track track,
    required List<ParsedLyricLine> syncedLines,
    required List<String> plainLines,
    required int activeIdx,
    required bool isDesktop,
    required bool reduceMotion,
  }) {
    final mw = context.mw;
    if (widget.state.isLoadingLyrics) {
      return Center(child: MyWaveLoader(color: mw.playerAccent));
    }
    if (syncedLines.isNotEmpty) {
      return Stack(
        children: [
          NotificationListener<UserScrollNotification>(
            onNotification: (_) {
              if (!_manualScroll) setState(() => _manualScroll = true);
              return false;
            },
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(vertical: 32),
              itemCount: syncedLines.length,
              itemBuilder: (_, idx) {
                final line = syncedLines[idx];
                final isCurrent = idx == activeIdx;
                final dist = (idx - activeIdx).abs();
                return MyWavePressable(
                  onTap: () {
                    setState(() => _manualScroll = false);
                    context.read<AudioPlayerBloc>().add(
                      SeekEvent(line.timestamp),
                    );
                  },
                  borderRadius: MyWaveRadius.allMd,
                  pressScale: 0.99,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: isDesktop ? 14 : 11,
                    ),
                    child: AnimatedDefaultTextStyle(
                      duration: MyWaveMotion.resolve(
                        context,
                        MyWaveMotion.micro,
                      ),
                      curve: MyWaveMotion.easeOutFluid,
                      style: TextStyle(
                        fontSize: isCurrent
                            ? (isDesktop ? 40 : 25)
                            : (isDesktop ? 26 : 19),
                        fontWeight: isCurrent
                            ? FontWeight.w800
                            : FontWeight.w700,
                        height: 1.22,
                        letterSpacing: isCurrent ? -0.8 : -0.3,
                        color: isCurrent
                            ? Colors.white
                            : (dist == 1
                                  ? Colors.white.withValues(alpha: 0.68)
                                  : Colors.white.withValues(alpha: 0.34)),
                      ),
                      child: Text(line.text),
                    ),
                  ),
                );
              },
            ),
          ),
          if (_manualScroll)
            Positioned(
              right: 0,
              bottom: 8,
              child: MyWaveActionButton(
                label: 'Back to current line',
                height: 40,
                borderRadius: MyWaveRadius.allPill,
                onPressed: () {
                  setState(() => _manualScroll = false);
                  if (activeIdx >= 0) _scrollToIndex(activeIdx, reduceMotion);
                },
              ),
            ),
        ],
      );
    }
    if (plainLines.isNotEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 20),
        itemCount: plainLines.length,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            plainLines[i],
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.84),
              fontSize: isDesktop ? 22 : 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isDesktop) ...[
            MyWaveCoverArtwork(
              url: track.album?.coverUrl,
              width: 140,
              height: 140,
              borderRadius: BorderRadius.circular(18),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            'No lyrics available for this track',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: isDesktop ? 20 : 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.state.currentTrack!;
    final mw = context.mw;
    final reduce = MyWaveMotion.isReduced(context);
    final isDesktop =
        MediaQuery.sizeOf(context).width >= MyWaveBreakpoints.desktopStage;
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);
    final lyrics = widget.state.currentLyrics;
    final syncedLines = (lyrics?.synced != null && lyrics!.synced!.isNotEmpty)
        ? parseSyncedLrc(lyrics.synced!)
        : const <ParsedLyricLine>[];
    final plainLines = (lyrics?.plain != null && lyrics!.plain!.isNotEmpty)
        ? lyrics.plain!.split('\n').where((l) => l.trim().isNotEmpty).toList()
        : const <String>[];

    final activeIdx = syncedLines.isNotEmpty
        ? _findActiveIndex(syncedLines, widget.state.position)
        : -1;

    if (activeIdx >= 0 && activeIdx != _lastActiveIndex && !_manualScroll) {
      _lastActiveIndex = activeIdx;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_manualScroll) _scrollToIndex(activeIdx, reduce);
      });
    }

    if (isDesktop) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(72, 108, 72, 36),
        child: Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 360,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MyWaveCoverArtwork(
                          url: track.album?.coverUrl,
                          width: 340,
                          height: 340,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    track.artist?.name ?? 'Unknown Artist',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.72,
                                      ),
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PlayerFavoriteHeart(
                              trackId: track.id,
                              isFavorite: isFav,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 72),
                  Expanded(
                    child: _buildLyricsContent(
                      context,
                      track: track,
                      syncedLines: syncedLines,
                      plainLines: plainLines,
                      activeIdx: activeIdx,
                      isDesktop: true,
                      reduceMotion: reduce,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            PlayerScrubber(
              position: widget.state.position,
              duration: widget.state.duration,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      EqualizerBarsIcon(color: mw.playerAccent, size: 13),
                      const SizedBox(width: 8),
                      Text(
                        syncedLines.isNotEmpty ? 'Synced lyrics' : 'Lyrics',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 360,
                  child: PlayerTransportRow(
                    state: widget.state,
                    lyricsHighlighted: true,
                    onToggleLyrics: widget.onToggleLyrics,
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: PlayerVolumeControl(
                      volume: widget.state.volume,
                      sliderWidth: 150,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 68, 22, 20),
      child: Column(
        children: [
          Row(
            children: [
              MyWaveCoverArtwork(
                url: track.album?.coverUrl,
                width: 52,
                height: 52,
                borderRadius: BorderRadius.circular(10),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      track.artist?.name ?? 'Unknown Artist',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              PlayerFavoriteHeart(trackId: track.id, isFavorite: isFav),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _buildLyricsContent(
              context,
              track: track,
              syncedLines: syncedLines,
              plainLines: plainLines,
              activeIdx: activeIdx,
              isDesktop: false,
              reduceMotion: reduce,
            ),
          ),
          const SizedBox(height: 12),
          PlayerScrubber(
            position: widget.state.position,
            duration: widget.state.duration,
          ),
          const SizedBox(height: 14),
          PlayerTransportRow(
            state: widget.state,
            lyricsHighlighted: true,
            onToggleLyrics: widget.onToggleLyrics,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              EqualizerBarsIcon(color: mw.playerAccent, size: 12),
              const SizedBox(width: 8),
              Text(
                syncedLines.isNotEmpty ? 'Synced lyrics' : 'Lyrics',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
