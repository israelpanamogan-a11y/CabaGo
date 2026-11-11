/// Privacy Notice (handout §4.3, RA 10173).
///
/// Linked from the registration form and the sign-in page. It states what
/// we collect, why, how it is protected, how long we keep it and who to
/// contact - the five points the handout asks for.
library;

import "package:flutter/material.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/layout.dart";

class PrivacyNoticeScreen extends StatelessWidget {
  const PrivacyNoticeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      BrandMark(onTap: () => context.go("/")),
                      const Spacer(),
                      TextButton(
                        onPressed: () => context.canPop()
                            ? context.pop()
                            : context.go("/"),
                        child: const Text("Close",
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.inkSoft)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Eyebrow(text: "RA 10173 - DATA PRIVACY ACT OF 2012"),
                  const SizedBox(height: 10),
                  Text("Privacy Notice",
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02)),
                  const SizedBox(height: 8),
                  Text(
                    "CabaGo - food delivery for Cabadbaran City. This notice "
                    "explains what we collect when you create an account and "
                    "what we do with it.",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14.5, color: AppColors.inkSoft, height: 1.5),
                  ),
                  const SizedBox(height: 22),
                  _Section(
                    title: "What we collect",
                    body: "Your ID Number, name, birthdate and age, address "
                        "(purok/street, barangay, city, province, country, "
                        "ZIP code), email address, contact number, username "
                        "and password, your three security-question answers, "
                        "your order history, and optional details you choose "
                        "to add: cuisine preference, allergies or dietary "
                        "restrictions, and a delivery landmark.",
                  ),
                  _Section(
                    title: "Why we collect it",
                    body: "To create and protect your account, to deliver "
                        "your orders to the right address, to reach you when "
                        "something goes wrong, and to keep our restaurants "
                        "and riders updated.",
                  ),
                  _Section(
                    title: "How we protect it",
                    body: "Your password, your security answers and every "
                        "one-time code are stored as one-way hashes - nobody "
                        "at CabaGo can read them. Your contact number is "
                        "encrypted with AES-256 before it is stored. We never "
                        "sell or share your personal information.",
                  ),
                  _Section(
                    title: "How long we keep it",
                    body: "We keep your account and order history for as long "
                        "as your account is open. Security logs are kept for "
                        "up to 24 months so we can investigate attacks on "
                        "your account.",
                  ),
                  _Section(
                    title: "Who to contact",
                    body: "For questions about your data, or to ask for it to "
                        "be corrected or removed, contact us at "
                        "privacy@cabago.ph or visit the CabaGo admin office "
                        "in Cabadbaran City, Agusan del Norte.",
                  ),
                  _Section(
                    title: "Your consent",
                    body: "By ticking the consent box on the registration "
                        "form, you confirm that you have read this notice "
                        "and agree to the collection and processing of your "
                        "personal data in accordance with the Data Privacy "
                        "Act of 2012 (RA 10173). We store the date and time "
                        "of your consent with your account.",
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: CabagoButton(
                      label: "Back",
                      onPressed: () =>
                          context.canPop() ? context.pop() : context.go("/"),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 15.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(body,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14, color: AppColors.inkSoft, height: 1.55)),
        ],
      ),
    );
  }
}
