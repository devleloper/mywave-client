import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/injection.dart';
import '../../core/router/routes.dart';
import '../../core/services/player_navigation_coordinator.dart';
import '../../core/theme/mywave_design_tokens.dart';
import '../../core/theme/mywave_motion.dart';
import '../../core/theme/mywave_tokens.dart';
import '../../data/datasources/remote/auth_api_client.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/playback_context.dart';
import '../../domain/entities/track.dart';
import '../../domain/repositories/download_repository.dart';
import '../core/bloc/app_settings_cubit.dart';
import '../features/player/bloc/audio_player_bloc.dart';
import '../features/player/bloc/audio_player_event.dart';
import '../features/player/bloc/audio_player_state.dart';
import 'ambient_scaffold.dart';
import 'mywave_components.dart';

bool _isDesktopModal(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 700;

/// Custom non-Material adaptive modal: fluid spring sheet on mobile, frosted dialog on desktop.
Future<T?> showMyWaveAdaptiveModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double desktopMaxWidth = 440,
}) {
  final isDesktop = _isDesktopModal(context);
  final reduce = MyWaveMotion.isReduced(context);

  return showGeneralDialog<T>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    barrierColor: Colors.black.withValues(alpha: MyWaveOpacity.scrim),
    transitionDuration: reduce
        ? MyWaveMotion.reduced
        : (isDesktop ? MyWaveMotion.component : MyWaveMotion.page),
    pageBuilder: (ctx, _, _) {
      final viewInsets = MediaQuery.viewInsetsOf(ctx);
      if (isDesktop) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: desktopMaxWidth),
              child: Material(color: Colors.transparent, child: builder(ctx)),
            ),
          ),
        );
      }
      return Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.only(bottom: viewInsets.bottom),
          child: Material(color: Colors.transparent, child: builder(ctx)),
        ),
      );
    },
    transitionBuilder: (ctx, anim, _, child) {
      if (reduce) return FadeTransition(opacity: anim, child: child);
      final curved = CurvedAnimation(
        parent: anim,
        curve: MyWaveMotion.easeOutFluid,
        reverseCurve: MyWaveMotion.easeInExit,
      );
      if (isDesktop) {
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      }
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

Future<void> showAudioQualityModal(BuildContext context) {
  return showMyWaveAdaptiveModal(
    context: context,
    builder: (ctx) => const _AudioQualityModalContent(),
  );
}

class _AudioQualityModalContent extends StatelessWidget {
  const _AudioQualityModalContent();

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final isDesktop = _isDesktopModal(context);

    return BlocBuilder<AppSettingsCubit, AppSettingsState>(
      builder: (context, settingsState) {
        return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
          buildWhen: (prev, curr) =>
              prev.currentTrack?.id != curr.currentTrack?.id ||
              prev.actualFormat.label != curr.actualFormat.label,
          builder: (context, playerState) {
            final selected = settingsState.settings.qualityPreference;
            final actualLabel = playerState.currentTrack == null
                ? 'Idle · No active stream'
                : playerState.actualFormat.label;

            return _MyWaveModalSurface(
              isDesktop: isDesktop,
              gradientColors: mw.isDark
                  ? [
                      mw.matchCoverColors
                          ? mw.playerDeepTone
                          : MyWaveBaseColors.darkSurface,
                      mw.background,
                    ]
                  : [mw.surface, mw.background],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Audio quality',
                          style: Theme.of(
                            context,
                          ).textTheme.headlineLarge?.copyWith(fontSize: 24),
                        ),
                      ),
                      _CloseCircleButton(
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Playing now',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: mw.textSecondary,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          actualLabel,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Divider(color: mw.border.withValues(alpha: 0.55), height: 1),
                  const SizedBox(height: 12),
                  for (final option in AudioQualityPreference.values)
                    _QualityOptionRow(
                      option: option,
                      isSelected: option == selected,
                      onTap: () async {
                        await context
                            .read<AppSettingsCubit>()
                            .setQualityPreference(option);
                        if (context.mounted) {
                          context.read<AudioPlayerBloc>().add(
                            SetQualityPreferenceEvent(option),
                          );
                        }
                      },
                    ),
                  const SizedBox(height: 10),
                  Text(
                    'Higher quality uses more data.',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: mw.textSecondary),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _QualityOptionRow extends StatelessWidget {
  final AudioQualityPreference option;
  final bool isSelected;
  final VoidCallback onTap;

  const _QualityOptionRow({
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: MyWavePressable(
        onTap: onTap,
        borderRadius: MyWaveRadius.allMd,
        semanticSelected: isSelected,
        semanticLabel: '${option.title}, ${option.subtitle}',
        child: AnimatedContainer(
          duration: MyWaveMotion.resolve(context, MyWaveMotion.micro),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? mw.glassSurface.withValues(alpha: 0.72)
                : Colors.transparent,
            borderRadius: MyWaveRadius.allMd,
            border: Border.all(
              color: isSelected ? mw.glassBorder : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      option.subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: mw.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                Icon(Icons.check_rounded, color: mw.action, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// Context menu for a track.
/// Navigation actions (Go to album / Go to artist) cleanly dismiss all player/modal overlays
/// synchronously before pushing the destination screen, preserving active playback.
Future<void> showTrackMenuModal(
  BuildContext context,
  Track track, {
  VoidCallback? onOpenPlayer,
  VoidCallback? onOpenPlayerStyle,
}) {
  return showMyWaveAdaptiveModal(
    context: context,
    builder: (ctx) => _TrackMenuContent(
      parentContext: context,
      track: track,
      onOpenPlayer: onOpenPlayer,
      onOpenPlayerStyle: onOpenPlayerStyle,
    ),
  );
}

class _TrackMenuContent extends StatelessWidget {
  final BuildContext parentContext;
  final Track track;
  final VoidCallback? onOpenPlayer;
  final VoidCallback? onOpenPlayerStyle;

  const _TrackMenuContent({
    required this.parentContext,
    required this.track,
    this.onOpenPlayer,
    this.onOpenPlayerStyle,
  });

  Future<void> _sendFeedback(
    BuildContext context,
    String targetType,
    String targetId,
    String action,
    String toastMessage,
  ) async {
    Navigator.of(context).pop();
    if (getIt.isRegistered<MyWaveSessionClient>()) {
      await getIt<MyWaveSessionClient>().sendRecommendationFeedback(
        targetType: targetType,
        targetId: targetId,
        action: action,
      );
    }
    if (parentContext.mounted) {
      MyWaveToast.show(
        parentContext,
        toastMessage,
        icon: Icons.auto_awesome_rounded,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final isDesktop = _isDesktopModal(context);
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);

    return _MyWaveModalSurface(
      isDesktop: isDesktop,
      maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                MyWaveCoverArtwork(
                  url: track.album?.coverUrl,
                  width: 48,
                  height: 48,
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
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        track.artist?.name ?? 'Unknown Artist',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: mw.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                _CloseCircleButton(onTap: () => Navigator.of(context).pop()),
              ],
            ),
            const SizedBox(height: 14),
            Divider(color: mw.border.withValues(alpha: 0.5), height: 1),
            const SizedBox(height: 8),
            if (onOpenPlayer != null)
              _MenuActionTile(
                icon: Icons.play_circle_outline_rounded,
                label: 'Open player',
                onTap: () {
                  Navigator.of(context).pop();
                  onOpenPlayer!();
                },
              ),
            if (onOpenPlayerStyle != null)
              _MenuActionTile(
                icon: Icons.auto_awesome_mosaic_outlined,
                label: 'Player style',
                onTap: () {
                  Navigator.of(context).pop();
                  onOpenPlayerStyle!();
                },
              ),
            _MenuActionTile(
              icon: Icons.graphic_eq_rounded,
              label: 'Audio quality',
              onTap: () {
                Navigator.of(context).pop();
                showAudioQualityModal(parentContext);
              },
            ),
            _MenuActionTile(
              icon: isFav
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              label: isFav ? 'Remove from favorites' : 'Add to favorites',
              accentIcon: isFav,
              onTap: () {
                context.read<AppSettingsCubit>().toggleFavorite(track.id);
                Navigator.of(context).pop();
              },
            ),
            if (track.album != null)
              _MenuActionTile(
                key: const Key('track_menu_go_to_album'),
                icon: Icons.album_outlined,
                label: 'Go to album',
                onTap: () {
                  PlayerNavigationCoordinator.dismissOverlaysAndPush(
                    parentContext,
                    '/${AppRoutes.album}/${track.album!.id}',
                  );
                },
              ),
            if (track.artist != null)
              _MenuActionTile(
                key: const Key('track_menu_go_to_artist'),
                icon: Icons.person_outline_rounded,
                label: 'Go to artist',
                onTap: () {
                  PlayerNavigationCoordinator.dismissOverlaysAndPush(
                    parentContext,
                    '/${AppRoutes.artist}/${track.artist!.id}',
                  );
                },
              ),
            _MenuActionTile(
              icon: Icons.thumb_up_alt_outlined,
              label: 'More like this',
              onTap: () => _sendFeedback(
                context,
                'track',
                track.id,
                'more_like',
                'We will recommend more tracks like "${track.title}"',
              ),
            ),
            _MenuActionTile(
              icon: Icons.thumb_down_alt_outlined,
              label: 'Less like this',
              onTap: () => _sendFeedback(
                context,
                'track',
                track.id,
                'less_like',
                'Tuned down similar recommendations',
              ),
            ),
            _MenuActionTile(
              icon: Icons.visibility_off_outlined,
              label: 'Do not recommend this track',
              onTap: () => _sendFeedback(
                context,
                'track',
                track.id,
                'hide_track',
                '"${track.title}" hidden from recommendations',
              ),
            ),
            if (track.artist != null)
              _MenuActionTile(
                icon: Icons.block_rounded,
                label: 'Do not recommend ${track.artist!.name}',
                onTap: () => _sendFeedback(
                  context,
                  'artist',
                  track.artist!.id,
                  'block_artist',
                  '${track.artist!.name} excluded from recommendations',
                ),
              ),
            if (getIt.isRegistered<DownloadRepository>())
              _MenuActionTile(
                icon: track.isDownloaded
                    ? Icons.delete_outline_rounded
                    : Icons.download_rounded,
                label: track.isDownloaded
                    ? 'Remove download'
                    : 'Download track',
                onTap: () async {
                  Navigator.of(context).pop();
                  final repo = getIt<DownloadRepository>();
                  try {
                    if (track.isDownloaded) {
                      await repo.removeDownloadedTrack(track.id);
                    } else {
                      await repo.downloadTrack(track);
                    }
                  } catch (_) {
                    if (parentContext.mounted) {
                      MyWaveToast.show(
                        parentContext,
                        'Download failed. Check your connection.',
                        isError: true,
                      );
                    }
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _MenuActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool accentIcon;

  const _MenuActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.accentIcon = false,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return MyWavePressable(
      onTap: onTap,
      borderRadius: MyWaveRadius.allMd,
      semanticLabel: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              Icon(
                icon,
                size: 21,
                color: accentIcon ? mw.action : mw.textPrimary,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showSignOutModal(BuildContext context) {
  return showMyWaveAdaptiveModal(
    context: context,
    desktopMaxWidth: 400,
    builder: (ctx) {
      final mw = ctx.mw;
      final isDesktop = _isDesktopModal(ctx);
      return _MyWaveModalSurface(
        isDesktop: isDesktop,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sign Out', style: Theme.of(ctx).textTheme.headlineMedium),
            const SizedBox(height: 10),
            Text(
              'Are you sure you want to sign out? Your active session and private cached state will be cleared on this device.',
              style: Theme.of(
                ctx,
              ).textTheme.bodyMedium?.copyWith(color: mw.textSecondary),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: MyWaveActionButton(
                    label: 'Cancel',
                    variant: MyWaveButtonVariant.secondary,
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MyWaveActionButton(
                    label: 'Sign Out',
                    variant: MyWaveButtonVariant.danger,
                    onPressed: () async {
                      final playerBloc = context.read<AudioPlayerBloc>();
                      final settingsCubit = context.read<AppSettingsCubit>();
                      final router = GoRouter.of(context);
                      Navigator.of(ctx).pop();
                      playerBloc.add(StopSessionEvent());
                      if (getIt.isRegistered<MyWaveSessionClient>()) {
                        await getIt<MyWaveSessionClient>().signOut();
                      }
                      await settingsCubit.clearPrivateSessionState();
                      router.go(AppRoutes.onboarding);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

Future<void> showDeleteAccountModal(BuildContext context) {
  return showMyWaveAdaptiveModal(
    context: context,
    desktopMaxWidth: 420,
    builder: (ctx) {
      final mw = ctx.mw;
      final isDesktop = _isDesktopModal(ctx);
      return _MyWaveModalSurface(
        isDesktop: isDesktop,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Delete Account',
              style: Theme.of(
                ctx,
              ).textTheme.headlineMedium?.copyWith(color: mw.danger),
            ),
            const SizedBox(height: 10),
            Text(
              'This permanently deletes your MyWave profile, playlists, favorites, listening history, taste profile, and active sessions. This action cannot be undone.',
              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                color: mw.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: MyWaveActionButton(
                    label: 'Cancel',
                    variant: MyWaveButtonVariant.secondary,
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MyWaveActionButton(
                    label: 'Delete Forever',
                    variant: MyWaveButtonVariant.danger,
                    onPressed: () async {
                      final playerBloc = context.read<AudioPlayerBloc>();
                      final settingsCubit = context.read<AppSettingsCubit>();
                      final router = GoRouter.of(context);
                      Navigator.of(ctx).pop();
                      playerBloc.add(StopSessionEvent());
                      if (getIt.isRegistered<MyWaveSessionClient>()) {
                        await getIt<MyWaveSessionClient>().deleteAccount();
                      }
                      await settingsCubit.clearPrivateSessionState();
                      router.go(AppRoutes.onboarding);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

Future<void> showAboutPrivacyModal(BuildContext context) {
  return showMyWaveAdaptiveModal(
    context: context,
    desktopMaxWidth: 440,
    builder: (ctx) {
      final mw = ctx.mw;
      final isDesktop = _isDesktopModal(ctx);
      return _MyWaveModalSurface(
        isDesktop: isDesktop,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const MyWaveBrandIcon(size: 44, borderRadius: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'About & Privacy',
                        style: Theme.of(ctx).textTheme.headlineMedium,
                      ),
                      Text(
                        'MyWave · v2.0.0',
                        style: Theme.of(
                          ctx,
                        ).textTheme.bodySmall?.copyWith(color: mw.textSecondary),
                      ),
                    ],
                  ),
                ),
                _CloseCircleButton(onTap: () => Navigator.of(ctx).pop()),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Identity is verified server-side via official Telegram authentication. Rotating opaque session tokens are stored exclusively in OS secure storage and transmitted via HTTP headers. You can pause personalization, reset your taste profile, or permanently delete your account anytime.',
              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                color: mw.textSecondary,
                height: 1.48,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: MyWaveActionButton(
                label: 'Done',
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      );
    },
  );
}

Future<void> showQueueModal(BuildContext context) {
  return showMyWaveAdaptiveModal(
    context: context,
    desktopMaxWidth: 480,
    builder: (ctx) {
      final mw = ctx.mw;
      final isDesktop = _isDesktopModal(ctx);
      return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
        buildWhen: (prev, curr) =>
            prev.currentTrack?.id != curr.currentTrack?.id ||
            prev.isPlaying != curr.isPlaying ||
            prev.queue.length != curr.queue.length,
        builder: (context, state) {
          return _MyWaveModalSurface(
            isDesktop: isDesktop,
            maxHeight: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Up next',
                        style: Theme.of(ctx).textTheme.headlineMedium,
                      ),
                    ),
                    _CloseCircleButton(onTap: () => Navigator.of(ctx).pop()),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: state.queue.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Queue is empty',
                              style: TextStyle(color: mw.textSecondary),
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: state.queue.length,
                          itemBuilder: (_, idx) {
                            final tr = state.queue[idx];
                            final active = tr.id == state.currentTrack?.id;
                            return MyWaveTile(
                              highlighted: active,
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
                                tr.artist?.name ?? 'Unknown Artist',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: mw.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                              trailing: Text(
                                formatDuration(
                                  Duration(seconds: tr.durationSeconds),
                                ),
                                style: TextStyle(
                                  color: mw.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                              onTap: () {
                                context.read<AudioPlayerBloc>().add(
                                  PlayTrackEvent(
                                    track: tr,
                                    initialQueue: state.queue,
                                    context:
                                        state.context ??
                                        const PlaybackContext(
                                          type: PlaybackContextType.chart,
                                          id: 'queue',
                                        ),
                                  ),
                                );
                                Navigator.of(ctx).pop();
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class _MyWaveModalSurface extends StatelessWidget {
  final bool isDesktop;
  final Widget child;
  final List<Color>? gradientColors;
  final double? maxHeight;

  const _MyWaveModalSurface({
    required this.isDesktop,
    required this.child,
    this.gradientColors,
    this.maxHeight,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final radius = isDesktop
        ? MyWaveRadius.allXl
        : const BorderRadius.vertical(top: Radius.circular(MyWaveRadius.sheet));

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: MediaQuery.highContrastOf(context)
            ? ImageFilter.blur(sigmaX: 0, sigmaY: 0)
            : ImageFilter.blur(
                sigmaX: MyWaveBlur.surface,
                sigmaY: MyWaveBlur.surface,
              ),
        child: Container(
          constraints: maxHeight != null
              ? BoxConstraints(maxHeight: maxHeight!)
              : const BoxConstraints(),
          decoration: BoxDecoration(
            color: gradientColors == null
                ? mw.surface.withValues(alpha: 0.94)
                : null,
            gradient: gradientColors != null
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: gradientColors!,
                  )
                : null,
            borderRadius: radius,
            border: Border.all(color: mw.glassBorder),
          ),
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isDesktop)
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: mw.textSecondary.withValues(alpha: 0.42),
                        borderRadius: MyWaveRadius.allPill,
                      ),
                    ),
                  ),
                Flexible(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseCircleButton extends StatelessWidget {
  final VoidCallback onTap;
  const _CloseCircleButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return MyWaveCircleIconButton(
      icon: Icons.close_rounded,
      iconSize: 20,
      semanticLabel: 'Close',
      backgroundColor: mw.nestedSurface.withValues(alpha: 0.72),
      iconColor: mw.textPrimary,
      onTap: onTap,
    );
  }
}
