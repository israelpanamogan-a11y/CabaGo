/// Register — mirrors templates/register.html 1:1:
/// welcome note (HELLOCABA), name row, email, phone, optional address,
/// password + confirm with the 8-char/number rule, terms, Google stub.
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
import "../../profile/address_providers.dart";
import "../auth_controller.dart";
import "login_screen.dart" show AuthErrorBanner, AuthField;

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _obscureConfirm = true;
  bool _terms = false;
  String? _termsError;

  /// Selected Cabadbaran barangay — required once a street is typed.
  String? _barangayValue;

  @override
  void dispose() {
    for (final c in [
      _firstName, _lastName, _email, _phone,
      _address, _password, _confirm,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    ref.read(authControllerProvider.notifier).clearError();
    setState(() => _termsError = null);
    if (!_formKey.currentState!.validate()) return;
    if (!_terms) {
      setState(() => _termsError =
          "Please agree to the Terms of service to continue.");
      return;
    }
    final fullName =
        "${_firstName.text.trim()} ${_lastName.text.trim()}".trim();
    await ref.read(authControllerProvider.notifier).register(
          fullName: fullName,
          email: _email.text.trim(),
          password: _password.text,
          phone: _phone.text.trim(),
          address: _address.text.trim(),
          barangay: _barangayValue,
        );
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
              Text("Already part of the table?",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5, color: AppColors.muted)),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => context.go("/login"),
                child: Text("Log in",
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
                constraints: const BoxConstraints(maxWidth: 460),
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
                            Text("back to discovering",
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.inkSoft)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Eyebrow(text: "There's a place for you here"),
                      const SizedBox(height: 10),
                      Text("Let's dig in.",
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.02)),
                      const SizedBox(height: 10),
                      Text("Create an account. Find your next favorite.",
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 14.5, color: AppColors.muted)),
                      const SizedBox(height: 24),
                      if (error != null && error.isNotEmpty) ...[
                        AuthErrorBanner(message: error),
                        const SizedBox(height: 16),
                      ],
                      // .welcome-note — 🎂 ₱100 off / HELLOCABA copy.
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.brandSoft,
                          borderRadius:
                              BorderRadius.circular(AppRadius.field),
                          border:
                              Border.all(color: AppColors.brandLine),
                        ),
                        child: Row(
                          children: [
                            const Text("🎂", style: TextStyle(fontSize: 18)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text.rich(
                                TextSpan(children: [
                                  const TextSpan(
                                      text: "A warm welcome: "),
                                  TextSpan(
                                      text: "₱100 off",
                                      style: GoogleFonts.plusJakartaSans(
                                          fontWeight: FontWeight.w800)),
                                  const TextSpan(
                                      text:
                                          " your first order. Use "),
                                  TextSpan(
                                      text: "HELLOCABA",
                                      style: GoogleFonts.plusJakartaSans(
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.brand)),
                                  const TextSpan(
                                      text: " on orders of ₱500+."),
                                ]),
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    color: AppColors.ink,
                                    height: 1.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      // .name-row — first + last side by side.
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AuthField(
                              controller: _firstName,
                              label: "First name",
                              hint: "Alex",
                              icon: Icons.person_outline_rounded,
                              validator: Validators.fullName,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AuthField(
                              controller: _lastName,
                              label: "Last name",
                              hint: "Morgan",
                              icon: Icons.person_outline_rounded,
                              validator: (v) {
                                final value = (v ?? "").trim();
                                if (value.isEmpty) {
                                  return "Last name is required.";
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      AuthField(
                        controller: _email,
                        label: "Email address",
                        hint: "you@example.com",
                        icon: Icons.alternate_email_rounded,
                        validator: Validators.email,
                      ),
                      const SizedBox(height: 14),
                      AuthField(
                        controller: _phone,
                        label: "Phone number",
                        hint: "0917 123 4567",
                        icon: Icons.call_outlined,
                        validator: (v) => Validators.phone(v, required: true),
                      ),
                      const SizedBox(height: 14),
                      AuthField(
                        controller: _address,
                        label: "Delivery address",
                        hint: "Purok 2, M.R. Palma St., Cabadbaran City",
                        icon: Icons.home_outlined,
                        validator: null,
                        optionalLabel: "(optional)",
                      ),
                      const SizedBox(height: 14),
                      // Barangay dropdown from the delivery-area lookup —
                      // only real, deliverable Cabadbaran barangays.
                      ref.watch(barangaysProvider).when(
                        loading: () => const SizedBox(
                            height: 64,
                            child: Center(
                                child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: AppColors.brand))),
                        error: (e, _) => Text(
                            "Barangay list unavailable — is the backend running?",
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                color: AppColors.errorInk)),
                        data: (rows) {
                          final open = rows
                              .where((b) => b.isDeliverable)
                              .toList()
                            ..sort((a, b) =>
                                a.name.compareTo(b.name));
                          return Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text.rich(
                                  TextSpan(children: [
                                    const TextSpan(text: "Barangay"),
                                    TextSpan(
                                        text:
                                            " (required with an address)",
                                        style: GoogleFonts.plusJakartaSans(
                                            fontSize: 12,
                                            color: AppColors.muted)),
                                  ]),
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String>(
                                initialValue: _barangayValue,
                                isDense: true,
                                validator: (v) =>
                                    _address.text.trim().isNotEmpty &&
                                            (v == null || v.isEmpty)
                                        ? "Pick the barangay your address is in — we deliver inside Cabadbaran City only."
                                        : null,
                                hint: const Text(
                                    "Select a Cabadbaran barangay",
                                    style: TextStyle(fontSize: 13.5)),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  prefixIcon: Icon(
                                      Icons.location_city_rounded,
                                      size: 18),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.all(
                                          Radius.circular(12))),
                                ),
                                items: [
                                  for (final b in open)
                                    DropdownMenuItem(
                                        value: b.name,
                                        child: Text(b.name,
                                            style: const TextStyle(
                                                fontSize: 13.5))),
                                ],
                                onChanged: (v) => setState(
                                    () => _barangayValue = v),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                  "CabaGo delivers inside Cabadbaran City only.",
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11.5,
                                      color: AppColors.muted)),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      AuthField(
                        controller: _password,
                        label: "Password",
                        hint: "Create a strong password",
                        icon: Icons.lock_outline_rounded,
                        obscureText: _obscure,
                        onToggleObscure: () =>
                            setState(() => _obscure = !_obscure),
                        validator: Validators.password,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 2),
                        child: Text(
                            "At least 8 characters, including a number.",
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 12, color: AppColors.muted)),
                      ),
                      const SizedBox(height: 14),
                      AuthField(
                        controller: _confirm,
                        label: "Confirm password",
                        hint: "Repeat your password",
                        icon: Icons.lock_reset_outlined,
                        obscureText: _obscureConfirm,
                        onToggleObscure: () => setState(
                            () => _obscureConfirm = !_obscureConfirm),
                        validator: (v) =>
                            Validators.confirmPassword(v, _password.text),
                      ),
                      const SizedBox(height: 18),
                      // .terms-row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: _terms,
                              onChanged: (v) =>
                                  setState(() => _terms = v ?? false),
                              activeColor: AppColors.brand,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text.rich(
                              TextSpan(children: [
                                const TextSpan(text: "I agree to CabaGo's "),
                                TextSpan(
                                    text: "Terms of service",
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.brand)),
                                const TextSpan(text: " and "),
                                TextSpan(
                                    text: "Privacy policy",
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.brand)),
                                const TextSpan(text: "."),
                              ]),
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13, color: AppColors.inkSoft),
                            ),
                          ),
                        ],
                      ),
                      if (_termsError != null) ...[
                        const SizedBox(height: 8),
                        Text(_termsError!,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: AppColors.errorInk,
                                fontWeight: FontWeight.w600)),
                      ],
                      const SizedBox(height: 20),
                      CabagoBlockButton(
                        label: busy ? "Creating your account…" : "Create my account",
                        icon: Icons.how_to_reg_rounded,
                        onPressed: busy ? null : _submit,
                      ),
                      const SizedBox(height: 18),
                      // .btn-outline-full Google stub — wired when OAuth lands.
                      Center(
                        child: Text(
                          "By creating an account you agree to CabaGo's friendly terms.",
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12, color: AppColors.muted),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Center(
                        child: GestureDetector(
                          onTap: () => context.go("/login"),
                          child: Text.rich(
                            TextSpan(children: [
                              const TextSpan(
                                  text: "Already have an account? "),
                              TextSpan(
                                  text: "Log in",
                                  style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.brand)),
                            ]),
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 13, color: AppColors.inkSoft),
                          ),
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
              Text("© 2026 CabaGo. Good food, good company.",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, color: AppColors.muted)),
              const Spacer(),
              Text("Privacy   Terms   Need a hand?",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, color: AppColors.muted)),
            ],
          ),
        ),
      ],
    );

    return AuthShell(
      imageUrl:
          "https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=1100&q=60",
      eyebrow: "♥ YOUR NEIGHBORHOOD, SERVED.",
      headline: "Good food tastes\nbetter together.",
      copy:
          "Join a community of food lovers. Discover local gems, save your favorites, and make every meal a good one.",
      child: panel,
    );
  }
}
