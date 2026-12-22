import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/mywave_tokens.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_modals.dart';
import '../../player/bloc/audio_player_bloc.dart';
import '../../player/bloc/audio_player_state.dart';
import '../../player/view/audio_player_screen.dart';
import 'player_style_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _openPlayerStyle(BuildContext context) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => PlayerStyleScreen(
          onStyleApplied: () {
            Navigator.of(context, rootNavigator: true).push(
              PageRouteBuilder(
                opaque: false,
                transitionDuration: const Duration(milliseconds: 360),
                reverseTransitionDuration: const Duration(milliseconds: 280),
                pageBuilder: (_, anim, _) =>
                    AudioPlayerScreen(routeAnimation: anim),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 900;
    final hPad = width >= 1160 ? 44.0 : (width <= 370 ? 16.0 : 20.0);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
          builder: (context, settingsState) {
            return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
              builder: (context, playerState) {
                final settings = settingsState.settings;
                final currentCoverUrl = playerState.currentTrack?.album?.coverUrl;
                final qualitySubtitle = playerState.currentTrack != null
                    ? playerState.actualFormat.label
                    : settings.qualityPreference.subtitle;

                final accountCard = _AccountHeroCard(
                  displayName: settings.userDisplayName,
                  tier: settings.userTier,
                  isSquare: isDesktop,
                );

                final settingsColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Player style preview card
                    InkWell(
                      key: const Key('profile_player_style_card'),
                      onTap: () => _openPlayerStyle(context),
                      borderRadius: BorderRadius.circular(18),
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
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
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

                    // Grouped settings card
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
                            subtitle: 'Backgrounds, cards and menus',
                            value: settings.matchCoverColors,
                            onToggle: () => context
                                .read<AppSettingsCubit>()
                                .toggleMatchCoverColors(),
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
                    const SizedBox(height: 14),

                    // Sign Out button
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('profile_sign_out_button'),
                        onPressed: () => showSignOutModal(context),
                        style: TextButton.styleFrom(
                          foregroundColor: mw.danger,
                          minimumSize: const Size(44, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        icon: Icon(Icons.logout_rounded, color: mw.danger),
                        label: Text(
                          'Sign Out',
                          style: TextStyle(
                            color: mw.danger,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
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
  final String tier;
  final bool isSquare;

  const _AccountHeroCard({
    required this.displayName,
    required this.tier,
    required this.isSquare,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final tintActive = mw.matchCoverColors && !mw.coverPalette.isFallback;
    final topCol = tintActive ? mw.playerLight : const Color(0xFF0A6674);
    final botCol = tintActive ? mw.playerDeepTone : const Color(0xFF092330);

    return Container(
      height: isSquare ? 280 : 134,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [botCol, topCol, botCol],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Soft sun/moon halo behind mascot
          Positioned(
            right: isSquare ? 55 : 22,
            top: isSquare ? 22 : 10,
            child: Container(
              width: isSquare ? 190 : 112,
              height: isSquare ? 190 : 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.28),
              ),
            ),
          ),
          // Mascot image
          Positioned(
            right: isSquare ? 78 : 30,
            top: isSquare ? 36 : 16,
            child: Image.asset(
              'assets/brand/mascot_original.png',
              width: isSquare ? 150 : 94,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(
                Icons.surfing_rounded,
                color: Colors.white,
                size: 64,
              ),
            ),
          ),
          // Text contrast gradient
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: isSquare
                      ? Alignment.topCenter
                      : Alignment.centerLeft,
                  end: isSquare
                      ? Alignment.bottomCenter
                      : Alignment.centerRight,
                  stops: const [0.0, 0.6, 1.0],
                  colors: isSquare
                      ? [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.18),
                          Colors.black.withValues(alpha: 0.72),
                        ]
                      : [
                          Colors.black.withValues(alpha: 0.65),
                          Colors.black.withValues(alpha: 0.25),
                          Colors.transparent,
                        ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Align(
              alignment: isSquare ? Alignment.bottomCenter : Alignment.centerLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: isSquare
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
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
                  const SizedBox(height: 4),
                  Text(
                    tier,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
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
    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(14),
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
