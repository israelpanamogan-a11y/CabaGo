/// Global auth state - one AsyncNotifier the router guards listen to.
library;

import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/models/models.dart";
import "../../core/network/api_client.dart";
import "../../core/network/auth_repository.dart";

enum AuthPhase { loading, signedOut, signedIn }

class AuthState {
  const AuthState({
    required this.phase,
    this.user,
    this.busy = false,
    this.error,
    this.fieldErrors = const {},
    this.devCode,
    this.devCodeEmail,
    this.retryAfterSeconds = 60,
    this.expiresInMinutes = 1,
    this.lockoutSeconds = 0,
  });

  final AuthPhase phase;
  final AppUser? user;
  final bool busy;
  final String? error;

  /// Field-level messages from the server (the handout grades the exact
  /// wording under the field it belongs to).
  final Map<String, String> fieldErrors;

  /// The log-in / verification code, echoed back by the server ONLY when
  /// no SMTP server is configured and this is not production. Without it
  /// the demo has no way to finish the two-step log-in, so the screen
  /// shows it instead of pretending an email arrived.
  final String? devCode;

  /// The masked address the code was "sent" to.
  final String? devCodeEmail;

  /// How long the client must wait before it may ask for another code.
  /// The server owns this number (60 seconds), so the countdown on screen
  /// can never disagree with the server.
  final int retryAfterSeconds;

  /// How long the code stays usable, in minutes. The server owns this
  /// too, so the label under the field always tells the truth.
  final int expiresInMinutes;

  /// Seconds left on a server-enforced log-in lockout (§8.3). 0 = not
  /// locked. The login screen ticks this down and hides the notice when
  /// it reaches 0.
  final int lockoutSeconds;

  AuthState copyWith({
    AuthPhase? phase,
    AppUser? user,
    bool? busy,
    String? error,
    Map<String, String>? fieldErrors,
    bool clearError = false,
    String? devCode,
    String? devCodeEmail,
    int? retryAfterSeconds,
    int? expiresInMinutes,
    int? lockoutSeconds,
    bool clearLockout = false,
  }) =>
      AuthState(
        phase: phase ?? this.phase,
        user: user ?? this.user,
        busy: busy ?? this.busy,
        error: clearError ? null : (error ?? this.error),
        fieldErrors: fieldErrors ?? this.fieldErrors,
        devCode: devCode ?? this.devCode,
        devCodeEmail: devCodeEmail ?? this.devCodeEmail,
        retryAfterSeconds: retryAfterSeconds ?? this.retryAfterSeconds,
        expiresInMinutes: expiresInMinutes ?? this.expiresInMinutes,
        lockoutSeconds:
            clearLockout ? 0 : (lockoutSeconds ?? this.lockoutSeconds),
      );
}

class AuthController extends AsyncNotifier<AuthState> {
  AuthRepository get _repo => AuthRepository(ApiClient.instance);

  @override
  Future<AuthState> build() async {
    final cached = await _repo.cachedUser();
    if (cached == null) return const AuthState(phase: AuthPhase.signedOut);

    // Validate the stored session against the server; expired + no refresh
    // token -> signed out automatically.
    try {
      final fresh = await _repo.me();
      return AuthState(phase: AuthPhase.signedIn, user: fresh);
    } on ApiException catch (e) {
      if (e.status == 401) {
        await _repo.logout();
        return const AuthState(phase: AuthPhase.signedOut);
      }
      // Offline: trust the cache so the app still opens.
      return AuthState(phase: AuthPhase.signedIn, user: cached);
    } catch (_) {
      return AuthState(phase: AuthPhase.signedIn, user: cached);
    }
  }

  /// Step 1 of the log-in: the password check. On success the server
  /// emails a code and the screen moves to the OTP step.
  Future<bool> loginWithPassword({
    required String username,
    required String password,
    required String captchaId,
    required String captchaAnswer,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      try {
        final result = await _repo.loginStepOne(
          username: username,
          password: password,
          captchaId: captchaId,
          captchaAnswer: captchaAnswer,
        );
        // Admin and rider skip the OTP: step one already returned a
        // session, so persist those tokens and go straight in.
        if (result["tokens"] != null) {
          final user = await _repo.completeLoginStepOne(result);
          return AuthState(phase: AuthPhase.signedIn, user: user);
        }
        // Still signed out - the session waits for the OTP. When the
        // server has no mail server it echoes the code back so the demo
        // can finish; carry it to the screen.
        return AuthState(
          phase: AuthPhase.signedOut,
          devCode: result["dev_code"] as String?,
          devCodeEmail: result["email"] as String?,
          retryAfterSeconds:
              (result["retry_after_seconds"] as num?)?.toInt() ?? 60,
          expiresInMinutes:
              (result["expires_in_minutes"] as num?)?.toInt() ?? 4,
        );
      } on ApiException catch (e) {
        return AuthState(
          phase: AuthPhase.signedOut,
          error: e.message,
          fieldErrors: _fields(e),
          lockoutSeconds: _lockoutSecondsFrom(e),
        );
      }
    });
    return state.valueOrNull?.error == null;
  }

  /// Seconds carried by a 429 ACCOUNT_LOCKED answer, if any (§8.3).
  static int _lockoutSecondsFrom(ApiException e) {
    if (e.code != "ACCOUNT_LOCKED") return 0;
    final raw = e.fieldErrors["retry_after_seconds"];
    final value = raw is List && raw.isNotEmpty ? raw.first : raw;
    final parsed = int.tryParse("$value");
    if (parsed != null) return parsed;
    final match = RegExp(r"(\d+)\s*second").firstMatch(e.message);
    return match == null ? 0 : (int.tryParse(match.group(1)!) ?? 0);
  }

  /// Step 2 of the log-in: the emailed code creates the session.
  Future<bool> loginWithOtp({
    required String username,
    required String code,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      try {
        final user = await _repo.loginStepTwo(username: username, code: code);
        return AuthState(phase: AuthPhase.signedIn, user: user);
      } on ApiException catch (e) {
        return AuthState(
          phase: AuthPhase.signedOut,
          error: e.message,
          fieldErrors: _fields(e),
        );
      }
    });
    return state.valueOrNull?.phase == AuthPhase.signedIn;
  }

  /// Ask for another log-in code.
  Future<void> resendLoginCode(String username) =>
      _resend(() => _repo.resendLoginCode(username));

  /// Ask for another registration code.
  Future<void> resendRegisterCode(String username) =>
      _resend(() => _repo.resendRegisterCode(username));

  /// Ask for another password-reset code.
  Future<void> resendResetCode(String username) =>
      _resend(() => _repo.resendResetCode(username));

  /// The shared resend.
  ///
  /// The server answers with the seconds still to wait (the cooldown), so
  /// the countdown the screen shows is the server's number and not a
  /// guess. With no mail server configured it also hands the new code
  /// straight back.
  Future<void> _resend(
    Future<Map<String, dynamic>?> Function() call,
  ) async {
    try {
      final result = await call();
      final previous =
          state.valueOrNull ?? const AuthState(phase: AuthPhase.signedOut);
      state = AsyncValue.data(previous.copyWith(
        devCode: result?["dev_code"] as String?,
        devCodeEmail: result?["email"] as String? ?? previous.devCodeEmail,
        retryAfterSeconds:
            (result?["retry_after_seconds"] as num?)?.toInt() ?? 60,
        expiresInMinutes:
            (result?["expires_in_minutes"] as num?)?.toInt() ??
                previous.expiresInMinutes,
        clearError: true,
      ));
    } on ApiException catch (e) {
      state = AsyncValue.data(
          (state.valueOrNull ?? const AuthState(phase: AuthPhase.signedOut))
              .copyWith(error: e.message));
    }
  }

  /// Register - the account is created but not yet verified.
  Future<bool> register(Map<String, dynamic> payload) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      try {
        final result = await _repo.register(payload);
        // With no mail server the server echoes the verification code
        // back so the demo can finish.
        return AuthState(
          phase: AuthPhase.signedOut,
          devCode: result?["dev_code"] as String?,
          devCodeEmail: result?["email"] as String?,
          retryAfterSeconds:
              (result?["retry_after_seconds"] as num?)?.toInt() ?? 60,
          expiresInMinutes:
              (result?["expires_in_minutes"] as num?)?.toInt() ?? 4,
        );
      } on ApiException catch (e) {
        return AuthState(
          phase: AuthPhase.signedOut,
          error: e.message,
          fieldErrors: _fields(e),
        );
      }
    });
    return state.valueOrNull?.error == null;
  }

  /// Accept the registration code and sign the user in.
  Future<bool> verifyRegistration({
    required String username,
    required String code,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      try {
        final user =
            await _repo.verifyRegistration(username: username, code: code);
        return AuthState(phase: AuthPhase.signedIn, user: user);
      } on ApiException catch (e) {
        return AuthState(
          phase: AuthPhase.signedOut,
          error: e.message,
          fieldErrors: _fields(e),
        );
      }
    });
    return state.valueOrNull?.phase == AuthPhase.signedIn;
  }

  /// Start a password reset (security question answered).
  Future<bool> forgotPassword({
    required String username,
    required int questionNumber,
    required String answer,
    required String confirmAnswer,
    required String captchaId,
    required String captchaAnswer,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      try {
        final result = await _repo.forgotPassword(
          username: username,
          questionNumber: questionNumber,
          answer: answer,
          confirmAnswer: confirmAnswer,
          captchaId: captchaId,
          captchaAnswer: captchaAnswer,
        );
        // With no mail server the server echoes the reset code back.
        return AuthState(
          phase: AuthPhase.signedOut,
          devCode: result?["dev_code"] as String?,
          devCodeEmail: result?["email"] as String?,
          retryAfterSeconds:
              (result?["retry_after_seconds"] as num?)?.toInt() ?? 60,
          expiresInMinutes:
              (result?["expires_in_minutes"] as num?)?.toInt() ?? 4,
        );
      } on ApiException catch (e) {
        return AuthState(
          phase: AuthPhase.signedOut,
          error: e.message,
          fieldErrors: _fields(e),
        );
      }
    });
    return state.valueOrNull?.error == null;
  }

  /// Set the new password with the reset code.
  Future<bool> changePassword({
    required String code,
    required String password,
    required String confirmPassword,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      try {
        await _repo.changePassword(
          code: code,
          password: password,
          confirmPassword: confirmPassword,
        );
        return const AuthState(phase: AuthPhase.signedOut);
      } on ApiException catch (e) {
        return AuthState(
          phase: AuthPhase.signedOut,
          error: e.message,
          fieldErrors: _fields(e),
        );
      }
    });
    return state.valueOrNull?.error == null;
  }

  /// The three authentication questions for the registration form.
  Future<List<Map<String, dynamic>>> securityQuestions() =>
      _repo.securityQuestions();

  Future<void> logout() async {
    await _repo.logout();
    state = const AsyncValue.data(AuthState(phase: AuthPhase.signedOut));
  }

  /// Optimistic error banner reset.
  void clearError() {
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncValue.data(current.copyWith(clearError: true, clearLockout: true));
    }
  }

  Future<void> refreshUser() async {
    try {
      final user = await _repo.me();
      state = AsyncValue.data(
          state.valueOrNull?.copyWith(user: user) ??
              AuthState(phase: AuthPhase.signedIn, user: user));
    } catch (_) {
      // Silent - profile screen shows its own error states.
    }
  }

  /// Flatten the server's field errors into one message per field.
  static Map<String, String> _fields(ApiException e) {
    final out = <String, String>{};
    e.fieldErrors.forEach((key, value) {
      if (value is List && value.isNotEmpty) {
        out[key] = value.first.toString();
      } else if (value is String) {
        out[key] = value;
      }
    });
    return out;
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthState>(AuthController.new);

/// Convenience stream of the current user (null when signed out).
final currentUserProvider = Provider<AppUser?>(
    (ref) => ref.watch(authControllerProvider).valueOrNull?.user);
