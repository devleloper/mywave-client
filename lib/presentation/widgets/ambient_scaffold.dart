import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/theme/mywave_tokens.dart';

/// Full-bleed ambient wash + reflected light background layer matching Figma FINAL / Claude.
/// Driven directly by the root AnimatedTheme controller so surfaces and ambient layers
/// transition in lockstep without stacked double-animations.
class MyWaveAmbientBackground extends StatelessWidget {
  final Widget child;
  final bool forceCoverTint;

  const MyWaveAmbientBackground({
    super.key,
    required this.child,
    this.forceCoverTint = false,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;

    final topColor = forceCoverTint ? mw.playerDeepTone : mw.ambientTop;
    final baseColor = forceCoverTint ? mw.playerBase : mw.ambientBase;
    final bottomColor = forceCoverTint
        ? mw.playerDeepTone.withValues(alpha: 0.88)
        : mw.ambientBottom;
    final lightColor = forceCoverTint
        ? mw.playerLight.withValues(alpha: 0.36)
        : mw.reflectedLight;

    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.0, 0.56, 0.75, 1.0],
              colors: [topColor, baseColor, baseColor, bottomColor],
            ),
          ),
        ),
        if (lightColor.a > 0)
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  stops: const [0.0, 0.75],
                  colors: [lightColor, lightColor.withValues(alpha: 0.0)],
                ),
              ),
            ),
          ),
        child,
      ],
    );
  }
}

/// Translucent card surface that degrades cleanly to opaque surfaces under Reduce Transparency.
class MyWaveGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final BorderRadius borderRadius;
  final Color? color;
  final Color? borderColor;
  final bool enableBlur;

  const MyWaveGlassCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.color,
    this.borderColor,
    this.enableBlur = false,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final reduceTransparency = MediaQuery.highContrastOf(context);
    final fill = reduceTransparency
        ? (mw.isDark
            ? MyWaveBaseColors.darkSurface
            : MyWaveBaseColors.lightSurface)
        : (color ?? mw.glassSurface);

    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: borderRadius,
        border: Border.all(color: borderColor ?? mw.glassBorder, width: 1),
      ),
      child: child,
    );

    if (!enableBlur || reduceTransparency) return box;
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: box,
      ),
    );
  }
}

/// Figma-accurate pill toggle switch with 180ms thumb motion and full semantics.
class MyWaveSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String semanticLabel;

  const MyWaveSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final trackColor = value
        ? mw.action
        : (mw.isDark ? const Color(0xFF34393D) : const Color(0xFFD5DCDE));
    final thumbColor = value
        ? (mw.isDark ? const Color(0xFF0A1D20) : Colors.white)
        : (mw.isDark ? const Color(0xFFE7ECEF) : Colors.white);

    return Semantics(
      toggled: value,
      label: semanticLabel,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 50, minHeight: 44),
          child: Center(
            child: AnimatedContainer(
              duration: reduceMotion
                  ? const Duration(milliseconds: 80)
                  : const Duration(milliseconds: 180),
              curve: const Cubic(0.2, 0, 0, 1),
              width: 48,
              height: 28,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: trackColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: AnimatedAlign(
                duration: reduceMotion
                    ? const Duration(milliseconds: 80)
                    : const Duration(milliseconds: 180),
                curve: const Cubic(0.2, 0, 0, 1),
                alignment:
                    value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: thumbColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Safe artwork renderer with deterministic fallback for missing/offline images.
class MyWaveCoverArtwork extends StatelessWidget {
  final String? url;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final BoxFit fit;
  final bool circular;

  const MyWaveCoverArtwork({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
    this.fit = BoxFit.cover,
    this.circular = false,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final placeholder = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [mw.playerDeepTone, mw.playerBase],
        ),
      ),
      child: Icon(
        Icons.music_note_rounded,
        color: mw.playerAccent.withValues(alpha: 0.75),
        size: ((width ?? 48) * 0.42).clamp(16, 48),
      ),
    );

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheW = (width != null && width!.isFinite && width! > 0)
        ? (width! * dpr).round().clamp(64, 1024)
        : null;
    final cacheH = (height != null && height!.isFinite && height! > 0)
        ? (height! * dpr).round().clamp(64, 1024)
        : null;

    final imageWidget = (url != null && url!.isNotEmpty)
        ? CachedNetworkImage(
            imageUrl: url!,
            width: width,
            height: height,
            memCacheWidth: cacheW,
            memCacheHeight: cacheH,
            fadeInDuration: const Duration(milliseconds: 100),
            fit: fit,
            placeholder: (_, _) => placeholder,
            errorWidget: (_, _, _) => placeholder,
          )
        : placeholder;

    if (circular) {
      return ClipOval(child: imageWidget);
    }
    return ClipRRect(borderRadius: borderRadius, child: imageWidget);
  }
}

/// Adaptive vector MyWave brand icon that responds smoothly to Dark/Light mode
/// and Match Cover Colors (mirrors Apple Icon Composer Default, Dark & Tinted looks).
class MyWaveBrandIcon extends StatelessWidget {
  final double size;
  final double borderRadius;
  final bool forceSignatureTheme;

  const MyWaveBrandIcon({
    super.key,
    this.size = 38,
    this.borderRadius = 10,
    this.forceSignatureTheme = false,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final useCoverPalette = !forceSignatureTheme && mw.matchCoverColors;
    final isDark = forceSignatureTheme || mw.isDark;

    final Color bgTop;
    final Color bgBottom;
    final Color borderColor;
    final Color? waveTint;

    if (isDark) {
      if (useCoverPalette) {
        bgTop = Color.lerp(mw.playerDeepTone, mw.playerBase, 0.25)!;
        bgBottom = Color.lerp(mw.playerBase, Colors.black, 0.22)!;
        borderColor = mw.playerAccent.withValues(alpha: 0.34);
        waveTint = mw.playerAccent;
      } else {
        bgTop = const Color(0xFF14353C);
        bgBottom = const Color(0xFF09181D);
        borderColor = const Color(0xFF36E0CE).withValues(alpha: 0.32);
        waveTint = const Color(0xFF36E0CE);
      }
    } else {
      if (useCoverPalette) {
        bgTop = Colors.white;
        bgBottom = Color.lerp(Colors.white, mw.playerAccent, 0.30)!;
        borderColor = mw.action.withValues(alpha: 0.24);
        waveTint = mw.action;
      } else {
        bgTop = Colors.white;
        bgBottom = const Color(0xFFACF2E7);
        borderColor = const Color(0xFFD9E0E1);
        waveTint = null; // Original Lagoon gradient
      }
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: const Cubic(0.4, 0, 0.2, 1),
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bgTop, bgBottom],
        ),
        border: Border.all(color: borderColor, width: 0.9),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: mw.isDark ? 0.32 : 0.10),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius - 0.5),
        child: Stack(
          fit: StackFit.expand,
          children: [
            SvgPicture.asset(
              'assets/brand/icon_waves.svg',
              fit: BoxFit.cover,
              colorFilter: waveTint != null
                  ? ColorFilter.mode(waveTint, BlendMode.srcIn)
                  : null,
            ),
            // Subtle top glass specular highlight matching Liquid Glass icon
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.42],
                    colors: [
                      Colors.white.withValues(alpha: mw.isDark ? 0.14 : 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Animated 4-bar equalizer icon used in the "Now playing" spotlight pill.
class EqualizerBarsIcon extends StatelessWidget {
  final Color color;
  final double size;

  const EqualizerBarsIcon({
    super.key,
    required this.color,
    this.size = 14,
  });

  @override
  Widget build(BuildContext context) {
    final heights = [0.55, 1.0, 0.72, 0.44];
    return SizedBox(
      width: size,
      height: size,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: heights
            .map(
              (h) => Container(
                width: 2,
                height: size * h,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

String formatDuration(Duration d) {
  final totalSeconds = d.inSeconds.clamp(0, 359999);
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}
