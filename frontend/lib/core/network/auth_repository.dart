/// Auth repository — register/login/refresh/me against the Flask JWT API.
library;

import "dart:convert";

import "api_client.dart";
import "api_endpoints.dart";
import "auth_storage.dart";
import "../models/models.dart";

class AuthRepository {
  AuthRepository(this._client);

  final ApiClient _client;

  /// register → {user, tokens}; also persists tokens + cached user.
  Future<AppUser> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
    String? address,
    String? barangay,
  }) async {
    final data = await _client.post(ApiEndpoints.register, body: {
      "full_name": fullName,
      "email": email,
      "password": password,
      "confirm_password": password,
      if (phone != null && phone.isNotEmpty) "phone": phone,
      if (address != null && address.isNotEmpty) "address": address,
      if (barangay != null && barangay.isNotEmpty) "barangay": barangay,
    });
    return _persist(data, loginFallback: true);
  }

  Future<AppUser> login(String email, String password) async {
    final data = await _client.post(ApiEndpoints.login, body: {
      "email": email,
      "password": password,
    });
    return _persist(data);
  }

  /// Server says who we are (also refreshes the cached profile on bootstrap).
  Future<AppUser> me() async {
    final data = await _client.get(ApiEndpoints.me);
    final user = AppUser.fromMap((data["user"] as Map).cast<String, dynamic>());
    await AuthStorage.instance.saveUser(jsonEncode(user.toMap()));
    return user;
  }

  Future<void> logout() async {
    try {
      await _client.post(ApiEndpoints.logout);
    } catch (_) {
      // Stateless JWT — clearing local storage is the real sign-out.
    }
    await AuthStorage.instance.clearTokens();
  }

  /// Nothing stored yet → the guard routes to /login.
  Future<AppUser?> cachedUser() async {
    final raw = await AuthStorage.instance.userJson;
    final refresh = await AuthStorage.instance.refresh;
    if (raw == null || refresh == null) return null;
    try {
      return AppUser.fromMap(
          (jsonDecode(raw) as Map).cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  Future<AppUser> _persist(Map data, {bool loginFallback = false}) async {
    final tokens = (data["tokens"] ?? const {}) as Map;
    await AuthStorage.instance.save(
      access: (tokens["access_token"] ?? "") as String,
      refresh: (tokens["refresh_token"] ?? "") as String,
      userJson: jsonEncode(
          AppUser.fromMap((data["user"] as Map).cast<String, dynamic>()).toMap()),
    );
    return AppUser.fromMap((data["user"] as Map).cast<String, dynamic>());
  }
}
