/// JWT storage backed by flutter_secure_storage.
library;

import "package:flutter_secure_storage/flutter_secure_storage.dart";

class AuthStorage {
  AuthStorage._();
  static final AuthStorage instance = AuthStorage._();

  static const _storage = FlutterSecureStorage();

  static const _accessTokenKey = "cabago.access";
  static const _refreshTokenKey = "cabago.refresh";
  static const _userKey = "cabago.user";

  Future<void> save(
      {required String access, required String refresh, String? userJson}) async {
    await _storage.write(key: _accessTokenKey, value: access);
    await _storage.write(key: _refreshTokenKey, value: refresh);
    if (userJson != null) {
      await _storage.write(key: _userKey, value: userJson);
    }
  }

  Future<String?> get access async =>
      await _storage.read(key: _accessTokenKey);

  Future<String?> get refresh async =>
      await _storage.read(key: _refreshTokenKey);

  Future<bool> get hasRefreshToken async =>
      await _storage.read(key: _refreshTokenKey) != null;

  Future<void> clearTokens() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }

  /// Stored user payload survives app restarts so guards can route by role
  /// without a network call (server is still the source of truth; /auth/me
  /// refreshes this on bootstrap).
  Future<String?> get userJson async => await _storage.read(key: _userKey);

  Future<void> saveUser(String json) => _storage.write(key: _userKey, value: json);
}
