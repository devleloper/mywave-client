import 'package:equatable/equatable.dart';

/// Six refined player visual styles sharing a single audio session and queue.
/// Deprecated styles (live_lyrics, halo, studio, echo) safely migrate to [cinema].
enum PlayerStyle {
  cinema('cinema', 'Cinema', 'Full-screen artwork'),
  vinyl('vinyl', 'Vinyl', 'Turntable and sleeve'),
  tides('tides', 'Tides', 'Cover carousel'),
  cassette('cassette', 'Cassette', 'Retro tape deck'),
  prism('prism', 'Prism', 'Fluted glass arch'),
  cdCase('cd_case', 'CD Case', 'Jewel case disc');

  final String apiValue;
  final String displayName;
  final String subtitle;

  const PlayerStyle(this.apiValue, this.displayName, this.subtitle);

  static const Set<String> deprecatedApiValues = {
    'live_lyrics',
    'liveLyrics',
    'halo',
    'studio',
    'echo',
  };

  /// Safely deserializes a style identifier, migrating removed legacy styles to [cinema].
  static PlayerStyle fromApi(String? raw) {
    if (raw == null || raw.isEmpty) return PlayerStyle.cinema;
    if (deprecatedApiValues.contains(raw)) return PlayerStyle.cinema;
    for (final style in PlayerStyle.values) {
      if (style.apiValue == raw || style.name == raw) return style;
    }
    return PlayerStyle.cinema;
  }
}

/// User-selected audio quality preference (stored separately from decoded stream metadata).
enum AudioQualityPreference {
  automatic(
    apiValue: 'automatic',
    streamQuery: 'AUTOMATIC',
    title: 'Automatic',
    subtitle: 'Adapts to your connection',
  ),
  standard(
    apiValue: 'standard',
    streamQuery: 'MP3_128',
    title: 'Standard',
    subtitle: 'MP3 · 128 kbps',
  ),
  high(
    apiValue: 'high',
    streamQuery: 'MP3_320',
    title: 'High',
    subtitle: 'MP3 · 320 kbps',
  ),
  lossless(
    apiValue: 'lossless',
    streamQuery: 'FLAC',
    title: 'Lossless',
    subtitle: 'FLAC · 16-bit / 44.1 kHz',
  );

  final String apiValue;
  final String streamQuery;
  final String title;
  final String subtitle;

  const AudioQualityPreference({
    required this.apiValue,
    required this.streamQuery,
    required this.title,
    required this.subtitle,
  });

  static AudioQualityPreference fromApi(String? raw) {
    for (final q in AudioQualityPreference.values) {
      if (q.apiValue == raw || q.streamQuery == raw || q.name == raw) return q;
    }
    return AudioQualityPreference.automatic;
  }
}

/// Verified format metadata reported by the actual decoded stream or local file.
class ActualStreamFormat extends Equatable {
  final String label;
  final String qualityCode;
  final bool isLocalFile;

  const ActualStreamFormat({
    required this.label,
    required this.qualityCode,
    this.isLocalFile = false,
  });

  static const ActualStreamFormat unknown = ActualStreamFormat(
    label: 'Stream ready',
    qualityCode: 'AUTOMATIC',
  );

  @override
  List<Object?> get props => [label, qualityCode, isLocalFile];
}

class AppSettings extends Equatable {
  final bool isDarkMode;
  final bool matchCoverColors;
  final PlayerStyle playerStyle;
  final AudioQualityPreference qualityPreference;
  final List<String> recentSearches;
  final Set<String> favoriteTrackIds;
  final Set<String> followedArtistIds;
  final Set<String> savedAlbumIds;
  final String userId;
  final int? telegramId;
  final String username;
  final String avatarUrl;
  final String authProvider;
  final String userDisplayName;
  final String userTier;
  final String memberSinceIso;
  final bool personalizationEnabled;
  final bool onboardingCompleted;
  final int preferencesVersion;

  const AppSettings({
    this.isDarkMode = true,
    this.matchCoverColors = true,
    this.playerStyle = PlayerStyle.cinema,
    this.qualityPreference = AudioQualityPreference.automatic,
    this.recentSearches = const [],
    this.favoriteTrackIds = const {},
    this.followedArtistIds = const {},
    this.savedAlbumIds = const {},
    this.userId = '',
    this.telegramId,
    this.username = '',
    this.avatarUrl = '',
    this.authProvider = 'telegram',
    this.userDisplayName = 'MyWave Listener',
    this.userTier = 'MyWave Member',
    this.memberSinceIso = '',
    this.personalizationEnabled = true,
    this.onboardingCompleted = false,
    this.preferencesVersion = 1,
  });

  AppSettings copyWith({
    bool? isDarkMode,
    bool? matchCoverColors,
    PlayerStyle? playerStyle,
    AudioQualityPreference? qualityPreference,
    List<String>? recentSearches,
    Set<String>? favoriteTrackIds,
    Set<String>? followedArtistIds,
    Set<String>? savedAlbumIds,
    String? userId,
    int? telegramId,
    bool clearTelegramId = false,
    String? username,
    String? avatarUrl,
    String? authProvider,
    String? userDisplayName,
    String? userTier,
    String? memberSinceIso,
    bool? personalizationEnabled,
    bool? onboardingCompleted,
    int? preferencesVersion,
  }) {
    return AppSettings(
      isDarkMode: isDarkMode ?? this.isDarkMode,
      matchCoverColors: matchCoverColors ?? this.matchCoverColors,
      playerStyle: playerStyle ?? this.playerStyle,
      qualityPreference: qualityPreference ?? this.qualityPreference,
      recentSearches: recentSearches ?? this.recentSearches,
      favoriteTrackIds: favoriteTrackIds ?? this.favoriteTrackIds,
      followedArtistIds: followedArtistIds ?? this.followedArtistIds,
      savedAlbumIds: savedAlbumIds ?? this.savedAlbumIds,
      userId: userId ?? this.userId,
      telegramId: clearTelegramId ? null : (telegramId ?? this.telegramId),
      username: username ?? this.username,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      authProvider: authProvider ?? this.authProvider,
      userDisplayName: userDisplayName ?? this.userDisplayName,
      userTier: userTier ?? this.userTier,
      memberSinceIso: memberSinceIso ?? this.memberSinceIso,
      personalizationEnabled:
          personalizationEnabled ?? this.personalizationEnabled,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      preferencesVersion: preferencesVersion ?? this.preferencesVersion,
    );
  }

  Map<String, dynamic> toJson() => {
    'isDarkMode': isDarkMode,
    'matchCoverColors': matchCoverColors,
    'playerStyle': playerStyle.apiValue,
    'qualityPreference': qualityPreference.apiValue,
    'recentSearches': recentSearches,
    'favoriteTrackIds': favoriteTrackIds.toList(),
    'followedArtistIds': followedArtistIds.toList(),
    'savedAlbumIds': savedAlbumIds.toList(),
    'userId': userId,
    if (telegramId != null) 'telegramId': telegramId,
    'username': username,
    'avatarUrl': avatarUrl,
    'authProvider': authProvider,
    'userDisplayName': userDisplayName,
    'userTier': userTier,
    'memberSinceIso': memberSinceIso,
    'personalizationEnabled': personalizationEnabled,
    'onboardingCompleted': onboardingCompleted,
    'preferencesVersion': preferencesVersion,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      isDarkMode: json['isDarkMode'] as bool? ?? true,
      matchCoverColors: json['matchCoverColors'] as bool? ?? true,
      playerStyle: PlayerStyle.fromApi(json['playerStyle'] as String?),
      qualityPreference: AudioQualityPreference.fromApi(
        json['qualityPreference'] as String?,
      ),
      recentSearches: (json['recentSearches'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      favoriteTrackIds: (json['favoriteTrackIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toSet(),
      followedArtistIds:
          (json['followedArtistIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toSet(),
      savedAlbumIds: (json['savedAlbumIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toSet(),
      userId: json['userId'] as String? ?? '',
      telegramId: (json['telegramId'] as num?)?.toInt(),
      username: json['username'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String? ?? '',
      authProvider: json['authProvider'] as String? ?? 'telegram',
      userDisplayName: json['userDisplayName'] as String? ?? 'MyWave Listener',
      userTier: json['userTier'] as String? ?? 'MyWave Member',
      memberSinceIso: json['memberSinceIso'] as String? ?? '',
      personalizationEnabled: json['personalizationEnabled'] as bool? ?? true,
      onboardingCompleted: json['onboardingCompleted'] as bool? ?? false,
      preferencesVersion: json['preferencesVersion'] as int? ?? 1,
    );
  }

  @override
  List<Object?> get props => [
    isDarkMode,
    matchCoverColors,
    playerStyle,
    qualityPreference,
    recentSearches,
    favoriteTrackIds,
    followedArtistIds,
    savedAlbumIds,
    userId,
    telegramId,
    username,
    avatarUrl,
    authProvider,
    userDisplayName,
    userTier,
    memberSinceIso,
    personalizationEnabled,
    onboardingCompleted,
    preferencesVersion,
  ];
}
