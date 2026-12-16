import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mywave/core/services/local_proxy_server.dart';

void main() {
  group('LocalProxyServer', () {
    late HttpServer upstream;
    late LocalProxyServer proxy;
    String? lastMethod;
    Uri? lastUri;
    String? lastApiKey;
    String? lastStreamAuth;

    setUp(() async {
      lastMethod = null;
      lastUri = null;
      lastApiKey = null;
      lastStreamAuth = null;

      upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      upstream.listen((req) async {
        lastMethod = req.method;
        lastUri = req.uri;
        lastApiKey = req.headers.value('x-api-key');
        lastStreamAuth = req.headers.value('x-stream-auth');
        req.response.statusCode = HttpStatus.ok;
        req.response.headers.set('content-type', 'audio/flac');
        if (req.method != 'HEAD') {
          req.response.write('synthetic-audio');
        }
        await req.response.close();
      });

      proxy = LocalProxyServer();
      await proxy.start();
    });

    tearDown(() async {
      await proxy.stop();
      await upstream.close(force: true);
    });

    test('forwards credentials in headers only and never in upstream URL', () async {
      proxy.registerTrack(
        trackId: '42',
        apiKey: 'synthetic-key',
        arl: 'synthetic-arl',
        backendBaseUrl: 'http://127.0.0.1:${upstream.port}/api/v1',
      );

      final res = await http.get(Uri.parse(proxy.proxyUrlFor('42')));
      expect(res.statusCode, 200);
      expect(res.body, 'synthetic-audio');
      expect(lastMethod, 'GET');
      expect(lastApiKey, 'synthetic-key');
      expect(lastStreamAuth, 'synthetic-arl');
      expect(lastUri?.queryParameters.containsKey('api_key'), isFalse);
      expect(lastUri?.queryParameters.containsKey('arl'), isFalse);
    });

    test('preserves HEAD method for iOS AVPlayer probing', () async {
      proxy.registerTrack(
        trackId: '42',
        apiKey: 'synthetic-key',
        arl: 'synthetic-arl',
        backendBaseUrl: 'http://127.0.0.1:${upstream.port}/api/v1',
      );

      final res = await http.head(Uri.parse(proxy.proxyUrlFor('42')));
      expect(res.statusCode, 200);
      expect(lastMethod, 'HEAD');
    });

    test('returns 404 after clearCredentials on profile switch', () async {
      proxy.registerTrack(
        trackId: '99',
        apiKey: 'synthetic-key',
        arl: 'synthetic-arl',
        backendBaseUrl: 'http://127.0.0.1:${upstream.port}/api/v1',
      );
      proxy.clearCredentials();

      final res = await http.get(Uri.parse(proxy.proxyUrlFor('99')));
      expect(res.statusCode, 404);
    });
  });
}
