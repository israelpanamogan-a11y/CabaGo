/// Checkout — deliver-to picker, promo field, kitchen note, COD pay
/// band, totals + "Place order" (POST /orders → tracking screen).
library;

import "dart:math";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/models/models.dart";
import "../../../core/network/api_client.dart";
import "../../../core/network/api_endpoints.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/utils/formatters.dart";
import "../../../features/cart/cart_providers.dart";
import "../../../features/orders/orders_providers.dart"
    show ordersProvider, recentOrderProvider;
import "../../../features/profile/address_providers.dart";
import "../../shared/error_messages.dart";
import "../../shared/widgets/basket.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/state_views.dart";

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  int? _addressId;
  final _promoCtl = TextEditingController();
  final _noteCtl = TextEditingController();
  bool _placing = false;
  String? _error;
  String? _promoError;

  /// Stable for this checkout attempt: if the request times out after the
  /// server created the order, tapping "Place order" again replays it instead
  /// of creating a duplicate.
  late final String _idempotencyKey = _newIdempotencyKey();

  static String _newIdempotencyKey() {
    final random = Random.secure();
    final suffix = List.generate(
      4,
      (_) => random.nextInt(1 << 32).toRadixString(16).padLeft(8, "0"),
    ).join();
    return "checkout-${DateTime.now().microsecondsSinceEpoch}-$suffix";
  }

  @override
  void dispose() {
    _promoCtl.dispose();
    _noteCtl.dispose();
    super.dispose();
  }

  Future<void> _applyPromo() async {
    setState(() => _promoError = null);
    final error = await ref
        .read(cartProvider.notifier)
        .applyPromo(_promoCtl.text.trim());
    if (!mounted) return;
    setState(() => _promoError = error);
  }

  Future<void> _placeOrder(CartModel cart) async {
    setState(() {
      _placing = true;
      _error = null;
    });
    try {
      final data = await ApiClient.instance.post(
        ApiEndpoints.orders,
        headers: {"Idempotency-Key": _idempotencyKey},
        body: {
          "address_id": _addressId,
          "payment_method": "cod",
          "customer_note": _noteCtl.text.trim().isEmpty
              ? null
              : _noteCtl.text.trim(),
        },
      );
      final order = data is Map && data["order"] is Map
          ? OrderModel.fromMap(
              (data["order"] as Map).cast<String, dynamic>())
          : null;
      ref.invalidate(cartProvider);
      ref.invalidate(recentOrderProvider);
      // The orders list caches its pages — drop them so "My orders" shows
      // this brand-new order instead of the pre-checkout (empty) snapshot.
      ref.invalidate(ordersProvider);
      if (!mounted) return;
      if (order != null) {
        context.go("/dashboard/orders/${order.id}");
      } else {
        context.go("/dashboard/orders");
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _placing = false;
        _error = friendlyMessage(e is ApiException ? e : e.toString());
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final addresses = ref.watch(addressesProvider);

    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.ink),
          onPressed: () => context.go("/dashboard"),
        ),
        title: Text("Checkout",
            style: GoogleFonts.plusJakartaSans(
                fontSize: 16, fontWeight: FontWeight.w800,
                color: AppColors.ink)),
      ),
      body: cart.when(
        loading: () => const LoadingView(),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: ErrorView(
            error: e,
            onRetry: () => ref.invalidate(cartProvider),
          ),
        ),
        data: (model) {
          final list = addresses.valueOrNull ?? const <AddressModel>[];
          // Default the picker to the default endpoint address.
          if (_addressId == null && list.isNotEmpty) {
            _addressId = defaultAddressOf(list)?.id;
          }
          if (model == null || model.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: EmptyView(
                icon: Icons.shopping_basket_outlined,
                title: "Nothing to check out",
                message: "Fill the basket first, then come back here.",
                actionLabel: "Browse restaurants",
                onAction: () => context.go("/dashboard"),
              ),
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
                children: [
                  // Basket summary band --------------------------------
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      boxShadow: AppShadows.soft,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(model.restaurantName ?? "Your basket",
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 10),
                        ...model.items.map((item) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Text("${item.quantity}×",
                                      style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.brand)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(item.menuItem.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600)),
                                  ),
                                  Text(pesoCompact(item.lineTotal),
                                      style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700)),
                                ],
                              ),
                            )),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Deliver-to picker ----------------------------------
                  _SectionCard(
                    title: "Deliver to · Cabadbaran City only",
                    child: addresses.when(
                      loading: () => const InlineLoading(height: 80),
                      error: (e, _) => Text(
                          friendlyMessage(e), style: const TextStyle(
                              fontSize: 12.5, color: AppColors.errorInk)),
                      data: (list) {
                        if (list.isEmpty) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                  "No saved addresses yet — add one in your profile first.",
                                  style: TextStyle(
                                      fontSize: 13, color: AppColors.muted)),
                              const SizedBox(height: 10),
                              CabagoButton(
                                label: "Add an address",
                                small: true,
                                onPressed: () =>
                                    context.go("/dashboard/profile"),
                              ),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            for (final address in list)
                              _AddressChoice(
                                address: address,
                                selected: _addressId == address.id,
                                onTap: () =>
                                    setState(() => _addressId = address.id),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Promo + note ----------------------------------------
                  _SectionCard(
                    title: "Promo & notes",
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (model.promoCode != null) ...[
                          AppliedNote(
                            code: model.promoCode!,
                            onRemove: () => ref
                                .read(cartProvider.notifier)
                                .applyPromo(""),
                          ),
                          const SizedBox(height: 10),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _promoCtl,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  style: const TextStyle(fontSize: 13.5),
                                  decoration: const InputDecoration(
                                    hintText: "e.g. LUNCHLOVE",
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              CabagoButton(
                                label: "Apply",
                                small: true,
                                onPressed: _applyPromo,
                              ),
                            ],
                          ),
                          if (_promoError != null) ...[
                            const SizedBox(height: 8),
                            Text(_promoError!,
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.errorInk)),
                          ],
                        ],
                        const SizedBox(height: 14),
                        Text("Note for the kitchen (optional)",
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _noteCtl,
                          maxLines: 2,
                          maxLength: 240,
                          style: const TextStyle(fontSize: 13.5),
                          decoration: const InputDecoration(
                            hintText:
                                "extra spicy, ring the doorbell, hold the mayo…",
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Payment ---------------------------------------------
                  _SectionCard(
                    title: "Payment",
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.brandSoft,
                            borderRadius:
                                BorderRadius.circular(AppRadius.field),
                          ),
                          child: const Icon(Icons.payments_rounded,
                              size: 20, color: AppColors.brand),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Cash on delivery",
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800)),
                              Text(
                                  "Pay your rider when the food lands. GCash lands later.",
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted)),
                            ],
                          ),
                        ),
                        const Icon(Icons.check_circle_rounded,
                            color: AppColors.brand, size: 20),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Totals + place order --------------------------------
                  TotalsBlock(totals: model.totals, promoCode: model.promoCode),
                  const SizedBox(height: 10),
                  if (_error != null) ...[
                    FlashBanner(
                        message: _error!,
                        isError: true,
                        onDismiss: () => setState(() => _error = null)),
                    const SizedBox(height: 12),
                  ],
                  ObxlessPlaceOrder(
                    enabled: _addressId != null,
                    busy: _placing,
                    total: model.totals.total,
                    onTap: () => _placeOrder(model),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      "🔒 Your ₱ stays between you, the rider, and the good food.",
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5, color: AppColors.muted),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class ObxlessPlaceOrder extends StatelessWidget {
  const ObxlessPlaceOrder({
    super.key,
    required this.enabled,
    required this.busy,
    required this.total,
    required this.onTap,
  });

  final bool enabled;
  final bool busy;
  final num total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: CabagoButton(
        label: busy ? "Sending to the kitchen…" : "Place order  ·  ${peso(total)}",
        onPressed: enabled && !busy ? onTap : null,
        icon: Icons.receipt_long_rounded,
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .02,
                  color: AppColors.muted)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _AddressChoice extends StatelessWidget {
  const _AddressChoice({
    required this.address,
    required this.selected,
    required this.onTap,
  });

  final AddressModel address;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandSoft : AppColors.cream,
          borderRadius: BorderRadius.circular(AppRadius.field),
          border: Border.all(
              color: selected ? AppColors.brand : AppColors.line, width: 1.5),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 18,
              color: selected ? AppColors.brand : AppColors.muted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      "${address.label}${address.isDefault ? "  ·  default" : ""}",
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(address.oneLine,
                      style: const TextStyle(
                          fontSize: 12.5, color: AppColors.inkSoft)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
