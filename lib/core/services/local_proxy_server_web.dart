import 'package:flutter/foundation.dart';

import '../../domain/entities/app_settings.dart';

/// Web/Telegram Mini App no-op stub for LocalProxyServer (Web plays HTTPS audio directly).
class LocalProxyServer {
  final ValueNotifier<ActualStreamFormat> lastStreamFormat = ValueNotifier(
    ActualStreamFormat.unknown,
  );

  int get port => 0;
  bool get isRunning => false;

  Future<void> start() async {}
  Future<void> stop() async {}
  void clearCredentials() {}

  void registerTrack({
    required String trackId,
    required String apiKey,
    required String arl,
    String bearerToken = '',
    required String backendBaseUrl,
    String quality = 'AUTOMATIC',
  }) {}

  String proxyUrlFor(String trackId, {String extension = 'mp3'}) => '';
}
