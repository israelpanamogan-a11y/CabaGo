/// My orders (customer): top bar, section head, status filters, the order
/// list (or a framed empty state), and the closing rows.
///
/// Layout follows the design mock: "MY ORDERS" eyebrow, headline, subtitle,
/// a row of status chips, then the list — or the framed empty state, which
/// carries the closing note inside it — then the help band.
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
import "../../../features/cart/cart_providers.dart";
import "../../../features/orders/orders_providers.dart";
import "../../../features/profile/address_providers.dart";
import "../../shared/notifications.dart";
import "../../shared/widgets/cabago_button.dart";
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

  /// What the customer typed in the top-bar search pill.
  String _search = "";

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

  /// The search filters the loaded orders by restaurant name or order number.
  List<OrderModel> _filter(List<OrderModel> items) {
    final needle = _search.trim().toLowerCase();
    if (needle.isEmpty) return items;
    return items.where((o) {
      if (o.restaurantName.toLowerCase().contains(needle)) return true;
      if (o.id.toString() == needle) return true;
      return o.itemSummary.toLowerCase().contains(needle);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(ordersFilterProvider);
    final orders = ref.watch(ordersProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ---- top bar (deliver-to | search | bell) ----------------------
        _OrdersTopBar(
          searchController: _searchCtl,
          onSearch: (v) => setState(() => _search = v),
          onClearSearch: () {
            _searchCtl.clear();
            setState(() => _search = "");
          },
          hasSearch: _search.isNotEmpty,
        ),
        const SizedBox(height: 22),

        // ---- section head ----------------------------------------------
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
              ("preparing", "In the Kitchen"),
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
            final visible = _filter(page.items);

            if (visible.isEmpty) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _OrdersEmptyState(
                    hasSearch: _search.isNotEmpty,
                    onBrowse: () => context.go("/dashboard"),
                  ),
                  const SizedBox(height: 18),
                  const _HelpBand(),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final order in visible)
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
                const _HelpBand(),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// The customer top bar: "DELIVER TO" + address, the order search pill and
/// the notifications bell. Mirrors the Discover header, with the search
/// placeholder pointing at orders instead of the catalogue.
class _OrdersTopBar extends ConsumerWidget {
  const _OrdersTopBar({
    required this.searchController,
    required this.onSearch,
    required this.onClearSearch,
    required this.hasSearch,
  });

  final TextEditingController searchController;
  final ValueChanged<String> onSearch;
  final VoidCallback onClearSearch;
  final bool hasSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(addressesProvider);
    final address =
        home.valueOrNull == null ? null : defaultAddressOf(home.valueOrNull!);

    return Row(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("DELIVER TO",
                  style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .1,
                      color: AppColors.muted)),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      "Home · ${address?.oneLine ?? "no address yet"}",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 15, color: AppColors.muted),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        // ---- search pill -------------------------------------------------
        Expanded(
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, size: 17, color: AppColors.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (v) => onSearch(v.trim()),
                    style: const TextStyle(fontSize: 13.5),
                    decoration: const InputDecoration(
                      hintText: "Search your orders",
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                if (hasSearch)
                  GestureDetector(
                    onTap: onClearSearch,
                    child: const Icon(Icons.close_rounded,
                        size: 15, color: AppColors.muted),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        // §6.2 bell — poll:false because the bottom-nav bell already polls.
        const NotificationsBell(poll: false),
      ],
    );
  }
}

/// Framed empty state — the mock draws it as a bordered card (not a
/// shadowed one) so it reads as "nothing here yet", not "something broke".
/// The closing note sits inside it, below a rule.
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
                    : "When you order it shows up in this list — receipt and all.",
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13, color: AppColors.muted, height: 1.55),
              ),
            ),
            const SizedBox(height: 18),
            CabagoButton(
              label: "Find something tasty",
              trailing: const Icon(Icons.arrow_forward_rounded,
                  size: 15, color: Colors.white),
              onPressed: onBrowse,
            ),
            const SizedBox(height: 30),
            const _NextMealNote(inCard: true),
          ],
        ),
      );
}

/// "Your last good meal is just around the corner."
class _NextMealNote extends StatelessWidget {
  const _NextMealNote({this.inCard = false});

  /// Inside the empty-state card the note follows a rule; on the list it
  /// brings its own.
  final bool inCard;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.line),
          ),
          alignment: Alignment.center,
          child: const Icon(Icons.delivery_dining_rounded,
              size: 11, color: AppColors.brand),
        ),
        const SizedBox(width: 8),
        Text("Your last good meal is just around the corner.",
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5, color: AppColors.muted)),
      ],
    );

    if (inCard) {
      return Column(
        children: [
          const Divider(color: AppColors.line, height: 1),
          const SizedBox(height: 16),
          row,
        ],
      );
    }
    return Column(
      children: [
        const Divider(color: AppColors.line, height: 26),
        row,
      ],
    );
  }
}

/// "Need a hand with an order?" — a soft sage band with a Get help link.
class _HelpBand extends StatelessWidget {
  const _HelpBand();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.sage,
          borderRadius: BorderRadius.circular(AppRadius.field),
          border: Border.all(color: AppColors.sageLine),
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
                  Text("We're here for the tricky moments.",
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
                  const Icon(Icons.arrow_forward_rounded,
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
                      StatusPill(
                          label: status.label,
                          color: status.pillColor,
                          small: true),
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
