/// Register - the full account form (handout §4).
///
/// Core fields (ID Number, split names, birthdate, six-part address,
/// email, username, password), this system's own fields (contact number,
/// cuisine preference, allergies, delivery landmark), the three
/// authentication questions and the RA 10173 privacy consent.
///
/// The account is created but not verified: the server emails a 6-digit
/// code, and the second step accepts it.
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
import "../../shared/widgets/motion.dart";
import "../auth_controller.dart";
import "../widgets/auth_widgets.dart";
import "login_screen.dart" show AuthErrorBanner, AuthField;

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  // core fields
  final _idNumber = TextEditingController();
  final _firstName = TextEditingController();
  final _middleName = TextEditingController();
  final _lastName = TextEditingController();
  final _nameExtension = TextEditingController();
  final _birthdate = TextEditingController();
  final _street = TextEditingController();
  final _barangay = TextEditingController();
  final _city = TextEditingController(text: "Cabadbaran City");
  final _province = TextEditingController(text: "Agusan Del Norte");
  final _country = TextEditingController(text: "Philippines");
  final _zip = TextEditingController();
  final _email = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  // system fields
  final _phone = TextEditingController();
  final _allergies = TextEditingController();
  final _landmark = TextEditingController();

  // security questions
  final _answer1 = TextEditingController();
  final _answer2 = TextEditingController();
  final _answer3 = TextEditingController();

  bool _obscure = true;
  bool _consent = false;
  bool _stepTwo = false;

  /// Wizard step for the detail form: 0.._totalSteps-1, then the OTP step.
  int _step = 0;
  static const int _totalSteps = 6;
  String? _consentError;
  String? _cuisine;
  String? _extension;
  final _otp = TextEditingController();
  List<Map<String, dynamic>> _questions = const [];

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
      setState(() => _questions = questions);
    } catch (_) {
      // The form still works without the drop-down.
    }
  }

  @override
  void dispose() {
    for (final c in [
      _idNumber,
      _firstName,
      _middleName,
      _lastName,
      _nameExtension,
      _birthdate,
      _street,
      _barangay,
      _city,
      _province,
      _country,
      _zip,
      _email,
      _username,
      _password,
      _confirm,
      _phone,
      _allergies,
      _landmark,
      _answer1,
      _answer2,
      _answer3,
      _otp,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    ref.read(authControllerProvider.notifier).clearError();
    setState(() => _consentError = null);
    if (!_formKey.currentState!.validate()) return;
    if (!_consent) {
      setState(() =>
          _consentError = "You must agree to the Privacy Notice to register.");
      return;
    }
    final ok = await ref.read(authControllerProvider.notifier).register({
      "id_number": _idNumber.text.trim(),
      "first_name": _firstName.text.trim(),
      if (_middleName.text.trim().isNotEmpty)
        "middle_name": _middleName.text.trim(),
      "last_name": _lastName.text.trim(),
      if (_extension != null && _extension!.isNotEmpty)
        "name_extension": _extension,
      "birthdate": _birthdate.text.trim(),
      "purok_street": _street.text.trim(),
      "barangay": _barangay.text.trim(),
      "city": _city.text.trim(),
      "province": _province.text.trim(),
      "country": _country.text.trim(),
      "zip_code": _zip.text.trim(),
      "email": _email.text.trim(),
      "username": _username.text.trim(),
      "password": _password.text,
      "confirm_password": _confirm.text,
      "phone": _phone.text.trim(),
      if (_cuisine != null && _cuisine!.isNotEmpty)
        "cuisine_preference": _cuisine,
      if (_allergies.text.trim().isNotEmpty)
        "allergies": _allergies.text.trim(),
      if (_landmark.text.trim().isNotEmpty)
        "delivery_landmark": _landmark.text.trim(),
      "answer_1": _answer1.text.trim(),
      "answer_2": _answer2.text.trim(),
      "answer_3": _answer3.text.trim(),
      "privacy_consent": true,
      "website": "",
    });
    if (!mounted) return;
    if (ok) setState(() => _stepTwo = true);
  }

  /// Validate the current section, then reveal the next one.
  void _next() {
    ref.read(authControllerProvider.notifier).clearError();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _step += 1);
  }

  Future<void> _verify() async {
    final ok =
        await ref.read(authControllerProvider.notifier).verifyRegistration(
              username: _username.text.trim(),
              code: _otp.text.trim(),
            );
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Account verified. Welcome to CabaGo!",
            style: TextStyle(fontSize: 13)),
        behavior: SnackBarBehavior.floating,
      ));
      context.go("/dashboard");
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final busy = auth.isLoading;
    final error = auth.valueOrNull?.error;
    // With no mail server the server echoes the code back - show it,
    // otherwise the verification step can never be finished.
    final devCode = auth.valueOrNull?.devCode;
    final devCodeEmail = auth.valueOrNull?.devCodeEmail;
    // The server owns the resend cooldown.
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
                constraints: const BoxConstraints(maxWidth: 520),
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
                      const Eyebrow(text: "Create your account"),
                      const SizedBox(height: 10),
                      TextReveal("Pull up a chair, kababayan.",
                          delay: const Duration(milliseconds: 80),
                          stagger: const Duration(milliseconds: 26),
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.02)),
                      const SizedBox(height: 8),
                      Text(
                        _stepTwo
                            ? "We sent a 6-digit code to your email. Enter it to activate your account."
                            : "Your details, your orders, your neighbourhood's favourite food.",
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 14, color: AppColors.muted, height: 1.5),
                      ),
                      const SizedBox(height: 22),
                      if (error != null && error.isNotEmpty) ...[
                        AuthErrorBanner(message: error),
                        const SizedBox(height: 16),
                      ],
                      if (!_stepTwo) ...[
                        _StepHeader(step: _step, total: _totalSteps),
                        const SizedBox(height: 18),
                        StepTransition(
                          stepKey: _step,
                          child: Column(
                            key: ValueKey("reg-step-$_step"),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_step == 0) ...[
                                _SectionTitle("Your details"),
                                AuthField(
                                  controller: _idNumber,
                                  label: "ID Number",
                                  hint: "xxxx-xxxx",
                                  icon: Icons.badge_outlined,
                                  validator: Validators.idNumber,
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: AuthField(
                                        controller: _firstName,
                                        label: "First Name",
                                        hint: "Juan",
                                        icon: Icons.person_outline_rounded,
                                        validator: (v) => Validators.namePart(
                                            v, "First Name"),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: AuthField(
                                        controller: _middleName,
                                        label: "Middle Name",
                                        hint: "Optional",
                                        icon: Icons.person_outline_rounded,
                                        optionalLabel: "optional",
                                        validator: (v) =>
                                            (v == null || v.trim().isEmpty)
                                                ? null
                                                : Validators.namePart(
                                                    v, "Middle Name"),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: AuthField(
                                        controller: _lastName,
                                        label: "Family Name",
                                        hint: "Dela Cruz",
                                        icon: Icons.person_outline_rounded,
                                        validator: (v) => Validators.namePart(
                                            v, "Family Name"),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _DropdownField(
                                        label: "Name Extension",
                                        value: _extension,
                                        hint: "Optional",
                                        options: const [
                                          "Jr.",
                                          "Sr.",
                                          "I",
                                          "II",
                                          "III",
                                          "IV",
                                          "IX",
                                          "X",
                                        ],
                                        onChanged: (v) =>
                                            setState(() => _extension = v),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                AuthField(
                                  controller: _birthdate,
                                  label: "Birthdate",
                                  hint: "YYYY-MM-DD",
                                  icon: Icons.cake_outlined,
                                  validator: Validators.birthdate,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  "Age: ${Validators.ageFromBirthdate(_birthdate.text)} (calculated by the server)",
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11.5, color: AppColors.muted),
                                ),
                                const SizedBox(height: 20),
                              ] else if (_step == 1) ...[
                                _SectionTitle("Where we deliver"),
                                AuthField(
                                  controller: _street,
                                  label: "Purok / Street",
                                  hint: "e.g. P1",
                                  icon: Icons.home_outlined,
                                  validator: Validators.street,
                                ),
                                const SizedBox(height: 14),
                                AuthField(
                                  controller: _barangay,
                                  label: "Barangay",
                                  hint: "e.g. Poblacion 2",
                                  icon: Icons.place_outlined,
                                  validator: Validators.barangay,
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: AuthField(
                                        controller: _city,
                                        label: "Municipality / City",
                                        hint: "Cabadbaran City",
                                        icon: Icons.location_city_outlined,
                                        validator: (v) =>
                                            Validators.titleCasePart(
                                                v, "Municipality / City"),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: AuthField(
                                        controller: _province,
                                        label: "Province",
                                        hint: "Agusan Del Norte",
                                        icon: Icons.map_outlined,
                                        validator: (v) =>
                                            Validators.titleCasePart(
                                                v, "Province"),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: AuthField(
                                        controller: _country,
                                        label: "Country",
                                        hint: "Philippines",
                                        icon: Icons.public_outlined,
                                        validator: (v) =>
                                            Validators.titleCasePart(
                                                v, "Country"),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: AuthField(
                                        controller: _zip,
                                        label: "ZIP Code",
                                        hint: "8609",
                                        icon: Icons.markunread_mailbox_outlined,
                                        validator: Validators.zip,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),
                              ] else if (_step == 2) ...[
                                _SectionTitle("Your sign-in details"),
                                AuthField(
                                  controller: _email,
                                  label: "Email",
                                  hint: "you@cabago.ph",
                                  icon: Icons.alternate_email_rounded,
                                  validator: Validators.email,
                                ),
                                const SizedBox(height: 14),
                                AuthField(
                                  controller: _username,
                                  label: "Username",
                                  hint:
                                      "6 to 20 characters, letters and digits",
                                  icon: Icons.person_pin_outlined,
                                  validator: Validators.username,
                                ),
                                const SizedBox(height: 14),
                                AuthField(
                                  controller: _password,
                                  label: "Password",
                                  hint: "At least 8 characters",
                                  icon: Icons.lock_outline_rounded,
                                  obscureText: _obscure,
                                  onToggleObscure: () =>
                                      setState(() => _obscure = !_obscure),
                                  validator: Validators.password,
                                ),
                                const SizedBox(height: 6),
                                PasswordRequirements(controller: _password),
                                const SizedBox(height: 14),
                                AuthField(
                                  controller: _confirm,
                                  label: "Re-enter Password",
                                  hint: "Type it again",
                                  icon: Icons.check_circle_outline_rounded,
                                  validator: (v) => Validators.confirmPassword(
                                      v, _password.text),
                                ),
                                const SizedBox(height: 20),
                              ] else if (_step == 3) ...[
                                _SectionTitle("Food delivery details"),
                                AuthField(
                                  controller: _phone,
                                  label: "Contact Number",
                                  hint: "0917 123 4567",
                                  icon: Icons.phone_outlined,
                                  validator: (v) =>
                                      Validators.phone(v, required: true),
                                ),
                                const SizedBox(height: 14),
                                _DropdownField(
                                  label: "Cuisine Preference",
                                  value: _cuisine,
                                  hint: "Optional",
                                  options: const [
                                    "Filipino",
                                    "Ilocano",
                                    "Bisaya",
                                    "Pampanga-style",
                                    "None",
                                  ],
                                  onChanged: (v) =>
                                      setState(() => _cuisine = v),
                                ),
                                const SizedBox(height: 14),
                                AuthField(
                                  controller: _allergies,
                                  label: "Allergies / Restrictions",
                                  hint: "peanuts, seafood",
                                  icon: Icons.health_and_safety_outlined,
                                  optionalLabel: "optional",
                                  validator: Validators.allergies,
                                ),
                                const SizedBox(height: 14),
                                AuthField(
                                  controller: _landmark,
                                  label: "Delivery Landmark",
                                  hint: "near 7-Eleven",
                                  icon: Icons.place_outlined,
                                  optionalLabel: "optional",
                                  validator: Validators.landmark,
                                ),
                                const SizedBox(height: 20),
                              ] else if (_step == 4) ...[
                                _SectionTitle("Security questions"),
                                Text(
                                  "You will answer these if you ever forget your password.",
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12, color: AppColors.muted),
                                ),
                                const SizedBox(height: 12),
                                for (var i = 0; i < _questions.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: AuthField(
                                      controller: i == 0
                                          ? _answer1
                                          : i == 1
                                              ? _answer2
                                              : _answer3,
                                      label:
                                          _questions[i]["question"] as String,
                                      hint: "Your answer",
                                      icon: Icons.help_outline_rounded,
                                      validator: Validators.securityAnswer,
                                    ),
                                  ),
                              ] else ...[
                                _SectionTitle("Privacy Notice"),
                                const SizedBox(height: 4),
                                // Privacy consent (RA 10173).
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.cream,
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.field),
                                    border: Border.all(color: AppColors.line),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Checkbox(
                                            value: _consent,
                                            onChanged: (v) => setState(() {
                                              _consent = v ?? false;
                                              _consentError = null;
                                            }),
                                          ),
                                          Expanded(
                                            child: GestureDetector(
                                              onTap: () => setState(() {
                                                _consent = !_consent;
                                                _consentError = null;
                                              }),
                                              child: Text.rich(
                                                TextSpan(
                                                  style: GoogleFonts
                                                      .plusJakartaSans(
                                                          fontSize: 12.5,
                                                          color:
                                                              AppColors.inkSoft,
                                                          height: 1.5),
                                                  children: [
                                                    const TextSpan(
                                                        text:
                                                            "I have read the Privacy Notice and agree to the collection and processing of my personal data in accordance with the Data Privacy Act of 2012 (RA 10173). "),
                                                    WidgetSpan(
                                                      alignment:
                                                          PlaceholderAlignment
                                                              .middle,
                                                      child: GestureDetector(
                                                        onTap: () => context.go(
                                                            "/privacy-notice"),
                                                        child: const Text(
                                                          "Read the Privacy Notice",
                                                          style: TextStyle(
                                                              fontSize: 12.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: AppColors
                                                                  .brand,
                                                              decoration:
                                                                  TextDecoration
                                                                      .underline),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (_consentError != null) ...[
                                        const SizedBox(height: 6),
                                        Text(_consentError!,
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.errorInk)),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ] else ...[
                        OtpField(
                          controller: _otp,
                          helper: "The code expires in $expiresInMinutes "
                              "minute${expiresInMinutes == 1 ? "" : "s"}. "
                              "Check your inbox.",
                          onCompleted: (_) => _verify(),
                        ),
                        const SizedBox(height: 10),
                        // The code only lives for a minute, so the customer
                        // needs a way to ask for another one.
                        AuthResendControl(
                          cooldownSeconds: retryAfterSeconds,
                          hint: "Sent to the email on your account.",
                          onResend: () => ref
                              .read(authControllerProvider.notifier)
                              .resendRegisterCode(_username.text.trim()),
                        ),
                        // No mail server configured, so no email will ever
                        // arrive - the server hands the code back instead.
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
                      if (_stepTwo)
                        SizedBox(
                          width: double.infinity,
                          child: CabagoButton(
                            label: "Verify my account",
                            onPressed: busy ? null : _verify,
                          ),
                        )
                      else
                        Row(
                          children: [
                            if (_step > 0) ...[
                              Expanded(
                                child: CabagoButton(
                                  label: "Back",
                                  style: CabagoButtonStyle.ghost,
                                  onPressed: busy
                                      ? null
                                      : () => setState(() => _step -= 1),
                                ),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: CabagoButton(
                                label: _step < _totalSteps - 1
                                    ? "Next"
                                    : "Create account",
                                onPressed: busy
                                    ? null
                                    : (_step < _totalSteps - 1
                                        ? _next
                                        : _submit),
                              ),
                            ),
                          ],
                        ),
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
          "https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=1100&q=60",
      eyebrow: "♥ YOUR NEIGHBORHOOD, SERVED.",
      headline: "Good food tastes\nbetter together.",
      copy:
          "Join a community of food lovers. Discover local gems, save your favorites, and make every meal a good one.",
      child: panel,
    );
  }
}

/// Wizard progress header: "STEP n OF N" plus a segmented bar.
class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "STEP ${step + 1} OF $total",
          style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: .7,
              color: AppColors.muted),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: i <= step ? AppColors.brand : AppColors.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(width: 3, height: 15, color: AppColors.brand),
          const SizedBox(width: 8),
          Text(text,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .4,
                  color: AppColors.ink)),
        ],
      ),
    );
  }
}

/// Dropdown that mirrors the AuthField look (label above, box below).
class _DropdownField extends StatelessWidget {
  const _DropdownField({
    required this.label,
    required this.value,
    required this.hint,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String? value;
  final String hint;
  final List<String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: value,
          isExpanded: true,
          decoration: InputDecoration(hintText: hint),
          items: [
            for (final option in options)
              DropdownMenuItem(
                value: option,
                child: Text(option, style: const TextStyle(fontSize: 13)),
              ),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// Weak / Medium / Strong meter lives in the shared [PasswordRequirements]
/// widget, next to the live rule checklist, so registration and password
/// reset always show the same policy.
