import 'dart:io' show Platform, Process;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

bool isTelegramMiniApp() => false;

String getInitData() => '';

String getPlatform() {
  if (Platform.isIOS) return 'ios';
  if (Platform.isAndroid) return 'android';
  if (Platform.isMacOS) return 'macos';
  if (Platform.isLinux) return 'linux';
  if (Platform.isWindows) return 'windows';
  return 'native';
}

String getStartParam() => '';

String getColorScheme() => 'dark';

EdgeInsets getSafeInsets() => EdgeInsets.zero;

String getCurrentWebOrigin() => '';

bool readyAndExpand() => false;

void setBackButtonVisible(bool visible) {}

void onBackButtonClick(VoidCallback callback) {}

void hapticImpact(String style) {
  switch (style) {
    case 'heavy':
      HapticFeedback.heavyImpact();
    case 'medium':
      HapticFeedback.mediumImpact();
    default:
      HapticFeedback.lightImpact();
  }
}

/// Opens an HTTPS Telegram OIDC/Login URL in the system browser on desktop/mobile.
Future<bool> openExternalUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
    return false;
  }
  try {
    if (Platform.isMacOS) {
      final res = await Process.run('open', [url]);
      return res.exitCode == 0;
    }
    if (Platform.isLinux) {
      final res = await Process.run('xdg-open', [url]);
      return res.exitCode == 0;
    }
    if (Platform.isWindows) {
      final res = await Process.run('cmd', ['/c', 'start', '', url]);
      return res.exitCode == 0;
    }
    // On iOS/Android, attempt platform channel if registered.
    const channel = MethodChannel('com.mywave.auth/browser');
    final launched = await channel.invokeMethod<bool>('openUrl', {'url': url});
    return launched ?? false;
  } catch (_) {
    return false;
  }
}

void registerLifecycle({
  VoidCallback? onActivated,
  VoidCallback? onDeactivated,
  VoidCallback? onViewportChanged,
}) {}
