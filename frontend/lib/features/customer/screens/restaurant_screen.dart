/// Restaurant detail (mock `customer/01-restaurant.png`): a hero card with
/// the kitchen's tag and a favourite heart, the info band, cuisine-style
/// chips, a menu card with per-dish add buttons, the COD band, and (on
/// desktop) the "Your basket" column on the right.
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

/// "BESTSELLER" -> "Bestsellers", "FRESH PICK" -> "Fresh pick".
String _chipLabel(String raw) {
  final words = raw
      .toLowerCase()
      .split(RegExp(r"[\s\-]+"))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return raw;
  return words
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(" ");
}

class RestaurantScreen extends ConsumerStatefulWidget {
  const RestaurantScreen({super.key, required this.restaurantId});

  final int restaurantId;

  @override
  ConsumerState<RestaurantScreen> createState() => _RestaurantScreenState();
}

class _RestaurantScreenState extends ConsumerState<RestaurantScreen> {
  String? _flashError;

  /// The selected chip: "Bestsellers" or one of the dishes' own tags.
  String _chip = "Bestsellers";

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
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 64,
        leading: IconButton(
          tooltip: "Back to Discover",
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.ink),
          onPressed: () => context.go("/dashboard"),
        ),
        titleSpacing: 0,
        // Same breadcrumb as the portal header.
        title: Row(
          children: [
            Text("CabaGo",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5, color: AppColors.muted)),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded,
                size: 16, color: AppColors.muted),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                detail.valueOrNull?.name ?? "Restaurant",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink),
              ),
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.line),
        ),
      ),
      body: detail.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () =>
              ref.invalidate(restaurantDetailProvider(widget.restaurantId)),
        ),
        data: (r) {
          // ---- the menu, filtered by the selected chip ------------------
          final menuCard = menu.when(
            loading: () => const Shimmer(
              child: ListRowsSkeleton(rows: 3, rowHeight: 84),
            ),
            error: (e, _) => ErrorView(
              error: e,
              onRetry: () =>
                  ref.invalidate(restaurantMenuProvider(widget.restaurantId)),
            ),
            data: (items) {
              if (items.isEmpty) {
                return _Card(
                  child: EmptyView(
                    icon: Icons.ramen_dining_rounded,
                    title: "No dishes on the menu yet",
                    message: "This spot hasn't published any dishes.",
                    compact: true,
                  ),
                );
              }
              // The chips come from the dishes themselves, so every chip
              // always has something to show.
              final tags = <String>[];
              for (final item in items) {
                final tag = item.tag?.trim() ?? "";
                if (tag.isNotEmpty && !tags.contains(tag)) tags.add(tag);
              }
              final chips = <String>[
                if (items.any((i) => i.isBestseller)) "Bestsellers",
                ...tags,
              ];
              final selected =
                  chips.contains(_chip) ? _chip : (chips.isEmpty ? "" : chips.first);
              final visible = selected == "Bestsellers"
                  ? items.where((i) => i.isBestseller).toList()
                  : items.where((i) => i.tag?.toLowerCase() ==
                        selected.toLowerCase()).toList();
              final shown = visible.isEmpty ? items : visible;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ---- cuisine chips (mock) ---------------------------
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final chip in chips)
                        _Chip(
                          label: chip,
                          selected: chip == selected,
                          onTap: () => setState(() => _chip = chip),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // ---- menu card --------------------------------------
                  _Card(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text("Menu",
                                  style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.brandSoft,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                "${shown.length} "
                                "dish${shown.length == 1 ? "" : "es"}",
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.brand),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        for (var i = 0; i < shown.length; i++) ...[
                          if (i > 0)
                            const Divider(height: 1, color: AppColors.line),
                          _DishRow(
                            item: shown[i],
                            onAdd: () => _add(shown[i]),
                          ),
                        ],
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ],
              );
            },
          );

          final left = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _HeroCard(restaurant: r),
              if (!r.isOpen) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.errorBg,
                    borderRadius: BorderRadius.circular(AppRadius.field),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.schedule_rounded,
                          size: 15, color: AppColors.errorInk),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "This kitchen is closed right now — you can still browse the menu.",
                          style: TextStyle(
                              fontSize: 12.5, color: AppColors.errorInk),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_flashError != null) ...[
                const SizedBox(height: 14),
                FlashBanner(
                  message: _flashError!,
                  isError: true,
                  onDismiss: () => setState(() => _flashError = null),
                ),
              ],
              const SizedBox(height: 18),
              menuCard,
              const SizedBox(height: 18),
              _CodBand(freeDelivery: r.deliveryFee == 0),
            ],
          );

          return LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 980;
            return Stack(
              children: [
                SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                      wide ? 34 : 16, 24, wide ? 34 : 16, wide ? 60 : 120),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1240),
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: left),
                                const SizedBox(width: 24),
                                SizedBox(
                                  width: 340,
                                  child: _BasketColumn(
                                    restaurantName: r.name,
                                    deliveryFee: r.deliveryFee,
                                  ),
                                ),
                              ],
                            )
                          : left,
                    ),
                  ),
                ),
                // Narrow screens: the basket column would be a long scroll
                // away, so keep the one-tap checkout bar instead.
                if (!wide &&
                    cart.valueOrNull != null &&
                    cart.valueOrNull!.itemCount > 0)
                  Positioned(
                    left: 16,
                    right: 16,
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
          });
        },
      ),
    );
  }
}

/// A white card with the mock's hairline border.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: child,
    );
  }
}

/// The hero: photo with tag + heart, then the info band.
class _HeroCard extends ConsumerWidget {
  const _HeroCard({required this.restaurant});

  final Restaurant restaurant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = restaurant;
    final favorite = ref.watch(favoritesProvider).contains(r.id);
    final tag = (r.badge != null && r.badge!.trim().isNotEmpty)
        ? r.badge!.trim()
        : (r.isFeatured ? "LOCAL FAVORITE" : r.cuisine);
    final eyebrow = r.tagList.isEmpty
        ? r.cuisine.toUpperCase()
        : r.tagList.join(" · ").toUpperCase();

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---- photo + overlay -------------------------------------
          SizedBox(
            height: 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: "restaurant-photo-${r.id}",
                  child: FoodImage(url: r.imageUrl),
                ),
                Positioned(
                  left: 18,
                  top: 18,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.brand,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      tag.toUpperCase(),
                      style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .8,
                          color: Colors.white),
                    ),
                  ),
                ),
                Positioned(
                  right: 18,
                  top: 18,
                  child: Semantics(
                    button: true,
                    label: favorite
                        ? "Remove ${r.name} from favorites"
                        : "Save ${r.name} to favorites",
                    child: GestureDetector(
                      onTap: () =>
                          ref.read(favoritesProvider.notifier).toggle(r.id),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                            color: Colors.white, shape: BoxShape.circle),
                        child: Icon(
                          favorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 18,
                          color:
                              favorite ? AppColors.brand : AppColors.inkSoft,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // ---- info band -------------------------------------------
          Padding(
            padding: const EdgeInsets.all(22),
            child: LayoutBuilder(builder: (context, box) {
              final inline = box.maxWidth > 560;

              final copy = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eyebrow,
                    style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: AppColors.brand),
                  ),
                  const SizedBox(height: 8),
                  Text(r.name,
                      style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.025,
                          height: 1.1)),
                  if (r.description != null &&
                      r.description!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(r.description!,
                        style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.45,
                            color: AppColors.muted)),
                  ],
                ],
              );

              final meta = Column(
                crossAxisAlignment:
                    inline ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: r.isOpen
                          ? AppColors.successBg
                          : AppColors.errorBg,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      r.isOpen ? "Open now" : "Closed now",
                      style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: r.isOpen
                              ? AppColors.successInk
                              : AppColors.errorInk),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        r.ratingCount > 0
                            ? "${r.rating.toStringAsFixed(1)} ★ "
                                "(${r.ratingCount.toInt()})"
                            : "${r.rating.toStringAsFixed(1)} ★",
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                      const Text("·",
                          style: TextStyle(
                              fontSize: 13, color: AppColors.muted)),
                      Text(etaLabel(r.deliveryTimeMin, r.deliveryTimeMax),
                          style: const TextStyle(
                              fontSize: 13, color: AppColors.inkSoft)),
                      const Text("·",
                          style: TextStyle(
                              fontSize: 13, color: AppColors.muted)),
                      Text(
                        r.deliveryFee == 0
                            ? "Free delivery"
                            : "${pesoCompact(r.deliveryFee)} delivery",
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: r.deliveryFee == 0
                                ? AppColors.successInk
                                : AppColors.ink),
                      ),
                    ],
                  ),
                ],
              );

              if (!inline) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [copy, const SizedBox(height: 14), meta],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: copy),
                  const SizedBox(width: 18),
                  meta,
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// One filter chip: orange filled when selected, white outline otherwise.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.brand : Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
              color: selected ? AppColors.brand : AppColors.line),
        ),
        child: Text(
          _chipLabel(label),
          style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : AppColors.ink),
        ),
      ),
    );
  }
}

/// One menu row: thumb, name + tag, description, price and the add button.
class _DishRow extends StatelessWidget {
  const _DishRow({required this.item, required this.onAdd});

  final MenuItem item;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final tag = item.tag?.trim() ?? "";
    final detail = [
      if (item.description != null && item.description!.isNotEmpty)
        item.description!,
      if (item.calories != null) "${item.calories} cal",
    ].join(" · ");

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 64,
              height: 64,
              child: FoodImage(url: item.imageUrl),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(item.name,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800)),
                    if (tag.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.brandSoft,
                          borderRadius:
                              BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          tag.toUpperCase(),
                          style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: .5,
                              color: AppColors.brand),
                        ),
                      ),
                  ],
                ),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12.5, color: AppColors.muted)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(pesoCompact(item.price),
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(width: 12),
          Semantics(
            button: true,
            label: item.isAvailable
                ? "Add ${item.name} to your basket"
                : "${item.name} is sold out",
            child: GestureDetector(
              onTap: item.isAvailable ? onAdd : null,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: item.isAvailable
                      ? AppColors.brandSoft
                      : AppColors.creamDeep,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  item.isAvailable ? Icons.add_rounded : Icons.block_rounded,
                  size: item.isAvailable ? 20 : 16,
                  color:
                      item.isAvailable ? AppColors.brand : AppColors.muted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The light "Cash on delivery" band under the menu.
class _CodBand extends StatelessWidget {
  const _CodBand({required this.freeDelivery});

  final bool freeDelivery;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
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
            alignment: Alignment.center,
            child: const Icon(Icons.payments_outlined,
                size: 17, color: AppColors.brand),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Cash on delivery",
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800)),
                SizedBox(height: 2),
                Text("Pay your rider when the food lands.",
                    style:
                        TextStyle(fontSize: 12.5, color: AppColors.inkSoft)),
              ],
            ),
          ),
          if (freeDelivery) ...[
            const SizedBox(width: 12),
            const Text("Free delivery on this spot",
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brand)),
          ],
        ],
      ),
    );
  }
}

/// The right-hand basket column (mock): items with steppers, totals, checkout.
class _BasketColumn extends ConsumerWidget {
  const _BasketColumn({
    required this.restaurantName,
    required this.deliveryFee,
  });

  final String restaurantName;
  final num deliveryFee;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final model = ref.watch(cartProvider).valueOrNull;

    Widget line(String label, Widget value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.inkSoft)),
              const Spacer(),
              value,
            ],
          ),
        );

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text("Your basket",
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.brandSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text("${model?.itemCount ?? 0}",
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brand)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (model == null || model.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                "Your basket is empty — tap a dish from $restaurantName to start.",
                style: const TextStyle(
                    fontSize: 12.5, color: AppColors.muted, height: 1.45),
              ),
            )
          else ...[
            for (var i = 0; i < model.items.length; i++) ...[
              if (i > 0) const Divider(height: 18, color: AppColors.line),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(model.items[i].menuItem.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                height: 1.3)),
                        const SizedBox(height: 3),
                        Text(peso(model.items[i].lineTotal),
                            style: const TextStyle(
                                fontSize: 12.5, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _Stepper(
                    quantity: model.items[i].quantity,
                    onChanged: (qty) => ref
                        .read(cartProvider.notifier)
                        .setQuantity(model.items[i].id, qty),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            const Divider(height: 22, color: AppColors.line),
            line(
              "Subtotal",
              Text(peso(model.totals.subtotal),
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700)),
            ),
            line(
              "Delivery fee",
              Text(
                deliveryFee == 0 ? "Free" : peso(deliveryFee),
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: deliveryFee == 0
                        ? AppColors.successInk
                        : AppColors.ink),
              ),
            ),
            const Divider(height: 22, color: AppColors.line),
            Row(
              children: [
                const Text("Total",
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
                const Spacer(),
                Text(peso(model.totals.total),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: CabagoButton(
                label: "Checkout  →",
                onPressed: () => context.go("/dashboard/checkout"),
              ),
            ),
            const SizedBox(height: 10),
            const Center(
              child: Text("Cash on delivery",
                  style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
            ),
          ],
        ],
      ),
    );
  }
}

/// The compact − qty + control in the basket column.
class _Stepper extends StatelessWidget {
  const _Stepper({required this.quantity, required this.onChanged});

  final int quantity;
  final ValueChanged<int> onChanged;

  Widget _button(IconData icon, VoidCallback? onTap, String label) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 26,
          height: 26,
          decoration: const BoxDecoration(
            color: AppColors.brandSoft,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 15, color: AppColors.brand),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _button(Icons.remove_rounded, () => onChanged(quantity - 1),
              "One less"),
          SizedBox(
            width: 26,
            child: Text("$quantity",
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800)),
          ),
          _button(Icons.add_rounded, () => onChanged(quantity + 1),
              "One more"),
        ],
      ),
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
                child: Text(
                    restaurantName != null
                        ? "$restaurantName — ${pesoCompact(total)}"
                        : "Your basket — ${pesoCompact(total)}",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800)),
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
