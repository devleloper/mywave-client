import 'package:equatable/equatable.dart';

/// Ten player visual styles sharing a single audio session and queue.
enum PlayerStyle {
  cinema('cinema', 'Cinema', 'Full-screen artwork'),
  vinyl('vinyl', 'Vinyl', 'Turntable and sleeve'),
  liveLyrics('live_lyrics', 'Live lyrics', 'Lyrics in focus'),
  tides('tides', 'Tides', 'Cover carousel'),
  cassette('cassette', 'Cassette', 'Retro tape deck'),
  halo('halo', 'Halo', 'Circular spectrum'),
  studio('studio', 'Studio', 'Equalizer and queue'),
  prism('prism', 'Prism', 'Fluted glass arch'),
  echo('echo', 'Echo', 'Ambient wave ribbons'),
  cdCase('cd_case', 'CD Case', 'Jewel case disc');

  final String apiValue;
  final String displayName;
  final String subtitle;

  const PlayerStyle(this.apiValue, this.displayName, this.subtitle);

  static PlayerStyle fromApi(String? raw) {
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
  final String userDisplayName;
  final String userTier;
  final int preferencesVersion;

  const AppSettings({
    this.isDarkMode = true,
    this.matchCoverColors = true,
    this.playerStyle = PlayerStyle.cinema,
    this.qualityPreference = AudioQualityPreference.automatic,
    this.recentSearches = const [],
    this.favoriteTrackIds = const {},
    this.userDisplayName = 'MyWave User',
    this.userTier = 'Premium Account',
    this.preferencesVersion = 1,
  });

  AppSettings copyWith({
    bool? isDarkMode,
    bool? matchCoverColors,
    PlayerStyle? playerStyle,
    AudioQualityPreference? qualityPreference,
    List<String>? recentSearches,
    Set<String>? favoriteTrackIds,
    String? userDisplayName,
    String? userTier,
    int? preferencesVersion,
  }) {
    return AppSettings(
      isDarkMode: isDarkMode ?? this.isDarkMode,
      matchCoverColors: matchCoverColors ?? this.matchCoverColors,
      playerStyle: playerStyle ?? this.playerStyle,
      qualityPreference: qualityPreference ?? this.qualityPreference,
      recentSearches: recentSearches ?? this.recentSearches,
      favoriteTrackIds: favoriteTrackIds ?? this.favoriteTrackIds,
      userDisplayName: userDisplayName ?? this.userDisplayName,
      userTier: userTier ?? this.userTier,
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
    'userDisplayName': userDisplayName,
    'userTier': userTier,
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
      userDisplayName: json['userDisplayName'] as String? ?? 'MyWave User',
      userTier: json['userTier'] as String? ?? 'Premium Account',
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
    userDisplayName,
    userTier,
    preferencesVersion,
  ];
}
