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

// ---------------------------------------------------------------------
// Brand
// ---------------------------------------------------------------------

/// `.brand` — gradient scooter badge + "CabaGo" with orange "Go".
///
/// Mirrors the CabaGo app icon: orange→red diagonal gradient squircle with a
/// white delivery rider (scooter + box). The horizontal nav lockup keeps the
/// two-tone wordmark (ink/white + orange) so it stays readable on cream and
/// dark surfaces; the badge itself matches the app-icon gradient.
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

  static const LinearGradient _badgeGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [
      Color(0xFF8B0E1A),
      Color(0xFFD92B00),
      Color(0xFFFF7A1A),
    ],
  );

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
                decoration: BoxDecoration(
                  gradient: _badgeGradient,
                  borderRadius:
                      BorderRadius.circular(badgeSize * 0.28),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33D92B00),
                      offset: Offset(0, 2),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Center(
                  child: Icon(
                    Icons.delivery_dining_rounded,
                    size: badgeSize * 0.64,
                    color: Colors.white,
                  ),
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
                          fontSize: compact ? 13 : 14,
                          color: AppColors.muted)),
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
              style:
                  TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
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
            const TextSpan(text: " →", style: TextStyle(fontSize: 12.5, color: Colors.white)),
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
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 16, 28, 16),
          child: Row(
            children: [
              BrandMark(
                onTap: () => context.go("/"),
              ),
              const Spacer(),
              TextButton(
                onPressed: onLogin,
                child: Text("Log in",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.inkSoft)),
              ),
              const SizedBox(width: 10),
              CabagoButton(
                label: "Sign up",
                small: true,
                onPressed: onSignup,
              ),
            ],
          ),
        ),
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
    ("🧭", "1", "Find your craving", "Search healthy bowls, late-night burgers, or a Plazza classic. Filter by how hungry you are."),
    ("🛒", "2", "Fill your basket", "Stack the basket, drop a promo code, tell the kitchen anything in the note. COD keeps it simple."),
    ("🛵", "3", "Track to your door", "From 'kitchen accepted' to a moped outside your gate — follow every step until lunch lands."),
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
      {required this.icon, required this.num, required this.title, required this.body});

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
              fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white)),
    );
  }
}

/// `.cta` — orange band with white copy ("Hungry Yet? Delivery's Close.").
class CtaBand extends StatelessWidget {
  const CtaBand({super.key, required this.onCta, this.ctaLabel = "Order something tasty"});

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
            gradient: LinearGradient(colors: [Color(0xFFE05A2B), Color(0xFFF8D9C7)]),
          ),
          child: const Center(child: Text("🍟", style: TextStyle(fontSize: 48))),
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
            CabagoButton(label: ctaLabel, style: CabagoButtonStyle.white, onPressed: onCta),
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
      final inner = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandMark(light: true),
              const Spacer(),
              CabagoButton(label: "Partner", style: CabagoButtonStyle.ghost, small: true, onPressed: null),
            ],
          ),
          const SizedBox(height: 40),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  flex: 3,
                  child: col("CabaGo", const ["Discover", "Restaurants", "How it works"], brandTitled: true)),
              Expanded(flex: 1, child: col("City", const ["Cabadbaran", "Areas we deliver", "Rider perks"])),
              Expanded(flex: 1, child: col("Support", const ["Help center", "Order issues", "Contact"])),
              Expanded(flex: 1, child: col("Legal", const ["Terms", "Privacy", "Cookies"])),
            ],
          ),
          Container(
            margin: const EdgeInsets.only(top: 40),
            padding: const EdgeInsets.only(top: 24),
            decoration: const BoxDecoration(
                border: Border(
                    top: BorderSide(color: Color(0x14FFFFFF)))),
            child: Row(
              children: [
                Expanded(
                    child: Text("© 2026 CabaGo — Cabadbaran City, Agusan del Norte.",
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
                          gradient: LinearGradient(colors: AppColors.photoFallback),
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

/// `.side-link` — sidebar nav rows.
class SideNavTile extends StatefulWidget {
  const SideNavTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  State<SideNavTile> createState() => _SideNavTileState();
}

class _SideNavTileState extends State<SideNavTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: Motion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: active
                ? AppColors.brand
                : (_hover
                    ? AppColors.brand.withValues(alpha: .08)
                    : Colors.transparent),
            borderRadius: BorderRadius.circular(AppRadius.field),
          ),
          child: Row(
            children: [
              Icon(widget.icon,
                  size: 17,
                  color: active ? Colors.white : (_hover ? AppColors.brand : AppColors.inkSoft)),
              const SizedBox(width: 11),
              Expanded(
                child: Text(widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : (_hover ? AppColors.brand : AppColors.inkSoft))),
              ),
              if (widget.trailing != null) widget.trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

/// `.user-chip` — accent initial avatar + name/role.
///
/// The avatar's disc color comes from the portal's role accent
/// (§4: customer orange / restaurant green / rider blue / admin charcoal)
/// so someone flipping between two accounts can tell portals apart at a
/// glance. Pass [accent] explicitly; defaults to the customer brand.
class UserChip extends StatelessWidget {
  const UserChip({
    super.key,
    required this.name,
    required this.role,
    this.roleDisplayName,
    this.accent,
    this.onSignOut,
  });

  final String name;

  /// Free-form second line (role text or the CSS slogan).
  final String role;
  final String? roleDisplayName;
  final Color? accent;

  /// When set, a sign-out glyph appears at the end of the chip.
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Tooltip(
          message: roleDisplayName ?? "User",
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
                color: accent ?? AppColors.brand, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : "?",
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5, fontWeight: FontWeight.w700)),
              Text(role,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11, color: AppColors.muted)),
            ],
          ),
        ),
        if (onSignOut != null) ...[
          const SizedBox(width: 6),
          Tooltip(
            message: "Log out",
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: onSignOut,
                child: const Icon(Icons.logout_rounded,
                    size: 16, color: AppColors.muted),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Shared tab transition: fade + slide-in over `Motion.base`.
///
/// Used by every tabbed portal (customer DashShell, owner, rider, admin)
/// so switching tabs anywhere slides the *content only* — the sidebar,
/// top bar, and bottom nav stay put. Instant when reduced motion is on.
/// The incoming tab slides in from the bottom-right (40px right, 60px
/// down) while fading — big enough to notice in a screen recording.
class TabFadeSlide extends StatelessWidget {
  const TabFadeSlide({
    super.key,
    required this.tabKey,
    required this.child,
  });

  final String tabKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final gated = MotionPrefs.gate(context);
    return AnimatedSwitcher(
      duration: gated ? Duration.zero : Motion.base,
      switchInCurve: Motion.baseCurve,
      switchOutCurve: Motion.baseCurve,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.topCenter,
        children: [
          ...previousChildren,
          if (currentChild != null) currentChild,
        ],
      ),
      transitionBuilder: (child, animation) {
        final curved =
            CurvedAnimation(parent: animation, curve: Motion.baseCurve);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: curved
                .drive(Tween<Offset>(begin: const Offset(0.08, 0.12), end: Offset.zero)),
            child: child,
          ),
        );
      },
      child: KeyedSubtree(key: ValueKey(tabKey), child: child),
    );
  }
}

/// `.dash-shell` responsive layout: 230px sidebar / 1fr main / 320px basket.
/// Mobile collapses to a top-bar + body without the basket column.
class DashShell extends StatelessWidget {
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
  });

  /// "discover" | "orders" | "addresses" | "favorites"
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth > AppBreakpoints.tablet;
        final mid = box.maxWidth > AppBreakpoints.mobile;

        final rawContent = children[current]?.builder(context) ??
            const SizedBox.shrink();

        // Tab content transition (see TabFadeSlide): the sidebar/bottom-nav
        // stay put; only the content column animates, so Dashboard ->
        // Orders feels like a slide, not a full-page reload. Instant when
        // reduced motion is on.
        final animatedContent = TabFadeSlide(tabKey: current, child: rawContent);

        // Desktop: permanent 230px sidebar.
        Widget body = Row(
          children: [
              Container(width: 230, color: AppColors.creamDeep, child: _sidebar(context)),
            Expanded(
                child: Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(34, 26, 34, 60),
                          child: animatedContent,
                        )))),
            if (basket != null && wide)
              Container(width: 320, color: AppColors.creamDeep, child: basket),
          ],
        );

        if (!wide) {
          // Tablet/mobile: bottom-nav shell instead of sidebar.
          body = Column(
            children: [
              Expanded(child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
                  child: animatedContent)),
              if (basket != null && mid)
                SizedBox(height: 300, child: basket)
              else
                const SizedBox.shrink(),
              _bottomNav(context),
            ],
          );
          if (basket != null && !mid && onBasketTap != null) {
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
                        "${basketCount != null && basketCount! > 0 ? ", $basketCount items" : ""}",
                    child: GestureDetector(
                      onTap: onBasketTap,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.brand,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [BoxShadow(
                              color: Colors.black.withValues(alpha: .18),
                              blurRadius: 14,
                              offset: const Offset(0, 4))],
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
                            if (basketCount != null &&
                                basketCount! > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text("$basketCount",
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
        }
        return body;
      }),
    );
  }

  Widget _sidebar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrandMark(fontSize: 18),
          const SizedBox(height: 34),
          const Text("YOUR EVERYDAY FOOD",
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .12,
                  color: AppColors.muted)),
          const SizedBox(height: 10),
          ...children.entries.map((e) {
            final entry = e.value;
            return SideNavTile(
              icon: entry.icon,
              label: entry.label,
              selected: e.key == current,
              onTap: () => onNavigate(e.key),
              trailing: entry.badgeCount != null && entry.badgeCount! > 0
                  ? CountPillMini(count: entry.badgeCount!)
                  : null,
            );
          }),
          const Spacer(),
          // .side-promo — referral band
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.brandLine),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("🎁", style: TextStyle(fontSize: 16)),
                const SizedBox(height: 8),
                Text("Good food. Better together.",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  "Give ₱100, get ₱100 on their first order.",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5, color: AppColors.muted, height: 1.45),
                ),
                const SizedBox(height: 10),
                Text("Invite a friend →",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brand)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.only(top: 14),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: Column(
              children: [
                // §6.2 bell — customer sidebar (desktop shell). The tabs with
                // a top bar (Discover, My orders) carry their own bell there.
                const NotificationsBell(),
                const SizedBox(height: 8),
                if (userName != null)
                  UserChip(
                    name: userName!,
                    role: userRole ?? "customer",
                    onSignOut: onLogout,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomNav(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 12, offset: const Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final e in children.entries)
              Expanded(
                child: InkWell(
                  onTap: () => onNavigate(e.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(e.value.icon,
                            size: 20,
                            color: e.key == current ? AppColors.brand : AppColors.muted),
                        const SizedBox(height: 4),
                        Text(e.value.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: e.key == current ? AppColors.brand : AppColors.muted)),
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

class CountPillMini extends StatelessWidget {
  const CountPillMini({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.brand,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text("$count",
          style: GoogleFonts.plusJakartaSans(
              fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
    );
  }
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
          child: Text("×", style: TextStyle(color: AppColors.muted, fontSize: 12)),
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
