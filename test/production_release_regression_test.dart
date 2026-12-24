import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mywave/core/auth/pkce_helper.dart';
import 'package:mywave/core/di/injection.dart';
import 'package:mywave/core/platform/telegram_web_app.dart';
import 'package:mywave/core/services/player_navigation_coordinator.dart';
import 'package:mywave/core/theme/app_theme.dart';
import 'package:mywave/core/theme/cover_palette_service.dart';
import 'package:mywave/data/datasources/local/settings_storage.dart';
import 'package:mywave/domain/entities/album.dart';
import 'package:mywave/domain/entities/app_settings.dart';
import 'package:mywave/domain/entities/artist.dart';
import 'package:mywave/domain/entities/lyrics.dart';
import 'package:mywave/domain/entities/search_result.dart';
import 'package:mywave/domain/entities/track.dart';
import 'package:mywave/domain/repositories/catalog_repository.dart';
import 'package:mywave/presentation/core/bloc/app_settings_cubit.dart';
import 'package:mywave/presentation/features/album/bloc/album_bloc.dart';
import 'package:mywave/presentation/features/album/view/album_screen.dart';
import 'package:mywave/presentation/features/artist/bloc/artist_bloc.dart';
import 'package:mywave/presentation/features/artist/view/artist_screen.dart';
import 'package:mywave/presentation/features/onboarding/view/onboarding_screen.dart';
import 'package:mywave/presentation/features/player/bloc/audio_player_bloc.dart';
import 'package:mywave/presentation/features/player/bloc/audio_player_event.dart';
import 'package:mywave/presentation/features/player/styles/player_styles.dart';
import 'package:mywave/presentation/widgets/mywave_components.dart';

import 'ui_and_player_styles_test.dart';

class _RichFakeCatalogRepo implements CatalogRepository {
  static const artist = Artist(
    id: 'art_101',
    name: 'Nova Horizon & The Midnight Ocean Ensemble',
    fans: 428900,
  );
  static const albumFull = Album(
    id: 'alb_201',
    title: 'Deep Current Sessions',
    releaseDate: '2026-09-12',
    trackCount: 10,
    artist: artist,
    tracks: [track1, track2],
  );
  static const albumSingle = Album(
    id: 'alb_202',
    title: 'Harbor Mist (Single)',
    releaseDate: '2026-11-01',
    trackCount: 2,
    artist: artist,
    tracks: [track2],
  );
  static const track1 = Track(
    id: 'trk_1001',
    title: 'Lagoon Horizon',
    durationSeconds: 209,
    artist: artist,
    album: Album(id: 'alb_201', title: 'Deep Current Sessions'),
  );
  static const track2 = Track(
    id: 'trk_1002',
    title: 'Harbor Mist',
    durationSeconds: 184,
    artist: artist,
    album: Album(id: 'alb_202', title: 'Harbor Mist (Single)'),
  );

  @override
  Future<Album> getAlbumDetails(String providerId) async => albumFull;

  @override
  Future<List<Album>> getArtistAlbums(String providerId) async => const [
    albumFull,
    albumSingle,
  ];

  @override
  Future<Artist> getArtistDetails(String providerId) async => artist;

  @override
  Future<List<Track>> getArtistTopTracks(String providerId) async => const [
    track1,
    track2,
  ];

  @override
  Future<List<Track>> getCharts() async => const [track1, track2];

  @override
  Future<Lyrics?> getLyrics(Track track) async => null;

  @override
  Future<SearchResult> search(String query) async =>
      const SearchResult(tracks: [track1], albums: [albumFull], artists: [artist]);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Player cleanup & safe legacy migration', () {
    test('exactly 6 active player styles remain and removed styles migrate safely to cinema', () {
      expect(
        PlayerStyle.values.map((e) => e.apiValue).toList(),
        ['cinema', 'vinyl', 'tides', 'cassette', 'prism', 'cd_case'],
      );

      for (final deprecated in ['live_lyrics', 'liveLyrics', 'halo', 'studio', 'echo']) {
        final migrated = AppSettings.fromJson({
          'isDarkMode': false,
          'matchCoverColors': false,
          'playerStyle': deprecated,
          'qualityPreference': 'lossless',
          'favoriteTrackIds': ['trk_1001'],
        });
        expect(migrated.playerStyle, PlayerStyle.cinema);
        // Other preferences must NOT be reset during migration!
        expect(migrated.isDarkMode, isFalse);
        expect(migrated.matchCoverColors, isFalse);
        expect(migrated.qualityPreference, AudioQualityPreference.lossless);
        expect(migrated.favoriteTrackIds, {'trk_1001'});
      }
    });

    test('Vinyl rotation period is slow and atmospheric (12..18s/rev)', () {
      expect(
        VinylPlayerScene.secondsPerRevolution,
        inInclusiveRange(12.0, 18.0),
      );
    });
  });

  group('PKCE & Telegram deep links', () {
    test('PkcePair generates valid S256 challenge matching RFC 7636 SHA-256 vector', () {
      final digest = PkcePair.sha256Bytes(Uint8List.fromList(utf8.encode('abc')));
      final hex = digest.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      expect(
        hex,
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );

      final pair = PkcePair.generate();
      expect(pair.verifier.length, greaterThanOrEqualTo(43));
      expect(pair.challenge.contains('='), isFalse);
      final recomputed = base64UrlEncode(
        PkcePair.sha256Bytes(Uint8List.fromList(utf8.encode(pair.verifier))),
      ).replaceAll('=', '');
      expect(pair.challenge, recomputed);
    });

    test('Telegram startParam resolves album, artist, track, and profile deep links', () {
      expect(TelegramWebAppBridge.resolveDeepLinkRoute('album_201'), '/album/201');
      expect(TelegramWebAppBridge.resolveDeepLinkRoute('artist_101'), '/artist/101');
      expect(TelegramWebAppBridge.resolveDeepLinkRoute('profile'), '/profile');
      expect(
        TelegramWebAppBridge.resolveDeepLinkRoute('track_99'),
        '/?playTrack=99',
      );
      expect(TelegramWebAppBridge.resolveDeepLinkRoute(''), isNull);
    });
  });

  group('Custom Design System invariants', () {
    test('AppTheme disables default Material ripple and splash effects', () {
      final dark = AppTheme.darkTheme;
      final light = AppTheme.lightTheme;
      for (final theme in [dark, light]) {
        expect(theme.splashFactory, NoSplash.splashFactory);
        expect(theme.splashColor, Colors.transparent);
        expect(theme.highlightColor, Colors.transparent);
        expect(theme.hoverColor, Colors.transparent);
      }
    });
  });

  testWidgets('Welcome screen has NO ARL/token input and renders Continue with Telegram + expired state', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final settingsCubit = AppSettingsCubit(
      storage: InMemorySettingsStorage(),
      paletteService: CoverPaletteService(),
    );
    await settingsCubit.initialize();

    await tester.pumpWidget(
      BlocProvider.value(
        value: settingsCubit,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const OnboardingScreen(sessionExpired: true),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    // ARL and raw token inputs must be completely absent
    expect(find.byKey(const Key('welcome_token_field')), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('ARL'), findsNothing);

    // Official Telegram CTA and session expired notice present
    expect(find.byKey(const Key('welcome_telegram_button')), findsOneWidget);
    expect(find.text('Continue with Telegram'), findsOneWidget);
    expect(find.byKey(const Key('welcome_status_banner')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => settingsCubit.close());
  });

  testWidgets('Player navigation bug regression: Go to Album closes full player, opens Album, keeps playback alive, and Back returns cleanly', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    PlayerNavigationCoordinator.resetForTesting();

    final catalog = _RichFakeCatalogRepo();
    if (getIt.isRegistered<AlbumBloc>()) getIt.unregister<AlbumBloc>();
    if (getIt.isRegistered<ArtistBloc>()) getIt.unregister<ArtistBloc>();
    getIt.registerFactory<AlbumBloc>(() => AlbumBloc(catalog));
    getIt.registerFactory<ArtistBloc>(() => ArtistBloc(catalog));
    addTearDown(() {
      if (getIt.isRegistered<AlbumBloc>()) getIt.unregister<AlbumBloc>();
      if (getIt.isRegistered<ArtistBloc>()) getIt.unregister<ArtistBloc>();
    });

    final repo = FakeAudioPlayerRepo();
    final playerBloc = AudioPlayerBloc(repo, catalog);
    final settingsCubit = AppSettingsCubit(
      storage: InMemorySettingsStorage(),
      paletteService: CoverPaletteService(),
    );
    await settingsCubit.initialize();

    playerBloc.add(
      const PlayTrackEvent(
        track: _RichFakeCatalogRepo.track1,
        initialQueue: [_RichFakeCatalogRepo.track1, _RichFakeCatalogRepo.track2],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (ctx, _) => Scaffold(
            body: Center(
              child: MyWaveActionButton(
                key: const Key('open_player_trigger'),
                label: 'Open Player',
                onPressed: () => PlayerNavigationCoordinator.openPlayer(ctx),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/album/:id',
          builder: (ctx, state) => AlbumScreen(albumId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/artist/:id',
          builder: (ctx, state) => ArtistScreen(artistId: state.pathParameters['id']!),
        ),
      ],
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: settingsCubit),
          BlocProvider.value(value: playerBloc),
        ],
        child: MaterialApp.router(
          theme: AppTheme.darkTheme,
          routerConfig: router,
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(disableAnimations: true),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pump();

    // 1. Open full-screen player
    await tester.tap(find.byKey(const Key('open_player_trigger')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(PlayerNavigationCoordinator.isPlayerOpen, isTrue);
    expect(find.byKey(const Key('player_quality_pill')), findsOneWidget);

    // 2. Open track options menu inside player
    await tester.tap(find.bySemanticsLabel('Track options'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('track_menu_go_to_album')), findsOneWidget);

    // 3. Tap "Go to album"
    await tester.tap(find.byKey(const Key('track_menu_go_to_album')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // 4. Full-screen player MUST be gone, Album screen MUST be visible, playback MUST continue!
    expect(PlayerNavigationCoordinator.isPlayerOpen, isFalse);
    expect(find.byKey(const Key('player_quality_pill')), findsNothing);
    expect(find.text('Deep Current Sessions'), findsOneWidget);
    expect(playerBloc.state.isPlaying, isTrue);
    expect(playerBloc.state.currentTrack?.id, _RichFakeCatalogRepo.track1.id);
    expect(playerBloc.state.queue.length, 2);

    // 5. Back navigates cleanly to previous screen ('/')
    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('open_player_trigger')), findsOneWidget);
    expect(playerBloc.state.isPlaying, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await playerBloc.close();
      await settingsCubit.close();
      await repo.dispose();
    });
  });

  testWidgets('Redesigned Artist screen renders Hero, Follow, Shuffle, Latest Release, Albums, and Singles without overflow', (tester) async {
    final catalog = _RichFakeCatalogRepo();
    if (getIt.isRegistered<ArtistBloc>()) getIt.unregister<ArtistBloc>();
    getIt.registerFactory<ArtistBloc>(() => ArtistBloc(catalog));
    addTearDown(() {
      if (getIt.isRegistered<ArtistBloc>()) getIt.unregister<ArtistBloc>();
    });

    final repo = FakeAudioPlayerRepo();
    final playerBloc = AudioPlayerBloc(repo, catalog);
    final settingsCubit = AppSettingsCubit(
      storage: InMemorySettingsStorage(),
      paletteService: CoverPaletteService(),
    );
    await settingsCubit.initialize();

    for (final size in [const Size(390, 844), const Size(1440, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: settingsCubit),
            BlocProvider.value(value: playerBloc),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const ArtistScreen(artistId: 'art_101'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Nova Horizon & The Midnight Ocean Ensemble'), findsWidgets);
      expect(find.byKey(const Key('artist_play_button')), findsOneWidget);
      expect(find.byKey(const Key('artist_shuffle_button')), findsOneWidget);
      expect(find.byKey(const Key('artist_follow_button')), findsOneWidget);
      expect(find.text('Popular tracks'), findsOneWidget);
      expect(find.text('Latest release'), findsOneWidget);
    }

    // Toggle Follow button
    await tester.tap(find.byKey(const Key('artist_follow_button')));
    await tester.pump();
    expect(settingsCubit.isFollowingArtist('art_101'), isTrue);
    expect(find.text('Following'), findsOneWidget);

    tester.view.resetPhysicalSize();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await playerBloc.close();
      await settingsCubit.close();
      await repo.dispose();
    });
  });
}
