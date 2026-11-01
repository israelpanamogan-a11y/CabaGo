/// Login — split-screen with branded visual (.auth-wrap).
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/utils/validators.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/layout.dart";
import "../auth_controller.dart";

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    ref.read(authControllerProvider.notifier).clearError();
    if (!_formKey.currentState!.validate()) return;
    await ref
        .read(authControllerProvider.notifier)
        .login(_email.text.trim(), _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final busy = auth.isLoading;
    final error = auth.valueOrNull?.error;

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
                        "Log in to pick up where your cravings left off.",
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 14.5, color: AppColors.muted),
                      ),
                      const SizedBox(height: 28),
                      if (error != null && error.isNotEmpty) ...[
                        AuthErrorBanner(message: error),
                        const SizedBox(height: 16),
                      ],
                      AuthField(
                        controller: _email,
                        label: "Email",
                        hint: "you@cabago.ph",
                        icon: Icons.alternate_email_rounded,
                        validator: Validators.email,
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
                        validator: (v) => (v ?? "").isEmpty
                            ? "Password is required."
                            : null,
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          const Text("Forgot your password?",
                              style: TextStyle(
                                  fontSize: 13, color: AppColors.muted)),
                          const Spacer(),
                          InkWell(
                            onTap: () {},
                            child: Text("Reset it",
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.brand)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      CabagoBlockButton(
                        label: busy ? "Signing in…" : "Log in",
                        icon: Icons.login_rounded,
                        onPressed: busy ? null : _submit,
                      ),
                      const SizedBox(height: 22),
                      Center(
                        child: Text(
                          "By continuing you agree to CabaGo's friendly terms.",
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12, color: AppColors.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(56, 0, 56, 20),
          child: Row(
            children: [
              Text("CabaGo — food delivery from your neighborhood",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, color: AppColors.muted)),
              const Spacer(),
              GestureDetector(
                onTap: () => context.go("/register"),
                child: Text("Create an account",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted)),
              ),
            ],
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
