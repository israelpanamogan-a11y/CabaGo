/// Photos with the CSS gradient fallback + hover-lift card support.
library;

import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";

import "../../../core/models/models.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/utils/formatters.dart";
import "../../../core/utils/resolve_url.dart";
import "motion.dart";
import "pills.dart";

/// Gradient placeholder used wherever a photo hasn't loaded
/// (linear-gradient(140deg, #f8d9c7, #fdeee6 55%, #f3ece4)).
class FoodImage extends StatelessWidget {
  const FoodImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  final String? url;
  final BoxFit fit;
  final double? width;
  final double? height;

  static const _fallback = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: AppColors.photoFallback,
  );

  @override
  Widget build(BuildContext context) {
    final resolved = resolveUrl(url);
    if (resolved == null) {
      return Container(
        width: width,
        height: height,
        decoration: const BoxDecoration(gradient: _fallback),
        child: const Center(
          child: Icon(Icons.restaurant_rounded,
              color: Color(0xFFC9A284), size: 28),
        ),
      );
    }
    return CachedNetworkImage(
      imageUrl: resolved,
      width: width,
      height: height,
      fit: fit,
      placeholder: (_, __) => Container(
        decoration: const BoxDecoration(gradient: _fallback),
      ),
      errorWidget: (_, __, ___) => Container(
        decoration: const BoxDecoration(gradient: _fallback),
        child: const Center(
          child: Icon(Icons.restaurant_rounded,
              color: Color(0xFFC9A284), size: 28),
        ),
      ),
    );
  }
}

/// `.rest-card` — hover lift, photo with badge + heart, dashed meta row.
class RestaurantCard extends StatefulWidget {
  const RestaurantCard({
    super.key,
    required this.restaurant,
    required this.onTap,
    this.isFavorite = false,
    this.onFavorite,
  });

  final Restaurant restaurant;
  final VoidCallback onTap;
  final bool isFavorite;
  final VoidCallback? onFavorite;

  @override
  State<RestaurantCard> createState() => _RestaurantCardState();
}

class _RestaurantCardState extends State<RestaurantCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.restaurant;
    return RepaintBoundary(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: Motion.fast,
            transform: _hover
                ? (Matrix4.identity()..translateByDouble(0, -3, 0, 1))
                : Matrix4.identity(),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.card),
              boxShadow: _hover ? AppShadows.large : AppShadows.soft,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 190,
                  width: double.infinity,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        // Shared-element flight to the restaurant detail hero
                        // (§3b: Discover → Restaurant). Same tag on the
                        // detail header photo.
                        child: Hero(
                          tag: "restaurant-photo-${r.id}",
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(AppRadius.card)),
                            child: TiltOnHover(
                              child: FoodImage(url: r.imageUrl),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 12,
                        left: 12,
                        child: PhotoBadge(text: r.badge ?? r.cuisine),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: _HeartButton(
                          filled: widget.isFavorite,
                          onTap: widget.onFavorite,
                        ),
                      ),
                      if (!r.isOpen)
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(AppRadius.card)),
                            child: Container(
                              color: AppColors.ink.withValues(alpha: .45),
                              alignment: Alignment.center,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
                                ),
                                child: const Text("CLOSED RIGHT NOW",
                                    style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: .06)),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(r.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.01)),
                          ),
                          Text(
                            "${r.rating.toStringAsFixed(1)} ★",
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.inkSoft),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.tags ?? r.cuisine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, color: AppColors.muted),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.only(top: 12),
                        decoration: const BoxDecoration(
                          border: Border(
                              top: BorderSide(
                                  color: AppColors.line,
                                  style: BorderStyle.solid,
                                  width: 1)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.star_rounded,
                                size: 13, color: AppColors.inkSoft),
                            const SizedBox(width: 5),
                            // The meta row has to survive a narrow grid
                            // column: without a flex the text spills out of
                            // the card (it overflowed by 48 px).
                            Flexible(
                              child: Text(
                                ratingLabel(r.rating, r.ratingCount),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.inkSoft),
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Icon(Icons.timer_outlined,
                                size: 13, color: AppColors.inkSoft),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                etaLabel(r.deliveryTimeMin, r.deliveryTimeMax),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.inkSoft),
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Icon(Icons.delivery_dining_rounded,
                                size: 13, color: AppColors.inkSoft),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                r.deliveryFee == 0
                                    ? "Free delivery"
                                    : pesoCompact(r.deliveryFee),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: r.deliveryFee == 0
                                        ? AppColors.successInk
                                        : AppColors.inkSoft),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeartButton extends StatelessWidget {
  const _HeartButton({required this.filled, this.onTap});

  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Visual stays a 34px disc; the hit area is ≥44px (§4 accessibility),
    // and screen readers get a real button label.
    return Semantics(
      button: true,
      label: filled ? "Remove from favorites" : "Add to favorites",
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 0,
        shadowColor: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
                child: Icon(
                  filled
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 15,
                  color: filled ? AppColors.brand : AppColors.inkSoft,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.mini-card` — dish card with white tag pill + round add button.
class MiniDishCard extends StatefulWidget {
  const MiniDishCard({
    super.key,
    required this.item,
    required this.onAdd,
    this.onOpen,
  });

  final MenuItem item;
  final VoidCallback onAdd;
  final VoidCallback? onOpen;

  @override
  State<MiniDishCard> createState() => _MiniDishCardState();
}

class _MiniDishCardState extends State<MiniDishCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return RepaintBoundary(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onOpen,
          child: AnimatedContainer(
            duration: Motion.fast,
            transform: _hover
                ? (Matrix4.identity()..translateByDouble(0, -3, 0, 1))
                : Matrix4.identity(),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.card),
              boxShadow: _hover ? AppShadows.large : AppShadows.soft,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 120,
                  width: double.infinity,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(AppRadius.card)),
                          child: TiltOnHover(
                            child: FoodImage(url: item.imageUrl),
                          ),
                        ),
                      ),
                      if (item.tag != null && item.tag!.isNotEmpty)
                        Positioned(
                            top: 10, left: 10, child: TagPill(text: item.tag!)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14.5, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text(
                        item.description ?? "",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.muted),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              pesoCompact(item.price),
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w800),
                            ),
                          ),
                          _AddButton(
                              onTap: item.isAvailable ? widget.onAdd : null),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `.add-btn` — 28px soft-orange circle with +.
class _AddButton extends StatefulWidget {
  const _AddButton({this.onTap});

  final VoidCallback? onTap;

  @override
  State<_AddButton> createState() => _AddButtonState();
}

class _AddButtonState extends State<_AddButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: _hover ? AppColors.brand : AppColors.brandSoft,
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.add_rounded,
              size: 17, color: _hover ? Colors.white : AppColors.brand),
        ),
      ),
    );
  }
}

/// Category tile `.cat` — used on landing + dashboard.
class CategoryTile extends StatefulWidget {
  const CategoryTile({
    super.key,
    required this.icon,
    required this.name,
    required this.active,
    this.count,
    required this.onTap,
  });

  final String icon;
  final String name;
  final bool active;
  final int? count;
  final VoidCallback onTap;

  @override
  State<CategoryTile> createState() => _CategoryTileState();
}

class _CategoryTileState extends State<CategoryTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: active ? AppColors.brand : AppColors.creamDeep,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color:
                  active || !_hover ? Colors.transparent : AppColors.brandLine,
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.icon,
                  style: const TextStyle(fontSize: 19, height: 1)),
              const SizedBox(height: 12),
              Text(widget.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : AppColors.ink)),
              const SizedBox(height: 2),
              Text(
                widget.count != null ? "${widget.count} spots" : "Browse",
                style: TextStyle(
                    fontSize: 11.5,
                    color: active
                        ? Colors.white.withValues(alpha: .85)
                        : AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
