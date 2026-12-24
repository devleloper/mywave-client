import 'dart:io' show Platform;
import 'dart:ui';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/repositories/audio_player_repository.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_modals.dart';
import '../../player/bloc/audio_player_bloc.dart';
import '../../player/bloc/audio_player_event.dart';
import '../../player/bloc/audio_player_state.dart';
import '../../player/view/audio_player_screen.dart';
import '../../profile/view/player_style_screen.dart';

/// Unified responsive shell for Mobile (<=699), Compact Rail (700..1159),
/// and Full Desktop Sidebar (>=1160) per Figma FINAL / Claude.
class MainLayout extends StatefulWidget {
  final StatefulNavigationShell navigationShell;

  const MainLayout({super.key, required this.navigationShell});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  String? _lastSyncedTrackId;

  void _syncCoverPalette(AudioPlayerState playerState) {
    final track = playerState.currentTrack;
    if (track?.id == _lastSyncedTrackId) return;
    _lastSyncedTrackId = track?.id;
    final next = playerState.nextTrack;
    context.read<AppSettingsCubit>().updateActiveTrackArtwork(
      trackId: track?.id,
      coverUrl: track?.album?.coverUrl,
      nextCoverUrl: next?.album?.coverUrl,
      nextCoverKey: next?.album?.coverUrl ?? next?.id,
    );
  }

  Future<void> _openFullPlayer(BuildContext context) async {
    final reduce = MediaQuery.disableAnimationsOf(context);
    await Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder(
        opaque: false,
        transitionDuration: reduce
            ? const Duration(milliseconds: 110)
            : const Duration(milliseconds: 360),
        reverseTransitionDuration: reduce
            ? const Duration(milliseconds: 110)
            : const Duration(milliseconds: 280),
        pageBuilder: (ctx, animation, secondaryAnimation) =>
            AudioPlayerScreen(routeAnimation: animation),
        transitionsBuilder: (ctx, animation, secondaryAnimation, child) {
          if (reduce) return FadeTransition(opacity: animation, child: child);
          final curved = CurvedAnimation(
            parent: animation,
            curve: const Cubic(0.2, 0, 0, 1),
            reverseCurve: const Cubic(0.4, 0, 1, 1),
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.08),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _openPlayerStylePicker(BuildContext context) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => PlayerStyleScreen(
          onStyleApplied: () => _openFullPlayer(context),
        ),
      ),
    );
  }

  void _onSelectTab(int index) {
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AudioPlayerBloc, AudioPlayerState>(
      listenWhen: (prev, curr) => prev.currentTrack?.id != curr.currentTrack?.id,
      listener: (_, state) => _syncCoverPalette(state),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final isMobile = width <= 699;
          final isCompactRail = width >= 700 && width <= 1159;

          return Scaffold(
            backgroundColor: context.mw.background,
            body: MyWaveAmbientBackground(
              child: isMobile
                  ? _buildMobileShell(context)
                  : _buildDesktopShell(context, compactRail: isCompactRail),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMobileShell(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Stack(
      children: [
        Positioned.fill(child: widget.navigationShell),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
                buildWhen: (prev, curr) =>
                    prev.currentTrack?.id != curr.currentTrack?.id ||
                    prev.isPlaying != curr.isPlaying ||
                    prev.queue.length != curr.queue.length,
                builder: (context, state) {
                  final track = state.currentTrack;
                  if (track == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(19, 0, 19, 10),
                    child: MobileMiniPlayerBar(
                      state: state,
                      onOpenPlayer: () => _openFullPlayer(context),
                    ),
                  );
                },
              ),
              MobileBottomDock(
                currentIndex: widget.navigationShell.currentIndex,
                bottomPadding: bottomInset,
                onSelect: _onSelectTab,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopShell(BuildContext context, {required bool compactRail}) {
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              DesktopSidebarNav(
                compact: compactRail,
                currentIndex: widget.navigationShell.currentIndex,
                onSelect: _onSelectTab,
                onOpenPlayerStyle: () => _openPlayerStylePicker(context),
              ),
              Expanded(child: widget.navigationShell),
            ],
          ),
        ),
        BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
          builder: (context, state) {
            if (state.currentTrack == null) return const SizedBox.shrink();
            return DesktopBottomPlayerBar(
              state: state,
              onOpenPlayer: () => _openFullPlayer(context),
            );
          },
        ),
      ],
    );
  }
}

/// Mobile floating bottom dock matching Figma FINAL / Claude.
class MobileBottomDock extends StatelessWidget {
  final int currentIndex;
  final double bottomPadding;
  final ValueChanged<int> onSelect;

  const MobileBottomDock({
    super.key,
    required this.currentIndex,
    required this.bottomPadding,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final reduceTransparency = MediaQuery.highContrastOf(context);
    final dockBg = reduceTransparency
        ? (mw.isDark
            ? MyWaveBaseColors.darkSurface
            : MyWaveBaseColors.lightSurface)
        : (mw.isDark
            ? mw.background.withValues(alpha: 0.88)
            : mw.surface.withValues(alpha: 0.94));

    const items = [
      (Icons.home_outlined, Icons.home_rounded, 'Home'),
      (Icons.search_rounded, Icons.search_rounded, 'Search'),
      (Icons.library_music_outlined, Icons.library_music_rounded, 'Collection'),
      (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: dockBg,
        border: Border(top: BorderSide(color: mw.glassBorder, width: 0.6)),
      ),
      padding: EdgeInsets.fromLTRB(12, 8, 12, bottomPadding > 0 ? bottomPadding : 10),
      child: Row(
        children: List.generate(items.length, (idx) {
          final selected = idx == currentIndex;
          final item = items[idx];
          return Expanded(
            child: Semantics(
              selected: selected,
              button: true,
              label: item.$3,
              child: InkWell(
                onTap: () => onSelect(idx),
                borderRadius: BorderRadius.circular(18),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: const Cubic(0.2, 0, 0, 1),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: selected
                        ? (mw.isDark
                            ? Colors.white.withValues(alpha: 0.11)
                            : mw.highlight.withValues(alpha: 0.85))
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        selected ? item.$2 : item.$1,
                        size: 22,
                        color: selected ? mw.textPrimary : mw.textSecondary,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.$3,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? mw.textPrimary : mw.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: selected ? 20 : 0,
                        height: 2.5,
                        decoration: BoxDecoration(
                          color: mw.action,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Compact mobile mini-player (height 63, cover gradient preserved even with Match cover off).
class MobileMiniPlayerBar extends StatelessWidget {
  final AudioPlayerState state;
  final VoidCallback onOpenPlayer;

  const MobileMiniPlayerBar({
    super.key,
    required this.state,
    required this.onOpenPlayer,
  });

  @override
  Widget build(BuildContext context) {
    final track = state.currentTrack!;
    final mw = context.mw;
    final progress = state.duration.inMilliseconds > 0
        ? (state.position.inMilliseconds / state.duration.inMilliseconds)
            .clamp(0.0, 1.0)
        : 0.0;

    return Semantics(
      label: 'Now playing ${track.title} by ${track.artist?.name ?? ''}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: MediaQuery.highContrastOf(context)
              ? ImageFilter.blur(sigmaX: 0, sigmaY: 0)
              : ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            height: 63,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color.lerp(mw.playerDeepTone, mw.playerLight, 0.32)!
                      .withValues(alpha: 0.92),
                  mw.playerDeepTone.withValues(alpha: 0.88),
                  Color.lerp(mw.playerDeepTone, mw.playerLight, 0.22)!
                      .withValues(alpha: 0.92),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.16),
                width: 0.8,
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: onOpenPlayer,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 10, right: 6),
                            child: Row(
                              children: [
                                MyWaveCoverArtwork(
                                  url: track.album?.coverUrl,
                                  width: 44,
                                  height: 44,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        track.artist?.name ?? 'Unknown Artist',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.72,
                                          ),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      _TransportMiniBtn(
                        icon: Icons.skip_previous_rounded,
                        label: 'Previous track',
                        onTap: () => context
                            .read<AudioPlayerBloc>()
                            .add(SkipToPreviousEvent()),
                      ),
                      _TransportMiniBtn(
                        icon: state.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        label: state.isPlaying ? 'Pause' : 'Play',
                        size: 28,
                        onTap: () => context.read<AudioPlayerBloc>().add(
                          state.isPlaying ? PauseEvent() : ResumeEvent(),
                        ),
                      ),
                      _TransportMiniBtn(
                        icon: Icons.skip_next_rounded,
                        label: 'Next track',
                        onTap: () => context
                            .read<AudioPlayerBloc>()
                            .add(SkipToNextEvent()),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ),
                ),
                // Bottom progress indicator hairline
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 2.5,
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: progress,
                    child: ColoredBox(color: mw.playerAccent),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TransportMiniBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double size;

  const _TransportMiniBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, color: Colors.white, size: size),
        ),
      ),
    );
  }
}

/// Desktop full sidebar (226px) or compact rail (88px) matching Figma FINAL / Claude.
class DesktopSidebarNav extends StatelessWidget {
  final bool compact;
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onOpenPlayerStyle;

  const DesktopSidebarNav({
    super.key,
    required this.compact,
    required this.currentIndex,
    required this.onSelect,
    required this.onOpenPlayerStyle,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final sidebarWidth = compact ? 88.0 : 226.0;

    const items = [
      (Icons.home_outlined, Icons.home_rounded, 'Home'),
      (Icons.search_rounded, Icons.search_rounded, 'Search'),
      (Icons.library_music_outlined, Icons.library_music_rounded, 'Collection'),
      (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
    ];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: sidebarWidth,
      decoration: BoxDecoration(
        color: mw.isDark
            ? mw.background.withValues(alpha: 0.72)
            : mw.surface.withValues(alpha: 0.85),
        border: Border(right: BorderSide(color: mw.glassBorder)),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final isCompactNow = compact || box.maxWidth < 150;
          final topLogoPadding = (!kIsWeb && Platform.isMacOS) ? 44.0 : 28.0;
          return SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    isCompactNow ? 22 : 22,
                    topLogoPadding,
                    isCompactNow ? 22 : 20,
                    32,
                  ),
                  child: Row(
                    mainAxisAlignment: isCompactNow
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          'assets/brand/app_icon_lagoon.png',
                          width: 38,
                          height: 38,
                          errorBuilder: (_, _, _) => Icon(
                            Icons.waves_rounded,
                            color: mw.action,
                            size: 32,
                          ),
                        ),
                      ),
                      if (!isCompactNow) ...[
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            'MyWave',
                            maxLines: 1,
                            overflow: TextOverflow.fade,
                            softWrap: false,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                for (var i = 0; i < items.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 3,
                    ),
                    child: Tooltip(
                      message: isCompactNow ? items[i].$3 : '',
                      child: InkWell(
                        onTap: () => onSelect(i),
                        borderRadius: BorderRadius.circular(14),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 48,
                          padding: EdgeInsets.symmetric(
                            horizontal: isCompactNow ? 0 : 14,
                          ),
                          decoration: BoxDecoration(
                            color: i == currentIndex
                                ? (mw.isDark
                                    ? Colors.white.withValues(alpha: 0.12)
                                    : mw.highlight)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            border: i == currentIndex
                                ? Border.all(color: mw.glassBorder)
                                : null,
                          ),
                          child: Row(
                            mainAxisAlignment: isCompactNow
                                ? MainAxisAlignment.center
                                : MainAxisAlignment.start,
                            children: [
                              Icon(
                                i == currentIndex ? items[i].$2 : items[i].$1,
                                color: i == currentIndex
                                    ? mw.textPrimary
                                    : mw.textSecondary,
                                size: 21,
                              ),
                              if (!isCompactNow) ...[
                                const SizedBox(width: 12),
                                Flexible(
                                  child: Text(
                                    items[i].$3,
                                    maxLines: 1,
                                    overflow: TextOverflow.fade,
                                    softWrap: false,
                                    style: TextStyle(
                                      color: i == currentIndex
                                          ? mw.textPrimary
                                          : mw.textSecondary,
                                      fontWeight: i == currentIndex
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 22),
                  child: Tooltip(
                    message: 'Player style',
                    child: InkWell(
                      onTap: onOpenPlayerStyle,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        height: 44,
                        padding: EdgeInsets.symmetric(
                          horizontal: isCompactNow ? 0 : 14,
                        ),
                        child: Row(
                          mainAxisAlignment: isCompactNow
                              ? MainAxisAlignment.center
                              : MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  EqualizerBarsIcon(
                                    color: mw.textSecondary,
                                    size: 15,
                                  ),
                                  if (!isCompactNow) ...[
                                    const SizedBox(width: 12),
                                    Flexible(
                                      child: Text(
                                        'Player style',
                                        maxLines: 1,
                                        overflow: TextOverflow.fade,
                                        softWrap: false,
                                        style: TextStyle(
                                          color: mw.textSecondary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (!isCompactNow)
                              Icon(
                                Icons.chevron_right_rounded,
                                color: mw.textSecondary,
                                size: 18,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Desktop 106px bottom player bar: left track+heart, centered transport+scrubber, right quality+volume+expand.
class DesktopBottomPlayerBar extends StatelessWidget {
  final AudioPlayerState state;
  final VoidCallback onOpenPlayer;

  const DesktopBottomPlayerBar({
    super.key,
    required this.state,
    required this.onOpenPlayer,
  });

  @override
  Widget build(BuildContext context) {
    final track = state.currentTrack!;
    final mw = context.mw;
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);
    final totalMs = state.duration.inMilliseconds.clamp(1, 36000000);
    final posMs = state.position.inMilliseconds.clamp(0, totalMs);

    return LayoutBuilder(
      builder: (context, constraints) {
        final barW = constraints.maxWidth;
        final showQualityPill = barW >= 1060;
        final showVolume = barW >= 860;
        final leftWidth = barW >= 1100 ? 270.0 : (barW >= 860 ? 210.0 : 180.0);
        final rightWidth = showQualityPill ? 290.0 : (showVolume ? 170.0 : 60.0);

        return Container(
          height: 106,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Color.lerp(mw.playerDeepTone, mw.playerLight, 0.35)!,
                mw.playerDeepTone,
                Color.lerp(mw.playerDeepTone, mw.playerLight, 0.30)!,
              ],
            ),
            border: Border(
              top: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
            ),
          ),
          padding: EdgeInsets.symmetric(horizontal: barW >= 900 ? 24 : 14),
          child: Row(
            children: [
              // Left: Track info + favorite
              SizedBox(
                width: leftWidth,
                child: Row(
                  children: [
                    InkWell(
                      onTap: onOpenPlayer,
                      borderRadius: BorderRadius.circular(10),
                      child: MyWaveCoverArtwork(
                        url: track.album?.coverUrl,
                        width: 54,
                        height: 54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: onOpenPlayer,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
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
                    ),
                    if (barW >= 820)
                      IconButton(
                        tooltip: isFav ? 'Remove favorite' : 'Add favorite',
                        onPressed: () => context
                            .read<AppSettingsCubit>()
                            .toggleFavorite(track.id),
                        icon: Icon(
                          isFav
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: isFav ? mw.playerAccent : Colors.white,
                          size: 21,
                        ),
                      ),
                  ],
                ),
              ),

              // Center: Transport controls + scrubber
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Repeat',
                            onPressed: () => context
                                .read<AudioPlayerBloc>()
                                .add(ToggleRepeatEvent()),
                            icon: Icon(
                              state.repeatMode == RepeatMode.one
                                  ? Icons.repeat_one_rounded
                                  : Icons.repeat_rounded,
                              color: state.isRepeatEnabled
                                  ? mw.playerAccent
                                  : Colors.white70,
                              size: 20,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Previous',
                            onPressed: () => context
                                .read<AudioPlayerBloc>()
                                .add(SkipToPreviousEvent()),
                            icon: const Icon(
                              Icons.skip_previous_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () => context.read<AudioPlayerBloc>().add(
                              state.isPlaying ? PauseEvent() : ResumeEvent(),
                            ),
                            customBorder: const CircleBorder(),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: mw.playerAccent,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                state.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: mw.playerOnAccent,
                                size: 26,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            tooltip: 'Next',
                            onPressed: () => context
                                .read<AudioPlayerBloc>()
                                .add(SkipToNextEvent()),
                            icon: const Icon(
                              Icons.skip_next_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Open lyrics',
                            onPressed: onOpenPlayer,
                            icon: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              color: Colors.white70,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Row(
                        children: [
                          Text(
                            formatDuration(state.position),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 11,
                            ),
                          ),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 5,
                                ),
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 12,
                                ),
                                activeTrackColor: mw.playerAccent,
                                inactiveTrackColor: Colors.white24,
                                thumbColor: Colors.white,
                              ),
                              child: Slider(
                                value: posMs.toDouble(),
                                min: 0,
                                max: totalMs.toDouble(),
                                onChanged: (v) =>
                                    context.read<AudioPlayerBloc>().add(
                                      SeekEvent(
                                        Duration(milliseconds: v.round()),
                                      ),
                                    ),
                              ),
                            ),
                          ),
                          Text(
                            formatDuration(state.duration),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Right: Quality pill + volume + expand
              SizedBox(
                width: rightWidth,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (showQualityPill) ...[
                      Flexible(
                        child: InkWell(
                          onTap: () => showAudioQualityModal(context),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                EqualizerBarsIcon(
                                  color: mw.playerAccent,
                                  size: 12,
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    state.actualFormat.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (showVolume) ...[
                      const Icon(
                        Icons.volume_up_rounded,
                        color: Colors.white70,
                        size: 18,
                      ),
                      SizedBox(
                        width: 74,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 4,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 10,
                            ),
                            activeTrackColor: mw.playerAccent,
                            inactiveTrackColor: Colors.white24,
                            thumbColor: Colors.white,
                          ),
                          child: Slider(
                            value: state.volume,
                            min: 0,
                            max: 1,
                            onChanged: (v) => context
                                .read<AudioPlayerBloc>()
                                .add(SetVolumeEvent(v)),
                          ),
                        ),
                      ),
                    ],
                    IconButton(
                      tooltip: 'Open full-screen player',
                      onPressed: onOpenPlayer,
                      icon: const Icon(
                        Icons.open_in_full_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
