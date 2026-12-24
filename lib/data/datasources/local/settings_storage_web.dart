import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import '../../../domain/entities/app_settings.dart';

@JS('window')
external JSObject get _window;

abstract class SettingsStorage {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
  Future<void> clearPrivateData();
}

/// Web & Telegram Mini App preferences storage backed by `window.localStorage`
/// with safe in-memory fallback when storage is restricted.
class LocalSettingsStorage implements SettingsStorage {
  static const String _storageKey = 'mywave_settings_v2';
  AppSettings _memory = const AppSettings();

  JSObject? get _localStorage {
    try {
      return _window.getProperty<JSObject?>('localStorage'.toJS);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<AppSettings> load() async {
    final ls = _localStorage;
    if (ls == null) return _memory;
    try {
      final raw = ls
          .callMethod<JSString?>('getItem'.toJS, _storageKey.toJS)
          ?.toDart;
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _memory = AppSettings.fromJson(decoded);
          return _memory;
        }
      }
    } catch (_) {}
    return _memory;
  }

  @override
  Future<void> save(AppSettings settings) async {
    _memory = settings;
    final ls = _localStorage;
    if (ls == null) return;
    try {
      ls.callMethod<JSAny?>(
        'setItem'.toJS,
        _storageKey.toJS,
        jsonEncode(settings.toJson()).toJS,
      );
    } catch (_) {}
  }

  @override
  Future<void> clearPrivateData() async {
    final cleaned = _memory.copyWith(
      recentSearches: const [],
      favoriteTrackIds: const {},
      followedArtistIds: const {},
      savedAlbumIds: const {},
      userId: '',
      clearTelegramId: true,
      username: '',
      avatarUrl: '',
      userDisplayName: 'MyWave Listener',
      userTier: 'MyWave Member',
      memberSinceIso: '',
      onboardingCompleted: false,
      preferencesVersion: 1,
    );
    await save(cleaned);
  }
}

class InMemorySettingsStorage implements SettingsStorage {
  AppSettings _stored;

  InMemorySettingsStorage([this._stored = const AppSettings()]);

  @override
  Future<AppSettings> load() async => _stored;

  @override
  Future<void> save(AppSettings settings) async {
    _stored = settings;
  }

  @override
  Future<void> clearPrivateData() async {
    _stored = _stored.copyWith(
      recentSearches: const [],
      favoriteTrackIds: const {},
      followedArtistIds: const {},
      savedAlbumIds: const {},
      userId: '',
      clearTelegramId: true,
      username: '',
      avatarUrl: '',
      userDisplayName: 'MyWave Listener',
      userTier: 'MyWave Member',
      memberSinceIso: '',
      onboardingCompleted: false,
      preferencesVersion: 1,
    );
  }
}
