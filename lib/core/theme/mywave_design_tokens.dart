import 'package:flutter/material.dart';

/// Centralized structural design tokens for MyWave.
/// Eliminates hardcoded magic numbers for spacing, radii, blur, opacity,
/// icon sizes, elevation, and responsive breakpoints.
class MyWaveSpacing {
  MyWaveSpacing._();
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 44;
}

class MyWaveRadius {
  MyWaveRadius._();
  static const double xs = 6;
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 24;
  static const double sheet = 26;
  static const double pill = 999;

  static final BorderRadius allSm = BorderRadius.circular(sm);
  static final BorderRadius allMd = BorderRadius.circular(md);
  static final BorderRadius allLg = BorderRadius.circular(lg);
  static final BorderRadius allXl = BorderRadius.circular(xl);
  static final BorderRadius allPill = BorderRadius.circular(pill);
}

class MyWaveBlur {
  MyWaveBlur._();
  static const double subtle = 12;
  static const double surface = 20;
  static const double hero = 32;
  static const double ambient = 48;
}

class MyWaveOpacity {
  MyWaveOpacity._();
  static const double disabled = 0.42;
  static const double subtleBorder = 0.12;
  static const double hoverSurface = 0.08;
  static const double pressedSurface = 0.14;
  static const double secondaryText = 0.72;
  static const double scrim = 0.58;
}

class MyWaveIconSize {
  MyWaveIconSize._();
  static const double xs = 16;
  static const double sm = 18;
  static const double md = 22;
  static const double lg = 26;
  static const double xl = 34;
}

class MyWaveBreakpoints {
  MyWaveBreakpoints._();
  static const double mobileMax = 699;
  static const double compactRailMax = 1159;
  static const double wideDesktop = 1160;
  static const double desktopStage = 820;

  static bool isMobile(double width) => width <= mobileMax;
  static bool isCompactRail(double width) =>
      width > mobileMax && width <= compactRailMax;
  static bool isFullDesktop(double width) => width >= wideDesktop;

  static double horizontalPadding(double width) {
    if (width >= wideDesktop) return MyWaveSpacing.xxxl;
    if (width <= 370) return MyWaveSpacing.md;
    return MyWaveSpacing.lg;
  }
}

class MyWaveElevation {
  MyWaveElevation._();

  static List<BoxShadow> soft(bool isDark) => [
    BoxShadow(
      color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.08),
      blurRadius: 20,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> hero(bool isDark) => [
    BoxShadow(
      color: Colors.black.withValues(alpha: isDark ? 0.52 : 0.16),
      blurRadius: 36,
      offset: const Offset(0, 16),
    ),
  ];
}
