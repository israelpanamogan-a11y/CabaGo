/// Customer dashboard (old /dashboard): deliver-to bar, search, hero card,
/// craving chips, restaurant grid, dishes row, reorder band + side basket.
library;

import "package:flutter/material.dart" hide Page;
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/models/models.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/utils/formatters.dart";
import "../../../core/utils/live_poller.dart";
import "../../../core/utils/order_status.dart";
import "../../../features/auth/auth_controller.dart";
import "../../../features/cart/cart_providers.dart";
import "../../../features/discover/catalog_providers.dart";
import "../../../features/orders/orders_providers.dart";
import "../../../features/profile/address_providers.dart";
import "../../shared/widgets/cards.dart";
import "../../shared/widgets/layout.dart";
import "../../shared/widgets/motion.dart";
import "../../shared/widgets/pills.dart";
import "../../shared/widgets/state_views.dart";

/// Dishes from the top featured restaurant's menu ("you'll love" row).
final lovedDishesProvider =
    FutureProvider.autoDispose<List<MenuItem>>((ref) async {
  final featured = await ref.watch(featuredRestaurantsProvider.future);
  if (featured.isEmpty) return const [];
  try {
    return await ref.watch(restaurantMenuProvider(featured.first.id).future);
  } catch (_) {
    return const [];
  }
});

class DiscoverScreen extends ConsumerWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Shell chrome (nav bar + basket) lives in DashboardShell; this is
    // just the Discover branch body.
    return const _DiscoverBody();
  }
}

/// "You said you like Filipino" — the IT 107 Cuisine Preference card.
///
/// The field is captured at registration; this card is where it pays off:
/// one tap puts the customer's preferred cuisine at the front of the feed,
/// and one tap again puts everything back. It is the third card in the
/// highlight row (see `_HighlightRow`).
class _CuisinePreferenceCard extends StatelessWidget {
  const _CuisinePreferenceCard({
    required this.cuisine,
    required this.applied,
    required this.onApply,
    required this.onClear,
  });

  final String cuisine;
  final bool applied;
  final VoidCallback onApply;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        // The highlight row stacks these cards in a plain Column on narrow
        // viewports, which gives the card unbounded height. A Column that
        // uses MainAxisSize.max with a Flexible child asserts in that case
        // ("non-zero flex but incoming height constraints are unbounded"),
        // which flooded the render tree with exceptions and froze the app.
        // Shrink-wrapping fixes it and still fills the card in the wide,
        // stretch-aligned row.
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.brandSoft,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.restaurant_rounded,
                size: 18, color: AppColors.brand),
          ),
          const SizedBox(height: 14),
          Text("You said you like $cuisine",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.25)),
          const SizedBox(height: 6),
          Flexible(
            child: Text(
              applied
                  ? "Showing $cuisine kitchens first."
                  : "Tap to lead with $cuisine kitchens.",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12.5, color: AppColors.muted, height: 1.4),
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: applied ? onClear : onApply,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: applied ? Colors.white : AppColors.brand,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                    color: applied ? AppColors.brandLine : AppColors.brand),
              ),
              child: Text(
                applied ? "Show all" : "Show me",
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: applied ? AppColors.brand : Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The three cards under the headline: promo code, live order, cuisine.
///
/// The mock puts them side by side (each card is a third of the row). On a
/// narrow viewport they stack, because three columns of 200px would clip
/// every label.
class _HighlightRow extends StatelessWidget {
  const _HighlightRow({required this.promo, this.activeOrder, this.cuisine});

  final Widget promo;
  final Widget? activeOrder;
  final Widget? cuisine;

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      promo,
      if (activeOrder != null) activeOrder!,
      if (cuisine != null) cuisine!,
    ];
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 720) {
        return Column(
          children: [
            for (final card in cards)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: card,
              ),
          ],
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: 16),
              Expanded(child: cards[i]),
            ],
          ],
        ),
      );
    });
  }
}

/// The dark "PROMO CODE / LUNCHLOVE" card.
class _PromoCodeCard extends StatelessWidget {
  const _PromoCodeCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 168),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "PROMO CODE",
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: AppColors.darkText.withValues(alpha: .8)),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text("LUNCHLOVE",
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.02,
                            color: Colors.white)),
                    const SizedBox(height: 4),
                    Text("Save big on your next order.",
                        maxLines: 2,
                        style: TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: AppColors.darkText.withValues(alpha: .78))),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // The little plate of food dots in the mock.
          Container(
            width: 62,
            height: 62,
            decoration: const BoxDecoration(
                color: Colors.white, shape: BoxShape.circle),
            child: Wrap(
              alignment: WrapAlignment.center,
              runAlignment: WrapAlignment.center,
              spacing: 2,
              runSpacing: 2,
              children: const [
                _Dot(color: Color(0xFFE8A04C)),
                _Dot(color: Color(0xFFD4483B)),
                _Dot(color: Color(0xFF6FA86F)),
                _Dot(color: Color(0xFFF0C36C)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "5 nearby" — the little count beside the section heading.
class _NearbyBadge extends StatelessWidget {
  const _NearbyBadge({this.count});

  final int? count;

  @override
  Widget build(BuildContext context) {
    if (count == null || count == 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.creamDeep,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text("$count nearby",
          style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: AppColors.muted)),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// "Deliver to · Purok 2, M.H. Palma St." — the header pill.
class _DeliverToPill extends StatelessWidget {
  const _DeliverToPill({required this.address});

  final AddressModel? address;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text("Deliver to · ",
              style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          Flexible(
            child: Text(
              address?.oneLine ?? "add an address",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscoverBody extends ConsumerStatefulWidget {
  const _DiscoverBody();

  @override
  ConsumerState<_DiscoverBody> createState() => _DiscoverBodyState();
}

class _DiscoverBodyState extends ConsumerState<_DiscoverBody> {
  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final home = ref.watch(addressesProvider);
    final address =
        home.valueOrNull == null ? null : defaultAddressOf(home.valueOrNull!);
    final filter = ref.watch(discoverFilterProvider);
    final resultsKey = "${filter.search}|"
        "${filter.categoryId ?? "all"}|${filter.cuisine ?? "all"}";
    final categories = ref.watch(categoriesProvider);
    final restaurants = ref.watch(restaurantsProvider);
    final loved = ref.watch(lovedDishesProvider);
    final recent = ref.watch(recentOrderProvider);
    final favs = ref.watch(favoritesProvider);
    final favRestaurants = ref.watch(favoriteRestaurantsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ---- page header (mock) --------------------------------------
        LayoutBuilder(builder: (context, box) {
          final inline = box.maxWidth > 620;
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const RevealFade(
                child: Eyebrow(text: "Your lunch break, upgraded"),
              ),
              const SizedBox(height: 8),
              RevealFade(
                delay: const Duration(milliseconds: 70),
                child: Text(
                  "Hey ${user?.firstName ?? "there"}, what sounds good?",
                  style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.025,
                      height: 1.15),
                ),
              ),
              const SizedBox(height: 6),
              const RevealFade(
                delay: Duration(milliseconds: 140),
                child: Text(
                  "A local favorite made right in your neighborhood.",
                  style: TextStyle(fontSize: 13.5, color: AppColors.muted),
                ),
              ),
            ],
          );
          final deliverTo = RevealFade(
            delay: const Duration(milliseconds: 300),
            child: _DeliverToPill(address: address),
          );
          if (!inline) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                copy,
                const SizedBox(height: 12),
                deliverTo,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: copy),
              const SizedBox(width: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: deliverTo,
              ),
            ],
          );
        }),
        const SizedBox(height: 20),
        // ---- the three highlight cards (mock) ------------------------
        _HighlightRow(
          promo: const _PromoCodeCard(),
          activeOrder: const _ActiveOrderBanner(),
          cuisine: user != null && user.hasCuisinePreference
              ? _CuisinePreferenceCard(
                  cuisine: user.cuisinePreference!,
                  applied: filter.cuisine == user.cuisinePreference,
                  onApply: () => ref
                      .read(discoverFilterProvider.notifier)
                      .setCuisine(user.cuisinePreference),
                  onClear: () => ref
                      .read(discoverFilterProvider.notifier)
                      .setCuisine(null),
                )
              : null,
        ),
        const SizedBox(height: 22),
        // ---- favorites shelf (P3) ------------------------------------
        _FavoritesShelf(
            restaurants: favRestaurants,
            onTapOpen: (r) => context.go("/dashboard/restaurant/${r.id}")),
        const SizedBox(height: 22),
        // ---- .chip-row ----------------------------------------------
        categories.maybeWhen(
          data: (list) => CravingChipRow(
            categories: [
              for (final c in list) (id: c.id, name: c.name, icon: c.icon),
            ],
            selectedId: filter.categoryId,
            onSelect: (id) =>
                ref.read(discoverFilterProvider.notifier).setCategory(id),
          ),
          orElse: () => const SizedBox.shrink(),
        ),
        const SizedBox(height: 26),
        // ---- .dash-section-head + grid -------------------------------
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                filter.isDefault
                    ? "Good places, great taste"
                    : "Matches for your craving",
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (filter.isDefault) ...[
              const SizedBox(width: 10),
              _NearbyBadge(count: restaurants.valueOrNull?.items.length),
            ],
            const Spacer(),
            SectionAction(
              label: filter.isDefault ? "View all →" : "Clear",
              onTap: () {
                ref.read(discoverFilterProvider.notifier).setCategory(null);
                ref.read(discoverFilterProvider.notifier).setSearch("");
                ref.read(discoverFilterProvider.notifier).setCuisine(null);
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        AnimatedResults<Page<Restaurant>>(
          value: restaurants,
          filtersKey: resultsKey,
          // First load only: a full skeleton. Later filter changes keep the
          // old grid on screen (dimming after 120 ms) and cross-fade.
          firstLoad: (context) => LayoutBuilder(builder: (context, box) {
            final columns =
                box.maxWidth > 780 ? 3 : (box.maxWidth > 480 ? 2 : 1);
            return Shimmer(
                child: RestaurantGridSkeleton(
                    columns: columns, count: columns * 2));
          }),
          errorBuilder: (context, error) => ErrorView(
            error: error,
            onRetry: () => ref.invalidate(restaurantsProvider),
          ),
          builder: (context, page) {
            if (page.items.isEmpty) {
              return EmptyView(
                icon: Icons.restaurant_menu_rounded,
                title: "No spots match that yet",
                message: "Try clearing the filters or peek at another craving.",
                actionLabel: "Show everything",
                onAction: () =>
                    ref.read(discoverFilterProvider.notifier).setCategory(null),
              );
            }

            Widget card(int index, Restaurant r) => StaggeredItem(
                  index: index,
                  replayKey: "$resultsKey-$index",
                  child: RestaurantCard(
                    restaurant: r,
                    isFavorite: favs.contains(r.id),
                    onFavorite: () =>
                        ref.read(favoritesProvider.notifier).toggle(r.id),
                    onTap: () => context.go("/dashboard/restaurant/${r.id}"),
                  ),
                );

            return LayoutBuilder(builder: (context, box) {
              final columns =
                  box.maxWidth > 780 ? 3 : (box.maxWidth > 480 ? 2 : 1);
              if (columns == 1) {
                return Column(
                  children: [
                    for (var i = 0; i < page.items.length; i++) ...[
                      card(i, page.items[i]),
                      const SizedBox(height: 16),
                    ],
                  ],
                );
              }
              return GridView.count(
                crossAxisCount: columns,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 0.72,
                children: [
                  for (var i = 0; i < page.items.length; i++)
                    card(i, page.items[i]),
                  // ---- promo tile: the last cell of the grid --------
                  if (filter.isDefault)
                    StaggeredItem(
                      index: page.items.length,
                      replayKey: "$resultsKey-promo",
                      child: const _NeighborhoodPromoTile(),
                    ),
                ],
              );
            });
          },
        ),
        // ---- .dish-row -------------------------------------------
        const SizedBox(height: 34),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: const Text("A few things you'll love",
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis),
            ),
            const Spacer(),
            SectionAction(
                label: "Explore dishes",
                onTap: () {
                  ref.read(lovedDishesProvider);
                  ref.invalidate(restaurantsProvider);
                }),
          ],
        ),
        const SizedBox(height: 16),
        loved.maybeWhen(
          data: (items) {
            if (items.isEmpty) return const SizedBox.shrink();
            return LayoutBuilder(builder: (context, box) {
              final columns =
                  box.maxWidth > 700 ? 3 : (box.maxWidth > 460 ? 2 : 1);
              final list = items.take(6).toList();
              if (columns == 1) {
                return Column(children: [
                  for (final item in list) ...[
                    _WideDishCard(item: item),
                    const SizedBox(height: 12),
                  ],
                ]);
              }
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: list.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.78,
                ),
                itemBuilder: (context, i) {
                  final item = list[i];
                  return MiniDishCard(
                    item: item,
                    onAdd: () => _addToCart(ref, item),
                  );
                },
              );
            });
          },
          orElse: () => const SizedBox.shrink(),
        ),
        // ---- .reorder-band -------------------------------------------
        const SizedBox(height: 30),
        recent.maybeWhen(
          data: (order) {
            if (order == null) return const SizedBox.shrink();
            return _ReorderBand(order: order);
          },
          orElse: () => const SizedBox.shrink(),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Future<void> _addToCart(WidgetRef ref, MenuItem item) async {
    var result = await ref.read(cartProvider.notifier).addItem(item.id);
    if (!mounted) return;

    // The server refuses to drop another restaurant's basket silently.
    if (result.isRestaurantConflict) {
      final replace = await _confirmReplaceBasket(result);
      if (replace != true || !mounted) return;
      result = await ref
          .read(cartProvider.notifier)
          .addItem(item.id, confirmReplace: true);
      if (!mounted) return;
    }

    if (!result.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result.error!, style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.errorInk,
        behavior: SnackBarBehavior.floating,
      ));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("${item.name} added to your basket",
            style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.successInk,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<bool?> _confirmReplaceBasket(CartAddResult result) {
    final current = result.currentRestaurant ?? "another restaurant";
    final requested = result.requestedRestaurant ?? "this restaurant";
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Start a new basket?"),
        content: Text(
          "Your basket already has items from $current. Adding this dish "
          "will clear it and start a basket from $requested.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text("Keep my basket"),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text("Clear & add"),
          ),
        ],
      ),
    );
  }
}

/// Simplified wide dish row card for narrow shells.
class _WideDishCard extends StatelessWidget {
  const _WideDishCard({required this.item});

  final MenuItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 62,
            height: 62,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: TiltOnHover(child: FoodImage(url: item.imageUrl)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(item.description ?? "",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(fontSize: 12, color: AppColors.muted)),
                const SizedBox(height: 4),
                Text(pesoCompact(item.price),
                    style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brand)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReorderBand extends StatelessWidget {
  const _ReorderBand({required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    final items = order.items.map((i) => i.name ?? "").take(1).join("");
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.brandLine),
      ),
      child: Row(
        children: [
          const Text("🔁", style: TextStyle(fontSize: 16)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Order from ${order.restaurantName} again?",
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800)),
                Text(
                    items.isEmpty
                        ? "Revive your last lunch — one tap reorders."
                        : "#${order.id} · $items and more",
                    style:
                        const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          TextButton(
            onPressed: () => context.go("/dashboard/orders/${order.id}"),
            child: Text("Track it →",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brand)),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// Active-order banner (P3) — "Order #12 is on the way · Track it"
// =====================================================================

/// Keeps an eye on the customer's newest live order and pins a one-tap
/// track banner above the dashboard. Polls cheaply every 10 s (paused
/// while the window is hidden) and stays out of the way when there's
/// nothing in flight.
class _ActiveOrderBanner extends ConsumerStatefulWidget {
  const _ActiveOrderBanner();

  @override
  ConsumerState<_ActiveOrderBanner> createState() => _ActiveOrderBannerState();
}

class _ActiveOrderBannerState extends ConsumerState<_ActiveOrderBanner> {
  OrderModel? _order;

  late final LivePoller _poller = LivePoller(
    _refresh,
    interval: const Duration(seconds: 10),
  );

  @override
  void initState() {
    super.initState();
    // Riverpod forbids container work (ref.invalidate) while initState is
    // still running — it blew up in release as "Null check operator used
    // on a null value". Defer the first fetch to just after build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
    _poller.start();
  }

  @override
  void dispose() {
    _poller.stop();
    super.dispose();
  }

  Future<void> _refresh() async {
    // Invalidate so every tick re-reads the server, then read the fresh
    // future directly — the banner never flashes on a poll.
    ref.invalidate(activeOrderProvider);
    try {
      final order = await ref.read(activeOrderProvider.future);
      if (mounted) setState(() => _order = order);
    } catch (_) {
      // banner is cosmetic — keep what's on screen
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    if (order == null) {
      // Nothing in flight: the mock's row still has three cells, so show a
      // quiet "browse" card instead of leaving a hole in the layout.
      return Container(
        constraints: const BoxConstraints(minHeight: 168),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.brandSoft,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.brandLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: const Icon(Icons.directions_bike_rounded,
                  size: 18, color: AppColors.brand),
            ),
            const SizedBox(height: 12),
            const Text("Nothing in flight",
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text(
              "Pick a kitchen below and your next order will show up here.",
              style: TextStyle(
                  fontSize: 12.5, color: AppColors.inkSoft, height: 1.4),
            ),
          ],
        ),
      );
    }
    final status = OrderStatus.from(order.status);

    return Container(
      constraints: const BoxConstraints(minHeight: 168),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: GestureDetector(
        onTap: () => context.go("/dashboard/orders/${order.id}"),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.brandSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              alignment: Alignment.center,
              child: Icon(status.icon, size: 18, color: status.pillColor),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Flexible(
                  child: Text("Order #${order.id}",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15.5, fontWeight: FontWeight.w800)),
                ),
                const Text(" · ",
                    style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.muted)),
                Flexible(
                  child: Text(status.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brand)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              "From ${order.restaurantName} · ${peso(order.total)}",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12.5, color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 12),
            Text("Track →",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brand)),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// Neighborhood promo tile — the last cell of the restaurant grid
// =====================================================================

class _NeighborhoodPromoTile extends StatelessWidget {
  const _NeighborhoodPromoTile();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.brandSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.brandLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.storefront_rounded,
                size: 17, color: AppColors.brand),
          ),
          const SizedBox(height: 12),
          const Text("Your neighborhood\nhas great taste.",
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                  letterSpacing: -0.01)),
          const SizedBox(height: 8),
          Text(
            "Discover the independent kitchens your local Cabadbaran is food for.",
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12, color: AppColors.inkSoft, height: 1.45),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => context.go("/dashboard/orders"),
            child: const Text("Meet your local favorites  →",
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brand)),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// Favorites shelf (P3) — hearts the customer gave, front and center
// =====================================================================

class _FavoritesShelf extends StatelessWidget {
  const _FavoritesShelf({
    required this.restaurants,
    required this.onTapOpen,
  });

  final AsyncValue<List<Restaurant>> restaurants;
  final void Function(Restaurant) onTapOpen;

  @override
  Widget build(BuildContext context) {
    return restaurants.maybeWhen(
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 154,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.hardEdge,
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final r = list[i];
              return GestureDetector(
                onTap: () => onTapOpen(r),
                child: Container(
                  width: 148,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    boxShadow: AppShadows.soft,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 74,
                        width: double.infinity,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: FoodImage(url: r.imageUrl),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(r.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w800)),
                      Text(
                          "${r.isOpen ? "Open" : "Closed"} · "
                          "${r.rating == 0 ? "new" : r.rating.toStringAsFixed(1)} ★",
                          style: TextStyle(
                              fontSize: 10.5,
                              color: r.isOpen
                                  ? AppColors.muted
                                  : AppColors.errorInk)),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}
