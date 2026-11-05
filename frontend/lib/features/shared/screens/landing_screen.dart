/// Landing — promo bar, pill header, hero with floating chips, favorites,
/// steps, CTA band, dark footer (landing.html 1:1).
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../features/discover/catalog_providers.dart"
    show featuredRestaurantsProvider;
import "../widgets/cabago_button.dart";
import "../widgets/cards.dart";
import "../widgets/layout.dart";
import "../widgets/state_views.dart" show Shimmer, RestaurantGridSkeleton;

class LandingScreen extends ConsumerWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Remove trailing glow on the left so it scrolls smoothly on desktop.
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: LayoutBuilder(builder: (context, box) {
        final compact = box.maxWidth < AppBreakpoints.mobile;
        final horizontal = compact ? 24.0 : AppSpacing.band;
        return SingleChildScrollView(
          child: Column(
            children: [
              const PromoBar(
                  message:
                      "A little welcome treat: get ₱100 off your first order"),
              SiteHeader(
                onLogin: () => context.go("/login"),
                onSignup: () => context.go("/register"),
              ),
              _Hero(horizontal: horizontal, onCta: () => context.go("/register")),
              _FavoritesRow(horizontal: horizontal, onSeeAll: () => context.go("/login")),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontal),
                child: const StepsBandCopy(),
              ),
              Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: horizontal, vertical: 40),
                child: CtaBand(onCta: () => context.go("/register")),
              ),
              DarkFooter(onSignup: () => context.go("/login")),
            ],
          ),
        );
      }),
    );
  }
}

// ---------------------------------------------------------------------
// Hero — "Your next great bite, delivered."
// ---------------------------------------------------------------------

class _Hero extends StatelessWidget {
  const _Hero({required this.horizontal, required this.onCta});

  final double horizontal;
  final VoidCallback onCta;

  @override
  Widget build(BuildContext context) {
    return SectionBox(
      padding: EdgeInsets.fromLTRB(horizontal, 40, horizontal, 46),
      child: LayoutBuilder(builder: (context, box) {
        final split = box.maxWidth > 720;
        final copy = Column(
          crossAxisAlignment:
              split ? CrossAxisAlignment.start : CrossAxisAlignment.start,
          children: [
            const Row(children: [
              Eyebrow(text: "📍 Local favorites. At your door."),
            ]),
            const SizedBox(height: 14),
            Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: "Your next great\n",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 44,
                        height: 1.05,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.02,
                        color: AppColors.ink)),
                TextSpan(
                    text: "bite, delivered.",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 44,
                        height: 1.05,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.02,
                        color: AppColors.brand)),
              ]),
            ),
            const SizedBox(height: 14),
            Text(
              "Skip the queue — order from The Good Bowl, Bun & Beyond, and the rest of Cabadbaran's favorites. Straight from their kitchens to your table.",
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 15, color: AppColors.inkSoft, height: 1.6),
            ),
            const SizedBox(height: 26),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CabagoButton(label: "Start an order", onPressed: onCta),
                const SizedBox(width: 12),
                CabagoButton(
                  label: "Log in",
                  style: CabagoButtonStyle.ghost,
                  onPressed: () => context.go("/login"),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(children: [
              const Icon(Icons.verified_rounded,
                  size: 15, color: AppColors.successInk),
              const SizedBox(width: 7),
              Expanded(
                child: Text("Locally owned · Cash on delivery · 20–35 min average",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5, fontWeight: FontWeight.w600,
                        color: AppColors.inkSoft)),
              ),
            ]),
          ],
        );

        final visual = AspectRatio(
          aspectRatio: 1.05,
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.hero),
                child: Image.network(
                  "https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=900&q=60",
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  errorBuilder: (_, __, ___) => Container(
                    decoration: const BoxDecoration(
                        gradient: LinearGradient(colors: AppColors.photoFallback)),
                  ),
                ),
              ),
              const Positioned(
                top: 20,
                left: -18,
                child: _FloatingChip(icon: "🍜", label: "4.9 The Good Bowl"),
              ),
              const Positioned(
                bottom: -20,
                right: 24,
                child: _FloatingChip(icon: "🛵", label: "Out for delivery — 12 min"),
              ),
            ],
          ),
        );

        if (split) {
          return Row(children: [
            Expanded(flex: 6, child: copy),
            const SizedBox(width: 40),
            Expanded(flex: 5, child: visual),
          ]);
        }
        return Column(children: [
          copy,
          const SizedBox(height: 30),
          visual,
        ]);
      }),
    );
  }
}

/// Floating chips off the hero photo (`hero-chip` circles).
class _FloatingChip extends StatelessWidget {
  const _FloatingChip({required this.icon, required this.label});

  final String icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: AppShadows.large,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(icon, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 8),
          Text(label,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Favorites band
// ---------------------------------------------------------------------

class _FavoritesRow extends ConsumerWidget {
  const _FavoritesRow({required this.horizontal, required this.onSeeAll});

  final double horizontal;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final featured = ref.watch(featuredRestaurantsProvider);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: horizontal, vertical: 10),
      child: Column(
        children: [
          const SectionHeader(
            title: "Neighborhood favorites",
            subtitle: "Cabadians keep coming back to these spots",
            // action wired in the row below
          ),
          featured.when(
            loading: () => Shimmer(
              child: LayoutBuilder(builder: (context, box) {
                final columns = box.maxWidth > 860 ? 3 : 1;
                return RestaurantGridSkeleton(columns: columns, count: columns);
              }),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                "Can't load the favorites — start the Flask backend.",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13, color: AppColors.muted),
              ),
            ),
            data: (list) {
              if (list.isEmpty) {
                return const Text("Featured spots coming soon.",
                    style: TextStyle(fontSize: 13, color: AppColors.muted));
              }
              return LayoutBuilder(builder: (context, box) {
                final wide = box.maxWidth > 860;
                final cards = list
                    .take(3)
                    .map((r) => RestaurantCard(
                          restaurant: r,
                          onTap: () => context.go("/login"),
                        ))
                    .toList();
                if (wide) {
                  return Row(children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(width: 22),
                      Expanded(
                        child: cards[i],
                      ),
                    ],
                  ]);
                }
                return Column(children: [
                  for (final c in cards) ...[c, const SizedBox(height: 22)]
                ]);
              });
            },
          ),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: SectionAction(label: "See all restaurants", onTap: onSeeAll),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Steps
// ---------------------------------------------------------------------

class StepsBandCopy extends StatelessWidget {
  const StepsBandCopy({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 64),
      child: Column(
        children: [
          const Align(
            alignment: Alignment.center,
            child: Eyebrow(text: "How it works"),
          ),
          const SizedBox(height: 10),
          Text("Hungry in three easy moves",
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 32, fontWeight: FontWeight.w800)),
          const SizedBox(height: 44),
          const StepsRow(),
        ],
      ),
    );
  }
}
