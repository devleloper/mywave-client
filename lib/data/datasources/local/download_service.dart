import 'dart:io';

import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rxdart/rxdart.dart';

import '../../../../domain/entities/track.dart';
import '../../../../domain/repositories/download_repository.dart';
import '../../models/local/local_track.dart';
import 'track_storage.dart';

@LazySingleton(as: DownloadRepository)
class DownloadServiceImpl implements DownloadRepository {
  final Dio _dio;
  final TrackStorage _trackStorage;
  final Map<String, BehaviorSubject<double>> _progressSubjects = {};

  DownloadServiceImpl(this._dio, this._trackStorage);

  @override
  Future<void> downloadTrack(Track track) async {
    final subject = _progressSubjects.putIfAbsent(
      track.id,
      () => BehaviorSubject<double>.seeded(0.0),
    );
    subject.add(0.01);

    final appDir = await getApplicationDocumentsDirectory();
    final saveDir = Directory('${appDir.path}/downloads');
    if (!saveDir.existsSync()) {
      saveDir.createSync(recursive: true);
    }

    // Sanitize track ID to prevent path traversal outside downloads directory.
    final safeId = track.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final downloadUrl = track.streamUrl ?? 'stream/$safeId?quality=FLAC';
    final savePath = '${saveDir.path}/$safeId.wav';

    try {
      await _dio.download(
        downloadUrl,
        savePath,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            subject.add((received / total).clamp(0.0, 1.0));
          }
        },
      );

      final localTrack = LocalTrack()
        ..providerId = track.id
        ..title = track.title
        ..durationSeconds = track.durationSeconds
        ..isExplicit = track.isExplicit
        ..artistName = track.artist?.name
        ..artistId = track.artist?.id
        ..albumTitle = track.album?.title
        ..albumId = track.album?.id
        ..coverUrl = track.album?.coverUrl
        ..localFilePath = savePath
        ..downloadedAt = DateTime.now();

      await _trackStorage.saveTrack(localTrack);
      subject.add(1.0);
    } catch (e) {
      final partial = File(savePath);
      if (partial.existsSync()) {
        partial.deleteSync();
      }
      subject.addError(e);
      rethrow;
    }
  }

  @override
  Future<void> removeDownloadedTrack(String providerId) async {
    final track = await _trackStorage.getTrackById(providerId);
    if (track != null) {
      final file = File(track.localFilePath);
      if (file.existsSync()) {
        file.deleteSync();
      }
      await _trackStorage.deleteTrack(providerId);
    }
    _progressSubjects.remove(providerId)?.close();
  }

  @override
  Stream<double> getDownloadProgress(String providerId) {
    final subject = _progressSubjects.putIfAbsent(
      providerId,
      () => BehaviorSubject<double>.seeded(0.0),
    );
    return subject.stream;
  }
}
