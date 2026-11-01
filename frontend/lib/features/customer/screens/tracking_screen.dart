/// Order tracking (old order tracking modal): 6-step stepper, live timeline
/// (polls GET /orders/:id/timeline every 5 s), receipt + cancel action.
library;

import "dart:async";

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
import "../../../core/utils/order_status.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/pills.dart";
import "../../shared/widgets/tracker.dart";
import "../../shared/widgets/state_views.dart";

class TrackingScreen extends ConsumerStatefulWidget {
  const TrackingScreen({super.key, required this.orderId});

  final int orderId;

  @override
  ConsumerState<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends ConsumerState<TrackingScreen> {
  OrderModel? _order;
  List<TimelineEntry> _timeline = [];
  String? _error;
  bool _loading = true;
  bool _cancelling = false;
  Timer? _poll;

  /// Local marker — flips after a successful review (or a REVIEW_EXISTS
  /// answer from the server) so the call-out card disappears.
  bool _reviewed = false;

  @override
  void initState() {
    super.initState();
    _fetch(full: true);
    // Tracking screen polls the light endpoint every 5 s.
    _poll = Timer.periodic(
        const Duration(seconds: 5), (_) => _fetch(full: false));
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _fetch({required bool full}) async {
    try {
      if (full) {
        final data = await ApiClient.instance.get(ApiEndpoints.order(widget.orderId));
        _order = OrderModel.fromMap((data["order"] as Map).cast<String, dynamic>());
        _timeline = [
          for (final e in data["timeline"] as List? ?? const [])
            TimelineEntry.fromMap((e as Map).cast<String, dynamic>()),
        ];
      } else {
        final data =
            await ApiClient.instance.get(ApiEndpoints.orderTimeline(widget.orderId));
        _timeline = [
          for (final e in data["timeline"] as List? ?? const [])
            TimelineEntry.fromMap((e as Map).cast<String, dynamic>()),
        ];
        if ((data["status"] as String?) != _order?.status) {
          // Status marched on — pull the full order for totals/rider copy.
          await _fetch(full: true);
          return;
        }
      }
      if (mounted) {
        setState(() {
          _error = null;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is ApiException ? e.message : "$e";
          _loading = false;
        });
      }
    }
  }

  Future<void> _cancel() async {
    if (_order == null) return;
    final agreed = await showCabagoConfirm(context);
    if (agreed == null) return; // dismissed
    setState(() => _cancelling = true);
    try {
      await ApiClient.instance.post(ApiEndpoints.orderCancel(_order!.id),
          body: {
            // Optional note — lands in orders.cancel_reason for the owner.
            if (agreed.trim().isNotEmpty) "reason": agreed.trim(),
          });
      await _fetch(full: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e is ApiException ? e.message : "$e",
              style: const TextStyle(fontSize: 13)),
          backgroundColor: AppColors.errorInk,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
    if (mounted) setState(() => _cancelling = false);
  }

  /// P2: star + comment review sheet for delivered orders. Pops a
  /// (stars, comment) record; null means dismissed without deciding.
  Future<void> _openReviewSheet() async {
    final order = _order;
    if (order == null) return;
    final result = await showModalBottomSheet<(int, String)>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _ReviewSheet(order: order),
    );
    if (result == null) return;
    final (stars, comment) = result;
    try {
      await ApiClient.instance.post(ApiEndpoints.orderReview(order.id), body: {
        "rating": stars,
        if (comment.trim().isNotEmpty) "comment": comment.trim(),
      });
      if (!mounted) return;
      setState(() => _reviewed = true);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 3),
        content: Text("Thank you! $stars star${stars == 1 ? "" : "s"} sent to "
            "${order.restaurantName}. 🧡",
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        backgroundColor: AppColors.successInk,
        behavior: SnackBarBehavior.floating,
      ));
    } catch (e) {
      if (!mounted) return;
      final already = e is ApiException && e.code == "REVIEW_EXISTS";
      if (already) setState(() => _reviewed = true);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          already
              ? "You already reviewed this order — thank you!"
              : e is ApiException
                  ? e.message
                  : "$e",
          style: const TextStyle(fontSize: 13),
        ),
        backgroundColor: already ? AppColors.muted : AppColors.errorInk,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.ink),
          onPressed: () => context.go("/dashboard/orders"),
        ),
        title: Text(order != null ? "Order #${order.id}" : "Tracking…",
            style: GoogleFonts.plusJakartaSans(
                fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink)),
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: Text(_error!,
                              style: const TextStyle(
                                  fontSize: 14, color: AppColors.errorInk)),
                        ),
                      ),
                      CabagoButton(
                        label: "Back to my orders",
                        onPressed: () => context.go("/dashboard/orders"),
                      ),
                    ],
                  ),
                )
              : order == null
                  ? const SizedBox.shrink()
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: ListView(
                          padding:
                              const EdgeInsets.fromLTRB(24, 4, 24, 40),
                          children: [
                            OrderStepper(status: OrderStatus.from(order.status)),
                            const SizedBox(height: 16),
                            // ---- review call-out (P2) -------------------
                            if (order.isDelivered && !_reviewed) ...[
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.card),
                                  border: Border.all(color: AppColors.brandLine),
                                  boxShadow: AppShadows.soft,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.restaurant_rounded,
                                        size: 20, color: AppColors.brand),
                                    const SizedBox(width: 12),
                                    const Expanded(
                                      child: Text(
                                        "Enjoyed it? Tell the kitchen what "
                                        "worked (or what didn't).",
                                        style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    CabagoButton(
                                      label: "Rate this order",
                                      small: true,
                                      onPressed: _openReviewSheet,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            if (order.isCancellableFlow &&
                                !order.isDelivered) ...[
                              Align(
                                alignment: Alignment.centerLeft,
                                child: CabagoButton(
                                  label: _cancelling
                                      ? "Cancelling…"
                                      : "Cancel this order",
                                  style: CabagoButtonStyle.dangerGhost,
                                  small: true,
                                  onPressed: _cancelling ? null : _cancel,
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            // ---- receipt card --------------------------
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.card),
                                boxShadow: AppShadows.soft,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(order.restaurantName,
                                          style: const TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w800)),
                                      const Spacer(),
                                      StatusPill(
                                        label: OrderStatus.from(order.status)
                                            .label,
                                        color: OrderStatus.from(order.status)
                                            .pillColor,
                                        small: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  ...order.items.map(
                                    (item) => Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Row(
                                        children: [
                                          Text("${item.quantity}×",
                                              style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.brand)),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(item.name ?? "",
                                                style: const TextStyle(
                                                    fontSize: 13)),
                                          ),
                                          Text(
                                              pesoCompact(item.unitPrice *
                                                  item.quantity),
                                              style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700)),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Divider(color: AppColors.line),
                                  const SizedBox(height: 4),
                                  _kv("Placed", formatDateTime(order.placedAt)),
                                  if (order.promoCode != null)
                                    _kv("Promo", order.promoCode!,
                                        valueColor:
                                            AppColors.successInk),
                                  _kv("Subtotal", pesoCompact(order.subtotal)),
                                  _kv("Delivery fee",
                                      order.deliveryFee == 0
                                          ? "Free"
                                          : pesoCompact(order.deliveryFee)),
                                  _kv("Service fee",
                                      pesoCompact(order.serviceFee)),
                                  if (order.discount > 0)
                                    _kv("Savings", "−${pesoCompact(order.discount)}",
                                        valueColor: AppColors.successInk),
                                  Padding(
                                    padding:
                                        const EdgeInsets.only(top: 8, bottom: 4),
                                    child: Row(
                                      children: [
                                        const Text("Total",
                                            style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w800)),
                                        const Spacer(),
                                        Text(peso(order.total),
                                            style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.brand)),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    "Payment: cash on delivery${order.riderName != null ? " · Rider ${order.riderName}" : ""}",
                                    style: const TextStyle(
                                        fontSize: 12, color: AppColors.muted),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            // ---- timeline card ------------------------
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.card),
                                boxShadow: AppShadows.soft,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Text("Kitchen & rider updates",
                                          style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800)),
                                      const Spacer(),
                                      const Icon(Icons.more_time_rounded,
                                          size: 15, color: AppColors.muted),
                                      const SizedBox(width: 6),
                                      Text("live · 5s",
                                          style: GoogleFonts.plusJakartaSans(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.muted)),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  OrderTimeline(entries: _timeline),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
    );
  }

  Widget _kv(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(label,
              style: const TextStyle(fontSize: 13, color: AppColors.inkSoft)),
          const Spacer(),
          Text(value,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? AppColors.ink)),
        ],
      ),
    );
  }
}

/// Cancel dialog. Returns null when dismissed, "" for a plain cancel,
/// or the optional reason text — it becomes `orders.cancel_reason` and
/// the owner sees it on the incoming-orders board.
Future<String?> showCabagoConfirm(BuildContext context) async {
  final reasonController = TextEditingController();
  final result = await showDialog<(bool, String)>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18)),
      title: const Text("Cancel this order?",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
              "The kitchen hasn't started cooking yet — you can cancel with no hard feelings.",
              style: TextStyle(fontSize: 13.5, height: 1.5)),
          const SizedBox(height: 10),
          TextField(
            controller: reasonController,
            maxLength: 120,
            decoration: const InputDecoration(
              hintText: "Optional note for the kitchen…",
              counterText: "",
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, (false, "")),
          child: const Text("Keep it",
              style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        TextButton(
          onPressed: () =>
              Navigator.pop(ctx, (true, reasonController.text.trim())),
          child: const Text("Cancel order",
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: AppColors.errorInk)),
        ),
      ],
    ),
  );
  return result?.$2;
}

/// Stars + comment sheet (P2). Pops `(5, "…")` on submit, null on dismiss.
class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.order});

  final OrderModel order;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  int _stars = 0;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 18,
        bottom: MediaQuery.of(context).viewInsets.bottom + 18,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("How was ${widget.order.restaurantName}?",
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    i <= _stars
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 34,
                    color: i <= _stars ? AppColors.brand : AppColors.line,
                  ),
                  onPressed: () => setState(() => _stars = i),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _comment,
            maxLines: 3,
            maxLength: 500,
            decoration: const InputDecoration(
              hintText: "Anything worth remembering? (optional)",
              counterText: "",
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Maybe later"),
              ),
              const SizedBox(width: 8),
              CabagoButton(
                label: "Send review",
                small: true,
                onPressed:
                    _stars > 0 ? () => Navigator.pop(context, (_stars, _comment.text)) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
