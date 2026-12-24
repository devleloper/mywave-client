import 'dart:async';

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mywave/core/theme/app_theme.dart';
import 'package:mywave/core/theme/cover_palette_service.dart';
import 'package:mywave/core/theme/mywave_tokens.dart';
import 'package:mywave/data/datasources/local/settings_storage.dart';
import 'package:mywave/domain/entities/album.dart';
import 'package:mywave/domain/entities/app_settings.dart';
import 'package:mywave/domain/entities/artist.dart';
import 'package:mywave/domain/entities/lyrics.dart';
import 'package:mywave/domain/entities/playback_context.dart';
import 'package:mywave/domain/entities/search_result.dart';
import 'package:mywave/domain/entities/track.dart';
import 'package:mywave/domain/repositories/audio_player_repository.dart';
import 'package:mywave/domain/repositories/catalog_repository.dart';
import 'package:mywave/presentation/core/bloc/app_settings_cubit.dart';
import 'package:mywave/presentation/features/main/view/main_layout.dart';
import 'package:mywave/presentation/features/player/bloc/audio_player_bloc.dart';
import 'package:mywave/presentation/features/player/bloc/audio_player_event.dart';
import 'package:mywave/presentation/features/player/view/audio_player_screen.dart';
import 'package:mywave/presentation/features/profile/view/player_style_screen.dart';
import 'package:mywave/presentation/features/profile/view/profile_screen.dart';
import 'package:rxdart/rxdart.dart';

class FakeAudioPlayerRepo implements AudioPlayerRepository {
  final _track = BehaviorSubject<Track?>.seeded(null);
  final _playing = BehaviorSubject<bool>.seeded(false);
  final _pos = BehaviorSubject<Duration>.seeded(const Duration(seconds: 66));
  final _buf = BehaviorSubject<Duration>.seeded(const Duration(seconds: 120));
  final _dur = BehaviorSubject<Duration?>.seeded(const Duration(seconds: 209));
  final _vol = BehaviorSubject<double>.seeded(0.8);
  final _fmt = BehaviorSubject<ActualStreamFormat>.seeded(
    const ActualStreamFormat(
      label: 'WAV Lossless · 16-bit / 44.1 kHz (Sample)',
      qualityCode: 'FLAC',
    ),
  );

  List<Track> _queue = [];
  int playTrackCalls = 0;

  @override
  Stream<Track?> get currentTrackStream => _track.stream;
  @override
  Stream<bool> get isPlayingStream => _playing.stream;
  @override
  Stream<Duration> get positionStream => _pos.stream;
  @override
  Stream<Duration> get bufferedPositionStream => _buf.stream;
  @override
  Stream<Duration?> get durationStream => _dur.stream;
  @override
  Stream<double> get volumeStream => _vol.stream;
  @override
  Stream<ActualStreamFormat> get actualFormatStream => _fmt.stream;

  @override
  Track? get currentTrack => _track.value;
  @override
  List<Track> get currentQueue => List.unmodifiable(_queue);
  @override
  double get volume => _vol.value;
  @override
  ActualStreamFormat get actualFormat => _fmt.value;

  @override
  Future<void> playTrack(
    Track track, {
    PlaybackContext? context,
    List<Track>? initialQueue,
  }) async {
    playTrackCalls++;
    _queue = initialQueue ?? [track];
    _track.add(track);
    _playing.add(true);
  }

  @override
  Future<void> pause() async => _playing.add(false);
  @override
  Future<void> resume() async => _playing.add(true);
  @override
  Future<void> seek(Duration position) async => _pos.add(position);
  @override
  Future<void> skipToNext() async {
    if (_queue.length > 1) _track.add(_queue.last);
  }

  @override
  Future<void> skipToPrevious() async {
    if (_queue.isNotEmpty) _track.add(_queue.first);
  }

  @override
  Future<void> setShuffleMode(bool enabled) async {}
  @override
  Future<void> setRepeatMode(RepeatMode mode) async {}
  @override
  Future<void> setVolume(double volume) async => _vol.add(volume);
  @override
  Future<void> setQualityPreference(AudioQualityPreference quality) async {}
  @override
  Future<void> stopAndClear() async {
    _queue = [];
    _track.add(null);
    _playing.add(false);
  }

  @override
  Future<void> addTracksToQueue(List<Track> tracks) async {
    _queue = [..._queue, ...tracks];
  }

  Future<void> dispose() async {
    await _track.close();
    await _playing.close();
    await _pos.close();
    await _buf.close();
    await _dur.close();
    await _vol.close();
    await _fmt.close();
  }
}

class FakeCatalogRepo implements CatalogRepository {
  @override
  Future<Album> getAlbumDetails(String providerId) => throw UnimplementedError();
  @override
  Future<Artist> getArtistDetails(String providerId) async => const Artist(
    id: 'art_101',
    name: 'Velvet Meridian',
    fans: 428900,
  );
  @override
  Future<List<Album>> getArtistAlbums(String providerId) async => const [
    Album(
      id: 'alb_201',
      title: 'Nightfall Overpass',
      releaseDate: '2026-09-12',
      trackCount: 10,
    ),
    Album(
      id: 'alb_202',
      title: 'Deep Current',
      releaseDate: '2026-05-03',
      trackCount: 3,
    ),
  ];
  @override
  Future<List<Track>> getArtistTopTracks(String providerId) async => const [
    _sampleTrack1,
    _sampleTrack2,
  ];
  @override
  Future<List<Track>> getCharts() async => const [];
  @override
  Future<Lyrics?> getLyrics(Track track) async => const Lyrics(
    synced: '[00:00.50] Signals glowing on the tide\n'
        '[00:50.00] City lights begin to pass\n'
        '[01:20.00] Every frequency aligned',
    plain: 'Signals glowing on the tide\nCity lights begin to pass',
    source: 'TEST',
  );
  @override
  Future<SearchResult> search(String query) async =>
      const SearchResult(tracks: [], albums: [], artists: []);
}

const _sampleTrack1 = Track(
  id: 'trk_1001',
  title: 'Lagoon Horizon',
  durationSeconds: 209,
  artist: Artist(id: 'art_101', name: 'Harbor Synth'),
  album: Album(id: 'alb_201', title: 'Deep Current'),
);

const _sampleTrack2 = Track(
  id: 'trk_1002',
  title: 'Crimson Skyline',
  durationSeconds: 195,
  artist: Artist(id: 'art_102', name: 'Velvet Meridian'),
  album: Album(id: 'alb_202', title: 'Nightfall Overpass'),
);

Widget _wrap({
  required Widget child,
  required AppSettingsCubit settingsCubit,
  required AudioPlayerBloc playerBloc,
  bool disableAnimations = false,
}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider.value(value: settingsCubit),
      BlocProvider.value(value: playerBloc),
    ],
    child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
      builder: (context, s) {
        return MaterialApp(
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
            data: MediaQuery.of(ctx).copyWith(
              disableAnimations: disableAnimations,
            ),
            child: appChild!,
          ),
          home: child,
        );
      },
    ),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('All 10 player styles render cleanly without restarting track and support temporary lyrics toggle', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = FakeAudioPlayerRepo();
    final playerBloc = AudioPlayerBloc(repo, FakeCatalogRepo());
    final settingsCubit = AppSettingsCubit(
      storage: InMemorySettingsStorage(),
      paletteService: CoverPaletteService(),
    );
    await settingsCubit.initialize();
    settingsCubit.setPaletteForTesting(
      trackId: _sampleTrack1.id,
      palette: CoverPalette.refNeonSkyline,
    );

    playerBloc.add(
      const PlayTrackEvent(
        track: _sampleTrack1,
        initialQueue: [_sampleTrack1, _sampleTrack2],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(repo.playTrackCalls, 1);

    await tester.pumpWidget(
      _wrap(
        child: const AudioPlayerScreen(),
        settingsCubit: settingsCubit,
        playerBloc: playerBloc,
        disableAnimations: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    // Switch through all 10 styles on the same active session
    for (final style in PlayerStyle.values) {
      await settingsCubit.setPlayerStyle(style);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Lagoon Horizon'), findsWidgets);
      expect(repo.playTrackCalls, 1, reason: 'Switching to $style must not restart track');
    }

    // Set style to Vinyl, then toggle temporary Lyrics and back
    await settingsCubit.setPlayerStyle(PlayerStyle.vinyl);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    await tester.tap(find.byKey(const Key('player_lyrics_toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Synced lyrics'), findsOneWidget);
    // Saved profile preference must remain Vinyl
    expect(settingsCubit.state.settings.playerStyle, PlayerStyle.vinyl);

    // Toggle back returns to Vinyl
    await tester.tap(find.byKey(const Key('player_lyrics_toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Synced lyrics'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await playerBloc.close();
      await settingsCubit.close();
      await repo.dispose();
    });
  });

  testWidgets('Profile toggles Dark Mode and Match Cover Colors independently and opens Player Style grid', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = FakeAudioPlayerRepo();
    final playerBloc = AudioPlayerBloc(repo, FakeCatalogRepo());
    final settingsCubit = AppSettingsCubit(
      storage: InMemorySettingsStorage(),
      paletteService: CoverPaletteService(),
    );
    await settingsCubit.initialize();
    settingsCubit.setPaletteForTesting(
      trackId: _sampleTrack1.id,
      palette: CoverPalette.refNeonSkyline,
    );

    await tester.pumpWidget(
      _wrap(
        child: const ProfileScreen(),
        settingsCubit: settingsCubit,
        playerBloc: playerBloc,
        disableAnimations: true,
      ),
    );
    await tester.pump();

    expect(settingsCubit.state.settings.isDarkMode, isTrue);
    expect(settingsCubit.state.settings.matchCoverColors, isTrue);

    await tester.tap(find.byKey(const Key('profile_dark_mode_row')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(settingsCubit.state.settings.isDarkMode, isFalse);
    expect(settingsCubit.state.settings.matchCoverColors, isTrue);

    await tester.tap(find.byKey(const Key('profile_match_cover_row')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(settingsCubit.state.settings.matchCoverColors, isFalse);

    // Open Audio quality modal and verify actual decoded format stays distinct from preference
    await tester.tap(find.byKey(const Key('profile_audio_quality_row')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Audio quality'), findsWidgets);
    expect(find.text('Playing now'), findsOneWidget);
    await tester.tap(find.text('Standard'));
    await tester.pump();
    expect(
      settingsCubit.state.settings.qualityPreference,
      AudioQualityPreference.standard,
    );

    // Close modal
    Navigator.of(tester.element(find.text('Playing now'))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Open Sign Out dialog and verify Cancel preserves state
    await tester.ensureVisible(find.byKey(const Key('profile_sign_out_button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('profile_sign_out_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(settingsCubit.state.settings.qualityPreference, AudioQualityPreference.standard);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await playerBloc.close();
      await settingsCubit.close();
      await repo.dispose();
    });
  });

  testWidgets('Mobile and Desktop docks + PlayerStyleScreen render across breakpoints without overflow', (tester) async {
    final repo = FakeAudioPlayerRepo();
    final playerBloc = AudioPlayerBloc(repo, FakeCatalogRepo());
    final settingsCubit = AppSettingsCubit(
      storage: InMemorySettingsStorage(),
      paletteService: CoverPaletteService(),
    );
    await settingsCubit.initialize();
    playerBloc.add(
      const PlayTrackEvent(
        track: _sampleTrack1,
        initialQueue: [_sampleTrack1, _sampleTrack2],
      ),
    );
    await tester.pump();

    // Mobile dock & mini-player at 360px and 699px
    for (final w in [360.0, 390.0, 699.0]) {
      tester.view.physicalSize = Size(w, 844);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        _wrap(
          child: Scaffold(
            body: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                MobileMiniPlayerBar(state: playerBloc.state, onOpenPlayer: () {}),
                MobileBottomDock(
                  currentIndex: 0,
                  bottomPadding: 0,
                  onSelect: (_) {},
                ),
              ],
            ),
          ),
          settingsCubit: settingsCubit,
          playerBloc: playerBloc,
        ),
      );
      await tester.pump();
      expect(find.text('Lagoon Horizon'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
    }

    // Desktop sidebar + player bar at 700, 1160, 1440
    for (final w in [700.0, 1160.0, 1440.0]) {
      tester.view.physicalSize = Size(w, 900);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        _wrap(
          child: Scaffold(
            body: Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      DesktopSidebarNav(
                        compact: w < 1160,
                        currentIndex: 0,
                        onSelect: (_) {},
                        onOpenPlayerStyle: () {},
                      ),
                      const Expanded(child: SizedBox()),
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
          settingsCubit: settingsCubit,
          playerBloc: playerBloc,
        ),
      );
      await tester.pump();
      expect(find.text('Lagoon Horizon'), findsOneWidget);
    }

    // Player style grid displays all 10 styles
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpWidget(
      _wrap(
        child: const PlayerStyleScreen(),
        settingsCubit: settingsCubit,
        playerBloc: playerBloc,
      ),
    );
    await tester.pump();
    expect(find.text('Cinema'), findsOneWidget);
    expect(find.text('Vinyl'), findsOneWidget);
    expect(find.text('Cassette'), findsOneWidget);

    tester.view.resetPhysicalSize();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await playerBloc.close();
      await settingsCubit.close();
      await repo.dispose();
    });
  });
}
