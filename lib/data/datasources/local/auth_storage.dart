import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';

abstract class AuthStorage {
  Future<void> saveToken(String token);
  Future<String?> getToken();
  Future<void> clearToken();

  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
  });
  Future<String?> getAccessToken();
  Future<String?> getRefreshToken();
  Future<void> clearSession();
}

@LazySingleton(as: AuthStorage)
class AuthStorageImpl implements AuthStorage {
  final FlutterSecureStorage _storage;
  static const String _tokenKey = 'auth_token';
  static const String _accessTokenKey = 'mywave_access_token';
  static const String _refreshTokenKey = 'mywave_refresh_token';

  AuthStorageImpl() : _storage = const FlutterSecureStorage();

  @override
  Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  @override
  Future<String?> getToken() async {
    final access = await _storage.read(key: _accessTokenKey);
    if (access != null && access.isNotEmpty) return access;
    return _storage.read(key: _tokenKey);
  }

  @override
  Future<void> clearToken() async {
    await clearSession();
  }

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
    await _storage.write(key: _tokenKey, value: accessToken);
  }

  @override
  Future<String?> getAccessToken() async {
    return _storage.read(key: _accessTokenKey);
  }

  @override
  Future<String?> getRefreshToken() async {
    return _storage.read(key: _refreshTokenKey);
  }

  @override
  Future<void> clearSession() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _tokenKey);
  }
}
