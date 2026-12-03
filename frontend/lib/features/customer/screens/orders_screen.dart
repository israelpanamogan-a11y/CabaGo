/// My orders (old "My orders" modal): status-pill cards, filters,
/// empty/loading/error states → tapping a card opens the tracker.
library;

import "package:flutter/material.dart" hide Page;
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../../core/models/models.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/utils/formatters.dart";
import "../../../core/utils/order_status.dart";
import "../../../features/cart/cart_providers.dart";
import "../../../features/orders/orders_providers.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/motion.dart";
import "../../shared/widgets/pills.dart";
import "../../shared/widgets/state_views.dart";

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Shell chrome lives in DashboardShell; this is just the Orders body.
    return const _OrdersBody();
  }
}

class _OrdersBody extends ConsumerStatefulWidget {
  const _OrdersBody();

  @override
  ConsumerState<_OrdersBody> createState() => _OrdersBodyState();
}

class _OrdersBodyState extends ConsumerState<_OrdersBody> {
  @override
  void initState() {
    super.initState();
    // Reopening the tab = recheck the server, without a loading flash.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(ordersProvider.notifier).silentRefresh();
    });
  }

  /// P2: one-tap "Order again" — server rebuilds the basket, skipping
  /// unavailable dishes and reporting them so nothing changes silently.
  Future<void> _reorder(OrderModel order) async {
    final result = await ref.read(cartProvider.notifier).reorder(order.id);
    if (!mounted) return;
    if (!result.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result.error!, style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.errorInk,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    final skippedNote = result.skipped.isEmpty
        ? ""
        : " · skipped (unavailable): "
            "${result.skipped.map((s) => s.name).join(", ")}";
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 4),
      content: Text(
        "🛒 ${result.added.length} item${result.added.length == 1 ? "" : "s"} "
        "back in your basket$skippedNote",
        style: const TextStyle(fontSize: 13),
      ),
      backgroundColor:
          result.skipped.isEmpty ? AppColors.successInk : AppColors.brand,
      behavior: SnackBarBehavior.floating,
      action: SnackBarAction(
        label: "Checkout",
        textColor: Colors.white,
        onPressed: () => context.go("/dashboard/checkout"),
      ),
    ));
  }

  /// The newest order that can be reordered - the mock's "I had that
  /// yesterday, get it again" band.
  OrderModel? _lastDelivered(List<OrderModel> items) {
    for (final order in items) {
      if (order.status == "delivered") return order;
    }
    for (final order in items) {
      if (order.status == "cancelled") return order;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(ordersFilterProvider);
    final orders = ref.watch(ordersProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ---- page header (mock) --------------------------------------
        LayoutBuilder(builder: (context, box) {
          final inline = box.maxWidth > 560;
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const RevealFade(
                child: Text("MY ORDERS",
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: AppColors.brand)),
              ),
              const SizedBox(height: 8),
              const RevealFade(
                delay: Duration(milliseconds: 70),
                child: Text("Where all the good receipts live",
                    style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.025,
                        height: 1.15)),
              ),
              const SizedBox(height: 6),
              const RevealFade(
                delay: Duration(milliseconds: 140),
                child: Text(
                  "Every order you place shows up here — receipt and all.",
                  style: TextStyle(fontSize: 13.5, color: AppColors.muted),
                ),
              ),
            ],
          );
          final action = RevealFade(
            delay: const Duration(milliseconds: 300),
            child: CabagoButton(
              label: "Find something tasty",
              onPressed: () => context.go("/dashboard"),
            ),
          );
          if (!inline) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                copy,
                const SizedBox(height: 12),
                action,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: copy),
              const SizedBox(width: 16),
              action,
            ],
          );
        }),
        const SizedBox(height: 20),
        // ---- status filter pills -------------------------------------
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (key, label) in const [
              (null, "All"),
              ("preparing", "In the kitchen"),
              ("out_for_delivery", "On the way"),
              ("delivered", "Delivered"),
              ("cancelled", "Cancelled"),
            ])
              CravingChip(
                label: label,
                icon: "",
                selected: filter == key,
                onTap: () =>
                    ref.read(ordersFilterProvider.notifier).state = key,
              ),
          ],
        ),
        const SizedBox(height: 20),
        AnimatedResults<Page<OrderModel>>(
          value: orders,
          filtersKey: filter ?? "all",
          firstLoad: (context) =>
              const Shimmer(child: ListRowsSkeleton(rows: 4)),
          errorBuilder: (context, error) => ErrorView(
            error: error,
            onRetry: () => ref.read(ordersProvider.notifier).refresh(),
          ),
          builder: (context, page) {
            if (page.items.isEmpty) {
              return EmptyView(
                icon: Icons.receipt_long_rounded,
                title: "No orders here yet",
                message:
                    "When you place an order it shows up in this list — receipt and all.",
                actionLabel: "Find something tasty",
                onAction: () => context.go("/dashboard"),
              );
            }
            final reorderable = _lastDelivered(page.items);
            return Column(
              children: [
                if (reorderable != null && filter == null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: _ReorderBand(
                      order: reorderable,
                      onReorder: () => _reorder(reorderable),
                    ),
                  ),
                for (var i = 0; i < page.items.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: StaggeredItem(
                      index: i,
                      replayKey: "orders:${filter ?? "all"}-$i",
                      child: _OrderCard(
                        order: page.items[i],
                        onReorder: () => _reorder(page.items[i]),
                      ),
                    ),
                  ),
                if (page.page < page.pages)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: CabagoButton(
                      label: "Load more",
                      style: CabagoButtonStyle.ghost,
                      onPressed: () =>
                          ref.read(ordersProvider.notifier).loadMore(),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// "I had that yesterday, get it again" — one tap back to the basket.
class _ReorderBand extends StatelessWidget {
  const _ReorderBand({required this.order, required this.onReorder});

  final OrderModel order;
  final VoidCallback onReorder;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.brandSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.brandLine),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
                color: Colors.white, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: const Icon(Icons.replay_rounded,
                size: 18, color: AppColors.brand),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("I had that yesterday, get it again",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(
                  "Order #${order.id} from ${order.restaurantName} · "
                  "${order.itemSummary}",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: onReorder,
            child: const Text("Order again →",
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brand)),
          ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onReorder});

  final OrderModel order;
  final VoidCallback onReorder;

  /// Reordering a delivered (or a rejected/closed) order is exactly the
  /// use case — "I had that yesterday, get it again". Server still
  /// refuses if the kitchen is gone/closed and the UI surfaces why.
  bool get canReorder =>
      order.status == "delivered" || order.status == "cancelled";

  @override
  Widget build(BuildContext context) {
    final status = OrderStatus.from(order.status);
    final live = order.isCancellableFlow;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        onTap: () => context.go("/dashboard/orders/${order.id}"),
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border:
                Border.all(color: live ? AppColors.brandLine : AppColors.line),
          ),
          child: LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth > 520;
            final thumb = Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.creamDeep,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Icon(status.icon, size: 22, color: status.pillColor),
            );
            final copy = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("#${order.id} · ${order.restaurantName}",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  "${order.itemSummary} · ${formatRelative(order.placedAt)}",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
              ],
            );
            final trailing = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                StatusPill(
                    label: status.label, color: status.pillColor, small: true),
                const SizedBox(width: 14),
                Text(peso(order.total),
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(width: 14),
                CabagoButton(
                  label: canReorder ? "Order again" : "Track",
                  style: CabagoButtonStyle.ghost,
                  small: true,
                  onPressed: canReorder ? onReorder : null,
                ),
              ],
            );
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      thumb,
                      const SizedBox(width: 14),
                      Expanded(child: copy),
                    ],
                  ),
                  const SizedBox(height: 12),
                  trailing,
                ],
              );
            }
            return Row(
              children: [
                thumb,
                const SizedBox(width: 14),
                Expanded(child: copy),
                const SizedBox(width: 12),
                trailing,
              ],
            );
          }),
        ),
      ),
    );
  }
}

extension on OrderModel {
  String get itemSummary {
    if (items.isEmpty) return "view receipt";
    final first = items.first.name ?? "your order";
    return items.length > 1
        ? "${items.first.quantity}× $first + ${items.length - 1} more"
        : "${items.first.quantity}× $first";
  }
}
