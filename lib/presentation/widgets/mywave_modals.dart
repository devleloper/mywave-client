import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/injection.dart';
import '../../core/router/routes.dart';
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

bool _isDesktopModal(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 700;

/// Shows a responsive modal: bottom sheet on mobile, centered dialog on desktop.
Future<T?> _showAdaptiveModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double desktopMaxWidth = 440,
}) {
  if (_isDesktopModal(context)) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? const Duration(milliseconds: 100)
          : const Duration(milliseconds: 200),
      pageBuilder: (ctx, _, _) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: desktopMaxWidth),
          child: Material(
            color: Colors.transparent,
            child: builder(ctx),
          ),
        ),
      ),
      transitionBuilder: (ctx, anim, _, child) {
        final reduce = MediaQuery.disableAnimationsOf(ctx);
        if (reduce) return FadeTransition(opacity: anim, child: child);
        final curved = CurvedAnimation(
          parent: anim,
          curve: const Cubic(0.2, 0, 0, 1),
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.98, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: builder(ctx),
    ),
  );
}

Future<void> showAudioQualityModal(BuildContext context) {
  return _showAdaptiveModal(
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
          builder: (context, playerState) {
            final selected = settingsState.settings.qualityPreference;
            final actualLabel = playerState.currentTrack == null
                ? 'Idle · No active stream'
                : playerState.actualFormat.label;

            return Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: mw.isDark
                      ? [
                          mw.matchCoverColors
                              ? mw.playerDeepTone
                              : MyWaveBaseColors.darkSurface,
                          mw.background,
                        ]
                      : [mw.surface, mw.background],
                ),
                borderRadius: isDesktop
                    ? BorderRadius.circular(24)
                    : const BorderRadius.vertical(top: Radius.circular(26)),
                border: Border.all(color: mw.glassBorder),
              ),
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isDesktop)
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: mw.textSecondary.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Audio quality',
                            style: Theme.of(context).textTheme.headlineLarge
                                ?.copyWith(fontSize: 26),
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
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: mw.textSecondary),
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
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: mw.textSecondary,
                      ),
                    ),
                  ],
                ),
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
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? mw.glassSurface.withValues(alpha: 0.7)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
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
                Icon(Icons.check_rounded, color: mw.textPrimary, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// Context menu for a track. Does NOT modify active playback track by itself.
Future<void> showTrackMenuModal(
  BuildContext context,
  Track track, {
  VoidCallback? onOpenPlayer,
  VoidCallback? onOpenPlayerStyle,
}) {
  return _showAdaptiveModal(
    context: context,
    builder: (ctx) => _TrackMenuContent(
      track: track,
      onOpenPlayer: onOpenPlayer,
      onOpenPlayerStyle: onOpenPlayerStyle,
    ),
  );
}

class _TrackMenuContent extends StatelessWidget {
  final Track track;
  final VoidCallback? onOpenPlayer;
  final VoidCallback? onOpenPlayerStyle;

  const _TrackMenuContent({
    required this.track,
    this.onOpenPlayer,
    this.onOpenPlayerStyle,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final isDesktop = _isDesktopModal(context);
    final isFav = context.watch<AppSettingsCubit>().isFavorite(track.id);

    return Container(
      decoration: BoxDecoration(
        color: mw.isDark
            ? (mw.matchCoverColors ? mw.surface : MyWaveBaseColors.darkSurface)
            : mw.surface,
        borderRadius: isDesktop
            ? BorderRadius.circular(24)
            : const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: mw.glassBorder),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isDesktop)
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: mw.textSecondary.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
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
                showAudioQualityModal(context);
              },
            ),
            _MenuActionTile(
              icon: isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              label: isFav ? 'Remove from favorites' : 'Add to favorites',
              accentIcon: isFav,
              onTap: () {
                context.read<AppSettingsCubit>().toggleFavorite(track.id);
                Navigator.of(context).pop();
              },
            ),
            if (track.album != null)
              _MenuActionTile(
                icon: Icons.album_outlined,
                label: 'Go to album',
                onTap: () {
                  Navigator.of(context).pop();
                  context.push('/${AppRoutes.album}/${track.album!.id}');
                },
              ),
            if (track.artist != null)
              _MenuActionTile(
                icon: Icons.person_outline_rounded,
                label: 'Go to artist',
                onTap: () {
                  Navigator.of(context).pop();
                  context.push('/${AppRoutes.artist}/${track.artist!.id}');
                },
              ),
            if (getIt.isRegistered<DownloadRepository>())
              _MenuActionTile(
                icon: track.isDownloaded
                    ? Icons.delete_outline_rounded
                    : Icons.download_rounded,
                label: track.isDownloaded ? 'Remove download' : 'Download track',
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
                    // Handled via collection error state if offline.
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
    required this.icon,
    required this.label,
    required this.onTap,
    this.accentIcon = false,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            children: [
              Icon(
                icon,
                size: 22,
                color: accentIcon ? mw.action : mw.textPrimary,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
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
  return _showAdaptiveModal(
    context: context,
    desktopMaxWidth: 400,
    builder: (ctx) {
      final mw = ctx.mw;
      final isDesktop = _isDesktopModal(ctx);
      return Container(
        decoration: BoxDecoration(
          color: mw.surface,
          borderRadius: isDesktop
              ? BorderRadius.circular(24)
              : const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: mw.glassBorder),
        ),
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sign Out', style: Theme.of(ctx).textTheme.headlineMedium),
              const SizedBox(height: 10),
              Text(
                'Are you sure you want to sign out? Your active session and private cached state will be cleared on this device.',
                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                  color: mw.textSecondary,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        side: BorderSide(color: mw.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: TextStyle(color: mw.textPrimary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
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
                      style: FilledButton.styleFrom(
                        backgroundColor: mw.danger,
                        foregroundColor:
                            mw.isDark ? const Color(0xFF1F070A) : Colors.white,
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Sign Out'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showAboutPrivacyModal(BuildContext context) {
  return _showAdaptiveModal(
    context: context,
    desktopMaxWidth: 440,
    builder: (ctx) {
      final mw = ctx.mw;
      final isDesktop = _isDesktopModal(ctx);
      return Container(
        decoration: BoxDecoration(
          color: mw.surface,
          borderRadius: isDesktop
              ? BorderRadius.circular(24)
              : const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: mw.glassBorder),
        ),
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/brand/app_icon_lagoon.png',
                      width: 44,
                      height: 44,
                      errorBuilder: (_, _, _) => Icon(
                        Icons.waves_rounded,
                        size: 36,
                        color: mw.action,
                      ),
                    ),
                  ),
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
                          'MyWave · v1.1.0',
                          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                            color: mw.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _CloseCircleButton(onTap: () => Navigator.of(ctx).pop()),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Session tokens are stored exclusively in OS secure storage and transmitted via HTTP headers. MyWave does not log credentials, does not collect tracking analytics, and clears private state upon sign-out.',
                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                  color: mw.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: mw.action,
                    foregroundColor: mw.onAction,
                    minimumSize: const Size(0, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showQueueModal(BuildContext context) {
  return _showAdaptiveModal(
    context: context,
    desktopMaxWidth: 480,
    builder: (ctx) {
      final mw = ctx.mw;
      final isDesktop = _isDesktopModal(ctx);
      return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
        builder: (context, state) {
          return Container(
            constraints: const BoxConstraints(maxHeight: 520),
            decoration: BoxDecoration(
              color: mw.surface,
              borderRadius: isDesktop
                  ? BorderRadius.circular(24)
                  : const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border.all(color: mw.glassBorder),
            ),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: SafeArea(
              top: false,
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
                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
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
                                  style: TextStyle(color: mw.textSecondary),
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
                                      context: state.context ??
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
            ),
          );
        },
      );
    },
  );
}

class _CloseCircleButton extends StatelessWidget {
  final VoidCallback onTap;
  const _CloseCircleButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return Semantics(
      button: true,
      label: 'Close',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: mw.nestedSurface.withValues(alpha: 0.7),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.close_rounded, color: mw.textPrimary, size: 20),
        ),
      ),
    );
  }
}
