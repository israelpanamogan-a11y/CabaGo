/// Customer dashboard (old /dashboard): deliver-to bar, search, hero card,
/// craving chips, restaurant grid, dishes row, reorder band + side basket.
library;

import "package:flutter/material.dart";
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
import "../../shared/notifications.dart";
import "../../shared/widgets/cards.dart";
import "../../shared/widgets/layout.dart";
import "../../shared/widgets/pills.dart";
import "../../shared/widgets/state_views.dart";

/// Dishes from the top featured restaurant's menu ("you'll love" row).
final lovedDishesProvider = FutureProvider.autoDispose<List<MenuItem>>(
    (ref) async {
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

/// "You like Filipino" — the IT 107 Cuisine Preference, doing something.
///
/// The field was captured at registration; this strip is where it pays
/// off: one tap puts the customer's preferred cuisine at the front of the
/// feed, and one tap again puts everything back.
class _CuisinePreferenceStrip extends StatelessWidget {
  const _CuisinePreferenceStrip({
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
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          color: AppColors.brandSoft,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.brandLine),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle),
              child: const Icon(Icons.restaurant_rounded,
                  size: 17, color: AppColors.brand),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("You said you like $cuisine",
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                    applied
                        ? "Showing $cuisine kitchens first."
                        : "Tap to lead with $cuisine kitchens.",
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: applied ? onClear : onApply,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: applied ? Colors.white : AppColors.brand,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(
                      color: applied ? AppColors.brandLine : AppColors.brand),
                ),
                child: Text(
                  applied ? "Show all" : "Show me",
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: applied ? AppColors.brand : Colors.white),
                ),
              ),
            ),
          ],
        ),
      );
}

class _DiscoverBody extends ConsumerStatefulWidget {
  const _DiscoverBody();

  @override
  ConsumerState<_DiscoverBody> createState() => _DiscoverBodyState();
}

class _DiscoverBodyState extends ConsumerState<_DiscoverBody> {
  final _searchCtl = TextEditingController();

  @override
  void dispose() {
    _searchCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final home = ref.watch(addressesProvider);
    final address = home.valueOrNull == null
        ? null
        : defaultAddressOf(home.valueOrNull!);
    final filter = ref.watch(discoverFilterProvider);
    final categories = ref.watch(categoriesProvider);
    final restaurants = ref.watch(restaurantsProvider);
    final loved = ref.watch(lovedDishesProvider);
    final recent = ref.watch(recentOrderProvider);
    final favs = ref.watch(favoritesProvider);
    final favRestaurants = ref.watch(favoriteRestaurantsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ---- .dash-topbar (deliver-to | search | bell) --------------
        Row(
          children: [
            Icon(Icons.location_on_rounded, size: 18, color: AppColors.brand),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("DELIVER TO",
                      style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .1,
                          color: AppColors.muted)),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          "Home · ${address?.oneLine ?? "no address yet"}",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down_rounded,
                          size: 15, color: AppColors.muted),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            // ---- search pill, in the top bar (mock layout) -----------
            Expanded(
              child: Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search_rounded,
                        size: 17, color: AppColors.muted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _searchCtl,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (v) => ref
                            .read(discoverFilterProvider.notifier)
                            .setSearch(v.trim()),
                        style: const TextStyle(fontSize: 13.5),
                        decoration: const InputDecoration(
                          hintText:
                              "Search dishes, restaurants, or a craving",
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    if (filter.search.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _searchCtl.clear();
                          ref
                              .read(discoverFilterProvider.notifier)
                              .setSearch("");
                        },
                        child: const Icon(Icons.close_rounded,
                            size: 15, color: AppColors.muted),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            // §6.2 bell — real now (the old stub had no action/badge);
            // poll:false because the bottom-nav bell already polls.
            const NotificationsBell(poll: false),
            const SizedBox(width: 10),
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                  color: AppColors.brand, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Text(
                user != null && user.fullName.isNotEmpty
                    ? user.fullName[0].toUpperCase()
                    : "?",
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.white),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // ---- active-order banner ------------------------------------
        const _ActiveOrderBanner(),
        const SizedBox(height: 22),
        // ---- .dash-hero-card ----------------------------------------
        Container(
          decoration: BoxDecoration(
            color: AppColors.brandSoft,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.brandLine),
          ),
          child: LayoutBuilder(builder: (context, box) {
            final split = box.maxWidth > 560;
            final copy = Padding(
              padding: EdgeInsets.fromLTRB(28, 26, 24, split ? 26 : 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow(text: "Your lunch break, upgraded"),
                  const SizedBox(height: 10),
                  Text(
                      "Hey ${user?.firstName ?? "there"}, what sounds good?",
                      style: TextStyle(
                          fontSize: split ? 24 : 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02,
                          color: AppColors.ink)),
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(children: [
                      const TextSpan(
                          text:
                              "A local favorite made right in your neighborhood. Save "),
                      const TextSpan(
                          text: "big",
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.brand)),
                      const TextSpan(text: " with code "),
                      const TextSpan(
                          text: "LUNCHLOVE",
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.brand)),
                    ]),
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.inkSoft, height: 1.5),
                  ),
                  const SizedBox(height: 14),
                  // ---- promo code pill (mock) ------------------------
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: AppColors.brandLine),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.local_offer_outlined,
                            size: 14, color: AppColors.brand),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text("Save big with code LUNCHLOVE",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.brand)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
            // The hero photo (mock shows a real food shot).
            final image = Container(
              height: split ? 190 : 130,
              clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppColors.photoFallback),
              ),
              child: Image.network(
                "https://images.unsplash.com/photo-1512621776951-a57141f2eefd"
                "?auto=format&fit=crop&w=700&q=70",
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Center(
                    child: Text("🥗", style: TextStyle(fontSize: 40))),
              ),
            );
            if (split) {
              // IntrinsicHeight, not CrossAxisAlignment.stretch: this row
              // lives inside the unbounded-height dashboard scroll column,
              // and stretching against an infinite height blew up layout
              // (blank dashboard below the hero).
              return IntrinsicHeight(
                child: Row(children: [
                  Expanded(child: copy),
                  Expanded(flex: 1, child: ClipRRect(child: image)),
                ]),
              );
            }
            return Column(children: [copy, image]);
          }),
        ),
        const SizedBox(height: 22),
        // ---- "your taste" strip (IT 107 Cuisine Preference) -----------
        // The customer told us at registration what they like. Here it is
        // again, doing something: one tap filters the feed to that cuisine.
        if (user != null && user.hasCuisinePreference)
          _CuisinePreferenceStrip(
            cuisine: user.cuisinePreference!,
            applied: filter.cuisine == user.cuisinePreference,
            onApply: () => ref
                .read(discoverFilterProvider.notifier)
                .setCuisine(user.cuisinePreference),
            onClear: () =>
                ref.read(discoverFilterProvider.notifier).setCuisine(null),
          ),
        if (user != null && user.hasCuisinePreference)
          const SizedBox(height: 18),
        // ---- favorites shelf (P3) ------------------------------------
        _FavoritesShelf(restaurants: favRestaurants, onTapOpen: (r) =>
            context.go("/dashboard/restaurant/${r.id}")),
        const SizedBox(height: 22),
        // ---- .chip-row ----------------------------------------------
        categories.maybeWhen(
          data: (list) => CravingChipRow(
            categories: [
              for (final c in list)
                (id: c.id, name: c.name, icon: c.icon),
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
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    filter.isDefault
                        ? "Good places, great taste"
                        : "Matches for your craving",
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w800),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    filter.isDefault
                        ? "Your neighborhood favorites, delivered to your door."
                        : "Every spot that matches what you asked for.",
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.muted),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Spacer(),
            SectionAction(
              label: filter.isDefault ? "View all →" : "Clear",
              onTap: () {
                ref.read(discoverFilterProvider.notifier).setCategory(null);
                ref.read(discoverFilterProvider.notifier).setSearch("");
                _searchCtl.clear();
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        restaurants.when(
          loading: () => LayoutBuilder(builder: (context, box) {
            final columns = box.maxWidth > 780 ? 3 : (box.maxWidth > 480 ? 2 : 1);
            return Shimmer(
                child: RestaurantGridSkeleton(columns: columns, count: columns * 2));
          }),
          error: (e, _) => ErrorView(
            error: e,
            onRetry: () => ref.invalidate(restaurantsProvider),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              return EmptyView(
                icon: Icons.restaurant_menu_rounded,
                title: "No spots match that yet",
                message:
                    "Try clearing the filters or peek at another craving.",
                actionLabel: "Show everything",
                onAction: () => ref
                    .read(discoverFilterProvider.notifier)
                    .setCategory(null),
              );
            }
            return LayoutBuilder(builder: (context, box) {
              final columns = box.maxWidth > 780
                  ? 3
                  : (box.maxWidth > 480 ? 2 : 1);
              if (columns == 1) {
                return Column(
                  children: [
                    for (final r in page.items) ...[
                      RestaurantCard(
                        restaurant: r,
                        isFavorite: favs.contains(r.id),
                        onFavorite: () => ref
                            .read(favoritesProvider.notifier)
                            .toggle(r.id),
                        onTap: () =>
                            context.go("/dashboard/restaurant/${r.id}"),
                      ),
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
                  for (final r in page.items)
                    RestaurantCard(
                      restaurant: r,
                      isFavorite: favs.contains(r.id),
                      onFavorite: () =>
                          ref.read(favoritesProvider.notifier).toggle(r.id),
                      onTap: () =>
                          context.go("/dashboard/restaurant/${r.id}"),
                    ),
                  // ---- promo tile: the last cell of the grid --------
                  if (filter.isDefault) const _NeighborhoodPromoTile(),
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
            SectionAction(label: "Explore dishes", onTap: () {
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
              child: FoodImage(url: item.imageUrl),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(item.description ?? "",
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.muted)),
                const SizedBox(height: 4),
                Text(pesoCompact(item.price),
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w800,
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
                Text(items.isEmpty
                    ? "Revive your last lunch — one tap reorders."
                    : "#${order.id} · $items and more",
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.muted)),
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
    if (order == null) return const SizedBox.shrink();
    final status = OrderStatus.from(order.status);

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: AppColors.brandSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.brand, width: 1.1),
      ),
      child: Row(
        children: [
          const Icon(Icons.directions_bike_rounded,
              size: 20, color: AppColors.brand),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Order #${order.id} · ${status.label}",
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800)),
                Text(
                    "From ${order.restaurantName} · ${peso(order.total)} "
                    "— tap to follow your food.",
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.inkSoft)),
              ],
            ),
          ),
          TextButton(
            onPressed: () => context.go("/dashboard/orders/${order.id}"),
            child: Text("Track →",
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
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800)),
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
