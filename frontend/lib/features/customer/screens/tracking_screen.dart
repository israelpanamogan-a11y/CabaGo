/// Order tracking (mock `customer/04-tracking.png`): status headline,
/// the six-step vertical rail, the live kitchen/rider updates, an inline
/// rating card once delivered, and the "Order summary" column on the right.
///
/// Polls GET /orders/:id/timeline every 5 s.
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
  /// answer from the server) so the rating card disappears.
  bool _reviewed = false;

  /// The inline "Rate this order" card's state.
  int _stars = 0;
  final _reviewCtl = TextEditingController();
  bool _reviewSending = false;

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
    _reviewCtl.dispose();
    super.dispose();
  }

  Future<void> _fetch({required bool full}) async {
    try {
      if (full) {
        final data =
            await ApiClient.instance.get(ApiEndpoints.order(widget.orderId));
        _order =
            OrderModel.fromMap((data["order"] as Map).cast<String, dynamic>());
        _timeline = [
          for (final e in data["timeline"] as List? ?? const [])
            TimelineEntry.fromMap((e as Map).cast<String, dynamic>()),
        ];
      } else {
        final data = await ApiClient.instance
            .get(ApiEndpoints.orderTimeline(widget.orderId));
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

  /// Sends the stars + comment from the inline card.
  Future<void> _submitReview() async {
    final order = _order;
    if (order == null || _stars == 0) return;
    setState(() => _reviewSending = true);
    try {
      await ApiClient.instance.post(ApiEndpoints.orderReview(order.id), body: {
        "rating": _stars,
        if (_reviewCtl.text.trim().isNotEmpty) "comment": _reviewCtl.text.trim(),
      });
      if (!mounted) return;
      setState(() {
        _reviewed = true;
        _reviewSending = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 3),
        content: Text(
            "Thank you! $_stars star${_stars == 1 ? "" : "s"} sent to "
            "${order.restaurantName}. 🧡",
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        backgroundColor: AppColors.successInk,
        behavior: SnackBarBehavior.floating,
      ));
    } catch (e) {
      if (!mounted) return;
      final already = e is ApiException && e.code == "REVIEW_EXISTS";
      setState(() {
        _reviewSending = false;
        if (already) _reviewed = true;
      });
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
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 64,
        leading: IconButton(
          tooltip: "Back to my orders",
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.ink),
          onPressed: () => context.go("/dashboard/orders"),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            Text("CabaGo",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5, color: AppColors.muted)),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded,
                size: 16, color: AppColors.muted),
            const SizedBox(width: 8),
            Text(order != null ? "Order #${order.id}" : "Tracking",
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
                  : LayoutBuilder(builder: (context, box) {
                      final wide = box.maxWidth >= 980;
                      final status = OrderStatus.from(order.status);

                      // ---- page header (mock) ------------------------
                      final headline = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("ORDER #${order.id}",
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.1,
                                  color: AppColors.brand)),
                          const SizedBox(height: 8),
                          Text(
                            _headline(status),
                            style: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.025,
                                height: 1.15),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            "From ${order.restaurantName} · "
                            "${_placedLabel(order.placedAt)}",
                            style: const TextStyle(
                                fontSize: 13.5, color: AppColors.muted),
                          ),
                        ],
                      );

                      final left = Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LayoutBuilder(builder: (context, headBox) {
                            final inline = headBox.maxWidth > 620;
                            final pill = StatusPill(
                                label: status.label, color: status.pillColor);
                            if (!inline) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  headline,
                                  const SizedBox(height: 12),
                                  pill,
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: headline),
                                const SizedBox(width: 16),
                                Padding(
                                  padding: const EdgeInsets.only(top: 22),
                                  child: pill,
                                ),
                              ],
                            );
                          }),
                          const SizedBox(height: 22),
                          _TrackingCard(
                            order: order,
                            timeline: _timeline,
                            status: status,
                          ),
                          const SizedBox(height: 18),
                          _Card(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Expanded(
                                      child: Text("Kitchen & rider updates",
                                          style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800)),
                                    ),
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
                          if (order.isDelivered && !_reviewed) ...[
                            const SizedBox(height: 18),
                            _Card(child: _rateCard(order)),
                          ],
                          const SizedBox(height: 10),
                        ],
                      );

                      final summary = _Card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Order summary",
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 16),
                            for (var i = 0; i < order.items.length; i++) ...[
                              if (i > 0)
                                const Divider(height: 18, color: AppColors.line),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(order.items[i].name ?? "",
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                height: 1.3)),
                                        const SizedBox(height: 2),
                                        Text("×${order.items[i].quantity}",
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.muted)),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                      peso(order.items[i].unitPrice *
                                          order.items[i].quantity),
                                      style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ],
                            const SizedBox(height: 6),
                            const Divider(height: 22, color: AppColors.line),
                            _kv("Subtotal", peso(order.subtotal)),
                            _kv(
                                "Delivery fee",
                                order.deliveryFee == 0
                                    ? "Free"
                                    : peso(order.deliveryFee),
                                valueColor: order.deliveryFee == 0
                                    ? AppColors.successInk
                                    : null),
                            _kv("Service fee", peso(order.serviceFee)),
                            if (order.discount > 0)
                              _kv("Savings", "− ${peso(order.discount)}",
                                  valueColor: AppColors.successInk),
                            const Divider(height: 22, color: AppColors.line),
                            Row(
                              children: [
                                const Text("Total",
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800)),
                                const Spacer(),
                                Text(peso(order.total),
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800)),
                              ],
                            ),
                            const Divider(height: 24, color: AppColors.line),
                            const Text("Deliver to",
                                style: TextStyle(
                                    fontSize: 13, color: AppColors.muted)),
                            const SizedBox(height: 6),
                            Text(
                              order.address?.oneLine ??
                                  "No address on this order.",
                              style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.45,
                                  fontWeight: FontWeight.w600),
                            ),
                            if (order.riderName != null) ...[
                              const SizedBox(height: 12),
                              const Text("Rider",
                                  style: TextStyle(
                                      fontSize: 13, color: AppColors.muted)),
                              const SizedBox(height: 4),
                              Text(order.riderName!,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700)),
                            ],
                            const Divider(height: 26, color: AppColors.line),
                            if (order.isCancellableFlow &&
                                !order.isDelivered) ...[
                              SizedBox(
                                width: double.infinity,
                                child: CabagoButton(
                                  label: _cancelling
                                      ? "Cancelling…"
                                      : "Cancel this order",
                                  style: CabagoButtonStyle.dangerGhost,
                                  onPressed: _cancelling ? null : _cancel,
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            SizedBox(
                              width: double.infinity,
                              child: CabagoButton(
                                label: "Back to my orders",
                                style: CabagoButtonStyle.ghost,
                                onPressed: () =>
                                    context.go("/dashboard/orders"),
                              ),
                            ),
                          ],
                        ),
                      );

                      return SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                            wide ? 34 : 16, 26, wide ? 34 : 16, 60),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1240),
                            child: wide
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: left),
                                      const SizedBox(width: 24),
                                      SizedBox(width: 360, child: summary),
                                    ],
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      left,
                                      const SizedBox(height: 8),
                                      summary,
                                    ],
                                  ),
                          ),
                        ),
                      );
                    }),
    );
  }

  /// The H1: where the order is, in one line.
  String _headline(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return "Sending your order to the kitchen";
      case OrderStatus.accepted:
        return "The kitchen has your order";
      case OrderStatus.preparing:
      case OrderStatus.outForDelivery:
        return "Your food is on its way";
      case OrderStatus.readyForPickup:
        return "Your food is waiting for a rider";
      case OrderStatus.delivered:
        return "Delivered — enjoy your food";
      case OrderStatus.cancelled:
        return "This order was cancelled";
    }
  }

  /// "placed today at 12:31 PM" / "placed Nov 14 · 7:08 PM".
  String _placedLabel(String? iso) {
    if (iso == null) return "placed just now";
    final placed = DateTime.tryParse(iso)?.toLocal();
    if (placed == null) return "placed just now";
    final now = DateTime.now();
    final sameDay = placed.year == now.year &&
        placed.month == now.month &&
        placed.day == now.day;
    return sameDay
        ? "placed today at ${formatClock(iso)}"
        : "placed ${formatDate(iso)} · ${formatClock(iso)}";
  }

  /// The mock's "Rate this order" card.
  Widget _rateCard(OrderModel order) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Rate this order",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 1; i <= 5; i++)
              GestureDetector(
                onTap: () => setState(() => _stars = i),
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(
                    i <= _stars
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 30,
                    color: i <= _stars ? AppColors.brand : AppColors.line,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _reviewCtl,
          maxLines: 4,
          maxLength: 500,
          style: const TextStyle(fontSize: 13.5),
          decoration: const InputDecoration(
            hintText: "Enjoyed it? Tell the kitchen what stood out…",
            counterText: "",
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            CabagoButton(
              label: _reviewSending ? "Sending…" : "Send review",
              small: true,
              onPressed: _stars > 0 && !_reviewSending ? _submitReview : null,
            ),
            const SizedBox(width: 10),
            TextButton(
              onPressed: () => setState(() => _reviewed = true),
              child: const Text("Maybe later",
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkSoft)),
            ),
          ],
        ),
      ],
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

/// A white card with the mock's hairline border.
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: child,
    );
  }
}

/// The six-step vertical rail in the mock's "Tracking" card.
class _TrackingCard extends StatelessWidget {
  const _TrackingCard({
    required this.order,
    required this.timeline,
    required this.status,
  });

  final OrderModel order;
  final List<TimelineEntry> timeline;
  final OrderStatus status;

  static const _steps = [
    "pending",
    "accepted",
    "preparing",
    "ready_for_pickup",
    "out_for_delivery",
    "delivered",
  ];
  static const _labels = [
    "Placed",
    "Accepted",
    "Cooking",
    "Ready for pickup",
    "On the way",
    "Delivered",
  ];

  /// The clock time a step happened, from the order's status history.
  String? _when(String stepStatus) {
    for (final entry in timeline) {
      if (entry.status == stepStatus) return formatClock(entry.createdAt);
    }
    if (stepStatus == "pending" && order.placedAt != null) {
      return formatClock(order.placedAt);
    }
    if (stepStatus == "delivered" && order.deliveredAt != null) {
      return formatClock(order.deliveredAt);
    }
    return null;
  }

  String _detail(int i) {
    switch (i) {
      case 0:
        return "We sent it to the kitchen";
      case 1:
        return "${order.restaurantName} accepted your order";
      case 2:
        return "The kitchen is cooking your food";
      case 3:
        return "Waiting for a rider";
      case 4:
        return order.riderName != null
            ? "${order.riderName} will bring it to you"
            : "A rider will bring it to you";
      default:
        return order.paymentMethod == "cod"
            ? "Pay your rider ${peso(order.total)} cash"
            : "Delivered — enjoy!";
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _steps.indexOf(status.apiValue);
    final cancelled = status == OrderStatus.cancelled;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Tracking",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          if (cancelled) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: BorderRadius.circular(AppRadius.field),
              ),
              child: const Row(
                children: [
                  Icon(Icons.cancel_rounded,
                      size: 16, color: AppColors.errorInk),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text("This order was cancelled.",
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.errorInk)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          for (var i = 0; i < _steps.length; i++)
            _railRow(
              index: i,
              done: !cancelled && i <= current,
              active: !cancelled && i == current,
              last: i == _steps.length - 1,
            ),
        ],
      ),
    );
  }

  Widget _railRow({
    required int index,
    required bool done,
    required bool active,
    required bool last,
  }) {
    final title = _labels[index];
    final when = _when(_steps[index]);
    final detail = _detail(index);
    final meta = when == null ? detail : "$when · $detail";

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                if (index > 0)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: done ? AppColors.brand : AppColors.line,
                    ),
                  ),
                Container(
                  width: 18,
                  height: 18,
                  margin: const EdgeInsets.symmetric(vertical: 2),
                  decoration: BoxDecoration(
                    color: done ? AppColors.brand : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: done ? AppColors.brand : AppColors.line,
                      width: 1.5,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: active
                      ? Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                              color: Colors.white, shape: BoxShape.circle),
                        )
                      : null,
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: index < _steps.indexOf(status.apiValue)
                          ? AppColors.brand
                          : AppColors.line,
                    ),
                  )
                else
                  // Keep the row from collapsing at the bottom.
                  const SizedBox(height: 0),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 2 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: done ? FontWeight.w800 : FontWeight.w700,
                          color: done ? AppColors.ink : AppColors.muted)),
                  const SizedBox(height: 3),
                  Text(meta,
                      style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: AppColors.muted)),
                ],
              ),
            ),
          ),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
