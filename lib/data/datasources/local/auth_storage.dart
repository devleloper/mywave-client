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
  Future<void> savePendingPkce({
    required String state,
    required String verifier,
  });
  Future<String?> consumePendingPkceVerifier(String state);
  Future<void> saveProviderArl(String arl);
  Future<String?> getProviderArl();
  Future<void> clearSession();
}

@LazySingleton(as: AuthStorage)
class AuthStorageImpl implements AuthStorage {
  final FlutterSecureStorage _storage;
  final Map<String, String> _memoryFallback = <String, String>{};
  final Set<String> _loadedKeys = <String>{};
  static const String _tokenKey = 'auth_token';
  static const String _accessTokenKey = 'mywave_access_token';
  static const String _refreshTokenKey = 'mywave_refresh_token';
  static const String _providerArlKey = 'mywave_provider_arl';
  static const String _pkceStateKey = 'mywave_pkce_state';
  static const String _pkceVerifierKey = 'mywave_pkce_verifier';

  AuthStorageImpl()
      : _storage = const FlutterSecureStorage(
          // Classic macOS Keychain avoids errSecMissingEntitlement (-34018) on
          // ad-hoc / unsigned local macOS builds while still storing secrets in Keychain.
          mOptions: MacOsOptions(usesDataProtectionKeychain: false),
        );

  Future<void> _write(String key, String value) async {
    _memoryFallback[key] = value;
    _loadedKeys.add(key);
    try {
      await _storage.write(key: key, value: value);
    } on PlatformException {
      // If an unsigned desktop sandbox blocks Keychain access (-34018), keep
      // credentials strictly in volatile memory for the active session only
      // (never persist plaintext credentials to disk).
    }
  }

  Future<String?> _read(String key) async {
    // Fast path: serve hot credentials from volatile RAM without repeating
    // platform Keychain/Keystore IPC on every HTTP request.
    if (_loadedKeys.contains(key)) {
      return _memoryFallback[key];
    }
    try {
      final value = await _storage.read(key: key);
      _loadedKeys.add(key);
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
    _loadedKeys.add(key);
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
  Future<void> savePendingPkce({
    required String state,
    required String verifier,
  }) async {
    await _write(_pkceStateKey, state);
    await _write(_pkceVerifierKey, verifier);
  }

  @override
  Future<String?> consumePendingPkceVerifier(String state) async {
    final savedState = await _read(_pkceStateKey);
    final savedVerifier = await _read(_pkceVerifierKey);
    await _delete(_pkceStateKey);
    await _delete(_pkceVerifierKey);
    if (savedState == null || savedState != state) return null;
    return savedVerifier;
  }

  @override
  Future<void> saveProviderArl(String arl) => _write(_providerArlKey, arl);

  @override
  Future<String?> getProviderArl() => _read(_providerArlKey);

  @override
  Future<void> clearSession() async {
    await _delete(_accessTokenKey);
    await _delete(_refreshTokenKey);
    await _delete(_providerArlKey);
    await _delete(_pkceStateKey);
    await _delete(_pkceVerifierKey);
    await _delete(_tokenKey);
  }
}
