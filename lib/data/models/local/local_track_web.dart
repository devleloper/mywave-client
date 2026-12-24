/// Pure-Dart LocalTrack model for Web & Telegram Mini App builds (zero Isar dependency).
class LocalTrack {
  int id = 0;
  late String providerId;
  late String title;
  late int durationSeconds;
  bool isExplicit = false;
  String? artistName;
  String? artistId;
  String? albumTitle;
  String? albumId;
  String? coverUrl;
  late String localFilePath;
  late DateTime downloadedAt;
}
