/// Auth repository - register / log-in (password then OTP) / recovery.
///
/// The log-in is two steps (handout §8.1): the password is checked first
/// and the server emails a 6-digit code; the session only exists once
/// that code is accepted.
library;

import "dart:convert";

import "package:dio/dio.dart";

import "api_client.dart";
import "api_endpoints.dart";
import "auth_storage.dart";
import "../models/models.dart";

/// A CAPTCHA image + the id the server keeps the answer under.
class CaptchaChallenge {
  const CaptchaChallenge({required this.id, required this.imageBytes});

  final String id;
  final List<int> imageBytes;
}

class AuthRepository {
  AuthRepository(this._client);

  final ApiClient _client;

  // ------------------------------------------------------------------
  // CAPTCHA (handout §7)
  // ------------------------------------------------------------------

  /// Fetch a fresh CAPTCHA image. The answer never leaves the server.
  Future<CaptchaChallenge> captcha() async {
    final response = await _client.dio.get<List<int>>(
      ApiEndpoints.captcha,
      options: Options(responseType: ResponseType.bytes),
    );
    final id = response.headers.value("x-captcha-id") ?? "";
    if (id.isEmpty) {
      // A browser can only read a response header the server exposes. If
      // the id is missing, the server never got the header (or the CORS
      // setup hides it) and every log-in would be refused with "Captcha
      // is required." - so say what is actually wrong instead.
      throw ApiException(
        0,
        "The CAPTCHA could not be loaded. Check that the API exposes the "
        "X-Captcha-Id header.",
        const {},
        "CAPTCHA_UNAVAILABLE",
      );
    }
    return CaptchaChallenge(id: id, imageBytes: response.data ?? const []);
  }

  // ------------------------------------------------------------------
  // Registration (handout §4, §6)
  // ------------------------------------------------------------------

  /// Register. The account is created but not verified: the server
  /// emails a code, and [verifyRegistration] activates it.
  Future<Map<String, dynamic>?> register(Map<String, dynamic> payload) async {
    final data = await _client.post(ApiEndpoints.register, body: payload);
    return (data as Map?)?.cast<String, dynamic>();
  }

  /// Accept the registration code and sign the user in.
  Future<AppUser> verifyRegistration({
    required String username,
    required String code,
  }) async {
    final data = await _client.post(
      ApiEndpoints.registerVerify,
      body: {"username": username, "code": code},
    );
    return _persist(data);
  }

  // ------------------------------------------------------------------
  // Log in (handout §8)
  // ------------------------------------------------------------------

  /// Step 1 - check the password and ask the server to email a code.
  Future<Map<String, dynamic>> loginStepOne({
    required String username,
    required String password,
    required String captchaId,
    required String captchaAnswer,
  }) async {
    final data = await _client.post(ApiEndpoints.login, body: {
      "username": username,
      "password": password,
      "captcha": captchaAnswer,
      "captcha_id": captchaId,
    });
    return (data as Map).cast<String, dynamic>();
  }

  /// Step 2 - the emailed code creates the session.
  Future<AppUser> loginStepTwo({
    required String username,
    required String code,
  }) async {
    final data = await _client.post(
      ApiEndpoints.loginVerify,
      body: {"username": username, "code": code},
    );
    return _persist(data);
  }

  /// Save a session that step one already produced.
  ///
  /// The admin and rider roles skip the OTP, so their log-in response
  /// carries the tokens; store them exactly like step two does.
  Future<AppUser> completeLoginStepOne(Map<String, dynamic> data) =>
      _persist(data);

  /// Ask for another log-in code (60 second cooldown).
  Future<Map<String, dynamic>?> resendLoginCode(String username) async {
    return resendOtp(ApiEndpoints.loginResend, username);
  }

  /// Ask for another registration code (60 second cooldown).
  Future<Map<String, dynamic>?> resendRegisterCode(String username) async {
    return resendOtp(ApiEndpoints.registerResend, username);
  }

  /// Ask for another password-reset code (60 second cooldown).
  Future<Map<String, dynamic>?> resendResetCode(String username) async {
    return resendOtp(ApiEndpoints.resetResend, username);
  }

  /// The shared "send me another code" call.
  ///
  /// The server owns the cooldown: it answers with the number of seconds
  /// still to wait, so the countdown on screen always matches the server.
  Future<Map<String, dynamic>?> resendOtp(String path, String username) async {
    final data = await _client.post(path, body: {"username": username});
    return (data as Map?)?.cast<String, dynamic>();
  }

  // ------------------------------------------------------------------
  // Recovery (handout §10, §11)
  // ------------------------------------------------------------------

  /// Answer a security question to start a reset.
  Future<Map<String, dynamic>?> forgotPassword({
    required String username,
    required int questionNumber,
    required String answer,
    required String confirmAnswer,
    required String captchaId,
    required String captchaAnswer,
  }) async {
    final data = await _client.post(ApiEndpoints.forgotPassword, body: {
      "username": username,
      "question_number": questionNumber,
      "answer": answer,
      "confirm_answer": confirmAnswer,
      "captcha": captchaAnswer,
      "captcha_id": captchaId,
    });
    return (data as Map?)?.cast<String, dynamic>();
  }

  /// Set the new password with the reset code.
  Future<void> changePassword({
    required String code,
    required String password,
    required String confirmPassword,
  }) async {
    await _client.post(ApiEndpoints.changePassword, body: {
      "code": code,
      "password": password,
      "confirm_password": confirmPassword,
    });
  }

  /// The three authentication questions shown at registration.
  Future<List<Map<String, dynamic>>> securityQuestions() async {
    final data = await _client.get(ApiEndpoints.securityQuestions);
    return [
      for (final item in (data["questions"] ?? const []) as List)
        (item as Map).cast<String, dynamic>(),
    ];
  }

  // ------------------------------------------------------------------
  // Session
  // ------------------------------------------------------------------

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
      // Stateless JWT - clearing local storage is the real sign-out.
    }
    await AuthStorage.instance.clearTokens();
  }

  /// Nothing stored yet -> the guard routes to /login.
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

  Future<AppUser> _persist(Map data) async {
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
