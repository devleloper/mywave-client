import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Base design tokens from Figma FINAL / Claude.
class MyWaveBaseColors {
  // Dark tokens
  static const Color darkBackground = Color(0xFF101214);
  static const Color darkSurface = Color(0xFF1B1E21);
  static const Color darkNested = Color(0xFF262A2E);
  static const Color darkTextPrimary = Color(0xFFF7F9FA);
  static const Color darkTextSecondary = Color(0xFFABB4BA);
  static const Color darkAction = Color(0xFF36E0CE);
  static const Color darkOnAction = Color(0xFF062522);
  static const Color darkBorder = Color(0xFF34393D);
  static const Color darkHighlight = Color(0xFF163331);
  static const Color darkDanger = Color(0xFFFF888C);

  // Light tokens
  static const Color lightBackground = Color(0xFFF6F8F9);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightNested = Color(0xFFE4EAED);
  static const Color lightTextPrimary = Color(0xFF12191A);
  static const Color lightTextSecondary = Color(0xFF505E62);
  static const Color lightAction = Color(0xFF00776F);
  static const Color lightOnAction = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFD9E0E1);
  static const Color lightHighlight = Color(0xFFD3F2EF);
  static const Color lightDanger = Color(0xFFB92739);

  // Fallback dark tone for missing/monochrome/overexposed covers
  static const Color fallbackDeepTone = Color(0xFF293538);
}

/// Extracted color palette for the currently active track artwork.
@immutable
class CoverPalette {
  final Color base;
  final Color deepTone;
  final Color light;
  final Color accent;
  final bool isFallback;
  final String coverKey;

  const CoverPalette({
    required this.base,
    required this.deepTone,
    required this.light,
    required this.accent,
    this.isFallback = false,
    this.coverKey = '',
  });

  static const CoverPalette fallback = CoverPalette(
    base: MyWaveBaseColors.darkBackground,
    deepTone: MyWaveBaseColors.fallbackDeepTone,
    light: Color(0xFF14747A),
    accent: MyWaveBaseColors.darkAction,
    isFallback: true,
    coverKey: 'fallback',
  );

  // Reference test palettes from Figma FINAL / Claude (used for visual tests only).
  static const CoverPalette refMidnightSignals = CoverPalette(
    base: Color(0xFF071119),
    deepTone: Color(0xFF144050),
    light: Color(0xFF047F88),
    accent: Color(0xFF83E8D3),
    coverKey: 'ref:midnight_signals',
  );
  static const CoverPalette refNeonSkyline = CoverPalette(
    base: Color(0xFF140B17),
    deepTone: Color(0xFF531735),
    light: Color(0xFFB72966),
    accent: Color(0xFFFF9C9D),
    coverKey: 'ref:neon_skyline',
  );
  static const CoverPalette refSolarEchoes = CoverPalette(
    base: Color(0xFF180F0D),
    deepTone: Color(0xFF532315),
    light: Color(0xFFBA5720),
    accent: Color(0xFFFFC479),
    coverKey: 'ref:solar_echoes',
  );
  static const CoverPalette refArcticWaves = CoverPalette(
    base: Color(0xFF090F20),
    deepTone: Color(0xFF243963),
    light: Color(0xFF486DBA),
    accent: Color(0xFFA5CDFF),
    coverKey: 'ref:arctic_waves',
  );
  static const CoverPalette refAfterglow = CoverPalette(
    base: Color(0xFF130B20),
    deepTone: Color(0xFF472464),
    light: Color(0xFF9C34C7),
    accent: Color(0xFFDDABFF),
    coverKey: 'ref:afterglow',
  );
  static const CoverPalette refEvergreen = CoverPalette(
    base: Color(0xFF071511),
    deepTone: Color(0xFF163E31),
    light: Color(0xFF4B832D),
    accent: Color(0xFFB4DE91),
    coverKey: 'ref:evergreen',
  );

  static CoverPalette lerp(CoverPalette a, CoverPalette b, double t) {
    return CoverPalette(
      base: Color.lerp(a.base, b.base, t) ?? b.base,
      deepTone: Color.lerp(a.deepTone, b.deepTone, t) ?? b.deepTone,
      light: Color.lerp(a.light, b.light, t) ?? b.light,
      accent: Color.lerp(a.accent, b.accent, t) ?? b.accent,
      isFallback: t < 0.5 ? a.isFallback : b.isFallback,
      coverKey: t < 0.5 ? a.coverKey : b.coverKey,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CoverPalette &&
      other.base == base &&
      other.deepTone == deepTone &&
      other.light == light &&
      other.accent == accent &&
      other.isFallback == isFallback &&
      other.coverKey == coverKey;

  @override
  int get hashCode =>
      Object.hash(base, deepTone, light, accent, isFallback, coverKey);
}

/// WCAG 2.1 contrast ratio calculation between two opaque colors.
double wcagContrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

/// Picks highest-contrast foreground (`darkOnAction` vs `white`) for a button fill.
Color bestForegroundOn(Color background) {
  const darkCandidate = Color(0xFF071B1E);
  const lightCandidate = Color(0xFFFFFFFF);
  return wcagContrastRatio(darkCandidate, background) >=
          wcagContrastRatio(lightCandidate, background)
      ? darkCandidate
      : lightCandidate;
}

/// Adjusts lightness of [fg] until it satisfies [minRatio] against [bg].
Color ensureMinContrast(Color fg, Color bg, double minRatio) {
  if (wcagContrastRatio(fg, bg) >= minRatio) return fg;
  final hsl = HSLColor.fromColor(fg);
  final bgLum = bg.computeLuminance();
  final lighten = bgLum < 0.35;
  for (var step = 1; step <= 16; step++) {
    final delta = step * 0.05;
    final nextL = (lighten ? hsl.lightness + delta : hsl.lightness - delta)
        .clamp(0.05, 0.96);
    final candidate = hsl.withLightness(nextL).toColor();
    if (wcagContrastRatio(candidate, bg) >= minRatio) {
      return candidate;
    }
  }
  return bestForegroundOn(bg);
}

/// ThemeExtension carrying exact semantic tokens for all four combinations:
/// (Dark / Light) × (Match cover colors on / off).
@immutable
class MyWaveThemeTokens extends ThemeExtension<MyWaveThemeTokens> {
  final bool isDark;
  final bool matchCoverColors;
  final CoverPalette coverPalette;

  final Color background;
  final Color surface;
  final Color nestedSurface;
  final Color glassSurface;
  final Color glassBorder;
  final Color textPrimary;
  final Color textSecondary;
  final Color action;
  final Color onAction;
  final Color border;
  final Color highlight;
  final Color danger;

  // Ambient screen wash colors (neutral when matchCoverColors == false)
  final Color ambientTop;
  final Color ambientBase;
  final Color ambientBottom;
  final Color reflectedLight;

  // Player & mini-player cover colors (preserved even when matchCoverColors == false)
  final Color playerAccent;
  final Color playerOnAccent;
  final Color playerDeepTone;
  final Color playerBase;
  final Color playerLight;

  const MyWaveThemeTokens({
    required this.isDark,
    required this.matchCoverColors,
    required this.coverPalette,
    required this.background,
    required this.surface,
    required this.nestedSurface,
    required this.glassSurface,
    required this.glassBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.action,
    required this.onAction,
    required this.border,
    required this.highlight,
    required this.danger,
    required this.ambientTop,
    required this.ambientBase,
    required this.ambientBottom,
    required this.reflectedLight,
    required this.playerAccent,
    required this.playerOnAccent,
    required this.playerDeepTone,
    required this.playerBase,
    required this.playerLight,
  });

  factory MyWaveThemeTokens.resolve({
    required bool isDark,
    required bool matchCoverColors,
    required CoverPalette palette,
    bool hasActiveTrack = false,
  }) {
    final effectivePalette = hasActiveTrack ? palette : CoverPalette.fallback;
    final adaptGlobal = matchCoverColors && hasActiveTrack && !effectivePalette.isFallback;

    final playerAccent = ensureMinContrast(
      effectivePalette.accent,
      effectivePalette.base,
      3.2,
    );
    final playerOnAccent = bestForegroundOn(playerAccent);

    if (isDark) {
      final bg = adaptGlobal ? effectivePalette.base : MyWaveBaseColors.darkBackground;
      final surf = adaptGlobal
          ? Color.lerp(MyWaveBaseColors.darkSurface, effectivePalette.deepTone, 0.34)!
          : MyWaveBaseColors.darkSurface;
      final nested = adaptGlobal
          ? Color.lerp(MyWaveBaseColors.darkNested, effectivePalette.deepTone, 0.42)!
          : MyWaveBaseColors.darkNested;
      final act = adaptGlobal ? playerAccent : MyWaveBaseColors.darkAction;
      final onAct = bestForegroundOn(act);
      final textPri = ensureMinContrast(MyWaveBaseColors.darkTextPrimary, bg, 4.5);
      final textSec = ensureMinContrast(
        adaptGlobal
            ? Color.lerp(MyWaveBaseColors.darkTextSecondary, effectivePalette.accent, 0.14)!
            : MyWaveBaseColors.darkTextSecondary,
        bg,
        4.5,
      );

      return MyWaveThemeTokens(
        isDark: true,
        matchCoverColors: matchCoverColors,
        coverPalette: effectivePalette,
        background: bg,
        surface: surf,
        nestedSurface: nested,
        glassSurface: adaptGlobal
            ? Color.lerp(effectivePalette.base, effectivePalette.deepTone, 0.48)!
                .withValues(alpha: 0.72)
            : MyWaveBaseColors.darkSurface.withValues(alpha: 0.85),
        glassBorder: Colors.white.withValues(alpha: adaptGlobal ? 0.14 : 0.10),
        textPrimary: textPri,
        textSecondary: textSec,
        action: act,
        onAction: onAct,
        border: adaptGlobal
            ? Color.lerp(MyWaveBaseColors.darkBorder, effectivePalette.light, 0.25)!
            : MyWaveBaseColors.darkBorder,
        highlight: adaptGlobal
            ? Color.lerp(effectivePalette.base, effectivePalette.light, 0.28)!
            : MyWaveBaseColors.darkHighlight,
        danger: MyWaveBaseColors.darkDanger,
        ambientTop: adaptGlobal ? effectivePalette.deepTone : MyWaveBaseColors.darkBackground,
        ambientBase: bg,
        ambientBottom: adaptGlobal
            ? effectivePalette.deepTone.withValues(alpha: 0.88)
            : MyWaveBaseColors.darkBackground,
        reflectedLight: adaptGlobal
            ? effectivePalette.light.withValues(alpha: 0.34)
            : Colors.transparent,
        playerAccent: playerAccent,
        playerOnAccent: playerOnAccent,
        playerDeepTone: effectivePalette.deepTone,
        playerBase: effectivePalette.base,
        playerLight: effectivePalette.light,
      );
    }

    // Light theme: 8–16% tint blended onto white when matchCoverColors is active.
    final bg = adaptGlobal
        ? Color.lerp(Colors.white, effectivePalette.light, 0.13)!
        : MyWaveBaseColors.lightBackground;
    final surf = adaptGlobal
        ? Color.lerp(Colors.white, effectivePalette.light, 0.06)!
        : MyWaveBaseColors.lightSurface;
    final nested = adaptGlobal
        ? Color.lerp(MyWaveBaseColors.lightNested, effectivePalette.light, 0.15)!
        : MyWaveBaseColors.lightNested;
    final lightAction = adaptGlobal
        ? ensureMinContrast(effectivePalette.light, surf, 4.5)
        : MyWaveBaseColors.lightAction;
    final onAct = bestForegroundOn(lightAction);
    final textPri = ensureMinContrast(MyWaveBaseColors.lightTextPrimary, bg, 4.5);
    final textSec = ensureMinContrast(MyWaveBaseColors.lightTextSecondary, bg, 4.5);

    return MyWaveThemeTokens(
      isDark: false,
      matchCoverColors: matchCoverColors,
      coverPalette: effectivePalette,
      background: bg,
      surface: surf,
      nestedSurface: nested,
      glassSurface: surf.withValues(alpha: 0.90),
      glassBorder: (adaptGlobal
              ? Color.lerp(MyWaveBaseColors.lightBorder, effectivePalette.light, 0.22)!
              : MyWaveBaseColors.lightBorder)
          .withValues(alpha: 0.9),
      textPrimary: textPri,
      textSecondary: textSec,
      action: lightAction,
      onAction: onAct,
      border: adaptGlobal
          ? Color.lerp(MyWaveBaseColors.lightBorder, effectivePalette.light, 0.20)!
          : MyWaveBaseColors.lightBorder,
      highlight: adaptGlobal
          ? Color.lerp(Colors.white, effectivePalette.light, 0.20)!
          : MyWaveBaseColors.lightHighlight,
      danger: MyWaveBaseColors.lightDanger,
      ambientTop: adaptGlobal
          ? Color.lerp(Colors.white, effectivePalette.light, 0.18)!
          : MyWaveBaseColors.lightBackground,
      ambientBase: bg,
      ambientBottom: adaptGlobal
          ? Color.lerp(Colors.white, effectivePalette.light, 0.14)!
          : MyWaveBaseColors.lightBackground,
      reflectedLight: adaptGlobal
          ? effectivePalette.accent.withValues(alpha: 0.18)
          : Colors.transparent,
      playerAccent: playerAccent,
      playerOnAccent: playerOnAccent,
      playerDeepTone: effectivePalette.deepTone,
      playerBase: effectivePalette.base,
      playerLight: effectivePalette.light,
    );
  }

  @override
  MyWaveThemeTokens copyWith({
    bool? isDark,
    bool? matchCoverColors,
    CoverPalette? coverPalette,
    Color? background,
    Color? surface,
    Color? nestedSurface,
    Color? glassSurface,
    Color? glassBorder,
    Color? textPrimary,
    Color? textSecondary,
    Color? action,
    Color? onAction,
    Color? border,
    Color? highlight,
    Color? danger,
    Color? ambientTop,
    Color? ambientBase,
    Color? ambientBottom,
    Color? reflectedLight,
    Color? playerAccent,
    Color? playerOnAccent,
    Color? playerDeepTone,
    Color? playerBase,
    Color? playerLight,
  }) {
    return MyWaveThemeTokens(
      isDark: isDark ?? this.isDark,
      matchCoverColors: matchCoverColors ?? this.matchCoverColors,
      coverPalette: coverPalette ?? this.coverPalette,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      nestedSurface: nestedSurface ?? this.nestedSurface,
      glassSurface: glassSurface ?? this.glassSurface,
      glassBorder: glassBorder ?? this.glassBorder,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      action: action ?? this.action,
      onAction: onAction ?? this.onAction,
      border: border ?? this.border,
      highlight: highlight ?? this.highlight,
      danger: danger ?? this.danger,
      ambientTop: ambientTop ?? this.ambientTop,
      ambientBase: ambientBase ?? this.ambientBase,
      ambientBottom: ambientBottom ?? this.ambientBottom,
      reflectedLight: reflectedLight ?? this.reflectedLight,
      playerAccent: playerAccent ?? this.playerAccent,
      playerOnAccent: playerOnAccent ?? this.playerOnAccent,
      playerDeepTone: playerDeepTone ?? this.playerDeepTone,
      playerBase: playerBase ?? this.playerBase,
      playerLight: playerLight ?? this.playerLight,
    );
  }

  @override
  MyWaveThemeTokens lerp(ThemeExtension<MyWaveThemeTokens>? other, double t) {
    if (other is! MyWaveThemeTokens) return this;
    return MyWaveThemeTokens(
      isDark: t < 0.5 ? isDark : other.isDark,
      matchCoverColors: t < 0.5 ? matchCoverColors : other.matchCoverColors,
      coverPalette: CoverPalette.lerp(coverPalette, other.coverPalette, t),
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      nestedSurface: Color.lerp(nestedSurface, other.nestedSurface, t)!,
      glassSurface: Color.lerp(glassSurface, other.glassSurface, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      action: Color.lerp(action, other.action, t)!,
      onAction: Color.lerp(onAction, other.onAction, t)!,
      border: Color.lerp(border, other.border, t)!,
      highlight: Color.lerp(highlight, other.highlight, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      ambientTop: Color.lerp(ambientTop, other.ambientTop, t)!,
      ambientBase: Color.lerp(ambientBase, other.ambientBase, t)!,
      ambientBottom: Color.lerp(ambientBottom, other.ambientBottom, t)!,
      reflectedLight: Color.lerp(reflectedLight, other.reflectedLight, t)!,
      playerAccent: Color.lerp(playerAccent, other.playerAccent, t)!,
      playerOnAccent: Color.lerp(playerOnAccent, other.playerOnAccent, t)!,
      playerDeepTone: Color.lerp(playerDeepTone, other.playerDeepTone, t)!,
      playerBase: Color.lerp(playerBase, other.playerBase, t)!,
      playerLight: Color.lerp(playerLight, other.playerLight, t)!,
    );
  }
}

extension MyWaveThemeContext on BuildContext {
  MyWaveThemeTokens get mw =>
      Theme.of(this).extension<MyWaveThemeTokens>() ??
      MyWaveThemeTokens.resolve(
        isDark: Theme.of(this).brightness == Brightness.dark,
        matchCoverColors: true,
        palette: CoverPalette.fallback,
      );
}
