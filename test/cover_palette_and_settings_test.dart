import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mywave/core/theme/cover_palette_service.dart';
import 'package:mywave/core/theme/mywave_tokens.dart';
import 'package:mywave/data/datasources/local/settings_storage.dart';
import 'package:mywave/domain/entities/app_settings.dart';
import 'package:mywave/presentation/core/bloc/app_settings_cubit.dart';
import 'package:mywave/presentation/features/player/widgets/player_lyrics_overlay.dart';

Uint8List _solidRgba(int r, int g, int b, {int a = 255, int pixels = 64 * 64}) {
  final out = Uint8List(pixels * 4);
  for (var i = 0; i < pixels; i++) {
    out[i * 4] = r;
    out[i * 4 + 1] = g;
    out[i * 4 + 2] = b;
    out[i * 4 + 3] = a;
  }
  return out;
}

class _DelayedPaletteService extends CoverPaletteService {
  final Map<String, Completer<CoverPalette>> completers;

  _DelayedPaletteService(this.completers);

  @override
  Future<CoverPalette> extractFromUrl(
    String? url, {
    required String coverKey,
  }) async {
    final c = completers[coverKey];
    if (c != null) return c.future;
    return CoverPalette.fallback;
  }
}

void main() {
  group('CoverPaletteService pixel analysis', () {
    test('extracts non-fallback high-contrast palettes across 6 distinct hues', () {
      final samples = <String, List<int>>{
        'teal': [18, 128, 138],
        'crimson': [183, 41, 102],
        'solar': [186, 87, 32],
        'arctic': [72, 109, 186],
        'violet': [156, 52, 199],
        'evergreen': [75, 131, 45],
      };

      for (final entry in samples.entries) {
        final rgba = _solidRgba(entry.value[0], entry.value[1], entry.value[2]);
        final palette = CoverPaletteService.extractFromRgba(
          rgba,
          coverKey: entry.key,
        );
        expect(palette.isFallback, isFalse, reason: '${entry.key} should not fallback');
        expect(
          wcagContrastRatio(palette.accent, palette.base),
          greaterThanOrEqualTo(4.5),
          reason: '${entry.key} accent contrast must satisfy WCAG AA 4.5:1',
        );
      }
    });

    test('falls back to #293538 for monochrome, transparent, and overexposed white images', () {
      for (final rgba in [
        _solidRgba(128, 128, 128), // gray monochrome
        _solidRgba(255, 255, 255), // overexposed white
        _solidRgba(100, 200, 220, a: 0), // transparent
        Uint8List(0), // empty
      ]) {
        final palette = CoverPaletteService.extractFromRgba(
          rgba,
          coverKey: 'edge',
        );
        expect(palette.isFallback, isTrue);
        expect(palette.deepTone, MyWaveBaseColors.fallbackDeepTone);
        expect(palette.accent, MyWaveBaseColors.darkAction);
      }
    });

    test('rejects invalid URL schemes and handles HTTP errors safely', () async {
      final mockClient = MockClient((_) async => http.Response('err', 500));
      final svc = CoverPaletteService(httpClient: mockClient);

      expect(
        (await svc.extractFromUrl('file:///etc/passwd', coverKey: 'bad')).isFallback,
        isTrue,
      );
      expect(
        (await svc.extractFromUrl('https://example.test/fail.png', coverKey: 'err')).isFallback,
        isTrue,
      );
      svc.dispose();
    });
  });

  group('MyWaveThemeTokens 4-state resolution & WCAG contrast', () {
    test('satisfies WCAG AA contrast in all 4 combinations across reference palettes', () {
      const palettes = [
        CoverPalette.refMidnightSignals,
        CoverPalette.refNeonSkyline,
        CoverPalette.refSolarEchoes,
        CoverPalette.refArcticWaves,
        CoverPalette.refAfterglow,
        CoverPalette.refEvergreen,
      ];

      for (final pal in palettes) {
        for (final isDark in [true, false]) {
          for (final match in [true, false]) {
            final tokens = MyWaveThemeTokens.resolve(
              isDark: isDark,
              matchCoverColors: match,
              palette: pal,
              hasActiveTrack: true,
            );
            expect(
              wcagContrastRatio(tokens.textPrimary, tokens.background),
              greaterThanOrEqualTo(4.5),
            );
            expect(
              wcagContrastRatio(tokens.textSecondary, tokens.background),
              greaterThanOrEqualTo(4.5),
            );

            // When Match Cover Colors is off, global surfaces remain neutral
            // while playerDeepTone stays preserved from the active cover.
            if (!match) {
              expect(
                tokens.background,
                isDark
                    ? MyWaveBaseColors.darkBackground
                    : MyWaveBaseColors.lightBackground,
              );
              expect(tokens.playerDeepTone, pal.deepTone);
            }
          }
        }
      }
    });
  });

  group('AppSettingsCubit persistence & race-safe palette cancellation', () {
    test('persists Dark Mode, Match Cover Colors, PlayerStyle, and Quality across restarts', () async {
      final storage = InMemorySettingsStorage();
      final cubit1 = AppSettingsCubit(
        storage: storage,
        paletteService: CoverPaletteService(),
      );
      await cubit1.initialize();

      // Defaults: dark mode on, match cover on, cinema style
      expect(cubit1.state.settings.isDarkMode, isTrue);
      expect(cubit1.state.settings.matchCoverColors, isTrue);
      expect(cubit1.state.settings.playerStyle, PlayerStyle.cinema);

      await cubit1.setDarkMode(false);
      await cubit1.setMatchCoverColors(false);
      await cubit1.setPlayerStyle(PlayerStyle.cassette);
      await cubit1.setQualityPreference(AudioQualityPreference.lossless);
      await cubit1.addRecentSearch('Lagoon');
      await cubit1.toggleFavorite('trk_1001');
      await cubit1.close();

      // Restart with fresh cubit reading same storage
      final cubit2 = AppSettingsCubit(
        storage: storage,
        paletteService: CoverPaletteService(),
      );
      await cubit2.initialize();

      expect(cubit2.state.settings.isDarkMode, isFalse);
      expect(cubit2.state.settings.matchCoverColors, isFalse);
      expect(cubit2.state.settings.playerStyle, PlayerStyle.cassette);
      expect(cubit2.state.settings.qualityPreference, AudioQualityPreference.lossless);
      expect(cubit2.state.settings.recentSearches, ['Lagoon']);
      expect(cubit2.isFavorite('trk_1001'), isTrue);

      // Sign-out clears private user state
      await cubit2.clearPrivateSessionState();
      expect(cubit2.state.settings.recentSearches, isEmpty);
      expect(cubit2.state.settings.favoriteTrackIds, isEmpty);
      expect(cubit2.state.hasActiveTrack, isFalse);
      await cubit2.close();
    });

    test('rapid track switches discard stale late-arriving cover palettes', () async {
      final c1 = Completer<CoverPalette>();
      final c2 = Completer<CoverPalette>();
      final svc = _DelayedPaletteService({
        'https://img.test/a.png': c1,
        'https://img.test/b.png': c2,
      });
      final cubit = AppSettingsCubit(
        storage: InMemorySettingsStorage(),
        paletteService: svc,
      );

      final f1 = cubit.updateActiveTrackArtwork(
        trackId: 'trk_1',
        coverUrl: 'https://img.test/a.png',
      );
      final f2 = cubit.updateActiveTrackArtwork(
        trackId: 'trk_2',
        coverUrl: 'https://img.test/b.png',
      );

      // Track 2 resolves FIRST, then Track 1 resolves LATE
      c2.complete(CoverPalette.refEvergreen);
      await f2;
      expect(cubit.state.activeTrackId, 'trk_2');
      expect(cubit.state.activePalette, CoverPalette.refEvergreen);

      c1.complete(CoverPalette.refNeonSkyline);
      await f1;

      // Track 2 must STILL win!
      expect(cubit.state.activeTrackId, 'trk_2');
      expect(cubit.state.activePalette, CoverPalette.refEvergreen);
      await cubit.close();
    });
  });

  test('parseSyncedLrc parses timestamps and sorts lines', () {
    const raw = '''
[00:10.50] Second line
[00:02.10] First line
invalid line ignored
[01:05.00] Third line
''';
    final lines = parseSyncedLrc(raw);
    expect(lines.length, 3);
    expect(lines[0].text, 'First line');
    expect(lines[0].timestamp, const Duration(seconds: 2, milliseconds: 100));
    expect(lines[2].timestamp, const Duration(minutes: 1, seconds: 5));
  });
}
