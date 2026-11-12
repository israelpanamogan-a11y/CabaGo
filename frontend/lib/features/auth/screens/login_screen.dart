/// Login - split-screen with branded visual (.auth-wrap).
///
/// Two steps (handout §8): username + password + CAPTCHA, then the
/// 6-digit code the server emails. The session only exists after the
/// code is accepted.
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/layout.dart";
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
  int _resendSeconds = 0;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _captcha.dispose();
    _otp.dispose();
    super.dispose();
  }

  void _startResendTimer() {
    _resendSeconds = 60;
    Future<void>.delayed(const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() {
        if (_resendSeconds > 0) _resendSeconds -= 1;
      });
      if (_resendSeconds > 0) _startResendTimer();
    });
  }

  Future<void> _submitPassword() async {
    ref.read(authControllerProvider.notifier).clearError();
    if (!_formKey.currentState!.validate()) return;
    final challenge = ref.read(captchaControllerProvider);
    if (challenge == null) return;
    final ok = await ref.read(authControllerProvider.notifier).loginWithPassword(
          username: _username.text.trim(),
          password: _password.text,
          captchaId: challenge.id,
          captchaAnswer: _captcha.text.trim(),
        );
    if (!mounted) return;
    if (ok) {
      setState(() => _stepTwo = true);
      _startResendTimer();
    } else {
      // A new CAPTCHA after every attempt.
      ref.read(captchaControllerProvider.notifier).refresh();
      _captcha.clear();
    }
  }

  Future<void> _submitOtp() async {
    ref.read(authControllerProvider.notifier).clearError();
    final ok = await ref.read(authControllerProvider.notifier).loginWithOtp(
          username: _username.text.trim(),
          code: _otp.text.trim(),
        );
    if (!mounted) return;
    if (ok) {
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
                      Text("Time to eat well again.",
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
                      if (error != null && error.isNotEmpty) ...[
                        AuthErrorBanner(message: error),
                        const SizedBox(height: 16),
                      ],
                      if (!_stepTwo) ...[
                        AuthField(
                          controller: _username,
                          label: "Username or email",
                          hint: "you@cabago.ph",
                          icon: Icons.alternate_email_rounded,
                          validator: (v) => (v == null || v.trim().isEmpty)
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
                                fontSize: 13.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _captcha,
                                textCapitalization: TextCapitalization.characters,
                                decoration: const InputDecoration(
                                    hintText: "Type the code"),
                                validator: (v) => (v == null || v.trim().isEmpty)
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
                          helper:
                              "The code expires in 4 minutes. Check your inbox.",
                          onCompleted: (_) => _submitOtp(),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.mail_outline_rounded,
                                size: 15, color: AppColors.muted),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                "Sent to the email on your account.",
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5, color: AppColors.muted),
                              ),
                            ),
                            if (_resendSeconds > 0)
                              Text("Resend in ${_resendSeconds}s",
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.muted))
                            else
                              GestureDetector(
                                onTap: () {
                                  ref
                                      .read(authControllerProvider.notifier)
                                      .resendLoginCode(_username.text.trim());
                                  _startResendTimer();
                                },
                                child: const Text("Resend code",
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.brand)),
                              ),
                          ],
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
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: CabagoButton(
                          label: _stepTwo ? "Verify and sign in" : "Log in",
                          onPressed:
                              busy ? null : (_stepTwo ? _submitOtp : _submitPassword),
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

/// Labeled field with inline icon + focus ring (uses the global
/// InputDecorationTheme; focus ring color comes from the theme).
class AuthField extends StatelessWidget {
  const AuthField({super.key,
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
            prefixIcon:
                Icon(icon, size: 17, color: AppColors.muted),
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
