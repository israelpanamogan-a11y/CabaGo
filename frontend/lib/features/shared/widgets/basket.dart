/// Basket column widgets — `.basket-card`, `.b-item`, `.deliver-box`,
/// `.totals`, `.applied-note` — pixel-matched from style.css.
library;

import "package:flutter/material.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/models/models.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/utils/formatters.dart";
import "cabago_button.dart";
import "cards.dart";

/// `.basket-head` — white card: "Basket" + count + subtotal + clear.
class BasketHead extends StatelessWidget {
  const BasketHead({
    super.key,
    required this.count,
    required this.onClear,
  });

  final int count;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        children: [
          Text("Basket",
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(width: 8),
          Container(
            constraints: const BoxConstraints(minWidth: 22),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.brand,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Text("$count",
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
          ),
          const Spacer(),
          TextButton(
            onPressed: count > 0 ? onClear : null,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.muted,
              textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            child: const Text("Clear"),
          ),
        ],
      ),
    );
  }
}

/// `.b-item` — one row: 46px thumb, name/restaurant, qty stepper, line total.
class BasketItemTile extends StatelessWidget {
  const BasketItemTile({
    super.key,
    required this.item,
    required this.onQuantity,
    this.quantityBusy = false,
  });

  final CartItemModel item;
  final void Function(int newQuantity) onQuantity;
  final bool quantityBusy;

  @override
  Widget build(BuildContext context) {
    final menuItem = item.menuItem;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: AppColors.brandSoft,
            ),
            child: FoodImage(url: menuItem.imageUrl),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(menuItem.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13, fontWeight: FontWeight.w700)),
                Text(pesoCompact(menuItem.price),
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5, color: AppColors.muted)),
                const SizedBox(height: 8),
                _QtyStepper(
                  quantity: item.quantity,
                  enabled: !quantityBusy,
                  onChange: onQuantity,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(pesoCompact(item.lineTotal),
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13, fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }
}

/// `.qty` — round − / + buttons with the count between.
class _QtyStepper extends StatelessWidget {
  const _QtyStepper({
    required this.quantity,
    required this.onChange,
    this.enabled = true,
  });

  final int quantity;
  final void Function(int) onChange;
  final bool enabled;

  void _change(int delta) {
    if (!enabled) return;
    final next = quantity + delta;
    if (next < 0) return;
    onChange(next);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _QtyButton(icon: Icons.remove_rounded, onTap: () => _change(-1)),
        SizedBox(
          width: 20,
          child: Text("$quantity",
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5, fontWeight: FontWeight.w800)),
        ),
        _QtyButton(icon: Icons.add_rounded, onTap: () => _change(1)),
        const Spacer(),
        IconButton(
          onPressed: enabled ? () => onChange(0) : null,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.delete_outline_rounded,
              size: 15, color: AppColors.muted),
        ),
      ],
    );
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.line, width: 1.5),
        ),
        child: Icon(icon, size: 12, color: AppColors.inkSoft),
      ),
    );
  }
}

/// `.deliver-box` — deliver-to card with default address + ETA.
class DeliverBox extends StatelessWidget {
  const DeliverBox({
    super.key,
    required this.addressLine,
    this.barangay,
    this.etaLabel,
    this.onChange,
  });

  final String addressLine;
  final String? barangay;
  final String? etaLabel;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text("Deliver to",
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800)),
              const Spacer(),
              if (onChange != null) ...[
                InkWell(
                  onTap: onChange,
                  child: const Text("Change",
                      style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brand)),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(addressLine,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12.5, color: AppColors.inkSoft)),
          if (etaLabel != null) ...[
            const SizedBox(height: 6),
            Row(children: [
              const Icon(Icons.moped_rounded, size: 14, color: AppColors.ink),
              const SizedBox(width: 6),
              Text(etaLabel!,
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700)),
            ]),
          ],
        ],
      ),
    );
  }
}

/// `.applied-note` — green promo-applied banner.
class AppliedNote extends StatelessWidget {
  const AppliedNote({super.key, required this.code, this.onRemove});

  final String code;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.successBg,
        borderRadius: BorderRadius.circular(AppRadius.field),
        border: Border.all(color: AppColors.successLine),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified_rounded,
              size: 15, color: AppColors.successInk),
          const SizedBox(width: 8),
          Expanded(
            child: Text("$code applied — lunch on sale!",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.successInk)),
          ),
          if (onRemove != null)
            InkWell(
              onTap: onRemove,
              child: const Icon(Icons.close_rounded,
                  size: 14, color: AppColors.successInk),
            ),
        ],
      ),
    );
  }
}

/// `.totals` — subtotal/fees/discount rows + dashed total.
class TotalsBlock extends StatelessWidget {
  const TotalsBlock({super.key, required this.totals, this.promoCode});

  final CartTotals totals;
  final String? promoCode;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, num value,
        {bool discountStyle = false, bool strong = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        strong ? FontWeight.w800 : FontWeight.w500,
                    color: strong ? AppColors.ink : AppColors.inkSoft)),
            const Spacer(),
            Text(
              (discountStyle ? "- " : "") + pesoCompact(value),
              style: TextStyle(
                fontSize: strong ? 15 : 13,
                fontWeight: strong ? FontWeight.w800 : FontWeight.w700,
                color: discountStyle
                    ? AppColors.successInk
                    : (strong ? AppColors.ink : AppColors.ink),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(2, 8, 2, 14),
      child: Column(
        children: [
          row("Subtotal", totals.subtotal),
          if (totals.deliveryFee > 0)
            row("Delivery fee", totals.deliveryFee)
          else
            row("Delivery fee", 0.0),
          row("Service fee", totals.serviceFee),
          if (totals.discount > 0)
            row("Promo · ${promoCode ?? ""}", totals.discount,
                discountStyle: true),
          const SizedBox(height: 8),
          // dashed divider: border-top: 1px dashed var(--line)
          CustomPaint(
            size: const Size(double.infinity, 1),
            painter: _DashedLinePainter(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text("Total",
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800)),
              const Spacer(),
              Text(peso(totals.total),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Empty basket prompt (`No cravings in the basket yet` copy).
class BasketEmpty extends StatelessWidget {
  const BasketEmpty({super.key, required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        children: [
          // ---- bag icon in a soft circle ---------------------------
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              color: AppColors.brandSoft,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.shopping_bag_outlined,
                size: 26, color: AppColors.brand),
          ),
          const SizedBox(height: 14),
          const Text("Good things are worth craving.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            "Your basket is waiting for something delicious. Explore local favorites and fill your next meal.",
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12, color: AppColors.muted, height: 1.5),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: CabagoButton(
              label: "Browse restaurants",
              small: true,
              onPressed: onBrowse,
            ),
          ),
        ],
      ),
    );
  }
}

/// 1px dashed line — CSS `border-top: 1px dashed var(--line)`.
class _DashedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1;
    const dashWidth = 5.0;
    const dashSpace = 4.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
          Offset(x, 0), Offset(x + dashWidth > size.width ? size.width : x + dashWidth, 0), paint);
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
