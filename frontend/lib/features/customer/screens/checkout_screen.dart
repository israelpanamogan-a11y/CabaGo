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
import "../../../core/utils/idempotency.dart";
import "../../../features/cart/cart_providers.dart";
import "../../../features/orders/orders_providers.dart"
    show ordersProvider, recentOrderProvider;
import "../../../features/profile/address_providers.dart";
import "../../shared/error_messages.dart";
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

  static String _newIdempotencyKey() => newIdempotencyKey("checkout");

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
        _error = friendlyMessage(e);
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
        // Same breadcrumb as the portal header, so leaving the shell for
        // checkout still feels like the same app.
        title: Row(
          children: [
            Text("CabaGo",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5, color: AppColors.muted)),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded,
                size: 16, color: AppColors.muted),
            const SizedBox(width: 8),
            Text("Checkout",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink)),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.line),
        ),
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

          // ---- page header (mock) --------------------------------------
          const header = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("ALMOST THERE",
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: AppColors.brand)),
              SizedBox(height: 8),
              Text("Checkout",
                  style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.025,
                      height: 1.15)),
              SizedBox(height: 6),
              Text("Review your order and where it is headed.",
                  style: TextStyle(fontSize: 13.5, color: AppColors.muted)),
            ],
          );

          // ---- deliver-to ----------------------------------------------
          final deliverCard = _SectionCard(
            title: "Deliver to · Cabadbaran City only",
            trailing: GestureDetector(
              onTap: () => context.go("/dashboard/profile"),
              child: const Text("Add an address",
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brand)),
            ),
            child: addresses.when(
              loading: () => const InlineLoading(height: 80),
              error: (e, _) => Text(
                friendlyMessage(e),
                style: const TextStyle(
                    fontSize: 12.5, color: AppColors.errorInk),
              ),
              data: (saved) {
                if (saved.isEmpty) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "No saved addresses yet — add one so the rider knows where to go.",
                        style:
                            TextStyle(fontSize: 13, color: AppColors.muted),
                      ),
                      const SizedBox(height: 12),
                      CabagoButton(
                        label: "Add an address",
                        small: true,
                        onPressed: () => context.go("/dashboard/profile"),
                      ),
                    ],
                  );
                }
                return Column(
                  children: [
                    for (var i = 0; i < saved.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      _AddressChoice(
                        address: saved[i],
                        selected: _addressId == saved[i].id,
                        onTap: () =>
                            setState(() => _addressId = saved[i].id),
                      ),
                    ],
                  ],
                );
              },
            ),
          );

          // ---- payment --------------------------------------------------
          final paymentCard = _SectionCard(
            title: "Payment",
            child: LayoutBuilder(builder: (context, box) {
              const cod = _PayChoice(
                title: "Cash on delivery",
                subtitle: "Pay your rider when the food lands.",
                selected: true,
              );
              const gcash = _PayChoice(
                title: "GCash",
                subtitle: "GCash lands later.",
                selected: false,
                disabled: true,
                badge: "Soon",
              );
              if (box.maxWidth < 440) {
                return const Column(
                  children: [cod, SizedBox(height: 10), gcash],
                );
              }
              return const IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cod),
                    SizedBox(width: 14),
                    Expanded(child: gcash),
                  ],
                ),
              );
            }),
          );

          // ---- promo & notes --------------------------------------------
          final promoCard = _SectionCard(
            title: "Promo & notes",
            child: LayoutBuilder(builder: (context, box) {
              final promo = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _FieldLabel("Promo code"),
                  const SizedBox(height: 8),
                  if (model.promoCode != null) ...[
                    Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius:
                            BorderRadius.circular(AppRadius.field),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(model.promoCode!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: .4)),
                          ),
                          GestureDetector(
                            onTap: () => ref
                                .read(cartProvider.notifier)
                                .applyPromo(""),
                            child: const Text("Remove",
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.muted)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text("Code applied",
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.successInk)),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _promoCtl,
                            textCapitalization: TextCapitalization.characters,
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
                              fontSize: 12, color: AppColors.errorInk)),
                    ],
                  ],
                ],
              );

              final note = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _FieldLabel("Note for the kitchen (optional)"),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteCtl,
                    maxLines: 2,
                    maxLength: 240,
                    style: const TextStyle(fontSize: 13.5),
                    decoration: const InputDecoration(
                      hintText: "No peanuts, please.",
                      counterText: "",
                    ),
                  ),
                ],
              );

              if (box.maxWidth < 520) {
                return Column(
                  children: [promo, const SizedBox(height: 18), note],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: promo),
                  const SizedBox(width: 20),
                  Expanded(child: note),
                ],
              );
            }),
          );

          // ---- basket summary column (mock, right) ----------------------
          final summary = _BasketSummary(
            model: model,
            placing: _placing,
            enabled: _addressId != null,
            error: _error,
            onDismissError: () => setState(() => _error = null),
            onPlace: () => _placeOrder(model),
          );

          return LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 980;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                  wide ? 34 : 18, 26, wide ? 34 : 18, 60),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1240),
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  header,
                                  const SizedBox(height: 22),
                                  deliverCard,
                                  const SizedBox(height: 18),
                                  paymentCard,
                                  const SizedBox(height: 18),
                                  promoCard,
                                ],
                              ),
                            ),
                            const SizedBox(width: 24),
                            SizedBox(width: 360, child: summary),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            header,
                            const SizedBox(height: 20),
                            deliverCard,
                            const SizedBox(height: 16),
                            paymentCard,
                            const SizedBox(height: 16),
                            promoCard,
                            const SizedBox(height: 20),
                            summary,
                          ],
                        ),
                ),
              ),
            );
          });
        },
      ),
    );
  }
}

/// The right-hand "Your basket" card: line items, totals and Place order.
class _BasketSummary extends StatelessWidget {
  const _BasketSummary({
    required this.model,
    required this.placing,
    required this.enabled,
    required this.onPlace,
    this.error,
    this.onDismissError,
  });

  final CartModel model;
  final bool placing;
  final bool enabled;
  final VoidCallback onPlace;
  final String? error;
  final VoidCallback? onDismissError;

  Widget _line(String label, String value,
      {Color? valueColor, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: bold ? 15 : 13,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                  color: bold ? AppColors.ink : AppColors.inkSoft)),
          const Spacer(),
          Text(value,
              style: TextStyle(
                  fontSize: bold ? 16 : 13,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
                  color: valueColor ?? AppColors.ink)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totals = model.totals;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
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
                child: Text("${model.itemCount}",
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brand)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < model.items.length; i++) ...[
            if (i > 0) const Divider(height: 18, color: AppColors.line),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                      const SizedBox(height: 2),
                      Text("×${model.items[i].quantity}",
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(peso(model.items[i].lineTotal),
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700)),
              ],
            ),
          ],
          const SizedBox(height: 6),
          const Divider(height: 22, color: AppColors.line),
          _line("Subtotal", peso(totals.subtotal)),
          _line("Delivery fee", peso(totals.deliveryFee)),
          _line("Service fee", peso(totals.serviceFee)),
          if (totals.discount > 0)
            _line("Savings", "- ${peso(totals.discount)}",
                valueColor: AppColors.successInk),
          const Divider(height: 22, color: AppColors.line),
          _line("Total", peso(totals.total), bold: true),
          const SizedBox(height: 16),
          if (error != null) ...[
            FlashBanner(
                message: error!,
                isError: true,
                onDismiss: onDismissError),
            const SizedBox(height: 12),
          ],
          SizedBox(
            width: double.infinity,
            height: 50,
            child: CabagoButton(
              label: placing ? "Sending to the kitchen…" : "Place order",
              onPressed: enabled && !placing ? onPlace : null,
              icon: Icons.receipt_long_rounded,
            ),
          ),
          const SizedBox(height: 12),
          const Center(
            child: Text(
              "🔒 Your ₱ stays between you, the rider, and the good food.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800)),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// A small bold field label above an input.
class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700));
  }
}

/// One address option: avatar, label (+ DEFAULT pill), address, radio.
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
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.brand : AppColors.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.brandSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.location_on_outlined,
                    size: 18, color: AppColors.brand),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(address.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800)),
                        ),
                        if (address.isDefault) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.brandSoft,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: const Text("DEFAULT",
                                style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: .6,
                                    color: AppColors.brand)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(address.oneLine,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.muted,
                            height: 1.4)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Radio: a filled orange dot when chosen.
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? AppColors.brand : Colors.white,
                  border: Border.all(
                    color: selected ? AppColors.brand : AppColors.line,
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: selected
                    ? Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                            color: Colors.white, shape: BoxShape.circle),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One payment option card (mock: COD selected, GCash "Soon").
class _PayChoice extends StatelessWidget {
  const _PayChoice({
    required this.title,
    required this.subtitle,
    required this.selected,
    this.disabled = false,
    this.badge,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final bool disabled;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selected ? AppColors.brand : AppColors.line,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: disabled ? AppColors.muted : AppColors.ink)),
              ),
              if (badge != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.creamDeep,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(badge!,
                      style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .5,
                          color: AppColors.muted)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(subtitle,
              style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: disabled
                      ? AppColors.muted.withValues(alpha: .8)
                      : AppColors.muted)),
        ],
      ),
    );
  }
}
