/// Admin console — dashboard, orders, and riders portals.
///
/// Mirrors the CabaGo admin UI mocks: storefront overview ("Everything at a
/// glance"), order board (ORDER / RESTAURANT / TOTAL / STATUS / NEXT STEP),
/// and rider management (profile card + stats + "Ready for the next run").
library;

import "dart:convert";

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/models/models.dart";
import "../../../core/network/api_client.dart";
import "../../../core/network/api_endpoints.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/theme/motion_prefs.dart";
import "../../../core/utils/formatters.dart";
import "../../../core/utils/live_poller.dart";
import "../../../core/utils/order_status.dart";
import "../../../features/auth/auth_controller.dart";
import "../../shared/notifications.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/cards.dart";
import "../../shared/widgets/layout.dart";
import "../../shared/widgets/pills.dart";
import "../../shared/widgets/state_views.dart";

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  String _tab = "dashboard";
  AdminStats? _stats;
  List<OrderModel> _orders = [];
  List<Map<String, dynamic>> _riders = [];
  String? _filter; // null = all, "pending", "delivered"
  bool _loading = true;
  String? _error;

  /// Console stays live: the active tab re-reads itself every 10 s
  /// (paused while the tab/window is hidden).
  late final LivePoller _poller = LivePoller(
    () => _load(_tab, silent: true),
    interval: const Duration(seconds: 10),
  );

  @override
  void initState() {
    super.initState();
    _load(_tab);
    _poller.start();
  }

  @override
  void dispose() {
    _poller.stop();
    super.dispose();
  }

  Future<void> _load(String tab, {bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      if (tab == "dashboard") {
        // GET /admin/stats answers with the stats map directly.
        final data = await ApiClient.instance.get(ApiEndpoints.adminStats);
        _stats = AdminStats.fromMap((data as Map).cast<String, dynamic>());
      } else if (tab == "orders") {
        final data = await ApiClient.instance.get(ApiEndpoints.adminOrders,
            query: {
              "page": 1,
              "per_page": 50,
              if (_filter != null) "status": _filter,
            });
        _orders = [
          for (final e in (data["items"] ?? const []) as List)
            OrderModel.fromMap((e as Map).cast<String, dynamic>()),
        ];
      } else if (tab == "riders") {
        final data = await ApiClient.instance.get(ApiEndpoints.adminRiders);
        _riders = List<Map<String, dynamic>>.from(
          (data["items"] ?? const []) as List,
        );
      }
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (silent) return; // keep what's on screen; next tick retries
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Couldn't load this section: "
              "${e is ApiException ? e.message : "$e"}",
              style: const TextStyle(fontSize: 13)),
          backgroundColor: AppColors.errorInk,
          behavior: SnackBarBehavior.floating,
        ));
      }
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _setOrderStatus(OrderModel order, String status) async {
    try {
      await ApiClient.instance.patch(
        ApiEndpoints.adminOrderStatus(order.id),
        body: {"status": status},
      );
      await _load("orders", silent: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e is ApiException ? e.message : "$e",
            style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.errorInk,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  String _tabTitle(String t) {
    switch (t) {
      case "dashboard":
        return "Dashboard";
      case "orders":
        return "Orders";
      case "riders":
        return "Riders";
      default:
        return t;
    }
  }

  String _tabSubtitle(String t) {
    switch (t) {
      case "dashboard":
        return "Your Cabadbaran workplace, from the kitchen to the doorstep.";
      case "orders":
        return "Review every order and match each delivery to its next step.";
      case "riders":
        return "Availability, active runs, and COD remittance in one place.";
      default:
        return "";
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);

    if (_loading) {
      return Scaffold(
        backgroundColor: AppColors.cream,
        body: const Padding(
          padding: EdgeInsets.all(24),
          child: Shimmer(
            child: Column(
              children: [
                PanelSkeleton(height: 130, tiles: 4),
                SizedBox(height: 14),
                ListRowsSkeleton(rows: 4),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth > 860;
        final tabs = const [
          ("dashboard", "Dashboard", Icons.speed_rounded),
          ("orders", "Orders", Icons.receipt_long_rounded),
          ("riders", "Riders", Icons.pedal_bike_rounded),
        ];

        final body = _tab == "dashboard"
            ? _buildDashboard()
            : _tab == "orders"
                ? _buildOrders()
                : _buildRiders();

        return Column(
          children: [
            // Top bar — "Admin console / <section> / Administrator ▾"
            Container(
              color: AppColors.creamDeep,
              padding: const EdgeInsets.fromLTRB(26, 16, 26, 16),
              child: Row(
                children: [
                  const BrandMark(),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text("Admin console",
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ink)),
                            const SizedBox(width: 10),
                            Text("/${_tabTitle(_tab)}",
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.muted)),
                            const SizedBox(width: 10),
                            const Icon(Icons.keyboard_arrow_down_rounded,
                                size: 18, color: AppColors.muted),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(_tabSubtitle(_tab),
                            style: TextStyle(
                                fontSize: 13.5,
                                color: AppColors.muted,
                                height: 1.4)),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      onPressed: () => _load(_tab)),
                  const SizedBox(width: 10),
                  Text(user?.email ?? "",
                      style: TextStyle(
                          fontSize: 12, color: AppColors.muted)),
                  const SizedBox(width: 10),
                  CabagoButton(
                    label: "Log out",
                    style: CabagoButtonStyle.dangerGhost,
                    small: true,
                    onPressed: () async {
                      await ref
                          .read(authControllerProvider.notifier)
                          .logout();
                      if (context.mounted) context.go("/");
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: wide
                  ? Row(
                      children: [
                        _rail(tabs),
                        Expanded(child: body),
                      ],
                    )
                  : Column(
                      children: [
                        _mobileTabs(tabs),
                        Expanded(child: body),
                      ],
                    ),
            ),
          ],
        );
      }),
    );
  }

  // ---- sidebar rail (desktop) -------------------------------------------

  Widget _rail(List tabs) {
    return Container(
      width: 220,
      color: AppColors.creamDeep,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (key, label, icon) in tabs)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SideNavTile(
                icon: icon,
                label: label,
                selected: _tab == key,
                onTap: () {
                  setState(() => _tab = key);
                  _load(key);
                },
              ),
            ),
        ],
      ),
    );
  }

  // ---- mobile tab row ---------------------------------------------------

  Widget _mobileTabs(List tabs) {
    return Container(
      color: AppColors.creamDeep,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Wrap(
        spacing: 6,
        children: [
          for (final (key, label, _) in tabs)
            GestureDetector(
              onTap: () {
                setState(() => _tab = key);
                _load(key);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _tab == key
                      ? AppColors.brand
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(label,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _tab == key
                            ? Colors.white
                            : AppColors.muted)),
              ),
            ),
        ],
      ),
    );
  }

  // =====================================================================
  // Dashboard tab — "Everything at a glance"
  // =====================================================================

  Widget _buildDashboard() {
    final s = _stats;
    final revenue = s?.revenue ?? 0;
    final orders = s?.orders ?? 0;
    final openOrders = s?.openOrders ?? 0;
    final ridersOnline = s?.ridersOnline ?? 0;
    final ridersTotal = s?.riders ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Everything, at a glance",
            style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.w800,
                letterSpacing: -0.02)),
        const SizedBox(height: 4),
        Text("Your Cabadbaran workplace, from the kitchen to the doorstep.",
            style: TextStyle(fontSize: 13.5, color: AppColors.muted)),
        const SizedBox(height: 22),
        // Stat cards row
        Row(
          children: [
            Expanded(flex: 2, child: _StatCard(
              label: "Revenue",
              value: pesoCompact(revenue),
              sub: "Record revenue",
              color: AppColors.brand,
            )),
            const SizedBox(width: 12),
            Expanded(child: _StatCard(
              label: "All orders",
              value: "$orders",
              sub: "Ready for attention",
              color: AppColors.ink,
            )),
            const SizedBox(width: 12),
            Expanded(child: _StatCard(
              label: "Open orders",
              value: "$openOrders",
              sub: "Ready for attention",
              color: AppColors.brand,
            )),
            const SizedBox(width: 12),
            Expanded(child: _StatCard(
              label: "Riders online",
              value: "$ridersOnline",
              sub: "${ridersTotal - ridersOnline > 0 ? "+${ridersTotal - ridersOnline} offline" : "All online"}",
              color: AppColors.accentRider,
            )),
          ],
        ),
        const SizedBox(height: 22),
        // Open orders
        _OpenOrdersSection(),
        const SizedBox(height: 22),
        // On the road (rider card)
        _OnTheRoadSection(),
      ],
    );
  }

  Widget _buildOrders() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Filter pills + export + search
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _PillChip(
              label: "All orders",
              selected: _filter == null,
              onTap: () => setState(() => _filter = null),
            ),
            const SizedBox(width: 8),
            _PillChip(
              label: "Open",
              selected: _filter == "pending",
              onTap: () => setState(() => _filter = "pending"),
            ),
            const SizedBox(width: 8),
            _PillChip(
              label: "Delivered",
              selected: _filter == "delivered",
              onTap: () => setState(() => _filter = "delivered"),
            ),
            const Spacer(),
            CabagoButton(
              label: "Export orders",
              icon: Icons.download_rounded,
              small: true,
              onPressed: () {},
            ),
            const SizedBox(width: 10),
            // Search
            Container(
              width: 260,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.field),
                border: Border.all(color: AppColors.line),
              ),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: "Search order or restaurant",
                  hintStyle: TextStyle(
                      fontSize: 13, color: AppColors.muted),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                ),
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        // Orders table
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: AppShadows.soft,
          ),
          child: _loading
              ? const PanelSkeleton(height: 260, tiles: 4)
              : _orders.isEmpty
                  ? const EmptyView(
                      icon: Icons.inventory_rounded,
                      title: "No orders",
                      message: "No orders match the current filter.",
                      compact: true,
                    )
                  : Column(
                      children: [
                        // Header row
                        Container(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                          decoration: BoxDecoration(
                            color: AppColors.creamDeep,
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(AppRadius.card),
                              topRight: Radius.circular(AppRadius.card),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(flex: 2,
                                  child: Text("ORDER",
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.muted,
                                          letterSpacing: .4))),
                              Expanded(flex: 2,
                                  child: Text("RESTAURANT",
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.muted,
                                          letterSpacing: .4))),
                              Expanded(
                                  child: Text("TOTAL",
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.muted,
                                          letterSpacing: .4),
                                      textAlign: TextAlign.right)),
                              Expanded(
                                  child: Text("CURRENT STATUS",
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.muted,
                                          letterSpacing: .4))),
                              Expanded(
                                  child: Text("NEXT STEP",
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.muted,
                                          letterSpacing: .4),
                                      textAlign: TextAlign.right)),
                            ],
                          ),
                        ),
                        ..._orders.map((order) => _OrderRow(order)),
                      ],
                    ),
        ),
      ],
    );
  }

  // =====================================================================
  // Dashboard sub-sections
  // =====================================================================

  Widget _OpenOrdersSection() {
    final open = _orders.where((o) =>
        o.status == "pending" || o.status == "accepted").toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text("Open orders",
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800,
                    color: AppColors.ink)),
            TextButton(
                onPressed: () {},
                child: const Text("Manage all orders →",
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brand))),
          ],
        ),
        const SizedBox(height: 12),
        if (open.isEmpty)
          const EmptyView(
            icon: Icons.inventory_rounded,
            title: "No open orders",
            message: "All caught up — nothing needs the kitchen right now.",
            compact: true,
          )
        else
          ...open.take(3).map((o) => _DashboardOrderCard(order: o)),
        if (open.length > 3)
          TextButton(
              onPressed: () => setState(() => _tab = "orders"),
              child: const Text("Manage all open orders →",
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brand))),
      ],
    );
  }

  Widget _OnTheRoadSection() {
    final rider = _riders.isNotEmpty ? _riders.first : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text("On the road",
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800,
                    color: AppColors.ink)),
            TextButton(
                onPressed: () => setState(() => _tab = "riders"),
                child: const Text("View riders →",
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brand))),
          ],
        ),
        const SizedBox(height: 12),
        if (_riders.isEmpty)
          const EmptyView(
            icon: Icons.pedal_bike_rounded,
            title: "No riders",
            message: "No riders are signed up yet.",
            compact: true,
          )
        else
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.card),
              boxShadow: AppShadows.soft,
            ),
            child: _RiderCard(
              name: _riders.first["full_name"] as String? ?? "Rider",
              vehicle: _riders.first["vehicle"] as String? ?? "Motorcycle",
              plate: _riders.first["plate_number"] as String? ?? "ABD-4321",
              isOnline: _riders.first["is_available"] as bool? ?? false,
              activeRuns: _riders.first["active_deliveries"] as int? ?? 0,
              delivered: _riders.first["total_delivered"] as int? ?? 0,
              codRemittance:
                  (_riders.first["cash_remitted"] as num? ?? 0),
              onViewRider: () => setState(() => _tab = "riders"),
            ),
          ),
      ],
    );
  }

  // =====================================================================
  // Orders table row
  // =====================================================================

  // =====================================================================
  // Riders tab
  // =====================================================================

  Widget _buildRiders() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Riders",
            style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.w800,
                letterSpacing: -0.02)),
        const SizedBox(height: 4),
        Text("Availability, active runs, and COD remittance in one place.",
            style: TextStyle(fontSize: 13.5, color: AppColors.muted)),
        const SizedBox(height: 22),
        // Rider cards (grid)
        ..._buildRiderCards(),
      ],
    );
  }

  List<Widget> _buildRiderCards() {
    if (_riders.isEmpty) {
      return [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: AppShadows.soft,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.people_alt_rounded,
                  size: 48, color: AppColors.muted),
              const SizedBox(height: 16),
              const Text("No riders",
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800,
                      color: AppColors.ink)),
              const SizedBox(height: 8),
              const Text("No riders have signed up yet.",
                  style: TextStyle(
                      fontSize: 13.5, color: AppColors.muted)),
            ],
          ),
        ),
      ];
    }

    return [
      ..._riders.map((r) => _RiderAdminCard(
        name: r["full_name"] as String? ?? "Rider",
        vehicle: r["vehicle"] as String? ?? "—",
        plate: r["plate_number"] as String? ?? "—",
        isOnline: r["is_available"] as bool? ?? false,
        activeRuns: r["active_deliveries"] as int? ?? 0,
        delivered: r["total_delivered"] as int? ?? 0,
        codRemittance: (r["cash_remitted"] as num? ?? 0),
      )),
    ];
  }

  // =====================================================================
  // Dashboard: stat card
  // =====================================================================

  Widget _StatCard({
    required String label,
    required String value,
    required String sub,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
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
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(Icons.attach_money,
                    size: 16, color: color),
              ),
              const Spacer(),
              Text("▲",
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.successInk)),
            ],
          ),
          const SizedBox(height: 14),
          Text(value,
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800,
                  color: AppColors.ink)),
          const SizedBox(height: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted)),
          const SizedBox(height: 2),
          Text(sub,
              style: const TextStyle(
                  fontSize: 11, color: AppColors.muted)),
        ],
      ),
    );
  }

  // =====================================================================
  // Dashboard: order card (open orders list)
  // =====================================================================

  Widget _DashboardOrderCard({required OrderModel order}) {
    final status = OrderStatus.from(order.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("#${order.id} · ${order.restaurantName}",
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(order.address?.oneLine ?? "Address on receipt",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.muted)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(peso(order.total),
                  style: const TextStyle(
                      fontSize: 14.5, fontWeight: FontWeight.w800,
                      color: AppColors.ink)),
              const SizedBox(height: 2),
              StatusPill(label: status.label,
                  color: status.pillColor, small: true),
            ],
          ),
        ],
      ),
    );
  }

  // =====================================================================
  // Orders table row
  // =====================================================================

  Widget _OrderRow(OrderModel order) {
    final status = OrderStatus.from(order.status);
    final next = OrderStatusMeta.nextStatus(status, "admin");
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(
            bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          Expanded(flex: 2,
              child: Text("#${order.id}",
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800,
                      color: AppColors.ink))),
          Expanded(flex: 2,
              child: Text(order.restaurantName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkSoft))),
          Expanded(
              child: Text(peso(order.total),
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800,
                      color: AppColors.ink),
                  textAlign: TextAlign.right)),
          Expanded(
              child: StatusPill(label: status.label,
                  color: status.pillColor, small: true)),
          Expanded(
              child: Align(
                  alignment: Alignment.centerRight,
                  child: CabagoButton(
                    label: next == null
                        ? (status == OrderStatus.delivered
                            ? "Delivered"
                            : status == OrderStatus.cancelled
                                ? "Cancelled"
                                : "—")
                        : (next == OrderStatus.accepted
                            ? "Accept order"
                            : next.label),
                    small: true,
                    onPressed: () => _setOrderStatus(order, next?.apiValue ?? ""),
                  )),
          ),
        ],
      ),
    );
  }

  // =====================================================================
  // Rider card (dashboard hero + riders tab)
  // =====================================================================

  Widget _RiderCard({
    required String name,
    required String vehicle,
    required String plate,
    required bool isOnline,
    required int activeRuns,
    required int delivered,
    required num codRemittance,
    required VoidCallback onViewRider,
  }) {
    final avatarName = name.isNotEmpty ? name[0].toUpperCase() : "?";
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: AppColors.accentRider.withValues(alpha: .15),
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: Text(avatarName,
              style: const TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800,
                  color: AppColors.accentRider)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(name,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800,
                          color: AppColors.ink)),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isOnline
                          ? AppColors.successInk.withValues(alpha: .15)
                          : AppColors.muted.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: isOnline
                                ? AppColors.successInk
                                : AppColors.muted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(isOnline ? "Online" : "Offline",
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppColors.successInk)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text("$vehicle · $plate",
                  style: const TextStyle(
                      fontSize: 12.5, color: AppColors.muted)),
              const SizedBox(height: 8),
              Text("Online with active runs · New orders for this rider",
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.muted)),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Column(
          children: [
            _StatPill(label: "Active runs", value: "$activeRuns"),
            const SizedBox(height: 8),
            _StatPill(label: "Delivered", value: "$delivered"),
            const SizedBox(height: 8),
            _StatPill(label: "COD remittance",
                value: pesoCompact(codRemittance)),
          ],
        ),
        const SizedBox(width: 16),
        CabagoButton(
          label: "View rider",
          small: true,
          onPressed: onViewRider,
        ),
      ],
    );
  }

  Widget _RiderAdminCard({
    required String name,
    required String vehicle,
    required String plate,
    required bool isOnline,
    required int activeRuns,
    required int delivered,
    required num codRemittance,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.accentRider.withValues(alpha: .15),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(name.isNotEmpty ? name[0].toUpperCase() : "?",
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800,
                        color: AppColors.accentRider)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800,
                            color: AppColors.ink)),
                    const SizedBox(height: 2),
                    Text("$vehicle · $plate",
                        style: const TextStyle(
                            fontSize: 12.5, color: AppColors.muted)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: isOnline
                                ? AppColors.successInk
                                : AppColors.muted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(isOnline ? "Online" : "Offline",
                            style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.successInk)),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(pesoCompact(codRemittance),
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800,
                            color: AppColors.ink)),
                    const SizedBox(height: 2),
                    Text("COD remittance",
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _StatTile(label: "Active runs", value: "$activeRuns"),
              const SizedBox(width: 14),
              _StatTile(label: "Delivered", value: "$delivered"),
            ],
          ),
        ],
      ),
    );
  }

  Widget _PillChip({required String label, required bool selected, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.brand : Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.line),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : AppColors.inkSoft)),
      ),
    );
  }

  Widget _StatPill({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.creamDeep,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800,
                  color: AppColors.ink)),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                  fontSize: 11, color: AppColors.muted)),
        ],
      ),
    );
  }

  Widget _StatTile({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w800,
                color: AppColors.ink)),
        const SizedBox(height: 2),
        Text(label,
            style: const TextStyle(
                fontSize: 11.5, color: AppColors.muted)),
      ],
    );
  }
}