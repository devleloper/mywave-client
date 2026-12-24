import '../../models/local/local_track_web.dart';

abstract class TrackStorage {
  Future<void> saveTrack(LocalTrack track);
  Future<List<LocalTrack>> getAllSavedTracks();
  Future<LocalTrack?> getTrackById(String providerId);
  Future<void> deleteTrack(String providerId);
}

class InMemoryTrackStorage implements TrackStorage {
  final Map<String, LocalTrack> _tracks = <String, LocalTrack>{};

  @override
  Future<void> saveTrack(LocalTrack track) async {
    _tracks[track.providerId] = track;
  }

  @override
  Future<List<LocalTrack>> getAllSavedTracks() async {
    final list = _tracks.values.toList()
      ..sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
    return list;
  }

  @override
  Future<LocalTrack?> getTrackById(String providerId) async =>
      _tracks[providerId];

  @override
  Future<void> deleteTrack(String providerId) async {
    _tracks.remove(providerId);
  }
}
