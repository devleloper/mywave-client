import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart' as shelf;
import 'package:shelf/shelf_io.dart' as shelf_io;

import '../../domain/entities/app_settings.dart';

class _TrackCredentials {
  final String apiKey;
  final String arl;
  final String bearerToken;
  final String backendBaseUrl;
  final String quality;

  const _TrackCredentials({
    required this.apiKey,
    required this.arl,
    required this.bearerToken,
    required this.backendBaseUrl,
    required this.quality,
  });
}

class LocalProxyServer {
  HttpServer? _server;
  final Map<String, _TrackCredentials> _registry = {};
  final http.Client _httpClient = http.Client();
  final ValueNotifier<ActualStreamFormat> lastStreamFormat = ValueNotifier(
    ActualStreamFormat.unknown,
  );

  int get port {
    assert(_server != null, 'LocalProxyServer.start() must be called first.');
    return _server!.port;
  }

  bool get isRunning => _server != null;

  Future<void> start() async {
    if (_server != null) return;

    final handler = const shelf.Pipeline()
        .addMiddleware(_logMiddleware())
        .addHandler(_handleRequest);

    _server = await shelf_io.serve(
      handler,
      InternetAddress.loopbackIPv4,
      0,
      shared: false,
    );

    debugPrint('[LocalProxy] Listening on 127.0.0.1:${_server!.port}');
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
    _httpClient.close();
    _registry.clear();
    debugPrint('[LocalProxy] Server stopped.');
  }

  void registerTrack({
    required String trackId,
    required String apiKey,
    required String arl,
    String bearerToken = '',
    required String backendBaseUrl,
    String quality = 'AUTOMATIC',
  }) {
    _registry[trackId] = _TrackCredentials(
      apiKey: apiKey,
      arl: arl,
      bearerToken: bearerToken,
      backendBaseUrl: backendBaseUrl,
      quality: quality,
    );
  }

  void clearCredentials() {
    _registry.clear();
    lastStreamFormat.value = ActualStreamFormat.unknown;
  }

  String proxyUrlFor(String trackId, {String extension = 'wav'}) {
    assert(_server != null, 'Call start() before proxyUrlFor().');
    return 'http://127.0.0.1:$port/$trackId.$extension';
  }

  Future<shelf.Response> _handleRequest(shelf.Request request) async {
    final rawPath = request.url.path;
    final trackId = rawPath
        .replaceAll('.flac', '')
        .replaceAll('.mp3', '')
        .replaceAll('.wav', '');

    final creds = _registry[trackId];
    if (creds == null) {
      debugPrint('[LocalProxy] No credentials for trackId: $trackId');
      return shelf.Response.notFound('Track not registered: $trackId');
    }

    final base = creds.backendBaseUrl.endsWith('/')
        ? creds.backendBaseUrl
        : '${creds.backendBaseUrl}/';

    final targetUri = Uri.parse(
      '${base}stream/$trackId?quality=${Uri.encodeQueryComponent(creds.quality)}',
    );

    // Credentials are strictly sent via HTTP headers, never in URL query params.
    final forwardHeaders = <String, String>{
      'Accept': '*/*',
      'User-Agent': 'MyWave/1.1 (StreamProxy)',
    };
    if (creds.bearerToken.isNotEmpty) {
      forwardHeaders['Authorization'] = 'Bearer ${creds.bearerToken}';
      if (creds.arl.isNotEmpty) {
        forwardHeaders['x-provider-arl'] = creds.arl;
      }
    } else {
      if (creds.apiKey.isNotEmpty) {
        forwardHeaders['x-api-key'] = creds.apiKey;
      }
      if (creds.arl.isNotEmpty) {
        forwardHeaders['x-stream-auth'] = creds.arl;
      }
    }

    final rangeHeader = request.headers['range'] ?? request.headers['Range'];
    if (rangeHeader != null) {
      forwardHeaders['Range'] = rangeHeader;
    }

    try {
      final method = request.method.toUpperCase() == 'HEAD' ? 'HEAD' : 'GET';
      final upstreamRequest = http.Request(method, targetUri)
        ..headers.addAll(forwardHeaders);

      final streamedResponse = await _httpClient.send(upstreamRequest);

      final responseHeaders = <String, String>{};
      responseHeaders['Accept-Ranges'] = 'bytes';

      final defaultMime = rawPath.endsWith('.mp3')
          ? 'audio/mpeg'
          : (rawPath.endsWith('.flac') ? 'audio/flac' : 'audio/wav');
      final contentType =
          streamedResponse.headers['content-type'] ?? defaultMime;
      responseHeaders['Content-Type'] = contentType;

      final contentLength = streamedResponse.headers['content-length'];
      if (contentLength != null) {
        responseHeaders['Content-Length'] = contentLength;
      }
      final contentRange = streamedResponse.headers['content-range'];
      if (contentRange != null) {
        responseHeaders['Content-Range'] = contentRange;
      }

      // Capture honest decoded stream format reported by Go API headers.
      final reportedFormat = streamedResponse.headers['x-audio-format'];
      final reportedQuality = streamedResponse.headers['x-audio-quality'];
      if (reportedFormat != null && reportedFormat.isNotEmpty) {
        lastStreamFormat.value = ActualStreamFormat(
          label: reportedFormat,
          qualityCode: reportedQuality ?? creds.quality,
        );
      }

      return shelf.Response(
        streamedResponse.statusCode,
        body: streamedResponse.stream,
        headers: responseHeaders,
      );
    } on http.ClientException catch (e) {
      debugPrint('[LocalProxy] HTTP error forwarding $trackId: $e');
      return shelf.Response.internalServerError(
        body: 'Upstream request failed',
      );
    } catch (e) {
      debugPrint('[LocalProxy] Unexpected error for $trackId: $e');
      return shelf.Response.internalServerError(body: 'Proxy error');
    }
  }

  shelf.Middleware _logMiddleware() {
    return (shelf.Handler inner) {
      return (shelf.Request request) async {
        debugPrint(
          '[LocalProxy] ${request.method} /${request.url.path}'
          '${request.headers.containsKey("range") ? " [Range: ${request.headers["range"]}]" : ""}',
        );
        final response = await inner(request);
        debugPrint('[LocalProxy] -> ${response.statusCode}');
        return response;
      };
    };
  }
}
