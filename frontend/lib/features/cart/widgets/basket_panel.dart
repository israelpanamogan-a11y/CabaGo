/// The full basket column (dash-shell right rail): head, items, deliver-to,
/// promo note, totals, "Go to checkout" — `.basket-card` from style.css.
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/utils/formatters.dart";
import "../../profile/address_providers.dart";
import "../../shared/widgets/basket.dart";
import "../../shared/widgets/cabago_button.dart";
import "../cart_providers.dart";

class BasketPanel extends ConsumerWidget {
  const BasketPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final addresses = ref.watch(addressesProvider);

    return cart.when(
      loading: () => const Center(
          child: CircularProgressIndicator(
              strokeWidth: 3, color: AppColors.brand)),
      error: (e, _) => Center(
        child: Text("Basket unavailable — is the backend running?",
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5, color: AppColors.muted)),
      ),
      data: (model) {
        final address =
            addresses.valueOrNull == null ? null : defaultAddressOf(addresses.valueOrNull!);
        final count = model?.itemCount ?? 0;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ---- rail head: "Your basket" + count ----------------
              Row(
                children: [
                  const Text("Your basket",
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink)),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Text("$count",
                        style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.inkSoft)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (model == null || model.isEmpty)
                BasketEmpty(onBrowse: () => context.go("/dashboard"))
              else ...[
                // .b-item restaurant header row
                if (model.restaurantName != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Text("🍲", style: TextStyle(fontSize: 16)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(model.restaurantName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800)),
                              if (model.eta != null)
                                Text(
                                    "Delivers in ${etaLabel(model.eta!.min, model.eta!.max)}",
                                    style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                ...model.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: BasketItemTile(
                      item: item,
                      quantityBusy: false,
                      onQuantity: (qty) => ref
                          .read(cartProvider.notifier)
                          .setQuantity(item.id, qty),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                DeliverBox(
                  addressLine:
                      address?.oneLine ?? "Add a delivery address first",
                  etaLabel: model.eta != null
                      ? "ETA ${etaLabel(model.eta!.min, model.eta!.max)}"
                      : null,
                  onChange: () => context.go("/dashboard/profile"),
                ),
                if (model.promoCode != null) ...[
                  const SizedBox(height: 10),
                  AppliedNote(
                    code: model.promoCode!,
                    onRemove: () => ref
                        .read(cartProvider.notifier)
                        .applyPromo(""),
                  ),
                ],
                const SizedBox(height: 10),
                TotalsBlock(
                    totals: model.totals, promoCode: model.promoCode),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: CabagoButton(
                    label: "Go to checkout  →",
                    onPressed: () => context.go("/dashboard/checkout"),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    "🔒 Safe, secure, and good to be delicious.",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5, color: AppColors.muted),
                  ),
                ),
                const SizedBox(height: 14),
                // ---- tip card ----------------------------------------
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.successBg,
                    borderRadius: BorderRadius.circular(AppRadius.field),
                    border: Border.all(color: AppColors.successLine),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.explore_outlined,
                          size: 16, color: AppColors.successInk),
                      const SizedBox(height: 8),
                      Text("A little closer to home",
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.successInk)),
                      const SizedBox(height: 4),
                      Text(
                        "Discover local food from independent neighborhood kitchens.",
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            color: AppColors.inkSoft,
                            height: 1.45),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Text(
                    "Made for your neighborhood.",
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
