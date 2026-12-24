import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/cover_palette_service.dart';
import '../../../core/theme/mywave_tokens.dart';
import '../../../data/datasources/local/settings_storage.dart';
import '../../../data/datasources/remote/auth_api_client.dart';
import '../../../domain/entities/app_settings.dart';

class AppSettingsState extends Equatable {
  final AppSettings settings;
  final CoverPalette activePalette;
  final String? activeTrackId;
  final bool initialized;

  const AppSettingsState({
    this.settings = const AppSettings(),
    this.activePalette = CoverPalette.fallback,
    this.activeTrackId,
    this.initialized = false,
  });

  bool get hasActiveTrack => activeTrackId != null && activeTrackId!.isNotEmpty;

  AppSettingsState copyWith({
    AppSettings? settings,
    CoverPalette? activePalette,
    String? activeTrackId,
    bool clearActiveTrack = false,
    bool? initialized,
  }) {
    return AppSettingsState(
      settings: settings ?? this.settings,
      activePalette: activePalette ?? this.activePalette,
      activeTrackId:
          clearActiveTrack ? null : (activeTrackId ?? this.activeTrackId),
      initialized: initialized ?? this.initialized,
    );
  }

  @override
  List<Object?> get props => [
    settings,
    activePalette,
    activeTrackId,
    initialized,
  ];
}

class AppSettingsCubit extends Cubit<AppSettingsState> {
  final SettingsStorage _storage;
  final CoverPaletteService _paletteService;
  final MyWaveSessionClient? _sessionClient;

  String? _pendingTrackId;

  AppSettingsCubit({
    required SettingsStorage storage,
    required CoverPaletteService paletteService,
    MyWaveSessionClient? sessionClient,
  }) : _storage = storage,
       _paletteService = paletteService,
       _sessionClient = sessionClient,
       super(const AppSettingsState());

  Future<void> initialize() async {
    final loaded = await _storage.load();
    emit(state.copyWith(settings: loaded, initialized: true));
  }

  Future<void> syncFromRemote() async {
    final client = _sessionClient;
    if (client == null) return;
    final profile = await client.fetchProfile();
    final remotePrefs = await client.fetchRemotePreferences();
    final remoteFavs = await client.fetchRemoteFavoriteIds();
    final remoteArtists = await client.fetchFollowedArtistIds();
    final remoteAlbums = await client.fetchSavedAlbumIds();
    var next = state.settings;
    if (profile != null) {
      next = next.copyWith(
        userId: profile.userId,
        telegramId: profile.telegramId,
        username: profile.username,
        avatarUrl: profile.avatarUrl,
        authProvider: profile.authProvider,
        userDisplayName: profile.displayName,
        userTier: profile.tier,
        memberSinceIso: profile.createdAtIso,
        personalizationEnabled: profile.personalizationEnabled,
        onboardingCompleted: profile.onboardingCompleted,
      );
    }
    if (remotePrefs != null) {
      next = next.copyWith(
        isDarkMode: remotePrefs['dark_mode'] as bool? ?? next.isDarkMode,
        matchCoverColors:
            remotePrefs['match_cover_colors'] as bool? ?? next.matchCoverColors,
        playerStyle: PlayerStyle.fromApi(remotePrefs['player_style'] as String?),
        qualityPreference: AudioQualityPreference.fromApi(
          remotePrefs['quality_preference'] as String?,
        ),
        preferencesVersion:
            remotePrefs['version'] as int? ?? next.preferencesVersion,
      );
    }
    if (remoteFavs != null) {
      next = next.copyWith(
        favoriteTrackIds: {...next.favoriteTrackIds, ...remoteFavs},
      );
    }
    if (remoteArtists != null) {
      next = next.copyWith(
        followedArtistIds: {...next.followedArtistIds, ...remoteArtists},
      );
    }
    if (remoteAlbums != null) {
      next = next.copyWith(
        savedAlbumIds: {...next.savedAlbumIds, ...remoteAlbums},
      );
    }
    await _persist(next, pushRemote: false);
  }

  Future<void> applySessionProfile(SessionResult session) async {
    await _persist(
      state.settings.copyWith(
        userId: session.userId,
        telegramId: session.telegramId,
        username: session.username,
        avatarUrl: session.avatarUrl,
        authProvider: session.authProvider,
        userDisplayName: session.displayName,
        userTier: session.tier,
        memberSinceIso: session.createdAtIso,
        personalizationEnabled: session.personalizationEnabled,
        onboardingCompleted: session.onboardingCompleted,
      ),
      pushRemote: false,
    );
  }

  Future<void> setUserIdentity({
    required String displayName,
    required String tier,
  }) async {
    await _persist(
      state.settings.copyWith(userDisplayName: displayName, userTier: tier),
      pushRemote: false,
    );
  }

  Future<void> setPersonalizationEnabled(bool enabled) async {
    await _persist(
      state.settings.copyWith(personalizationEnabled: enabled),
      pushRemote: false,
    );
    unawaited(
      _sessionClient?.updateProfile(personalizationEnabled: enabled),
    );
  }

  Future<void> markOnboardingCompleted() async {
    await _persist(
      state.settings.copyWith(onboardingCompleted: true),
      pushRemote: false,
    );
  }

  Future<void> toggleFollowArtist(String artistId) async {
    final current = Set<String>.from(state.settings.followedArtistIds);
    final nowFollowed = !current.contains(artistId);
    if (nowFollowed) {
      current.add(artistId);
    } else {
      current.remove(artistId);
    }
    await _persist(
      state.settings.copyWith(followedArtistIds: current),
      pushRemote: false,
    );
    unawaited(_sessionClient?.setFollowArtist(artistId, nowFollowed));
  }

  bool isFollowingArtist(String artistId) =>
      state.settings.followedArtistIds.contains(artistId);

  Future<void> toggleSavedAlbum(String albumId) async {
    final current = Set<String>.from(state.settings.savedAlbumIds);
    final nowSaved = !current.contains(albumId);
    if (nowSaved) {
      current.add(albumId);
    } else {
      current.remove(albumId);
    }
    await _persist(
      state.settings.copyWith(savedAlbumIds: current),
      pushRemote: false,
    );
    unawaited(_sessionClient?.setSavedAlbum(albumId, nowSaved));
  }

  bool isSavedAlbum(String albumId) =>
      state.settings.savedAlbumIds.contains(albumId);

  Future<void> setDarkMode(bool enabled) async {
    await _persist(state.settings.copyWith(isDarkMode: enabled));
  }

  Future<void> toggleDarkMode() => setDarkMode(!state.settings.isDarkMode);

  Future<void> setMatchCoverColors(bool enabled) async {
    await _persist(state.settings.copyWith(matchCoverColors: enabled));
  }

  Future<void> toggleMatchCoverColors() =>
      setMatchCoverColors(!state.settings.matchCoverColors);

  Future<void> setPlayerStyle(PlayerStyle style) async {
    await _persist(state.settings.copyWith(playerStyle: style));
  }

  Future<void> setQualityPreference(AudioQualityPreference quality) async {
    await _persist(state.settings.copyWith(qualityPreference: quality));
  }

  Future<void> addRecentSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final next = [
      trimmed,
      ...state.settings.recentSearches.where(
        (q) => q.toLowerCase() != trimmed.toLowerCase(),
      ),
    ].take(12).toList();
    await _persist(
      state.settings.copyWith(recentSearches: next),
      pushRemote: false,
    );
  }

  Future<void> removeRecentSearch(String query) async {
    final next = state.settings.recentSearches
        .where((q) => q != query)
        .toList();
    await _persist(
      state.settings.copyWith(recentSearches: next),
      pushRemote: false,
    );
  }

  Future<void> clearRecentSearches() async {
    await _persist(
      state.settings.copyWith(recentSearches: const []),
      pushRemote: false,
    );
  }

  Future<void> toggleFavorite(String trackId) async {
    final current = Set<String>.from(state.settings.favoriteTrackIds);
    final nowFav = !current.contains(trackId);
    if (nowFav) {
      current.add(trackId);
    } else {
      current.remove(trackId);
    }
    await _persist(
      state.settings.copyWith(favoriteTrackIds: current),
      pushRemote: false,
    );
    unawaited(_sessionClient?.setRemoteFavorite(trackId, nowFav));
  }

  bool isFavorite(String trackId) =>
      state.settings.favoriteTrackIds.contains(trackId);

  /// Updates cover palette strictly for the active track ID.
  /// If another track becomes active before extraction completes, the stale result is discarded.
  Future<void> updateActiveTrackArtwork({
    required String? trackId,
    required String? coverUrl,
    String? nextCoverUrl,
    String? nextCoverKey,
  }) async {
    _pendingTrackId = trackId;
    if (trackId == null || trackId.isEmpty) {
      emit(
        state.copyWith(
          clearActiveTrack: true,
          activePalette: CoverPalette.fallback,
        ),
      );
      return;
    }

    final coverKey = coverUrl ?? 'track:$trackId';
    final cached = _paletteService.getCached(coverKey);
    if (cached != null) {
      emit(state.copyWith(activeTrackId: trackId, activePalette: cached));
    } else {
      emit(state.copyWith(activeTrackId: trackId));
      final extracted = await _paletteService.extractFromUrl(
        coverUrl,
        coverKey: coverKey,
      );
      // Race protection: ignore stale extraction if track switched while awaiting.
      if (_pendingTrackId != trackId || isClosed) return;
      emit(state.copyWith(activeTrackId: trackId, activePalette: extracted));
    }

    if (nextCoverUrl != null && nextCoverUrl.isNotEmpty) {
      unawaited(
        _paletteService.prewarmUrl(
          nextCoverUrl,
          coverKey: nextCoverKey ?? nextCoverUrl,
        ),
      );
    }
  }

  /// Directly sets a precomputed palette (used by deterministic visual tests).
  void setPaletteForTesting({
    required String? trackId,
    required CoverPalette palette,
  }) {
    _pendingTrackId = trackId;
    emit(
      state.copyWith(
        activeTrackId: trackId,
        clearActiveTrack: trackId == null,
        activePalette: palette,
      ),
    );
  }

  Future<void> clearPrivateSessionState() async {
    _pendingTrackId = null;
    _paletteService.clearCache();
    await _storage.clearPrivateData();
    final cleaned = await _storage.load();
    emit(
      state.copyWith(
        settings: cleaned,
        clearActiveTrack: true,
        activePalette: CoverPalette.fallback,
      ),
    );
  }

  Future<void> _persist(AppSettings next, {bool pushRemote = true}) async {
    emit(state.copyWith(settings: next));
    await _storage.save(next);
    if (pushRemote && _sessionClient != null) {
      unawaited(_pushRemote(next));
    }
  }

  Future<void> _pushRemote(AppSettings next) async {
    final ver = await _sessionClient?.pushRemotePreferences(next);
    if (ver != null && !isClosed && ver != state.settings.preferencesVersion) {
      final updated = state.settings.copyWith(preferencesVersion: ver);
      emit(state.copyWith(settings: updated));
      await _storage.save(updated);
    }
  }
}
