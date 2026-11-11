/// My orders (customer): top bar, section head, status filters, order cards,
/// empty state, and the closing rows (next-meal note + help banner).
///
/// Layout follows the design mock: "MY ORDERS" eyebrow, headline, subtitle,
/// a row of status chips, then the list (or a framed empty state), then the
/// reassurance note and the help banner.
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/models/models.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/utils/formatters.dart";
import "../../../core/utils/order_status.dart";
import "../../cart/cart_providers.dart";
import "../../orders/orders_providers.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/dash_topbar.dart";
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
  final _searchCtl = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Reopening the tab = recheck the server, without a loading flash.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(ordersProvider.notifier).silentRefresh();
    });
  }

  @override
  void dispose() {
    _searchCtl.dispose();
    super.dispose();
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
    final search = ref.watch(ordersSearchProvider);
    final orders = ref.watch(ordersProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ---- .dash-topbar (deliver-to | search | bell) --------------
        DashTopBar(
          searchController: _searchCtl,
          searchHint: "Search your orders",
          showClearButton: search.isNotEmpty,
          onSearch: (v) =>
              ref.read(ordersSearchProvider.notifier).state = v,
          onClearSearch: () {
            _searchCtl.clear();
            ref.read(ordersSearchProvider.notifier).state = "";
          },
        ),
        const SizedBox(height: 22),

        // ---- section head --------------------------------------------
        const Text("MY ORDERS",
            style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: .1,
                color: AppColors.muted)),
        const SizedBox(height: 6),
        Text("Where all the good receipts live",
            style: const TextStyle(
                fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.02)),
        const SizedBox(height: 6),
        const Text("Track your current cravings and revisit your favorites.",
            style: TextStyle(fontSize: 13.5, color: AppColors.muted)),
        const SizedBox(height: 18),

        // ---- status filter chips ---------------------------------------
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
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _OrdersEmptyState(
                    hasSearch: search.isNotEmpty,
                    onBrowse: () => context.go("/dashboard"),
                  ),
                  const SizedBox(height: 26),
                  const _NextMealNote(),
                  const SizedBox(height: 18),
                  const _HelpBanner(),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                const SizedBox(height: 10),
                const _NextMealNote(),
                const SizedBox(height: 18),
                const _HelpBanner(),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Framed empty state — the mock draws it as a bordered card (not a
/// shadowed one) so it reads as "nothing here yet", not "something broke".
class _OrdersEmptyState extends StatelessWidget {
  const _OrdersEmptyState({required this.hasSearch, required this.onBrowse});

  final bool hasSearch;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 46),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: const BoxDecoration(
                color: AppColors.brandSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.receipt_long_rounded,
                  size: 26, color: AppColors.brand),
            ),
            const SizedBox(height: 16),
            Text("No orders here yet",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Text(
                hasSearch
                    ? "Nothing matched that search. Try another word, or clear the filter."
                    : "When you place an order it shows up in this list — receipt and all.",
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13, color: AppColors.muted, height: 1.55),
              ),
            ),
            const SizedBox(height: 18),
            CabagoButton(
              label: "Find something tasty",
              onPressed: onBrowse,
            ),
          ],
        ),
      );
}

/// "🛵 Your next good meal is just around the corner."
class _NextMealNote extends StatelessWidget {
  const _NextMealNote();

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const Divider(color: AppColors.line, height: 26),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.delivery_dining_rounded,
                  size: 15, color: AppColors.brand),
              const SizedBox(width: 8),
              Text("Your next good meal is just around the corner.",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5, color: AppColors.muted)),
            ],
          ),
        ],
      );
}

/// "Need a hand with an order?" — soft band with a Get help link.
class _HelpBanner extends StatelessWidget {
  const _HelpBanner();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.creamDeep,
          borderRadius: BorderRadius.circular(AppRadius.field),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle),
              child: const Icon(Icons.support_agent_rounded,
                  size: 17, color: AppColors.inkSoft),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("Need a hand with an order?",
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text("We're here for the little questions, too.",
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5, color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: () => context.go("/dashboard/profile"),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("Get help",
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brand)),
                  const Icon(Icons.arrow_outward,
                      size: 13, color: AppColors.brand),
                ],
              ),
            ),
          ],
        ),
      );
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
