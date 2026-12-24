import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../presentation/features/player/view/audio_player_screen.dart';
import '../../presentation/features/profile/view/player_style_screen.dart';
import '../theme/mywave_motion.dart';

/// Coordinates full-screen player overlays, style picker, and navigation from
/// player/modals back to GoRouter shell routes without interrupting playback
/// or leaving stuck overlay routes on the root navigator.
class PlayerNavigationCoordinator {
  PlayerNavigationCoordinator._();

  static const String playerRouteName = '/mywave_player_overlay';
  static const String stylePickerRouteName = '/mywave_style_picker_overlay';

  static bool _isPlayerRouteOpen = false;
  static bool _isTransitioning = false;

  static bool get isPlayerOpen => _isPlayerRouteOpen;

  /// Opens the full-screen player once, preventing duplicate pushes on rapid taps.
  static Future<void> openPlayer(BuildContext context) async {
    if (_isPlayerRouteOpen || _isTransitioning || !context.mounted) return;
    _isTransitioning = true;
    _isPlayerRouteOpen = true;

    final reduce = MyWaveMotion.isReduced(context);
    try {
      await Navigator.of(context, rootNavigator: true).push<void>(
        PageRouteBuilder<void>(
          settings: const RouteSettings(name: playerRouteName),
          opaque: false,
          transitionDuration: reduce
              ? MyWaveMotion.reduced
              : MyWaveMotion.playerExpand,
          reverseTransitionDuration: reduce
              ? MyWaveMotion.reduced
              : MyWaveMotion.playerCollapse,
          pageBuilder: (ctx, animation, secondaryAnimation) =>
              AudioPlayerScreen(routeAnimation: animation),
          transitionsBuilder: (ctx, animation, secondaryAnimation, child) {
            if (reduce) {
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
                  begin: const Offset(0, 0.07),
                  end: Offset.zero,
                ).animate(curved),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
                  child: child,
                ),
              ),
            );
          },
        ),
      );
    } finally {
      _isPlayerRouteOpen = false;
      _isTransitioning = false;
    }
  }

  /// Opens the Player Style selector using custom fluid motion (no MaterialPageRoute).
  static Future<void> openStylePicker(
    BuildContext context, {
    bool reopenPlayerOnApply = false,
  }) async {
    if (!context.mounted) return;
    final rootNav = Navigator.of(context, rootNavigator: true);
    await rootNav.push<void>(
      buildMyWavePageRoute<void>(
        settings: const RouteSettings(name: stylePickerRouteName),
        builder: (ctx) => PlayerStyleScreen(
          onStyleApplied: reopenPlayerOnApply
              ? () {
                  if (context.mounted) {
                    openPlayer(context);
                  }
                }
              : null,
        ),
      ),
    );
  }

  /// Dismisses all root overlays (modals, sheets, full-screen player) synchronously
  /// and pushes [location] onto GoRouter without touching AudioPlayerBloc playback.
  static void dismissOverlaysAndPush(BuildContext context, String location) {
    final router = GoRouter.of(context);
    final rootNav = Navigator.of(context, rootNavigator: true);

    // Pop any active modal sheets, dialogs, style picker, and full-screen player
    // cleanly down to the GoRouter shell route — no Future.delayed hacks.
    rootNav.popUntil((route) => route.isFirst);
    _isPlayerRouteOpen = false;
    _isTransitioning = false;

    final currentLocation = router.routerDelegate.currentConfiguration.uri
        .toString();
    if (currentLocation == location) {
      return;
    }
    router.push(location);
  }

  /// Dismisses all root overlays and switches to a top-level shell tab via `go`.
  static void dismissOverlaysAndGo(BuildContext context, String location) {
    final router = GoRouter.of(context);
    final rootNav = Navigator.of(context, rootNavigator: true);
    rootNav.popUntil((route) => route.isFirst);
    _isPlayerRouteOpen = false;
    _isTransitioning = false;
    router.go(location);
  }

  /// Resets internal guard state (for widget tests).
  static void resetForTesting() {
    _isPlayerRouteOpen = false;
    _isTransitioning = false;
  }
}
