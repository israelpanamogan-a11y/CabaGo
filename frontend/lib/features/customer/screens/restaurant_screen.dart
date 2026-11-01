/// Restaurant detail (old restaurant detail page): hero photo, info band,
/// menu grid with add-to-cart, sticky "view basket" bar when basket active.
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/models/models.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/utils/formatters.dart";
import "../../../features/discover/catalog_providers.dart";
import "../../../features/cart/cart_providers.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/cards.dart";
import "../../shared/widgets/state_views.dart";

class RestaurantScreen extends ConsumerStatefulWidget {
  const RestaurantScreen({super.key, required this.restaurantId});

  final int restaurantId;

  @override
  ConsumerState<RestaurantScreen> createState() => _RestaurantScreenState();
}

class _RestaurantScreenState extends ConsumerState<RestaurantScreen> {
  String? _flashError;

  Future<void> _add(MenuItem item) async {
    var result = await ref.read(cartProvider.notifier).addItem(item.id);
    if (!mounted) return;

    if (result.isRestaurantConflict) {
      final replace = await _confirmReplaceBasket(result);
      if (replace != true || !mounted) return;
      result = await ref
          .read(cartProvider.notifier)
          .addItem(item.id, confirmReplace: true);
      if (!mounted) return;
    }

    if (!result.ok) {
      setState(() => _flashError = result.error);
    } else {
      setState(() => _flashError = null);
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

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(restaurantDetailProvider(widget.restaurantId));
    final menu = ref.watch(restaurantMenuProvider(widget.restaurantId));
    final cart = ref.watch(cartProvider);

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: detail.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () =>
              ref.invalidate(restaurantDetailProvider(widget.restaurantId)),
        ),
        data: (r) {
          return Stack(
            children: [
              CustomScrollView(
                slivers: [
                  // ---- hero photo ------------------------------------
                  SliverAppBar(
                    expandedHeight: 300,
                    pinned: true,
                    backgroundColor: AppColors.cream,
                    surfaceTintColor: Colors.transparent,
                    leading: Padding(
                      padding: const EdgeInsets.all(6),
                      child: RoundIconButton(
                        icon: Icons.arrow_back_rounded,
                        onTap: () => context.go("/dashboard"),
                      ),
                    ),
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Landing point of the shared-element flight
                          // from the discover grid card (§3b).
                          Hero(
                            tag: "restaurant-photo-${r.id}",
                            child: FoodImage(url: r.imageUrl),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  AppColors.ink.withValues(alpha: .6),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // ---- info band -------------------------------------
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(r.name,
                                    style: const TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.02)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: r.isOpen
                                      ? AppColors.successBg
                                      : AppColors.errorBg,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
                                ),
                                child: Text(
                                  r.isOpen ? "OPEN" : "CLOSED",
                                  style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: r.isOpen
                                          ? AppColors.successInk
                                          : AppColors.errorInk),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(r.tags ?? r.cuisine,
                              style: const TextStyle(
                                  fontSize: 13.5, color: AppColors.muted)),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.card),
                              boxShadow: AppShadows.soft,
                            ),
                            child: Row(
                              children: [
                                _InfoCol(
                                    icon: Icons.star_rounded,
                                    label: ratingLabel(
                                        r.rating, r.ratingCount)),
                                const SizedBox(width: 26),
                                _InfoCol(
                                    icon: Icons.moped_rounded,
                                    label: etaLabel(
                                        r.deliveryTimeMin,
                                        r.deliveryTimeMax)),
                                const SizedBox(width: 26),
                                _InfoCol(
                                    icon: Icons.delivery_dining_rounded,
                                    label: r.deliveryFee == 0
                                        ? "Free delivery"
                                        : pesoCompact(r.deliveryFee)),
                                const SizedBox(width: 26),
                                _InfoCol(
                                    icon: Icons.paid_rounded,
                                    label: "Cash on delivery"),
                              ],
                            ),
                          ),
                          if (!r.isOpen) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.errorBg,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.field),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.schedule_rounded,
                                      size: 15, color: AppColors.errorInk),
                                  SizedBox(width: 8),
                                  Text(
                                      "This kitchen is closed right now — you can still browse the menu.",
                                      style: TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.errorInk)),
                                ],
                              ),
                            ),
                          ],
                          if (_flashError != null) ...[
                            const SizedBox(height: 14),
                            FlashBanner(
                              message: _flashError!,
                              isError: true,
                              onDismiss: () =>
                                  setState(() => _flashError = null),
                            ),
                          ],
                          if (r.description != null &&
                              r.description!.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            Text(r.description!,
                                style: const TextStyle(
                                    fontSize: 14, height: 1.55,
                                    color: AppColors.inkSoft)),
                          ],
                        ],
                      ),
                    ),
                  ),
                  // ---- menu grid --------------------------------------
                  menu.when(
                    loading: () => const SliverToBoxAdapter(
                        child: Shimmer(child: ListRowsSkeleton(rows: 4, rowHeight: 80))),
                    error: (e, _) => SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: ErrorView(
                          error: e,
                          onRetry: () => ref.invalidate(
                              restaurantMenuProvider(widget.restaurantId)),
                        ),
                      ),
                    ),
                    data: (items) => items.isEmpty
                        ? SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: EmptyView(
                                icon: Icons.ramen_dining_rounded,
                                title: "No dishes on the menu yet",
                                message:
                                    "This spot hasn't published any dishes.",
                                compact: true,
                              ),
                            ),
                          )
                        : SliverPadding(
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, 140),
                            sliver: SliverGrid(
                              gridDelegate:
                                  const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 300,
                                mainAxisSpacing: 16,
                                crossAxisSpacing: 16,
                                childAspectRatio: 0.74,
                              ),
                              delegate: SliverChildBuilderDelegate(
                                (context, i) {
                                  final item = items[i];
                                  return MiniDishCard(
                                    item: item,
                                    onAdd: () => _add(item),
                                  );
                                },
                                childCount: items.length,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
              // ---- sticky basket bar -------------------------------
              if (cart.valueOrNull != null && cart.valueOrNull!.itemCount > 0)
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 20,
                  child: _BasketBar(
                    count: cart.valueOrNull!.itemCount,
                    total: cart.valueOrNull!.totals.total,
                    restaurantName: cart.valueOrNull!.restaurantName,
                    onOpen: () => context.go("/dashboard/checkout"),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoCol extends StatelessWidget {
  const _InfoCol({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.brand),
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(
                fontSize: 12.5, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _BasketBar extends StatelessWidget {
  const _BasketBar({
    required this.count,
    required this.total,
    this.restaurantName,
    required this.onOpen,
  });

  final int count;
  final num total;
  final String? restaurantName;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      elevation: 0,
      child: InkWell(
        onTap: onOpen,
        customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: AppColors.brandLine, width: 1.5),
            boxShadow: AppShadows.large,
          ),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text("$count",
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                        restaurantName != null
                            ? "$restaurantName — ${pesoCompact(total)}"
                            : "Your basket — ${pesoCompact(total)}",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              Text("Checkout →",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brand)),
            ],
          ),
        ),
      ),
    );
  }
}
