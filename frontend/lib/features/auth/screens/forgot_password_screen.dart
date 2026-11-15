/// Forgot password (handout §10) and Change password (§11).
///
/// Three steps on one screen:
///   1. username + CAPTCHA + a security question  -> a reset code by email
///   2. the 6-digit reset code + the new password -> done
///
/// The Change Password page only opens for the holder of the code, so
/// typing the URL directly does nothing.
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/utils/validators.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/layout.dart";
import "../auth_controller.dart";
import "../widgets/auth_widgets.dart";
import "login_screen.dart";

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _answer = TextEditingController();
  final _confirmAnswer = TextEditingController();
  final _captcha = TextEditingController();
  final _otp = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  bool _stepTwo = false;
  bool _obscure = true;
  List<Map<String, dynamic>> _questions = const [];
  int? _questionNumber;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  Future<void> _loadQuestions() async {
    try {
      final questions =
          await ref.read(authControllerProvider.notifier).securityQuestions();
      if (!mounted) return;
      setState(() {
        _questions = questions;
        _questionNumber = questions.isEmpty ? null : questions.first["number"] as int;
      });
    } catch (_) {
      // The screen still works - the dropdown stays empty.
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _answer.dispose();
    _confirmAnswer.dispose();
    _captcha.dispose();
    _otp.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submitQuestion() async {
    ref.read(authControllerProvider.notifier).clearError();
    if (!_formKey.currentState!.validate()) return;
    final challenge = ref.read(captchaControllerProvider);
    if (challenge == null) return;
    final ok =
        await ref.read(authControllerProvider.notifier).forgotPassword(
              username: _username.text.trim(),
              questionNumber: _questionNumber ?? 1,
              answer: _answer.text.trim(),
              confirmAnswer: _confirmAnswer.text.trim(),
              captchaId: challenge.id,
              captchaAnswer: _captcha.text.trim(),
            );
    if (!mounted) return;
    if (ok) {
      setState(() => _stepTwo = true);
    } else {
      ref.read(captchaControllerProvider.notifier).refresh();
      _captcha.clear();
    }
  }

  Future<void> _submitNewPassword() async {
    ref.read(authControllerProvider.notifier).clearError();
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(authControllerProvider.notifier).changePassword(
          code: _otp.text.trim(),
          password: _password.text,
          confirmPassword: _confirmPassword.text,
        );
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Successfully Change Password.",
            style: TextStyle(fontSize: 13)),
        behavior: SnackBarBehavior.floating,
      ));
      context.go("/login");
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final busy = auth.isLoading;
    final error = auth.valueOrNull?.error;
    // With no mail server the server echoes the reset code back.
    final devCode = auth.valueOrNull?.devCode;
    final devCodeEmail = auth.valueOrNull?.devCodeEmail;
    // The server owns the resend cooldown.
    final retryAfterSeconds = auth.valueOrNull?.retryAfterSeconds ?? 60;
    // ...and the expiry, so the label under the field is always true.
    final expiresInMinutes = auth.valueOrNull?.expiresInMinutes ?? 1;

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () => context.go("/login"),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.arrow_back_rounded,
                              size: 15, color: AppColors.inkSoft),
                          const SizedBox(width: 8),
                          Text("Back to sign in",
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.inkSoft)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Eyebrow(
                        text: _stepTwo
                            ? "One more step"
                            : "PASSWORD RECOVERY"),
                    const SizedBox(height: 10),
                    Text(
                      _stepTwo ? "Set a new password" : "Let's get you back in",
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _stepTwo
                          ? "Enter the reset code we emailed you, then choose a new password."
                          : "Answer your security question and we'll email you a reset code.",
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 14.5, color: AppColors.muted, height: 1.5),
                    ),
                    const SizedBox(height: 24),
                    if (error != null && error.isNotEmpty) ...[
                      AuthErrorBanner(message: error),
                      const SizedBox(height: 16),
                    ],
                    if (!_stepTwo) ...[
                      AuthField(
                        controller: _username,
                        label: "Username",
                        hint: "your username",
                        icon: Icons.person_outline_rounded,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? "Username is required."
                            : null,
                      ),
                      const SizedBox(height: 14),
                      // The three seeded questions - only the user's own
                      // registered question may be answered.
                      Text("Choose the following question",
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<int>(
                        value: _questionNumber,
                        decoration: const InputDecoration(
                            border: OutlineInputBorder(), isDense: true),
                        items: [
                          for (final q in _questions)
                            DropdownMenuItem(
                              value: q["number"] as int,
                              child: Text(q["question"] as String,
                                  style: const TextStyle(fontSize: 13)),
                            ),
                        ],
                        onChanged: (v) =>
                            setState(() => _questionNumber = v),
                      ),
                      const SizedBox(height: 14),
                      AuthField(
                        controller: _answer,
                        label: "Your Answer",
                        hint: "Your answer",
                        icon: Icons.help_outline_rounded,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? "Your Answer is required."
                            : null,
                      ),
                      const SizedBox(height: 14),
                      AuthField(
                        controller: _confirmAnswer,
                        label: "Re-enter Answer",
                        hint: "Type it again",
                        icon: Icons.check_circle_outline_rounded,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? "Re-enter Answer is required."
                            : null,
                      ),
                      const SizedBox(height: 14),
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
                    ] else ...[
                      OtpField(
                        controller: _otp,
                        helper: "The code expires in $expiresInMinutes "
                            "minute${expiresInMinutes == 1 ? "" : "s"}.",
                      ),
                      const SizedBox(height: 10),
                      // The code only lives for a minute, so the customer
                      // needs a way to ask for another one.
                      AuthResendControl(
                        cooldownSeconds: retryAfterSeconds,
                        hint: "Sent to the email on your account.",
                        onResend: () => ref
                            .read(authControllerProvider.notifier)
                            .resendResetCode(_username.text.trim()),
                      ),
                      // No mail server configured - the server hands the
                      // reset code back instead of emailing it.
                      if (devCode != null && devCode.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        AuthDevCodePanel(
                          code: devCode,
                          email: devCodeEmail,
                          controller: _otp,
                        ),
                      ],
                      const SizedBox(height: 14),
                      AuthField(
                        controller: _password,
                        label: "Enter Password",
                        hint: "Your new password",
                        icon: Icons.lock_outline_rounded,
                        obscureText: _obscure,
                        onToggleObscure: () =>
                            setState(() => _obscure = !_obscure),
                        validator: (v) =>
                            Validators.password(v) ??
                            (Validators.passwordStrength(v) == "Weak"
                                ? "Password is too weak."
                                : null),
                      ),
                      const SizedBox(height: 6),
                      _StrengthMeter(controller: _password),
                      const SizedBox(height: 14),
                      AuthField(
                        controller: _confirmPassword,
                        label: "Re-enter Password",
                        hint: "Type it again",
                        icon: Icons.check_circle_outline_rounded,
                        validator: (v) =>
                            (v == null || v != _password.text)
                                ? "Passwords do not match."
                                : null,
                      ),
                    ],
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: CabagoButton(
                        label: _stepTwo ? "Change password" : "Send reset code",
                        onPressed: busy
                            ? null
                            : (_stepTwo ? _submitNewPassword : _submitQuestion),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Weak / Medium / Strong meter (handout §4.9).
class _StrengthMeter extends StatefulWidget {
  const _StrengthMeter({required this.controller});

  final TextEditingController controller;

  @override
  State<_StrengthMeter> createState() => _StrengthMeterState();
}

class _StrengthMeterState extends State<_StrengthMeter> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final label = Validators.passwordStrength(widget.controller.text);
    final color = label == "Strong"
        ? AppColors.successInk
        : label == "Medium"
            ? AppColors.statusPreparing
            : AppColors.muted;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: label == "Strong"
                  ? 1
                  : label == "Medium"
                      ? 0.6
                      : 0.25,
              minHeight: 5,
              backgroundColor: AppColors.line,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(label,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: color)),
      ],
    );
  }
}
