/// Global auth state — one AsyncNotifier the router guards listen to.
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
  });

  final AuthPhase phase;
  final AppUser? user;
  final bool busy;
  final String? error;

  AuthState copyWith({
    AuthPhase? phase,
    AppUser? user,
    bool? busy,
    String? error,
    bool clearError = false,
  }) =>
      AuthState(
        phase: phase ?? this.phase,
        user: user ?? this.user,
        busy: busy ?? this.busy,
        error: clearError ? null : (error ?? this.error),
      );
}

class AuthController extends AsyncNotifier<AuthState> {
  AuthRepository get _repo => AuthRepository(ApiClient.instance);

  @override
  Future<AuthState> build() async {
    final cached = await _repo.cachedUser();
    if (cached == null) return const AuthState(phase: AuthPhase.signedOut);

    // Validate the stored session against the server; expired + no refresh
    // token → signed out automatically.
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

  Future<void> login(String email, String password) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      try {
        final user = await _repo.login(email, password);
        return AuthState(phase: AuthPhase.signedIn, user: user);
      } on ApiException catch (e) {
        return AuthState(
            phase: AuthPhase.signedOut, error: e.message);
      }
    });
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
    String? address,
    String? barangay,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      try {
        final user = await _repo.register(
          fullName: fullName,
          email: email,
          password: password,
          phone: phone,
          address: address,
          barangay: barangay,
        );
        return AuthState(phase: AuthPhase.signedIn, user: user);
      } on ApiException catch (e) {
        String message = e.message;
        final field = e.fieldErrors.keys.isNotEmpty ? e.fieldErrors.keys.first : null;
        final firstError = e.fieldErrors[field];
        if (firstError is List && firstError.isNotEmpty) {
          message = "$field: ${firstError.first}";
        } else if (firstError is String) {
          message = firstError;
        }
        return AuthState(phase: AuthPhase.signedOut, error: message);
      }
    });
  }

  Future<void> logout() async {
    await _repo.logout();
    state = const AsyncValue.data(AuthState(phase: AuthPhase.signedOut));
  }

  /// Optimistic error banner reset.
  void clearError() {
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncValue.data(current.copyWith(clearError: true));
    }
  }

  Future<void> refreshUser() async {
    try {
      final user = await _repo.me();
      state = AsyncValue.data(
          state.valueOrNull?.copyWith(user: user) ??
              AuthState(phase: AuthPhase.signedIn, user: user));
    } catch (_) {
      // Silent — profile screen shows its own error states.
    }
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthState>(AuthController.new);

/// Convenience stream of the current user (null when signed out).
final currentUserProvider = Provider<AppUser?>(
    (ref) => ref.watch(authControllerProvider).valueOrNull?.user);
