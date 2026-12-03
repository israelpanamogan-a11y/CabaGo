/// Login - split-screen with branded visual (.auth-wrap).
///
/// Two steps (handout §8) for the customer and restaurant roles:
/// username + password + CAPTCHA, then the 6-digit code the server
/// emails. The session only exists after the code is accepted.
///
/// The admin and rider roles are provisioned accounts, not
/// self-registered, so they skip the emailed code: the first step signs
/// them straight in.
library;

import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/layout.dart";
import "../../shared/widgets/motion.dart";
import "../auth_controller.dart";
import "../widgets/auth_widgets.dart";

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _captcha = TextEditingController();
  final _otp = TextEditingController();
  bool _obscure = true;
  bool _stepTwo = false;

  /// Live lockout countdown (§8.3): seconds left on a server lock.
  int _lockRemaining = 0;
  Timer? _lockTimer;

  /// Why the CAPTCHA could not be used (shown instead of failing silently).
  String? _captchaError;

  @override
  void dispose() {
    _lockTimer?.cancel();
    _username.dispose();
    _password.dispose();
    _captcha.dispose();
    _otp.dispose();
    super.dispose();
  }

  /// Start (or restart) the visible lockout countdown. It ticks once a
  /// second and, at 0, clears the error so the notice disappears and the
  /// Log-in button re-enables (§8.3).
  void _startLockout(int seconds) {
    _lockTimer?.cancel();
    setState(() => _lockRemaining = seconds);
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final next = _lockRemaining - 1;
      setState(() => _lockRemaining = next < 0 ? 0 : next);
      if (next <= 0) {
        timer.cancel();
        _lockTimer = null;
        ref.read(authControllerProvider.notifier).clearError();
      }
    });
  }

  Future<void> _submitPassword() async {
    ref.read(authControllerProvider.notifier).clearError();
    if (!_formKey.currentState!.validate()) return;
    final challenge = ref.read(captchaControllerProvider);
    if (challenge == null || challenge.isBroken || challenge.id.isEmpty) {
      // Never fail silently: say why the CAPTCHA could not be used.
      setState(() => _captchaError = challenge?.error ??
          "The CAPTCHA did not load. Check that the API is running.");
      return;
    }
    setState(() => _captchaError = null);
    final ok =
        await ref.read(authControllerProvider.notifier).loginWithPassword(
              username: _username.text.trim(),
              password: _password.text,
              captchaId: challenge.id,
              captchaAnswer: _captcha.text.trim(),
            );
    if (!mounted) return;
    if (!ok) {
      // A new CAPTCHA after every attempt.
      ref.read(captchaControllerProvider.notifier).refresh();
      _captcha.clear();
      final lock =
          ref.read(authControllerProvider).valueOrNull?.lockoutSeconds ?? 0;
      if (lock > 0) _startLockout(lock);
      return;
    }
    // Admin and rider skip the emailed code, so the session already
    // exists - go straight in. Everyone else moves to the OTP step.
    if (ref.read(authControllerProvider).valueOrNull?.phase ==
        AuthPhase.signedIn) {
      _goHome();
    } else {
      setState(() => _stepTwo = true);
    }
  }

  /// Send the signed-in user to their role's home.
  void _goHome() {
    final home = ref.read(currentUserProvider);
    final role = home?.role ?? "customer";
    context.go(role == "admin"
        ? "/admin"
        : role == "restaurant"
            ? "/owner"
            : role == "rider"
                ? "/rider"
                : "/dashboard");
  }

  Future<void> _submitOtp() async {
    ref.read(authControllerProvider.notifier).clearError();
    final ok = await ref.read(authControllerProvider.notifier).loginWithOtp(
          username: _username.text.trim(),
          code: _otp.text.trim(),
        );
    if (!mounted) return;
    if (ok) {
      _goHome();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final busy = auth.isLoading;
    final error = auth.valueOrNull?.error;
    // When the server has no mail server configured it echoes the code
    // back. Show it, otherwise the demo has no way to finish the log-in.
    final devCode = auth.valueOrNull?.devCode;
    final devCodeEmail = auth.valueOrNull?.devCodeEmail;
    // The server owns the cooldown, so the countdown matches the rule it
    // actually enforces.
    final retryAfterSeconds = auth.valueOrNull?.retryAfterSeconds ?? 60;
    // ...and the expiry, so the label under the field is always true.
    final expiresInMinutes = auth.valueOrNull?.expiresInMinutes ?? 1;

    final panel = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(56, 28, 56, 0),
          child: Row(
            children: [
              BrandMark(onTap: () => context.go("/")),
              const Spacer(),
              Text("New here? Create an account",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5, color: AppColors.muted)),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => context.go("/register"),
                child: Text("Sign up",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brand)),
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () => context.go("/"),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.arrow_back_rounded,
                                size: 15, color: AppColors.inkSoft),
                            const SizedBox(width: 8),
                            Text("Back to home",
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.inkSoft)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Eyebrow(text: "Welcome back, kababayan."),
                      const SizedBox(height: 10),
                      TextReveal("Time to eat well again.",
                          delay: const Duration(milliseconds: 80),
                          stagger: const Duration(milliseconds: 26),
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.02)),
                      const SizedBox(height: 10),
                      Text(
                        _stepTwo
                            ? "Enter the 6-digit code we emailed you."
                            : "Log in to pick up where your cravings left off.",
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 14.5, color: AppColors.muted),
                      ),
                      const SizedBox(height: 28),
                      if (_lockRemaining > 0) ...[
                        _LockoutBanner(seconds: _lockRemaining),
                        const SizedBox(height: 16),
                      ] else if (error != null && error.isNotEmpty) ...[
                        AuthErrorBanner(message: error),
                        const SizedBox(height: 16),
                      ],
                      if (_captchaError != null) ...[
                        AuthErrorBanner(message: _captchaError!),
                        const SizedBox(height: 16),
                      ],
                      StepTransition(
                        stepKey: _stepTwo,
                        child: Column(
                          key: ValueKey("login-step-$_stepTwo"),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!_stepTwo) ...[
                              AuthField(
                                controller: _username,
                                label: "Username or email",
                                hint: "you@cabago.ph",
                                icon: Icons.alternate_email_rounded,
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? "Username or email is required."
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              AuthField(
                                controller: _password,
                                label: "Password",
                                hint: "Your password",
                                icon: Icons.lock_outline_rounded,
                                obscureText: _obscure,
                                onToggleObscure: () =>
                                    setState(() => _obscure = !_obscure),
                                validator: (v) => (v == null || v.isEmpty)
                                    ? "Password is required."
                                    : null,
                              ),
                              const SizedBox(height: 14),
                              // CAPTCHA - checked on the server (§7).
                              Text("CAPTCHA",
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 8),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _captcha,
                                      textCapitalization:
                                          TextCapitalization.characters,
                                      decoration: const InputDecoration(
                                          hintText: "Type the code"),
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty)
                                              ? "Captcha is required."
                                              : null,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const CaptchaImage(),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerRight,
                                child: GestureDetector(
                                  onTap: () => context.go("/forgot-password"),
                                  child: const Text("Forgot your password?",
                                      style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.brand)),
                                ),
                              ),
                            ] else ...[
                              OtpField(
                                controller: _otp,
                                helper: "The code expires in $expiresInMinutes "
                                    "minute${expiresInMinutes == 1 ? "" : "s"}. "
                                    "Check your inbox.",
                                onCompleted: (_) => _submitOtp(),
                              ),
                              const SizedBox(height: 10),
                              // "Resend code" with the server's 60 second
                              // cooldown running.
                              AuthResendControl(
                                cooldownSeconds: retryAfterSeconds,
                                onResend: () => ref
                                    .read(authControllerProvider.notifier)
                                    .resendLoginCode(_username.text.trim()),
                              ),
                              // No SMTP server is configured, so no email will
                              // ever arrive. The server hands the code back
                              // instead - show it, with a one-tap fill.
                              if (devCode != null && devCode.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                AuthDevCodePanel(
                                  code: devCode,
                                  email: devCodeEmail,
                                  controller: _otp,
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: CabagoButton(
                          label: _stepTwo ? "Verify and sign in" : "Log in",
                          onPressed: busy || _lockRemaining > 0
                              ? null
                              : (_stepTwo ? _submitOtp : _submitPassword),
                        ),
                      ),
                      if (!_stepTwo) ...[
                        const SizedBox(height: 16),
                        Center(
                          child: GestureDetector(
                            onTap: () => context.go("/privacy-notice"),
                            child: const Text("Read our Privacy Notice",
                                style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.muted,
                                    decoration: TextDecoration.underline)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return AuthShell(
      imageUrl:
          "https://images.unsplash.com/photo-1414235077428-338989a2e8c0?auto=format&fit=crop&w=1100&q=60",
      eyebrow: "♥ YOUR NEIGHBORHOOD, SERVED.",
      headline: "Your favorites.\nOne happy place.",
      copy:
          "The local spots you love, the flavors you crave, and a little less \"what's for dinner?\"",
      child: panel,
    );
  }
}

/// Shared error banner for auth screens.
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: BorderRadius.circular(AppRadius.field),
        border: Border.all(color: AppColors.errorLine),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 16, color: AppColors.errorInk),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.errorInk)),
          ),
        ],
      ),
    );
  }
}

/// Red lockout notice with the live "retry in N s" counter (§8.3).
class _LockoutBanner extends StatelessWidget {
  const _LockoutBanner({required this.seconds});

  final int seconds;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: BorderRadius.circular(AppRadius.field),
        border: Border.all(color: AppColors.errorLine),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_clock_rounded,
              size: 16, color: AppColors.errorInk),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "Account locked. Try again in $seconds second${seconds == 1 ? "" : "s"}.",
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.errorInk),
            ),
          ),
        ],
      ),
    );
  }
}

/// Labeled field with inline icon + focus ring (uses the global
/// InputDecorationTheme; focus ring color comes from the theme).
class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.validator,
    this.obscureText = false,
    this.onToggleObscure,
    this.optionalLabel,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final String? Function(String?)? validator;
  final bool obscureText;
  final VoidCallback? onToggleObscure;
  final String? optionalLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
            TextSpan(children: [
              TextSpan(text: label),
              if (optionalLabel != null)
                TextSpan(
                    text: " $optionalLabel",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12, color: AppColors.muted)),
            ]),
            style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          validator: validator,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, size: 17, color: AppColors.muted),
            suffixIcon: onToggleObscure == null
                ? null
                : IconButton(
                    padding: EdgeInsets.zero,
                    iconSize: 16,
                    icon: Icon(
                      obscureText
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: AppColors.muted,
                    ),
                    onPressed: onToggleObscure,
                  ),
          ),
        ),
      ],
    );
  }
}
