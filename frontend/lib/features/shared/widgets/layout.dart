/// Layout building blocks shared by landing, auth, dashboard and portals.
/// All measurements mirror style.css (230px sidebar / 320px basket,
/// 1240px max width, 16/10px radii, dashed dividers).
library;

import "package:flutter/material.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/theme/motion_prefs.dart";
import "../../../core/utils/formatters.dart" show AppText;
import "../notifications.dart";
import "cabago_button.dart";
import "portal_shell.dart";

// ---------------------------------------------------------------------
// Brand
// ---------------------------------------------------------------------

/// `.brand` — the CabaGo rider logo + the two-tone "CabaGo" wordmark.
///
/// The badge is the supplied green delivery-rider artwork, clipped to a
/// rounded squircle so it reads as an app icon on cream and dark surfaces.
/// The wordmark keeps its ink/white + orange treatment for contrast.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.onTap,
    this.light = false,
    this.fontSize = 17.5,
  });

  final VoidCallback? onTap;
  final bool light;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final badgeSize = fontSize * 1.94;
    return Semantics(
      label: "CabaGo",
      button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: badgeSize,
                height: badgeSize,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(badgeSize * 0.28),
                  border: Border.all(color: AppColors.line, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .12),
                      offset: const Offset(0, 2),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Image.asset(
                  "assets/images/cabago_logo.png",
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                  excludeFromSemantics: true,
                ),
              ),
              SizedBox(width: badgeSize * 0.26),
              Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: "Caba",
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: fontSize,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02,
                          color: light ? Colors.white : AppColors.ink)),
                  TextSpan(
                      text: "Go",
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: fontSize,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02,
                          color: AppColors.brand)),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Section scaffolding
// ---------------------------------------------------------------------

/// `.section-head` — h2 30px/800 + sub on one side, action link right.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: compact ? 21 : 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.02)),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!,
                      style: TextStyle(
                          fontSize: compact ? 13 : 14, color: AppColors.muted)),
                ],
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            SectionAction(label: actionLabel!, onTap: onAction!),
        ],
      ),
    );
  }
}

/// `.link-arrow` on the right side of a section head.
class SectionAction extends StatelessWidget {
  const SectionAction({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
              text: label,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brand)),
          const TextSpan(
              text: " →",
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

/// `.section` — centered max-1240 body wrapper.
class SectionBox extends StatelessWidget {
  const SectionBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(56, 26, 56, 64),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSpacing.pageMax),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Landing — promo bar / header / steps / CTA / footer
// ---------------------------------------------------------------------

/// `.promo-bar` — dark strip with the welcome code.
class PromoBar extends StatelessWidget {
  const PromoBar({super.key, required this.message, this.accent = "HELLOCABA"});

  final String message;
  final String accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(color: AppColors.ink),
      child: Center(
        child: Text.rich(
          TextSpan(children: [
            const TextSpan(text: "🍽️  ", style: TextStyle(fontSize: 12.5)),
            TextSpan(
                text: "$message. Use ",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5, color: AppColors.cream)),
            TextSpan(
                text: accent,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
            const TextSpan(
                text: " →",
                style: TextStyle(fontSize: 12.5, color: Colors.white)),
          ]),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

/// `.site-header` — blurred cream sticky pill navbar.
class SiteHeader extends StatelessWidget {
  const SiteHeader({super.key, this.onLogin, this.onSignup});

  final VoidCallback? onLogin;
  final VoidCallback? onSignup;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSpacing.pageMax),
        child: LayoutBuilder(builder: (context, box) {
          // Phones: the brand + both buttons do not fit, so the "Log in"
          // link moves into the page body and the padding tightens up.
          final narrow = box.maxWidth < 480;
          return Padding(
            padding:
                EdgeInsets.fromLTRB(narrow ? 16 : 28, 16, narrow ? 16 : 28, 16),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: BrandMark(
                      fontSize: narrow ? 15.5 : 17.5,
                      onTap: () => context.go("/"),
                    ),
                  ),
                ),
                if (!narrow) ...[
                  TextButton(
                    onPressed: onLogin,
                    child: Text("Log in",
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.inkSoft)),
                  ),
                  const SizedBox(width: 10),
                ],
                CabagoButton(
                  label: "Sign up",
                  small: true,
                  onPressed: onSignup,
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

/// `.eyebrow` chip used on landing + dash hero.
class Eyebrow extends StatelessWidget {
  const Eyebrow({super.key, required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: AppText.eyebrow.copyWith(color: color ?? AppColors.brand),
    );
  }
}

/// `.steps` — 3 columns with icon + number badge.
class StepsRow extends StatelessWidget {
  const StepsRow({super.key});

  static const _steps = [
    (
      "🧭",
      "1",
      "Find your craving",
      "Search healthy bowls, late-night burgers, or a Plazza classic. Filter by how hungry you are."
    ),
    (
      "🛒",
      "2",
      "Fill your basket",
      "Stack the basket, drop a promo code, tell the kitchen anything in the note. COD keeps it simple."
    ),
    (
      "🛵",
      "3",
      "Track to your door",
      "From 'kitchen accepted' to a moped outside your gate — follow every step until lunch lands."
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth > 760;
      final children = [
        for (final (icon, num, title, body) in _steps)
          _Step(icon: icon, num: num, title: title, body: body),
      ];
      if (wide) {
        return Row(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 40),
            Expanded(child: children[i]),
          ],
        ]);
      }
      return Column(
        children: [
          for (final step in children) ...[step, const SizedBox(height: 28)],
        ],
      );
    });
  }
}

class _Step extends StatelessWidget {
  const _Step(
      {required this.icon,
      required this.num,
      required this.title,
      required this.body});

  final String icon;
  final String num;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Center(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: AppShadows.soft,
                ),
                child: Center(
                    child: Text(icon, style: const TextStyle(fontSize: 22))),
              ),
              Positioned(
                top: -7,
                right: -7,
                child: _StepNumber(num: num),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(title,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: Text(body,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5, color: AppColors.muted, height: 1.55)),
        ),
      ],
    );
  }
}

class _StepNumber extends StatelessWidget {
  const _StepNumber({required this.num});

  final String num;

  @override
  Widget build(BuildContext context) {
    final label = num.isEmpty ? "1" : num;
    return Container(
      constraints: const BoxConstraints(minWidth: 20),
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: const BoxDecoration(
        color: AppColors.brand,
        shape: BoxShape.rectangle,
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
      alignment: Alignment.center,
      child: Text(label,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: Colors.white)),
    );
  }
}

/// `.cta` — orange band with white copy ("Hungry Yet? Delivery's Close.").
class CtaBand extends StatelessWidget {
  const CtaBand(
      {super.key,
      required this.onCta,
      this.ctaLabel = "Order something tasty"});

  final VoidCallback onCta;
  final String ctaLabel;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final side = ClipRRect(
        borderRadius: const BorderRadius.horizontal(
            right: Radius.circular(AppRadius.hero)),
        child: Container(
          constraints: BoxConstraints(
              minHeight: 240,
              minWidth: 220,
              // Guard against non-normalized constraints (maxWidth < minWidth)
              // when the hero band's parent is very narrow.
              maxWidth: (box.maxWidth * 0.36).clamp(220, double.infinity)),
          decoration: const BoxDecoration(
            gradient:
                LinearGradient(colors: [Color(0xFFE05A2B), Color(0xFFF8D9C7)]),
          ),
          child:
              const Center(child: Text("🍟", style: TextStyle(fontSize: 48))),
        ),
      );
      final copy = Padding(
        padding: const EdgeInsets.fromLTRB(44, 48, 44, 48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text("BUT WAIT, THERE'S LESS WALKING.",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .1,
                    color: Colors.white.withValues(alpha: .85))),
            const SizedBox(height: 12),
            Text("Hungry Yet?\nDelivery's Close.",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.15)),
            const SizedBox(height: 12),
            Text(
              "Sign up, order from the best of Cabadbaran, and eat before your utilities run out of patience.",
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14.5,
                  color: Colors.white.withValues(alpha: .9),
                  height: 1.55),
            ),
            const SizedBox(height: 26),
            CabagoButton(
                label: ctaLabel,
                style: CabagoButtonStyle.white,
                onPressed: onCta),
          ],
        ),
      );
      if (box.maxWidth > 760) {
        return Container(
          decoration: BoxDecoration(
            color: AppColors.brand,
            borderRadius: BorderRadius.circular(AppRadius.hero),
          ),
          child: Row(children: [
            Expanded(flex: 3, child: copy),
            side,
          ]),
        );
      }
      return Container(
        decoration: BoxDecoration(
          color: AppColors.brand,
          borderRadius: BorderRadius.circular(AppRadius.hero),
        ),
        child: copy,
      );
    });
  }
}

/// `.site-footer` — dark block with 4 columns + legal row.
class DarkFooter extends StatelessWidget {
  const DarkFooter({super.key, this.onSignup});

  final VoidCallback? onSignup;

  @override
  Widget build(BuildContext context) {
    Widget col(String title, List<String> links, {bool brandTitled = false}) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.toUpperCase(),
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .08,
                  color: Colors.white)),
          const SizedBox(height: 16),
          if (brandTitled) ...[
            Text(
              "Good food, delivered. Sa Cabadbaran pa.",
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5, color: AppColors.darkText, height: 1.5),
            ),
            const SizedBox(height: 20),
            Row(children: [
              ...["📸", "🐦", "👌"].map((e) => Container(
                    width: 34,
                    height: 34,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.white.withValues(alpha: .15)),
                    ),
                    alignment: Alignment.center,
                    child: Text(e, style: const TextStyle(fontSize: 14)),
                  )),
            ]),
          ] else ...[
            for (final link in links)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(link,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5, color: AppColors.darkText)),
              ),
          ],
        ],
      );
    }

    return LayoutBuilder(builder: (context, box) {
      const partner = CabagoButton(
          label: "Partner",
          style: CabagoButtonStyle.ghost,
          small: true,
          onPressed: null);
      final brandRow = LayoutBuilder(builder: (context, brandBox) {
        // The footer is asked to fit a narrow column on phones: the brand and
        // the Partner button cannot share one line there, so they stack.
        if (brandBox.maxWidth < 320) {
          return const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrandMark(light: true),
              SizedBox(height: 12),
              partner,
            ],
          );
        }
        return const Row(
          children: [
            BrandMark(light: true),
            Spacer(),
            partner,
          ],
        );
      });

      final inner = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          brandRow,
          const SizedBox(height: 40),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  flex: 3,
                  child: col("CabaGo",
                      const ["Discover", "Restaurants", "How it works"],
                      brandTitled: true)),
              Expanded(
                  flex: 1,
                  child: col("City",
                      const ["Cabadbaran", "Areas we deliver", "Rider perks"])),
              Expanded(
                  flex: 1,
                  child: col("Support",
                      const ["Help center", "Order issues", "Contact"])),
              Expanded(
                  flex: 1,
                  child: col("Legal", const ["Terms", "Privacy", "Cookies"])),
            ],
          ),
          Container(
            margin: const EdgeInsets.only(top: 40),
            padding: const EdgeInsets.only(top: 24),
            decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0x14FFFFFF)))),
            child: Row(
              children: [
                Expanded(
                    child: Text(
                        "© 2026 CabaGo — Cabadbaran City, Agusan del Norte.",
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5, color: AppColors.darkText))),
                const Spacer(),
                Expanded(
                    child: Text("Made with 🧡 for hungry neighbors",
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5, color: AppColors.darkText))),
              ],
            ),
          ),
        ],
      );

      return Container(
        color: AppColors.dark,
        padding: const EdgeInsets.fromLTRB(56, 56, 56, 28),
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSpacing.pageMax),
          child: inner,
        ),
      );
    });
  }
}

// ---------------------------------------------------------------------
// Auth split screen
// ---------------------------------------------------------------------

/// `.auth-wrap` — photo visual + cream panel. Collapses on mobile.
class AuthShell extends StatelessWidget {
  const AuthShell({
    super.key,
    required this.imageUrl,
    required this.eyebrow,
    required this.headline,
    required this.copy,
    required this.child,
  });

  final String imageUrl;
  final String eyebrow;
  final String headline;
  final String copy;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final showVisual = box.maxWidth > AppBreakpoints.tablet;
      if (!showVisual) {
        return Scaffold(
          backgroundColor: AppColors.cream,
          body: child,
        );
      }
      return Scaffold(
        backgroundColor: AppColors.cream,
        body: Row(
          children: [
            // .auth-visual — image + veil + copy
            Expanded(
              flex: 10,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF4A3325), Color(0xFF241A12)]),
                ),
                child: Stack(children: [
                  Positioned.fill(
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        decoration: const BoxDecoration(
                          gradient:
                              LinearGradient(colors: AppColors.photoFallback),
                        ),
                      ),
                    ),
                  ),
                  // Contrast scrim (§4): white copy over a photo must keep
                  // ≥4.5:1 even over a bright dish shot — deepen the veil
                  // toward the copy block (bottom third).
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.3, 1.0],
                          colors: [Color(0x33140E0A), Color(0xD9140E0A)],
                        ),
                      ),
                    ),
                  ),
                  // The CSS .auth-visual carries its copy over the photo;
                  // the params arrive from each auth screen.
                  Positioned(
                    left: 44,
                    right: 44,
                    bottom: 48,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(eyebrow,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: .12,
                                color: const Color(0xFFFFC9AE))),
                        const SizedBox(height: 10),
                        Text(headline,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.02,
                                height: 1.15,
                                color: Colors.white)),
                        const SizedBox(height: 10),
                        Text(copy,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 13.5,
                                height: 1.55,
                                color: const Color(0xFFF3E7DD))),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
            Expanded(flex: 11, child: child),
          ],
        ),
      );
    });
  }
}

// ---------------------------------------------------------------------
// Dashboard shell — sidebar + main + (optional) basket column
// ---------------------------------------------------------------------

/// Shared tab transition: the route slide + fade, applied to content instead
/// of a route.
///
/// Sidebar tabs inside a persistent shell (`StatefulShellRoute`) are not
/// route pushes, so there is no `MaterialPageRoute` to animate them - but
/// they should still feel like one. This reproduces
/// [SlideFadePageTransitionsBuilder]: on every tab change the content fades
/// in while sliding 1.5% of its width from the right over 300 ms. Only the
/// content moves; the sidebar, top bar and bottom nav stay put. Instant
/// when reduced motion is on.
///
/// The child is animated *in place* - its element is never moved to a new
/// parent. An earlier version cross-faded the outgoing and incoming tabs
/// with an `AnimatedSwitcher` keyed by `tabKey`, but that keeps both copies
/// mounted during the switch. The customer shell hands every tab the *same*
/// `StatefulNavigationShell`, which carries go_router's `GlobalKey`, so the
/// two copies collided: "Duplicate GlobalKey detected in widget tree". The
/// resulting reparent corrupted the render tree and flooded the console
/// with layout errors - the app appeared to hang on a tab switch (e.g.
/// after tracking an order and tapping back).
class TabSlideFade extends StatefulWidget {
  const TabSlideFade({
    super.key,
    required this.tabKey,
    required this.child,
  });

  final String tabKey;
  final Widget child;

  /// 1.5% of the content width: a hint of travel, not a full page push.
  static const Offset _from = Offset(0.015, 0);

  @override
  State<TabSlideFade> createState() => _TabSlideFadeState();
}

class _TabSlideFadeState extends State<TabSlideFade>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    // Start settled: the first tab is simply shown, with no entrance
    // animation (matching the shell's initial state).
    _controller = AnimationController(
      vsync: this,
      duration: Motion.navSlide,
      value: 1,
    );
    _opacity = _controller.drive(CurveTween(curve: Motion.baseCurve));
    _slide = _controller.drive(
      Tween<Offset>(begin: TabSlideFade._from, end: Offset.zero)
          .chain(CurveTween(curve: Motion.baseCurve)),
    );
  }

  @override
  void didUpdateWidget(TabSlideFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabKey == widget.tabKey) return;
    // Replay the slide + fade on every tab change. The child keeps its
    // element, so this never reparents it. Reduced motion collapses the
    // replay to an instant cut.
    _controller.duration =
        MotionPrefs.gate(context) ? Duration.zero : Motion.navSlide;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Wizard-step transition: a short slide + fade, replayed in place when
/// [stepKey] changes. The child keeps its element (no AnimatedSwitcher), so
/// form fields and their controllers are never duplicated.
class StepTransition extends StatefulWidget {
  const StepTransition({super.key, required this.stepKey, required this.child});

  final Object stepKey;
  final Widget child;

  @override
  State<StepTransition> createState() => _StepTransitionState();
}

class _StepTransitionState extends State<StepTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(vsync: this, duration: Motion.navSlide, value: 1);
    _opacity = _controller.drive(CurveTween(curve: Motion.baseCurve));
    _slide = _controller.drive(
      Tween<Offset>(begin: const Offset(0.015, 0), end: Offset.zero)
          .chain(CurveTween(curve: Motion.baseCurve)),
    );
  }

  @override
  void didUpdateWidget(StepTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stepKey == widget.stepKey) return;
    _controller.duration =
        MotionPrefs.gate(context) ? Duration.zero : Motion.navSlide;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// `.dash-shell` responsive layout: 230px sidebar / 1fr main / 320px basket.
/// Mobile collapses to a top-bar + body without the basket column.
class DashShell extends StatefulWidget {
  const DashShell({
    super.key,
    required this.current,
    required this.children,
    required this.onNavigate,
    this.basket,
    this.pendingOrders,
    this.userName,
    this.userRole,
    this.onLogout,
    this.basketCount,
    this.onBasketTap,
    this.onSearch,
  });

  /// "discover" | "orders" | "profile"
  final String current;
  final Map<String, DashEntry> children;
  final void Function(String key) onNavigate;
  final Widget? basket;
  final int? pendingOrders;
  final String? userName;
  final String? userRole;
  final VoidCallback? onLogout;

  /// Mobile-only floating basket: the side basket column is desktop/tablet
  /// only, so narrow screens get a pill button with a count badge instead.
  final int? basketCount;
  final VoidCallback? onBasketTap;

  /// The top-bar search box. Submitting it jumps to Discover and filters
  /// the feed, so the box is useful from every tab (the mock puts it in the
  /// header, above the content, not inside Discover).
  final ValueChanged<String>? onSearch;

  @override
  State<DashShell> createState() => _DashShellState();
}

class _DashShellState extends State<DashShell> {
  final _searchCtl = TextEditingController();
  final _scroll = ScrollController();
  String _query = "";

  /// The page name shown after the breadcrumb arrow.
  static const _titles = {
    "discover": "Discover",
    "orders": "My orders",
    "profile": "Favorites & profile",
  };

  @override
  void didUpdateWidget(DashShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A section tap should start at the top of the new tab, not halfway
    // down the previous one. Glide there while the content fades in.
    if (oldWidget.current != widget.current && _scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: MotionPrefs.gate(context) ? Duration.zero : Motion.base,
        curve: Motion.smooth,
      );
    }
  }

  @override
  void dispose() {
    _searchCtl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String get _initial {
    final name = widget.userName ?? "";
    return name.isEmpty ? "?" : name.characters.first.toUpperCase();
  }

  void _submitSearch(String value) {
    if (mounted) setState(() => _query = value.trim());
    widget.onSearch?.call(_query);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth > AppBreakpoints.tablet;
        final mid = box.maxWidth > AppBreakpoints.mobile;

        final rawContent = widget.children[widget.current]?.builder(context) ??
            const SizedBox.shrink();

        // Tab content transition (see TabSlideFade): the rail/top bar stay
        // put; only the content column animates, with the same zoom + fade
        // the Material page transition uses. Instant under reduced motion.
        final animatedContent =
            TabSlideFade(tabKey: widget.current, child: rawContent);

        if (!wide) {
          // Tablet/mobile: no rail. The top bar stays (it is the only thing
          // that carries the breadcrumb and the search box now), and the
          // nav moves to the bottom.
          Widget body = Column(
            children: [
              _topBar(),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
                  child: animatedContent,
                ),
              ),
              if (widget.basket != null && mid)
                SizedBox(height: 300, child: widget.basket)
              else
                const SizedBox.shrink(),
              _bottomNav(context),
            ],
          );
          if (widget.basket != null && !mid && widget.onBasketTap != null) {
            // Narrow screens: basket becomes a floating pill with a badge.
            body = Stack(
              children: [
                body,
                Positioned(
                  right: 16,
                  bottom: 74,
                  child: Semantics(
                    button: true,
                    label: "Open basket"
                        "${widget.basketCount != null && widget.basketCount! > 0 ? ", ${widget.basketCount} items" : ""}",
                    child: GestureDetector(
                      onTap: widget.onBasketTap,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.brand,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withValues(alpha: .18),
                                blurRadius: 14,
                                offset: const Offset(0, 4)),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.shopping_basket_rounded,
                                size: 18, color: Colors.white),
                            const SizedBox(width: 8),
                            Text("Basket",
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white)),
                            if (widget.basketCount != null &&
                                widget.basketCount! > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text("${widget.basketCount}",
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.brand)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          return body;
        }

        // Desktop: dark rail | (breadcrumb header over content + basket).
        return Row(
          children: [
            _rail(),
            Expanded(
              child: Column(
                children: [
                  _topBar(),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            controller: _scroll,
                            padding: const EdgeInsets.fromLTRB(34, 26, 34, 60),
                            child: Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 900),
                                child: animatedContent,
                              ),
                            ),
                          ),
                        ),
                        if (widget.basket != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(0, 22, 22, 22),
                            child: SizedBox(
                              width: 330,
                              child: widget.basket!,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  /// The dark rail on the left (desktop only) — the mock's customer chrome.
  Widget _rail() {
    return PortalSidebar(
      portalLabel: "Customer portal",
      dotColor: AppColors.brand,
      current: widget.current,
      items: [
        for (final entry in widget.children.entries)
          PortalNavItem(
            key: entry.key,
            label: entry.value.label,
            icon: entry.value.icon,
            badge: (entry.value.badgeCount ?? 0) > 0
                ? "${entry.value.badgeCount}"
                : null,
          ),
      ],
      onSelect: widget.onNavigate,
      identityName: widget.userName,
      identitySub: widget.userRole,
      identityInitial: _initial,
      identityColor: AppColors.brand,
      bottom: _inviteCard(),
    );
  }

  /// "Invite a neighbor" — the referral band above the identity.
  Widget _inviteCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Invite a neighbor",
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white)),
          const SizedBox(height: 4),
          Text(
            "Gift ₱100, get ₱100 when their first order lands.",
            style: TextStyle(
                fontSize: 12,
                height: 1.45,
                color: AppColors.darkText.withValues(alpha: .7)),
          ),
          const SizedBox(height: 8),
          const Text("Catch your code →",
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brand)),
        ],
      ),
    );
  }

  /// The breadcrumb header: portal > page, the search box, the bell and
  /// the signed-in identity.
  Widget _topBar() {
    return PortalTopBar(
      portal: "CabaGo",
      current: _titles[widget.current] ?? widget.current,
      searchHint: "Search dishes, restaurants, or a craving",
      searchController: _searchCtl,
      onSearch: _submitSearch,
      onClearSearch: () {
        _searchCtl.clear();
        _submitSearch("");
      },
      identityName: widget.userName,
      identityInitial: _initial,
      identityColor: AppColors.brand,
      trailing: const NotificationsBell(poll: false),
      onLogout: widget.onLogout,
    );
  }

  Widget _bottomNav(BuildContext context) {
    // Gentle, implicit selection change. Reduced motion makes the nav snap
    // like everything else in the app.
    final navDuration = MotionPrefs.gate(context) ? Duration.zero : Motion.base;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: .06),
              blurRadius: 12,
              offset: const Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final e in widget.children.entries)
              Expanded(
                child: InkWell(
                  onTap: () => widget.onNavigate(e.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Little brand tab over the active item: it grows
                        // out of the middle instead of just switching on.
                        AnimatedContainer(
                          duration: navDuration,
                          curve: Motion.smooth,
                          width: e.key == widget.current ? 18 : 0,
                          height: 3,
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: AppColors.brand,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(
                              begin: e.key == widget.current ? 1 : 0,
                              end: e.key == widget.current ? 1 : 0),
                          duration: navDuration,
                          curve: Motion.smooth,
                          builder: (context, t, _) {
                            final color = Color.lerp(
                                AppColors.muted, AppColors.brand, t)!;
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Transform.scale(
                                  scale: 1 + .08 * t,
                                  child: Icon(e.value.icon,
                                      size: 20, color: color),
                                ),
                                const SizedBox(height: 4),
                                Text(e.value.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.lerp(
                                            FontWeight.w600,
                                            FontWeight.w800,
                                            t),
                                        color: color)),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            // §6.2 bell — mobile/tablet customer shell (bottom nav)
            const Padding(
              padding: EdgeInsets.only(right: 8, left: 4),
              child: NotificationsBell(),
            ),
          ],
        ),
      ),
    );
  }
}

/// One sidebar/bottom-nav entry for DashShell.
class DashEntry {
  const DashEntry(this.icon, this.label, this.builder, {this.badgeCount});

  final IconData icon;
  final String label;
  final WidgetBuilder builder;
  final int? badgeCount;
}

/// `.support-fab` — white rounded bubble bottom-right.
class SupportFab extends StatefulWidget {
  const SupportFab({super.key});

  @override
  State<SupportFab> createState() => _SupportFabState();
}

class _SupportFabState extends State<SupportFab> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    if (!_open) {
      return Align(
          alignment: Alignment.bottomRight,
          child: RoundIconButton(
            icon: Icons.support_agent_rounded,
            size: 44,
            onTap: () => setState(() => _open = true),
          ));
    }
    return Align(
      alignment: Alignment.bottomRight,
      child: Stack(children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          constraints: const BoxConstraints(maxWidth: 260),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: AppShadows.large,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Need a hand?",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text("Chat with us about an order, a rider, or a restaurant.",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, color: AppColors.muted, height: 1.45)),
            ],
          ),
        ),
        const Positioned(
          top: 6,
          right: 8,
          child:
              Text("×", style: TextStyle(color: AppColors.muted, fontSize: 12)),
        ),
      ]),
    );
  }
}

/// Modal sheet helper matching the dialog radius (used across screens).
Future<T?> showCabagoSheet<T>(BuildContext context, Widget child,
    {bool fullscreenForMobile = true}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.hero)),
    ),
    builder: (_) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: child,
    ),
  );
}
