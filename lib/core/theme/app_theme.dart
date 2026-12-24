import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'mywave_motion.dart';
import 'mywave_tokens.dart';

class AppTheme {
  static const Color tiffanyBlue = MyWaveBaseColors.darkAction;
  static const Color backgroundDark = MyWaveBaseColors.darkBackground;
  static const Color surfaceDark = MyWaveBaseColors.darkSurface;

  static const Color backgroundLight = MyWaveBaseColors.lightBackground;
  static const Color surfaceLight = MyWaveBaseColors.lightSurface;
  static const Color textLight = MyWaveBaseColors.lightTextPrimary;

  static TextStyle _manrope(
    double size,
    FontWeight weight,
    Color color, {
    double? height,
    double? letterSpacing,
  }) {
    if (!GoogleFonts.config.allowRuntimeFetching) {
      return TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
    }
    try {
      return GoogleFonts.manrope(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
    } catch (_) {
      return TextStyle(
        fontFamily: 'Manrope',
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
    }
  }

  static TextTheme _buildTextTheme(TextTheme base, MyWaveThemeTokens tokens) {
    final p = tokens.textPrimary;
    final s = tokens.textSecondary;
    return base.copyWith(
      displayLarge: _manrope(52, FontWeight.w800, p, letterSpacing: -1.5),
      displayMedium: _manrope(40, FontWeight.w800, p, letterSpacing: -1.2),
      displaySmall: _manrope(30, FontWeight.w800, p, letterSpacing: -0.9),
      headlineLarge: _manrope(30, FontWeight.w800, p, letterSpacing: -0.8),
      headlineMedium: _manrope(22, FontWeight.w700, p, letterSpacing: -0.4),
      headlineSmall: _manrope(18, FontWeight.w700, p, letterSpacing: -0.2),
      titleLarge: _manrope(18, FontWeight.w700, p),
      titleMedium: _manrope(16, FontWeight.w700, p, letterSpacing: -0.15),
      titleSmall: _manrope(15, FontWeight.w600, p),
      bodyLarge: _manrope(16, FontWeight.w500, p),
      bodyMedium: _manrope(14, FontWeight.w500, p),
      bodySmall: _manrope(12, FontWeight.w500, s),
      labelLarge: _manrope(15, FontWeight.w700, p),
      labelMedium: _manrope(14, FontWeight.w600, s),
      labelSmall: _manrope(12, FontWeight.w600, s),
    );
  }

  static ThemeData buildTheme({
    required bool isDark,
    required bool matchCoverColors,
    required CoverPalette coverPalette,
    bool hasActiveTrack = false,
  }) {
    final tokens = MyWaveThemeTokens.resolve(
      isDark: isDark,
      matchCoverColors: matchCoverColors,
      palette: coverPalette,
      hasActiveTrack: hasActiveTrack,
    );

    final base = isDark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
    final scheme = isDark
        ? ColorScheme.dark(
            primary: tokens.action,
            onPrimary: tokens.onAction,
            secondary: tokens.playerAccent,
            onSecondary: tokens.playerOnAccent,
            surface: tokens.surface,
            onSurface: tokens.textPrimary,
            error: tokens.danger,
            outline: tokens.border,
          )
        : ColorScheme.light(
            primary: tokens.action,
            onPrimary: tokens.onAction,
            secondary: tokens.playerAccent,
            onSecondary: tokens.playerOnAccent,
            surface: tokens.surface,
            onSurface: tokens.textPrimary,
            error: tokens.danger,
            outline: tokens.border,
          );

    return base.copyWith(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primaryColor: tokens.action,
      scaffoldBackgroundColor: tokens.background,
      colorScheme: scheme,
      textTheme: _buildTextTheme(base.textTheme, tokens),
      dividerColor: tokens.border,
      // Eliminate all default Material ripple, ink splash, and highlight effects.
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: tokens.action.withValues(alpha: 0.28),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: MyWavePageTransitionsBuilder(),
          TargetPlatform.iOS: MyWavePageTransitionsBuilder(),
          TargetPlatform.macOS: MyWavePageTransitionsBuilder(),
          TargetPlatform.linux: MyWavePageTransitionsBuilder(),
          TargetPlatform.windows: MyWavePageTransitionsBuilder(),
        },
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.all(4),
        radius: const Radius.circular(4),
        thumbColor: WidgetStateProperty.all(
          tokens.textSecondary.withValues(alpha: 0.28),
        ),
        trackColor: WidgetStateProperty.all(Colors.transparent),
        trackBorderColor: WidgetStateProperty.all(Colors.transparent),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: tokens.surface.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: tokens.glassBorder),
        ),
        textStyle: TextStyle(
          color: tokens.textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        waitDuration: const Duration(milliseconds: 450),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: tokens.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      extensions: [tokens],
    );
  }

  static ThemeData get darkTheme => buildTheme(
    isDark: true,
    matchCoverColors: true,
    coverPalette: CoverPalette.fallback,
  );

  static ThemeData get lightTheme => buildTheme(
    isDark: false,
    matchCoverColors: true,
    coverPalette: CoverPalette.fallback,
  );
}
