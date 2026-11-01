/// My orders (old "My orders" modal): status-pill cards, filters,
/// empty/loading/error states → tapping a card opens the tracker.
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../../core/models/models.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/utils/formatters.dart";
import "../../../core/utils/order_status.dart";
import "../../../features/auth/auth_controller.dart";
import "../../../features/cart/cart_providers.dart";
import "../../../features/orders/orders_providers.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/layout.dart";
import "../../shared/widgets/pills.dart";
import "../../shared/widgets/state_views.dart";

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);

    return DashShell(
      current: "orders",
      userName: user?.fullName,
      userRole: user == null ? null : "Very good taste.",
      onLogout: () async => ref.read(authControllerProvider.notifier).logout(),
      basket: null,
      children: {
        "discover": DashEntry(Icons.explore_rounded, "Discover",
            (context) => const SizedBox.shrink()),
        "orders": DashEntry(Icons.inventory_2_outlined, "My orders",
            (context) => const _OrdersBody()),
        "profile": DashEntry(Icons.favorite_border_rounded,
            "Favorites & profile", (context) => const SizedBox.shrink()),
      },
      onNavigate: (key) {
        switch (key) {
          case "discover":
            context.go("/dashboard");
          case "profile":
            context.go("/dashboard/profile");
        }
      },
    );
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
        onPressed: () => context.go("/checkout"),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(ordersFilterProvider);
    final orders = ref.watch(ordersProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // dash-topbar (clipped to orders context)
        const Row(
          children: [
            Text("MY ORDERS",
                style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .1,
                    color: AppColors.muted)),
          ],
        ),
        const SizedBox(height: 6),
        Text("Where all the good receipts live",
            style: const TextStyle(
                fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.02)),
        const SizedBox(height: 16),
        // status filter chips
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (key, label) in const [
              (null, "All"),
              ("pending", "Pending"),
              ("preparing", "In the kitchen"),
              ("out_for_delivery", "On the way"),
              ("delivered", "Delivered"),
              ("cancelled", "Cancelled"),
            ])
              CravingChip(
                label: label,
                icon: "",
                selected: filter == key,
                onTap: () => ref.read(ordersFilterProvider.notifier).state = key,
              ),
          ],
        ),
        const SizedBox(height: 20),
        orders.when(
          loading: () => const Shimmer(child: ListRowsSkeleton(rows: 4)),
          error: (e, _) => ErrorView(
            error: e,
            onRetry: () => ref.read(ordersProvider.notifier).refresh(),
          ),
          data: (page) {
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
            return Column(
              children: [
                for (final order in page.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _OrderCard(
                      order: order,
                      onReorder: () => _reorder(order),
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
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
                color: live ? AppColors.brandLine : AppColors.line),
            boxShadow: AppShadows.soft,
          ),
          child: Column(
            children: [
              Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: status.pillColor.withValues(alpha: .14),
                  shape: BoxShape.circle,
                ),
                child: Icon(status.icon, size: 22, color: status.pillColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(order.restaurantName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800)),
                        ),
                        Text("#${order.id}",
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.muted)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "${formatRelative(order.placedAt)} · "
                      "${order.itemSummary}",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusPill(label: status.label, color: status.pillColor, small: true),
                  const SizedBox(height: 6),
                  Text(pesoCompact(order.total),
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w800)),
                ],
              ),
            ],
          ),
              if (canReorder) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Spacer(),
                    CabagoButton(
                      label: "Order again",
                      style: CabagoButtonStyle.ghost,
                      small: true,
                      onPressed: onReorder,
                    ),
                  ],
                ),
              ],
            ],
          ),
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
        ? "$first + ${items.length - 1} more"
        : first;
  }
}
