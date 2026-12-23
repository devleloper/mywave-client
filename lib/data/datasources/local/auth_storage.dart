import 'package:flutter/services.dart';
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
  final Map<String, String> _memoryFallback = <String, String>{};
  static const String _tokenKey = 'auth_token';
  static const String _accessTokenKey = 'mywave_access_token';
  static const String _refreshTokenKey = 'mywave_refresh_token';

  AuthStorageImpl()
      : _storage = const FlutterSecureStorage(
          // Classic macOS Keychain avoids errSecMissingEntitlement (-34018) on
          // ad-hoc / unsigned local macOS builds while still storing secrets in Keychain.
          mOptions: MacOsOptions(usesDataProtectionKeychain: false),
        );

  Future<void> _write(String key, String value) async {
    _memoryFallback[key] = value;
    try {
      await _storage.write(key: key, value: value);
    } on PlatformException {
      // If an unsigned desktop sandbox blocks Keychain access (-34018), keep
      // credentials strictly in volatile memory for the active session only
      // (never persist plaintext credentials to disk).
    }
  }

  Future<String?> _read(String key) async {
    try {
      final value = await _storage.read(key: key);
      if (value != null && value.isNotEmpty) {
        _memoryFallback[key] = value;
        return value;
      }
    } on PlatformException {
      // Fall back to in-memory session cache when Keychain is unavailable.
    }
    return _memoryFallback[key];
  }

  Future<void> _delete(String key) async {
    _memoryFallback.remove(key);
    try {
      await _storage.delete(key: key);
    } on PlatformException {
      // Already removed from volatile memory.
    }
  }

  @override
  Future<void> saveToken(String token) => _write(_tokenKey, token);

  @override
  Future<String?> getToken() async {
    final access = await _read(_accessTokenKey);
    if (access != null && access.isNotEmpty) return access;
    return _read(_tokenKey);
  }

  @override
  Future<void> clearToken() => clearSession();

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _write(_accessTokenKey, accessToken);
    await _write(_refreshTokenKey, refreshToken);
    await _write(_tokenKey, accessToken);
  }

  @override
  Future<String?> getAccessToken() => _read(_accessTokenKey);

  @override
  Future<String?> getRefreshToken() => _read(_refreshTokenKey);

  @override
  Future<void> clearSession() async {
    await _delete(_accessTokenKey);
    await _delete(_refreshTokenKey);
    await _delete(_tokenKey);
  }
}
