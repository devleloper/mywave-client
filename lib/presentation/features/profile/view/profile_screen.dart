import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/services/player_navigation_coordinator.dart';
import '../../../../core/theme/mywave_design_tokens.dart';
import '../../../../core/theme/mywave_tokens.dart';
import '../../../../data/datasources/remote/auth_api_client.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_components.dart';
import '../../../widgets/mywave_modals.dart';
import '../../player/bloc/audio_player_bloc.dart';
import '../../player/bloc/audio_player_state.dart';
import 'player_style_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _openPlayerStyle(BuildContext context) {
    PlayerNavigationCoordinator.openStylePicker(
      context,
      reopenPlayerOnApply: true,
    );
  }

  Future<void> _openSessionsModal(BuildContext context) async {
    await showMyWaveAdaptiveModal<void>(
      context: context,
      desktopMaxWidth: 460,
      builder: (_) => const _ActiveSessionsModal(),
    );
  }

  Future<void> _openTasteOnboardingModal(BuildContext context) async {
    await showMyWaveAdaptiveModal<void>(
      context: context,
      desktopMaxWidth: 480,
      builder: (_) => const _TastePreferencesModal(),
    );
  }

  Future<void> _confirmResetTaste(BuildContext context) async {
    await showMyWaveAdaptiveModal<void>(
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
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reset Taste Profile',
                  style: Theme.of(ctx).textTheme.headlineMedium,
                ),
                const SizedBox(height: 10),
                Text(
                  'This clears your recommendation listening history and feedback so MyWave learns your taste fresh. Favorites and playlists remain untouched.',
                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                    color: mw.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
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
                        label: 'Reset',
                        variant: MyWaveButtonVariant.danger,
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          if (getIt.isRegistered<MyWaveSessionClient>()) {
                            await getIt<MyWaveSessionClient>()
                                .resetTasteProfile();
                          }
                          if (context.mounted) {
                            MyWaveToast.show(
                              context,
                              'Music taste profile reset',
                              icon: Icons.refresh_rounded,
                            );
                          }
                        },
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

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 900;
    final hPad = MyWaveBreakpoints.horizontalPadding(width);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
          builder: (context, settingsState) {
            return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
              buildWhen: (prev, curr) =>
                  prev.currentTrack?.id != curr.currentTrack?.id ||
                  prev.actualFormat.label != curr.actualFormat.label,
              builder: (context, playerState) {
                final settings = settingsState.settings;
                final currentCoverUrl =
                    playerState.currentTrack?.album?.coverUrl;
                final qualitySubtitle = playerState.currentTrack != null
                    ? playerState.actualFormat.label
                    : settings.qualityPreference.subtitle;

                final accountCard = _AccountHeroCard(
                  displayName: settings.userDisplayName,
                  username: settings.username,
                  userId: settings.userId,
                  avatarUrl: settings.avatarUrl,
                  tier: settings.userTier,
                  memberSinceIso: settings.memberSinceIso,
                  isSquare: isDesktop,
                );

                final settingsColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Player style preview card
                    MyWavePressable(
                      key: const Key('profile_player_style_card'),
                      onTap: () => _openPlayerStyle(context),
                      borderRadius: MyWaveRadius.allLg,
                      pressScale: 0.985,
                      child: MyWaveGlassCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 91,
                              height: 66,
                              child: PlayerStyleThumbnail(
                                style: settings.playerStyle,
                                coverUrl: currentCoverUrl,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Player style',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(color: mw.textSecondary),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    settings.playerStyle.displayName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(fontSize: 19),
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
                    const SizedBox(height: 16),

                    // Appearance & Audio card
                    MyWaveGlassCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          _SettingsNavRow(
                            key: const Key('profile_audio_quality_row'),
                            leading: EqualizerBarsIcon(
                              color: mw.textSecondary,
                              size: 18,
                            ),
                            title: 'Audio quality',
                            trailingText: qualitySubtitle,
                            onTap: () => showAudioQualityModal(context),
                          ),
                          _RowDivider(color: mw.border.withValues(alpha: 0.4)),
                          _SettingsToggleRow(
                            key: const Key('profile_dark_mode_row'),
                            leading: Icon(
                              Icons.dark_mode_outlined,
                              color: mw.textSecondary,
                              size: 21,
                            ),
                            title: 'Dark Mode',
                            value: settings.isDarkMode,
                            onToggle: () => context
                                .read<AppSettingsCubit>()
                                .toggleDarkMode(),
                          ),
                          _RowDivider(color: mw.border.withValues(alpha: 0.4)),
                          _SettingsToggleRow(
                            key: const Key('profile_match_cover_row'),
                            leading: MyWaveCoverArtwork(
                              url: currentCoverUrl,
                              width: 21,
                              height: 21,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            title: 'Match cover colors',
                            subtitle: settings.matchCoverColors
                                ? 'Adaptive Theme · Backgrounds, cards and menus'
                                : 'Signature Breeze Theme active',
                            value: settings.matchCoverColors,
                            onToggle: () => context
                                .read<AppSettingsCubit>()
                                .toggleMatchCoverColors(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Personalization, Sessions & Privacy card
                    MyWaveGlassCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          _SettingsToggleRow(
                            key: const Key('profile_personalization_row'),
                            leading: Icon(
                              Icons.auto_awesome_rounded,
                              color: mw.textSecondary,
                              size: 21,
                            ),
                            title: 'Personalized recommendations',
                            subtitle: 'Adapt My Wave & mixes to your listening',
                            value: settings.personalizationEnabled,
                            onToggle: () => context
                                .read<AppSettingsCubit>()
                                .setPersonalizationEnabled(
                                  !settings.personalizationEnabled,
                                ),
                          ),
                          _RowDivider(color: mw.border.withValues(alpha: 0.4)),
                          _SettingsNavRow(
                            key: const Key('profile_taste_prefs_row'),
                            leading: Icon(
                              Icons.tune_rounded,
                              color: mw.textSecondary,
                              size: 21,
                            ),
                            title: 'Music preferences',
                            trailingText: 'Genres & seeds',
                            onTap: () => _openTasteOnboardingModal(context),
                          ),
                          _RowDivider(color: mw.border.withValues(alpha: 0.4)),
                          _SettingsNavRow(
                            key: const Key('profile_reset_taste_row'),
                            leading: Icon(
                              Icons.restart_alt_rounded,
                              color: mw.textSecondary,
                              size: 21,
                            ),
                            title: 'Reset music taste profile',
                            onTap: () => _confirmResetTaste(context),
                          ),
                          _RowDivider(color: mw.border.withValues(alpha: 0.4)),
                          _SettingsNavRow(
                            key: const Key('profile_sessions_row'),
                            leading: Icon(
                              Icons.devices_rounded,
                              color: mw.textSecondary,
                              size: 21,
                            ),
                            title: 'Active sessions',
                            onTap: () => _openSessionsModal(context),
                          ),
                          _RowDivider(color: mw.border.withValues(alpha: 0.4)),
                          _SettingsNavRow(
                            key: const Key('profile_about_row'),
                            leading: Icon(
                              Icons.info_outline_rounded,
                              color: mw.textSecondary,
                              size: 21,
                            ),
                            title: 'About & Privacy',
                            onTap: () => showAboutPrivacyModal(context),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Sign Out & Delete Account actions
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        MyWaveActionButton(
                          key: const Key('profile_sign_out_button'),
                          label: 'Sign Out',
                          variant: MyWaveButtonVariant.secondary,
                          leading: Icon(
                            Icons.logout_rounded,
                            color: mw.danger,
                            size: 18,
                          ),
                          onPressed: () => showSignOutModal(context),
                        ),
                        MyWaveActionButton(
                          key: const Key('profile_delete_account_button'),
                          label: 'Delete Account',
                          variant: MyWaveButtonVariant.ghost,
                          leading: Icon(
                            Icons.delete_forever_outlined,
                            color: mw.danger,
                            size: 18,
                          ),
                          onPressed: () => showDeleteAccountModal(context),
                        ),
                      ],
                    ),
                  ],
                );

                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    hPad,
                    isDesktop ? 28 : 14,
                    hPad,
                    isDesktop
                        ? 40
                        : (playerState.currentTrack != null ? 176 : 104),
                  ),
                  children: [
                    Text(
                      'Profile',
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontSize: isDesktop ? 40 : 32,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (isDesktop)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: 310, child: accountCard),
                          const SizedBox(width: 28),
                          Expanded(child: settingsColumn),
                        ],
                      )
                    else ...[
                      accountCard,
                      const SizedBox(height: 16),
                      settingsColumn,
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

class _AccountHeroCard extends StatelessWidget {
  final String displayName;
  final String username;
  final String userId;
  final String avatarUrl;
  final String tier;
  final String memberSinceIso;
  final bool isSquare;

  const _AccountHeroCard({
    required this.displayName,
    required this.username,
    required this.userId,
    required this.avatarUrl,
    required this.tier,
    required this.memberSinceIso,
    required this.isSquare,
  });

  String _formatMemberSince() {
    if (memberSinceIso.isEmpty) return '';
    final dt = DateTime.tryParse(memberSinceIso);
    if (dt == null) return '';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return 'Member since ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final tintActive = mw.matchCoverColors && !mw.coverPalette.isFallback;
    final topCol = tintActive ? mw.playerLight : const Color(0xFF0A4D68);
    final botCol = tintActive ? mw.playerDeepTone : const Color(0xFF071B2C);
    final initials = displayName.trim().isNotEmpty
        ? displayName.trim()[0].toUpperCase()
        : 'M';
    final since = _formatMemberSince();

    final avatar = Container(
      width: isSquare ? 88 : 62,
      height: isSquare ? 88 : 62,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35),
          width: 2,
        ),
        color: Colors.black.withValues(alpha: 0.28),
      ),
      clipBehavior: Clip.antiAlias,
      child: avatarUrl.isNotEmpty
          ? MyWaveCoverArtwork(
              url: avatarUrl,
              width: isSquare ? 88 : 62,
              height: isSquare ? 88 : 62,
              circular: true,
            )
          : Center(
              child: Text(
                initials,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isSquare ? 32 : 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
    );

    final meta = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          isSquare ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(
          displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          username.isNotEmpty ? '@$username · $tier' : tier,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.80),
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (userId.isNotEmpty || since.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            [if (since.isNotEmpty) since, if (userId.isNotEmpty) userId]
                .join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.56),
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );

    return Container(
      constraints: BoxConstraints(minHeight: isSquare ? 260 : 124),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [botCol, topCol, botCol],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      padding: const EdgeInsets.all(20),
      child: isSquare
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                avatar,
                const SizedBox(height: 16),
                meta,
              ],
            )
          : Row(
              children: [
                avatar,
                const SizedBox(width: 16),
                Expanded(child: meta),
              ],
            ),
    );
  }
}

class _ActiveSessionsModal extends StatefulWidget {
  const _ActiveSessionsModal();

  @override
  State<_ActiveSessionsModal> createState() => _ActiveSessionsModalState();
}

class _ActiveSessionsModalState extends State<_ActiveSessionsModal> {
  List<ActiveDeviceSession>? _sessions;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!getIt.isRegistered<MyWaveSessionClient>()) {
      if (mounted) setState(() => _sessions = const []);
      return;
    }
    final list = await getIt<MyWaveSessionClient>().listActiveSessions();
    if (mounted) setState(() => _sessions = list);
  }

  Future<void> _revoke(ActiveDeviceSession sess) async {
    if (!getIt.isRegistered<MyWaveSessionClient>()) return;
    final ok = await getIt<MyWaveSessionClient>().revokeSession(sess.id);
    if (ok && mounted) {
      MyWaveToast.show(context, 'Session revoked');
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return Container(
      constraints: const BoxConstraints(maxHeight: 480),
      decoration: BoxDecoration(
        color: mw.surface,
        borderRadius: MyWaveRadius.allXl,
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
                Expanded(
                  child: Text(
                    'Active Sessions',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                MyWaveCircleIconButton(
                  icon: Icons.close_rounded,
                  iconSize: 20,
                  semanticLabel: 'Close',
                  backgroundColor: mw.nestedSurface,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_sessions == null)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: MyWaveLoader()),
              )
            else if (_sessions!.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'No active remote sessions found.',
                  style: TextStyle(color: mw.textSecondary),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _sessions!.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final s = _sessions![idx];
                    return MyWaveGlassCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            s.platform.contains('ios') ||
                                    s.platform.contains('android')
                                ? Icons.smartphone_rounded
                                : Icons.laptop_mac_rounded,
                            color: s.current ? mw.action : mw.textSecondary,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.deviceName,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  s.current
                                      ? 'Current device · ${s.platform}'
                                      : s.platform,
                                  style: TextStyle(
                                    color: s.current
                                        ? mw.action
                                        : mw.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!s.current)
                            MyWaveActionButton(
                              label: 'Revoke',
                              variant: MyWaveButtonVariant.ghost,
                              height: 36,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              onPressed: () => _revoke(s),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TastePreferencesModal extends StatefulWidget {
  const _TastePreferencesModal();

  @override
  State<_TastePreferencesModal> createState() => _TastePreferencesModalState();
}

class _TastePreferencesModalState extends State<_TastePreferencesModal> {
  static const _genres = [
    'Electronic', 'Indie', 'Pop', 'Hip-Hop', 'Ambient',
    'R&B', 'Rock', 'Jazz', 'Synthwave', 'Alternative',
    'Classical', 'Lo-Fi',
  ];
  final Set<String> _selected = {};
  bool _saving = false;

  Future<void> _save({bool skipped = false}) async {
    setState(() => _saving = true);
    if (getIt.isRegistered<MyWaveSessionClient>()) {
      await getIt<MyWaveSessionClient>().submitTasteOnboarding(
        genres: skipped ? const [] : _selected.toList(),
        skipped: skipped,
      );
    }
    if (mounted) {
      await context.read<AppSettingsCubit>().markOnboardingCompleted();
      if (mounted) {
        Navigator.of(context).pop();
        MyWaveToast.show(
          context,
          skipped
              ? 'You can tune preferences anytime'
              : 'Your My Wave taste profile has been updated',
          icon: Icons.auto_awesome_rounded,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return Container(
      decoration: BoxDecoration(
        color: mw.surface,
        borderRadius: MyWaveRadius.allXl,
        border: Border.all(color: mw.glassBorder),
      ),
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tune Your Wave',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Pick a few genres you enjoy — optional, and always adaptable.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: mw.textSecondary),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _genres.map((genre) {
                final picked = _selected.contains(genre);
                return MyWavePressable(
                  onTap: () => setState(() {
                    if (picked) {
                      _selected.remove(genre);
                    } else {
                      _selected.add(genre);
                    }
                  }),
                  borderRadius: MyWaveRadius.allPill,
                  semanticSelected: picked,
                  semanticLabel: genre,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: picked ? mw.action : mw.nestedSurface,
                      borderRadius: MyWaveRadius.allPill,
                      border: Border.all(
                        color: picked ? mw.action : mw.glassBorder,
                      ),
                    ),
                    child: Text(
                      genre,
                      style: TextStyle(
                        color: picked ? mw.onAction : mw.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: MyWaveActionButton(
                    label: 'Skip',
                    variant: MyWaveButtonVariant.secondary,
                    onPressed: _saving ? null : () => _save(skipped: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MyWaveActionButton(
                    label: 'Save',
                    loading: _saving,
                    onPressed: _saving ? null : () => _save(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsNavRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? trailingText;
  final VoidCallback onTap;

  const _SettingsNavRow({
    super.key,
    required this.leading,
    required this.title,
    this.trailingText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return MyWavePressable(
      onTap: onTap,
      borderRadius: MyWaveRadius.allMd,
      pressScale: 0.99,
      semanticLabel: title,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              SizedBox(width: 26, child: Center(child: leading)),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (trailingText != null) ...[
                Flexible(
                  child: Text(
                    trailingText!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: mw.textSecondary, fontSize: 13),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Icon(
                Icons.chevron_right_rounded,
                color: mw.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsToggleRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final bool value;
  final VoidCallback onToggle;

  const _SettingsToggleRow({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return MyWavePressable(
      onTap: onToggle,
      borderRadius: MyWaveRadius.allMd,
      pressScale: 0.99,
      semanticLabel: title,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 58),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              SizedBox(width: 26, child: Center(child: leading)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(color: mw.textSecondary, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              IgnorePointer(
                child: MyWaveSwitch(
                  value: value,
                  onChanged: (_) {},
                  semanticLabel: title,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  final Color color;
  const _RowDivider({required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Divider(color: color, height: 1),
    );
  }
}
