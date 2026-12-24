import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mywave/core/di/injection.dart';
import 'package:mywave/core/theme/app_theme.dart';
import 'package:mywave/core/theme/cover_palette_service.dart';
import 'package:mywave/core/theme/mywave_tokens.dart';
import 'package:mywave/data/datasources/local/settings_storage.dart';
import 'package:mywave/domain/entities/album.dart';
import 'package:mywave/domain/entities/app_settings.dart';
import 'package:mywave/domain/entities/artist.dart';
import 'package:mywave/domain/entities/track.dart';
import 'package:mywave/presentation/core/bloc/app_settings_cubit.dart';
import 'package:mywave/presentation/features/artist/bloc/artist_bloc.dart';
import 'package:mywave/presentation/features/artist/view/artist_screen.dart';
import 'package:mywave/presentation/features/home/bloc/home_bloc.dart';
import 'package:mywave/presentation/features/home/bloc/home_event.dart';
import 'package:mywave/presentation/features/home/view/home_screen.dart';
import 'package:mywave/presentation/features/main/view/main_layout.dart';
import 'package:mywave/presentation/features/onboarding/view/onboarding_screen.dart';
import 'package:mywave/presentation/features/player/bloc/audio_player_bloc.dart';
import 'package:mywave/presentation/features/player/bloc/audio_player_event.dart';
import 'package:mywave/presentation/features/player/view/audio_player_screen.dart';
import 'package:mywave/presentation/features/profile/view/player_style_screen.dart';
import 'package:mywave/presentation/features/profile/view/profile_screen.dart';
import 'package:mywave/presentation/widgets/ambient_scaffold.dart';

import 'ui_and_player_styles_test.dart';

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String outDir,
  String fileName,
) async {
  await tester.runAsync(() async {
    final boundary =
        boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data != null) {
      final dir = Directory(outDir);
      if (!dir.existsSync()) dir.createSync(recursive: true);
      File('$outDir/$fileName').writeAsBytesSync(data.buffer.asUint8List());
    }
  });
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final outDir = Platform.environment['CAPTURE_SCREENSHOTS_DIR'];

  testWidgets('Visual capture of key Mobile (390x844) and Desktop (1440x900) screens', (tester) async {
    if (outDir == null || outDir.isEmpty) {
      return; // Only runs when CAPTURE_SCREENSHOTS_DIR is set
    }

    final repo = FakeAudioPlayerRepo();
    final catalogRepo = FakeCatalogRepo();
    final playerBloc = AudioPlayerBloc(repo, catalogRepo);
    final homeBloc = HomeBloc(catalogRepo)..add(LoadHomeDataEvent());
    final settingsCubit = AppSettingsCubit(
      storage: InMemorySettingsStorage(),
      paletteService: CoverPaletteService(),
    );
    await settingsCubit.initialize();

    const t1 = Track(
      id: 'trk_1001',
      title: 'Crimson Skyline',
      durationSeconds: 209,
      artist: Artist(id: 'art_101', name: 'Velvet Meridian'),
      album: Album(id: 'alb_201', title: 'Nightfall Overpass'),
    );
    const t2 = Track(
      id: 'trk_1002',
      title: 'Lagoon Horizon',
      durationSeconds: 222,
      artist: Artist(id: 'art_102', name: 'Harbor Synth'),
      album: Album(id: 'alb_202', title: 'Deep Current'),
    );
    settingsCubit.setPaletteForTesting(
      trackId: t1.id,
      palette: CoverPalette.refNeonSkyline,
    );
    playerBloc.add(const PlayTrackEvent(track: t1, initialQueue: [t1, t2]));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final key = GlobalKey();
    Widget host(Widget child) => MultiBlocProvider(
          providers: [
            BlocProvider.value(value: settingsCubit),
            BlocProvider.value(value: playerBloc),
          ],
          child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
            builder: (context, s) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.buildTheme(
                isDark: false,
                matchCoverColors: s.settings.matchCoverColors,
                coverPalette: s.activePalette,
                hasActiveTrack: s.hasActiveTrack,
              ),
              darkTheme: AppTheme.buildTheme(
                isDark: true,
                matchCoverColors: s.settings.matchCoverColors,
                coverPalette: s.activePalette,
                hasActiveTrack: s.hasActiveTrack,
              ),
              themeMode: s.settings.isDarkMode ? ThemeMode.dark : ThemeMode.light,
              builder: (ctx, appChild) => MediaQuery(
                data: MediaQuery.of(ctx).copyWith(disableAnimations: true),
                child: RepaintBoundary(key: key, child: appChild!),
              ),
              home: child,
            ),
          ),
        );

    // 1. Welcome 390x844
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(host(const OnboardingScreen()));
    await tester.pump(const Duration(milliseconds: 200));
    await _capture(tester, key, outDir, 'mobile_01_welcome.png');

    // 1b. Home Dark + Match On (390x844) with mini-player + dock
    await tester.pumpWidget(
      host(
        Scaffold(
          body: MyWaveAmbientBackground(
            child: Stack(
              children: [
                Positioned.fill(child: HomeScreen(bloc: homeBloc)),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(19, 0, 19, 10),
                        child: MobileMiniPlayerBar(
                          state: playerBloc.state,
                          onOpenPlayer: () {},
                        ),
                      ),
                      MobileBottomDock(
                        currentIndex: 0,
                        bottomPadding: 0,
                        onSelect: (_) {},
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));
    await _capture(tester, key, outDir, 'mobile_01b_home_dark_match_on.png');

    // 2. Profile Dark + Match On (390x844) with mini-player + dock
    await tester.pumpWidget(
      host(
        Scaffold(
          body: MyWaveAmbientBackground(
            child: Stack(
              children: [
                const Positioned.fill(child: ProfileScreen()),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(19, 0, 19, 10),
                        child: MobileMiniPlayerBar(
                          state: playerBloc.state,
                          onOpenPlayer: () {},
                        ),
                      ),
                      MobileBottomDock(
                        currentIndex: 3,
                        bottomPadding: 0,
                        onSelect: (_) {},
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await _capture(tester, key, outDir, 'mobile_02_profile_dark_match_on.png');

    // 3. Profile Light + Match Off (390x844)
    await settingsCubit.setDarkMode(false);
    await settingsCubit.setMatchCoverColors(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _capture(tester, key, outDir, 'mobile_03_profile_light_match_off.png');

    // Restore Dark + Match On
    await settingsCubit.setDarkMode(true);
    await settingsCubit.setMatchCoverColors(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // 4. Player Style Grid (390x844)
    await tester.pumpWidget(host(const PlayerStyleScreen()));
    await tester.pump(const Duration(milliseconds: 200));
    await _capture(tester, key, outDir, 'mobile_04_player_style_grid.png');

    // 5. Key Player Styles (Cinema, Vinyl, Cassette, Prism, CD Case)
    for (final style in [
      PlayerStyle.cinema,
      PlayerStyle.vinyl,
      PlayerStyle.cassette,
      PlayerStyle.prism,
      PlayerStyle.cdCase,
    ]) {
      await settingsCubit.setPlayerStyle(style);
      await tester.pumpWidget(host(const AudioPlayerScreen()));
      await tester.pump(const Duration(milliseconds: 200));
      await _capture(tester, key, outDir, 'mobile_player_${style.apiValue}.png');
    }

    // 5b. Redesigned Artist Screen (Mobile 390x844)
    if (getIt.isRegistered<ArtistBloc>()) getIt.unregister<ArtistBloc>();
    getIt.registerFactory<ArtistBloc>(() => ArtistBloc(catalogRepo));
    await tester.pumpWidget(
      host(
        Scaffold(
          body: MyWaveAmbientBackground(
            child: const ArtistScreen(artistId: 'art_101'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await _capture(tester, key, outDir, 'mobile_05_artist.png');

    // 6. Desktop 1440x900 Welcome
    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpWidget(host(const OnboardingScreen()));
    await tester.pump(const Duration(milliseconds: 250));
    await _capture(tester, key, outDir, 'desktop_00a_welcome_1440x900.png');

    // 6b. Desktop 1440x900 Home + Sidebar + Bottom Bar
    await tester.pumpWidget(
      host(
        Scaffold(
          body: MyWaveAmbientBackground(
            child: Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      DesktopSidebarNav(
                        compact: false,
                        currentIndex: 0,
                        onSelect: (_) {},
                        onOpenPlayerStyle: () {},
                      ),
                      Expanded(child: HomeScreen(bloc: homeBloc)),
                    ],
                  ),
                ),
                DesktopBottomPlayerBar(
                  state: playerBloc.state,
                  onOpenPlayer: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));
    await _capture(tester, key, outDir, 'desktop_00_home_1440x900.png');

    // 7. Desktop 1440x900 Profile + Sidebar + Bottom Bar
    await tester.pumpWidget(
      host(
        Scaffold(
          body: MyWaveAmbientBackground(
            child: Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      DesktopSidebarNav(
                        compact: false,
                        currentIndex: 3,
                        onSelect: (_) {},
                        onOpenPlayerStyle: () {},
                      ),
                      const Expanded(child: ProfileScreen()),
                    ],
                  ),
                ),
                DesktopBottomPlayerBar(
                  state: playerBloc.state,
                  onOpenPlayer: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));
    await _capture(tester, key, outDir, 'desktop_01_profile_1440x900.png');

    // 8. Desktop 1440x900 Player Style Grid
    await tester.pumpWidget(host(const PlayerStyleScreen()));
    await tester.pump(const Duration(milliseconds: 250));
    await _capture(tester, key, outDir, 'desktop_02_player_style_grid_1440x900.png');

    // 8b. Desktop 1440x900 Artist Screen
    await tester.pumpWidget(
      host(
        Scaffold(
          body: MyWaveAmbientBackground(
            child: const ArtistScreen(artistId: 'art_101'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await _capture(tester, key, outDir, 'desktop_03_artist_1440x900.png');
    if (getIt.isRegistered<ArtistBloc>()) getIt.unregister<ArtistBloc>();

    // 9. Desktop 1440x900 All 6 Player Styles
    for (final style in PlayerStyle.values) {
      await settingsCubit.setPlayerStyle(style);
      await tester.pumpWidget(host(const AudioPlayerScreen()));
      await tester.pump(const Duration(milliseconds: 250));
      await _capture(tester, key, outDir, 'desktop_player_${style.apiValue}_1440x900.png');
    }

    tester.view.resetPhysicalSize();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await homeBloc.close();
      await playerBloc.close();
      await settingsCubit.close();
      await repo.dispose();
    });
  });
}
