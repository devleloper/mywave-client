import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../../domain/entities/app_settings.dart';

abstract class SettingsStorage {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
  Future<void> clearPrivateData();
}

/// Persists UI and playback preferences as atomic JSON in the app support directory.
/// Falls back cleanly to in-memory storage on Web or constrained environments.
class LocalSettingsStorage implements SettingsStorage {
  AppSettings _memory = const AppSettings();

  Future<File?> _resolveFile() async {
    if (kIsWeb) return null;
    try {
      final dir = await getApplicationSupportDirectory();
      return File('${dir.path}/mywave_settings_v1.json');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<AppSettings> load() async {
    final file = await _resolveFile();
    if (file == null || !await file.exists()) {
      return _memory;
    }
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        _memory = AppSettings.fromJson(decoded);
        return _memory;
      }
    } catch (_) {
      // Corrupted preferences file falls back to safe defaults.
    }
    return _memory;
  }

  @override
  Future<void> save(AppSettings settings) async {
    _memory = settings;
    final file = await _resolveFile();
    if (file == null) return;
    try {
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(settings.toJson()), flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      // Keep in-memory state if disk is temporarily unavailable.
    }
  }

  @override
  Future<void> clearPrivateData() async {
    // Keep non-private appearance preferences (dark mode, match cover, style, quality)
    // while clearing user-scoped search history, favorites cache, and profile identity.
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
