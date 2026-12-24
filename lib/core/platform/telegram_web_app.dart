import 'package:flutter/widgets.dart';

import 'telegram_web_app_stub.dart'
    if (dart.library.js_interop) 'telegram_web_app_web.dart'
    as impl;

/// Safe cross-platform abstraction over the Telegram Mini Apps WebApp JS SDK.
/// Degrades cleanly to no-op on native mobile/desktop and standard web browsers.
class TelegramWebAppBridge {
  TelegramWebAppBridge._();

  static bool get isTelegramMiniApp => impl.isTelegramMiniApp();

  /// Returns raw cryptographically signed `Telegram.WebApp.initData` string.
  /// Never use `initDataUnsafe` for authentication; send this raw string to backend over HTTPS.
  static String get initData => impl.getInitData();

  static String get platform => impl.getPlatform();

  /// Deep-link start parameter (e.g. `track_123`, `album_456`, `artist_789`, `profile`).
  static String get startParam => impl.getStartParam();

  static String get colorScheme => impl.getColorScheme();

  static EdgeInsets get safeInsets => impl.getSafeInsets();

  static String get currentWebOrigin => impl.getCurrentWebOrigin();

  static bool readyAndExpand() => impl.readyAndExpand();

  static void setBackButtonVisible(bool visible) =>
      impl.setBackButtonVisible(visible);

  static void onBackButtonClick(VoidCallback callback) =>
      impl.onBackButtonClick(callback);

  static void hapticImpact([String style = 'light']) =>
      impl.hapticImpact(style);

  static Future<bool> openExternalUrl(String url) => impl.openExternalUrl(url);

  static void registerLifecycle({
    VoidCallback? onActivated,
    VoidCallback? onDeactivated,
    VoidCallback? onViewportChanged,
  }) => impl.registerLifecycle(
    onActivated: onActivated,
    onDeactivated: onDeactivated,
    onViewportChanged: onViewportChanged,
  );

  /// Translates a Telegram `start_param` into an internal MyWave GoRouter path.
  static String? resolveDeepLinkRoute(String rawParam) {
    final p = rawParam.trim();
    if (p.isEmpty) return null;
    if (p == 'profile' || p == 'settings') return '/profile';
    if (p.startsWith('album_') && p.length > 6) {
      return '/album/${p.substring(6)}';
    }
    if (p.startsWith('artist_') && p.length > 7) {
      return '/artist/${p.substring(7)}';
    }
    if (p.startsWith('track_') && p.length > 6) {
      return '/?playTrack=${Uri.encodeComponent(p.substring(6))}';
    }
    return null;
  }
}
