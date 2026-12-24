import 'package:flutter/material.dart';

/// Centralized MyWave Motion System.
/// Provides critically damped springs, fluid deceleration curves, standardized
/// timing tiers (80ms–1200ms), and automatic Reduce Motion adaptation.
class MyWaveMotion {
  MyWaveMotion._();

  // Standardized timing tiers
  static const Duration press = Duration(milliseconds: 110);
  static const Duration hover = Duration(milliseconds: 150);
  static const Duration micro = Duration(milliseconds: 185);
  static const Duration component = Duration(milliseconds: 260);
  static const Duration page = Duration(milliseconds: 340);
  static const Duration playerExpand = Duration(milliseconds: 420);
  static const Duration playerCollapse = Duration(milliseconds: 310);
  static const Duration ambient = Duration(milliseconds: 820);
  static const Duration reduced = Duration(milliseconds: 90);

  // Fluid easing curves (Apple HIG / Breeze inspired)
  static const Curve easeOutFluid = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve easeInOutFluid = Cubic(0.4, 0.0, 0.2, 1.0);
  static const Curve easeOutDecel = Cubic(0.16, 1.0, 0.3, 1.0);
  static const Curve easeInExit = Cubic(0.4, 0.0, 1.0, 1.0);

  // Critically damped springs for gesture-driven physics
  static const SpringDescription springGentle = SpringDescription(
    mass: 1.0,
    stiffness: 320.0,
    damping: 34.0,
  );

  static const SpringDescription springSnappy = SpringDescription(
    mass: 1.0,
    stiffness: 460.0,
    damping: 38.0,
  );

  static const SpringDescription springSheet = SpringDescription(
    mass: 1.0,
    stiffness: 280.0,
    damping: 32.0,
  );

  /// Resolves [duration] respecting the OS Reduce Motion setting.
  static Duration resolve(BuildContext context, Duration duration) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return duration < reduced ? duration : reduced;
    }
    return duration;
  }

  /// Resolves whether expressive motion should run.
  static bool isReduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);
}

/// Custom fluid page transition builder eliminating standard Material slide/zoom transitions.
class MyWavePageTransitionsBuilder extends PageTransitionsBuilder {
  const MyWavePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MyWaveMotion.isReduced(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    final curved = CurvedAnimation(
      parent: animation,
      curve: MyWaveMotion.easeOutFluid,
      reverseCurve: MyWaveMotion.easeInExit,
    );
    return FadeTransition(
      opacity: Tween<double>(begin: 0.0, end: 1.0).animate(curved),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.035, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// Helper for building custom non-Material modal/overlay routes with smooth spring-like curves.
PageRouteBuilder<T> buildMyWavePageRoute<T>({
  required WidgetBuilder builder,
  bool opaque = true,
  Duration? duration,
  Duration? reverseDuration,
  Offset beginOffset = const Offset(0.04, 0),
  RouteSettings? settings,
}) {
  return PageRouteBuilder<T>(
    settings: settings,
    opaque: opaque,
    transitionDuration: duration ?? MyWaveMotion.page,
    reverseTransitionDuration: reverseDuration ?? MyWaveMotion.component,
    pageBuilder: (ctx, animation, secondaryAnimation) => builder(ctx),
    transitionsBuilder: (ctx, animation, secondaryAnimation, child) {
      if (MyWaveMotion.isReduced(ctx)) {
        return FadeTransition(opacity: animation, child: child);
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: MyWaveMotion.easeOutFluid,
        reverseCurve: MyWaveMotion.easeInExit,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: beginOffset,
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}
