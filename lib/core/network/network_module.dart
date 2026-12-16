import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:injectable/injectable.dart';

@module
abstract class NetworkModule {
  @lazySingleton
  Dio get dio {
    const compileBaseUrl = String.fromEnvironment(
      'API_URL',
      defaultValue: 'http://localhost:8000/api/v1',
    );
    final envUrl = dotenv.isInitialized ? dotenv.env['API_URL'] : null;
    String baseUrl = (envUrl != null && envUrl.isNotEmpty)
        ? envUrl
        : compileBaseUrl;
    if (!baseUrl.endsWith('/')) {
      baseUrl += '/';
    }

    final apiKey = dotenv.isInitialized ? (dotenv.env['API_KEY'] ?? '') : '';
    final providerArl =
        dotenv.isInitialized ? (dotenv.env['PROVIDER_ARL'] ?? '') : '';

    final dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'X-API-Key': apiKey,
          if (providerArl.isNotEmpty) 'X-Stream-Auth': providerArl,
        },
      ),
    );

    return dio;
  }
}
