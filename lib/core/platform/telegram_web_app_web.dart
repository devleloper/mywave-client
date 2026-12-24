import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/widgets.dart';

@JS('mywaveTelegram')
external JSObject? get _mywaveTelegram;

@JS('window')
external JSObject get _window;

bool isTelegramMiniApp() {
  final bridge = _mywaveTelegram;
  if (bridge == null) return false;
  try {
    final result = bridge.callMethod<JSBoolean?>('isTelegramEnv'.toJS);
    return result?.toDart ?? false;
  } catch (_) {
    return false;
  }
}

String getInitData() {
  final bridge = _mywaveTelegram;
  if (bridge == null) return '';
  try {
    return bridge.callMethod<JSString?>('getInitData'.toJS)?.toDart ?? '';
  } catch (_) {
    return '';
  }
}

String getPlatform() {
  final bridge = _mywaveTelegram;
  if (bridge == null) return 'web';
  try {
    return bridge.callMethod<JSString?>('getPlatform'.toJS)?.toDart ?? 'web';
  } catch (_) {
    return 'web';
  }
}

String getStartParam() {
  final bridge = _mywaveTelegram;
  if (bridge == null) return '';
  try {
    return bridge.callMethod<JSString?>('getStartParam'.toJS)?.toDart ?? '';
  } catch (_) {
    return '';
  }
}

String getColorScheme() {
  final bridge = _mywaveTelegram;
  if (bridge == null) return 'dark';
  try {
    return bridge.callMethod<JSString?>('getColorScheme'.toJS)?.toDart ??
        'dark';
  } catch (_) {
    return 'dark';
  }
}

EdgeInsets getSafeInsets() {
  final bridge = _mywaveTelegram;
  if (bridge == null) return EdgeInsets.zero;
  try {
    final raw =
        bridge.callMethod<JSString?>('getSafeInsetsJson'.toJS)?.toDart ?? '';
    if (raw.isEmpty) return EdgeInsets.zero;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return EdgeInsets.fromLTRB(
      (map['left'] as num?)?.toDouble() ?? 0,
      (map['top'] as num?)?.toDouble() ?? 0,
      (map['right'] as num?)?.toDouble() ?? 0,
      (map['bottom'] as num?)?.toDouble() ?? 0,
    );
  } catch (_) {
    return EdgeInsets.zero;
  }
}

String getCurrentWebOrigin() {
  try {
    final loc = _window.getProperty<JSObject?>('location'.toJS);
    final origin = loc?.getProperty<JSString?>('origin'.toJS)?.toDart;
    return origin ?? '';
  } catch (_) {
    return '';
  }
}

bool readyAndExpand() {
  final bridge = _mywaveTelegram;
  if (bridge == null) return false;
  try {
    return bridge.callMethod<JSBoolean?>('readyAndExpand'.toJS)?.toDart ??
        false;
  } catch (_) {
    return false;
  }
}

void setBackButtonVisible(bool visible) {
  final bridge = _mywaveTelegram;
  if (bridge == null) return;
  try {
    bridge.callMethod<JSAny?>('setBackButtonVisible'.toJS, visible.toJS);
  } catch (_) {}
}

void onBackButtonClick(VoidCallback callback) {
  final bridge = _mywaveTelegram;
  if (bridge == null) return;
  try {
    bridge.callMethod<JSAny?>(
      'onBackButtonClick'.toJS,
      (() => callback()).toJS,
    );
  } catch (_) {}
}

void hapticImpact(String style) {
  final bridge = _mywaveTelegram;
  if (bridge == null) return;
  try {
    bridge.callMethod<JSAny?>('hapticImpact'.toJS, style.toJS);
  } catch (_) {}
}

Future<bool> openExternalUrl(String url) async {
  final bridge = _mywaveTelegram;
  if (bridge != null) {
    try {
      bridge.callMethod<JSAny?>('openExternalUrl'.toJS, url.toJS);
      return true;
    } catch (_) {}
  }
  try {
    final loc = _window.getProperty<JSObject?>('location'.toJS);
    loc?.callMethod<JSAny?>('assign'.toJS, url.toJS);
    return true;
  } catch (_) {
    return false;
  }
}

void registerLifecycle({
  VoidCallback? onActivated,
  VoidCallback? onDeactivated,
  VoidCallback? onViewportChanged,
}) {
  final bridge = _mywaveTelegram;
  if (bridge == null) return;
  try {
    bridge.callMethod<JSAny?>(
      'registerLifecycle'.toJS,
      (() => onActivated?.call()).toJS,
      (() => onDeactivated?.call()).toJS,
      (() => onViewportChanged?.call()).toJS,
    );
  } catch (_) {}
}
