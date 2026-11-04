/// Admin console (old admin.html): dashboard stats + draggable-free
/// management lists — users, restaurants, menu, orders, promos, settings.
library;

import "package:flutter/material.dart";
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
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _restaurants = [];
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _promos = [];
  List<Map<String, dynamic>> _barangays = [];
  List<Map<String, dynamic>> _settings = [];
  List<Map<String, dynamic>> _riders = [];
  List<Map<String, dynamic>> _auditLogs = [];
  int _auditPage = 1;
  int _auditPages = 1;
  bool _auditLoadingMore = false;
  bool _loading = true;

  /// Console stays live: the active tab re-reads itself every 10 s
  /// (paused while the tab/window is hidden). Silent reloads never throw
  /// up the full-screen loader or a toast — the board just updates.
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
    setState(() {
      if (!silent) _loading = true;
    });
    try {
      if (tab == "dashboard") {
        // GET /admin/stats answers with the stats map directly (no wrapper).
        final data = await ApiClient.instance.get(ApiEndpoints.adminStats);
        _stats = AdminStats.fromMap((data as Map).cast<String, dynamic>());
      } else if (tab == "users") {
        final data = await ApiClient.instance
            .get(ApiEndpoints.adminUsers, query: {"page": 1, "per_page": 50});
        _users = _mapList(data);
      } else if (tab == "restaurants") {
        final data = await ApiClient.instance.get(ApiEndpoints.adminRestaurants);
        _restaurants = _mapList(data);
      } else if (tab == "orders") {
        final data = await ApiClient.instance
            .get(ApiEndpoints.adminOrders, query: {"page": 1, "per_page": 30});
        _orders = _mapList(data);
      } else if (tab == "promos") {
        final data = await ApiClient.instance.get(ApiEndpoints.adminPromos);
        _promos = _mapList(data);
      } else if (tab == "riders") {
        final data = await ApiClient.instance.get(ApiEndpoints.adminRiders);
        _riders = _mapList(data);
      } else if (tab == "audit") {
        final data = await ApiClient.instance
            .get(ApiEndpoints.adminAuditLogs, query: {"page": 1, "per_page": 20});
        _auditLogs = _mapList(data);
        _auditPage = (data["page"] as num?)?.toInt() ?? 1;
        _auditPages = (data["pages"] as num?)?.toInt() ?? 1;
      } else if (tab == "town") {
        final data = await ApiClient.instance.get(ApiEndpoints.adminBarangays);
        _barangays = _mapList(data);
        final settings = await ApiClient.instance.get(ApiEndpoints.adminSettings);
        _settings = _mapList(settings);
      }
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (silent) return; // keep what's on screen; the next tick retries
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

  List<Map<String, dynamic>> _mapList(dynamic data) {
    final items = data is Map
        ? (data["items"] ?? data["stats"] ?? const [])
        : const [];
    return [
      for (final e in items as List)
        Map<String, dynamic>.from(e as Map),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);

    if (_loading) {
      // Skeleton first paint (P4): the console shape instead of a spinner.
      return Scaffold(
        backgroundColor: AppColors.cream,
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Shimmer(
            child: Column(
              children: const [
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
          ("users", "Users", Icons.people_alt_rounded),
          ("restaurants", "Restaurants", Icons.storefront_rounded),
          ("promos", "Promos", Icons.local_offer_rounded),
          ("town", "Town setup", Icons.map_rounded),
          ("audit", "Audit log", Icons.fact_check_rounded),
        ];
        final bodyContent = _tab == "dashboard"
            ? _buildDashboard()
            : _tab == "orders"
                ? _buildOrders()
                : _tab == "users"
                    ? _buildUsers()
                    : _tab == "riders"
                        ? _buildRiders()
                        : _tab == "restaurants"
                            ? _buildRestaurants()
                            : _tab == "promos"
                                ? _buildPromos()
                                : _tab == "town"
                                    ? _buildTown()
                                    : _buildAudit();
        // §3b: portal tab switch = fast cross-fade (collapsed to a plain
        // swap with the Reduce motion switch or OS reduced-motion on).
        final body = SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(26, 22, 26, 44),
          child: AnimatedSwitcher(
            duration: MotionPrefs.gate(context) ? Duration.zero : Motion.fast,
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: Alignment.topLeft,
              children: [
                ...previousChildren,
                if (currentChild != null) currentChild,
              ],
            ),
            child: KeyedSubtree(
                key: ValueKey("admin-tab-$_tab"), child: bodyContent),
          ),
        );

        final topBar = Container(
          color: AppColors.creamDeep,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const BrandMark(),
              const SizedBox(width: 18),
              Text("Admin console",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14, fontWeight: FontWeight.w800)),
              const Spacer(),
              // §6.2 bell — admin console
              const NotificationsBell(accent: AppColors.accentAdmin),
              const SizedBox(width: 10),
              Text(user?.email ?? "",
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.muted)),
              const SizedBox(width: 10),
              CabagoButton(
                label: "Log out",
                style: CabagoButtonStyle.dangerGhost,
                small: true,
                onPressed: () async {
                  await ref.read(authControllerProvider.notifier).logout();
                  if (context.mounted) context.go("/");
                },
              ),
            ],
          ),
        );

        final rail = Container(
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

        return Column(
          children: [
            topBar,
            Expanded(
              child: wide
                  ? Row(children: [
                      rail,
                      Expanded(child: body),
                    ])
                  : Column(
                      children: [
                        // horizontal wrap of tabs on narrow screens
                        Container(
                          color: AppColors.creamDeep,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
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
                        ),
                        Expanded(child: body),
                      ],
                    ),
            ),
          ],
        );
      }),
    );
  }

  // ---- dashboard ------------------------------------------------------
  Widget _buildDashboard() {
    final s = _stats;
    final attention = s?.ordersNeedingRider ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Everything, at a glance",
            style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.02)),
        const SizedBox(height: 18),
        // ---- needs attention -------------------------------------------
        if (attention > 0)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.brand, width: 1.4),
              boxShadow: AppShadows.soft,
            ),
            child: Row(
              children: [
                const Icon(Icons.notification_important_rounded,
                    size: 20, color: AppColors.brand),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "$attention order${attention == 1 ? "" : "s"} ready for pickup with no rider — bump the payout or wait for someone to claim.",
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    setState(() => _tab = "orders");
                    await _load("orders");
                  },
                  child: const Text("View orders",
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brand)),
                ),
              ],
            ),
          ),
        if (s != null)
          LayoutBuilder(builder: (context, box) {
            final cols = box.maxWidth > 800 ? 3 : 2;
            final cards = [
              ("Users", s.users, Icons.people_alt_rounded, false),
              ("Restaurants", s.restaurants, Icons.storefront_rounded, false),
              ("Dishes", s.dishes, Icons.restaurant_menu_rounded, false),
              ("Orders", s.orders, Icons.receipt_long_rounded, false),
              ("Open orders", s.openOrders, Icons.pending_rounded, false),
              ("Revenue", s.revenue, Icons.payments_rounded, true),
              ("Riders online", s.ridersOnline, Icons.moped_rounded, false),
            ];
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final c in cards)
                  SizedBox(
                    width: (box.maxWidth - 14 * (cols - 1)) / cols,
                    child: _StatTile(
                      label: c.$1,
                      value: c.$4 ? peso(c.$2) : "${c.$2.round()}",
                      icon: c.$3,
                    ),
                  ),
              ],
            );
          }),
      ],
    );
  }

  // ---- orders ---------------------------------------------------------
  Widget _buildOrders() {
    return _ListSection(
      title: "All orders",
      subtitle: "Force a transition or cancel anything stuck.",
      refresh: () => _load("orders"),
      child: Column(
        children: [
          if (_orders.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 30),
              child: Text("No orders yet.",
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.muted)),
            )
          else
            ..._orders.map((o) {
              final status = OrderStatus.from(o["status"] as String?);
              final next = OrderStatusMeta.nextStatus(status, "admin");
              return Row(
                children: [
                  Icon(status.icon, size: 17, color: status.pillColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            "#${o["id"]} · ${o["restaurant"] is Map ? o["restaurant"]["name"] : "—"} · ${pesoCompact((o["total"] ?? 0) as num)}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  if (status != OrderStatus.delivered &&
                      status != OrderStatus.cancelled && next != null)
                    TextButton(
                      onPressed: () => _advanceAdminOrder(o, next.apiValue),
                      child: Text(next.label,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.brand)),
                    ),
                  StatusPill(
                      label: status.label, color: status.pillColor, small: true),
                ],
              );
            }),
        ],
      ),
    );
  }

  Future<void> _advanceAdminOrder(Map<String, dynamic> o, String status) async {
    final id = (o["id"] as num).toInt();
    try {
      await ApiClient.instance
          .patch(ApiEndpoints.adminOrderStatus(id), body: {"status": status});
      await _load("orders");
    } catch (e) {
      _toast(e);
    }
  }

  // ---- riders board -----------------------------------------------------
  Widget _buildRiders() {
    return _ListSection(
      title: "Riders",
      subtitle: "Availability, active runs, and COD remittance.",
      refresh: () => _load("riders"),
      child: Column(
        children: [
          if (_riders.isEmpty)
            const LogolessEmpty()
          else
            ..._riders.map((r) {
              final available = (r["is_available"] ?? false) == true;
              final active = (r["active_deliveries"] as num?)?.toInt() ?? 0;
              final delivered = (r["total_delivered"] as num?)?.toInt() ?? 0;
              final remitted = (r["cash_remitted"] as num?)?.toDouble() ?? 0.0;
              return Row(
                children: [
                  const Icon(Icons.pedal_bike_rounded,
                      size: 17, color: AppColors.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r["full_name"] ?? "",
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                        Text(
                          "${r["vehicle"] ?? "—"}${(r["plate_number"] as String?)?.isNotEmpty == true ? " · ${r["plate_number"]}" : ""} · "
                          "$active active · $delivered delivered · ₱$remitted remitted",
                          style: const TextStyle(
                              fontSize: 11.5, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  StatusPill(
                    label: available ? "Online" : "Offline",
                    color: available ? Colors.green : Colors.grey,
                    small: true,
                  ),
                ],
              );
            }),
        ],
      ),
    );
  }

  // ---- users ----------------------------------------------------------
  Widget _buildUsers() {
    return _ListSection(
      title: "Users",
      subtitle: "Roles manage what everyone can see.",
      refresh: () => _load("users"),
      child: Column(
        children: [
          if (_users.isEmpty)
            const LogolessEmpty()
          else
            ..._users.map((u) {
              return Row(
                children: [
                  const Icon(Icons.person_rounded,
                      size: 17, color: AppColors.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(u["full_name"] ?? "",
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                        Text(u["email"] ?? "",
                            style: const TextStyle(
                                fontSize: 11.5, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  RoleDropdown(
                    current: u["role"] as String? ?? "customer",
                    minExtent: 1,
                    onChange: (role) => _setRole(u, role),
                  ),
                ],
              );
            }),
        ],
      ),
    );
  }

  Future<void> _setRole(Map<String, dynamic> u, String? role) async {
    if (role == null) return;
    final id = (u["id"] as num).toInt();
    try {
      await ApiClient.instance
          .patch(ApiEndpoints.adminUserRole(id), body: {"role": role});
      await _load("users");
    } catch (e) {
      _toast(e);
    }
  }

  // ---- restaurants ----------------------------------------------------
  Widget _buildRestaurants() {
    return _ListSection(
      title: "Restaurants",
      subtitle: "Approve, feature, or shut the lights.",
      refresh: () => _load("restaurants"),
      child: Column(
        children: [
          if (_restaurants.isEmpty)
            const LogolessEmpty()
          else
            ..._restaurants.map((r) {
              final active = (r["is_active"] ?? true) == true;
              return Row(
                children: [
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: FoodImage(url: r["image_url"] as String?),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r["name"] ?? "",
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                        Text(r["cuisine"] ?? "",
                            style: const TextStyle(
                                fontSize: 11.5, color: AppColors.muted)),
                        // P2 leftover surfacing: ownerless storefronts are
                        // blocked at checkout by the backend.
                        if (r["owner_user_id"] == null)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.errorInk.withValues(alpha: .08),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text("No owner — checkout blocked",
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.errorInk)),
                          ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        _patchAdminRestaurant(r, {"is_active": !active}),
                    child: Text(active ? "Deactivate" : "Activate",
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: active
                                ? AppColors.errorInk
                                : AppColors.successInk)),
                  ),
                  TextButton(
                    onPressed: () => _patchAdminRestaurant(
                        r, {"is_featured": !(r["is_featured"] == true)}),
                    child: Text(
                        r["is_featured"] == true ? "Unfeature" : "Feature",
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.brand)),
                  ),
                ],
              );
            }),
        ],
      ),
    );
  }

  Future<void> _patchAdminRestaurant(Map<String, dynamic> r, Map<String, dynamic> body) async {
    final id = (r["id"] as num).toInt();
    try {
      await ApiClient.instance.patch(ApiEndpoints.adminRestaurant(id), body: body);
      await _load("restaurants");
    } catch (e) {
      _toast(e);
    }
  }

  // ---- promos ---------------------------------------------------------
  Widget _buildPromos() {
    return _ListSection(
      title: "Promo codes",
      subtitle: "Flip is_active on value days.",
      refresh: () => _load("promos"),
      child: Column(
        children: [
          if (_promos.isEmpty)
            const LogolessEmpty()
          else
            ..._promos.map((p) {
              final active = (p["is_active"] ?? true) == true;
              final code = p["code"] as String? ?? "";
              return Row(
                children: [
                  const Icon(Icons.local_offer_rounded,
                      size: 16, color: AppColors.brand),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(code,
                            style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: .04)),
                        Text(
                            "${p["discount_type"] == "percent" ? "${p["discount_value"]}% off" : "₱${p["discount_value"]} off"} · min ₱${p["min_order"]}",
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      try {
                        await ApiClient.instance
                            .post(ApiEndpoints.adminPromoToggle(code));
                        await _load("promos");
                      } catch (e) {
                        _toast(e);
                      }
                    },
                    child: Text(active ? "Deactivate" : "Activate",
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: active
                                ? AppColors.errorInk
                                : AppColors.successInk)),
                  ),
                ],
              );
            }),
        ],
      ),
    );
  }

  // ---- town setup -----------------------------------------------------
  Widget _buildTown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Town setup",
            style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.02)),
        const SizedBox(height: 16),
        Text("Barangay delivery fees",
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        ..._barangays.map((b) {
          return _ListSection(
            title: "",
            subtitle: null,
            refresh: () => _load("town"),
            child: Row(
              children: [
                Expanded(
                  child: Text(b["name"] ?? "",
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                ),
                Text(
                    "₱${b["delivery_fee"] ?? "—"} · ${(b["is_deliverable"] ?? true) == true ? "deliverable" : "off"}",
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.muted)),
              ],
            ),
          );
        }),
        const SizedBox(height: 20),
        Text("Settings",
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        ..._settings.map((s) {
          final key = s["key"]?.toString() ?? "";
          final controller = TextEditingController(text: s["value"]?.toString() ?? "");
          return _ListSection(
            title: "",
            subtitle: null,
            refresh: () => _load("town"),
            child: Row(
              children: [
                SizedBox(
                  width: 150,
                  child: Text(key,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  child: TextField(
                    controller: controller,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(isDense: true),
                  ),
                ),
                const SizedBox(width: 10),
                CabagoButton(
                  label: "Save",
                  small: true,
                  onPressed: () async {
                    try {
                      await ApiClient.instance.patch(ApiEndpoints.adminSettings,
                          body: {key: controller.text});
                      await _load("town");
                    } catch (e) {
                      _toast(e);
                    }
                  },
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  // ---- audit log --------------------------------------------------------
  Widget _buildAudit() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Audit log",
            style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.02)),
        const SizedBox(height: 4),
        Text("Who changed what, newest first.",
            style: const TextStyle(fontSize: 13.5, color: AppColors.muted)),
        const SizedBox(height: 16),
        _ListSection(
          title: "",
          subtitle: null,
          refresh: () => _load("audit"),
          child: Column(
            children: [
              if (_auditLogs.isEmpty)
                const LogolessEmpty()
              else
                ..._auditLogs.map((e) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.brandLine,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(e["action"] ?? "",
                                style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 8),
                          Text(
                              "${e["resource_type"] ?? ""} #${e["resource_id"] ?? "—"}",
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700)),
                          const Spacer(),
                          Text(formatRelative(
                                  e["created_at"] as String?),
                              style: const TextStyle(
                                  fontSize: 11, color: AppColors.muted)),
                        ],
                      ),
                      if ((e["detail"] as String?)?.isNotEmpty == true)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(e["detail"]!,
                              style: const TextStyle(
                                  fontSize: 11.5, color: AppColors.muted)),
                        ),
                      const SizedBox(height: 12),
                    ],
                  );
                }),
              if (_auditPage < _auditPages)
                Center(
                  child: CabagoButton(
                    label: _auditLoadingMore ? "Loading…" : "Older entries",
                    style: CabagoButtonStyle.ghost,
                    small: true,
                    onPressed: _auditLoadingMore ? null : _loadMoreAudit,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _loadMoreAudit() async {
    setState(() => _auditLoadingMore = true);
    try {
      final data = await ApiClient.instance.get(ApiEndpoints.adminAuditLogs,
          query: {"page": _auditPage + 1, "per_page": 20});
      if (!mounted) return;
      setState(() {
        _auditLogs.addAll(
            _mapList(data));
        _auditPage = (data["page"] as num?)?.toInt() ?? _auditPage;
        _auditPages = (data["pages"] as num?)?.toInt() ?? _auditPages;
        _auditLoadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _auditLoadingMore = false);
      _toast(e);
    }
  }

  void _toast(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(e is ApiException ? e.message : "$e",
          style: const TextStyle(fontSize: 13)),
      backgroundColor: AppColors.errorInk,
      behavior: SnackBarBehavior.floating,
    ));
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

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
          Icon(icon, size: 18, color: AppColors.brand),
          const SizedBox(height: 10),
          Text(value,
              style: const TextStyle(
                  fontSize: 19, fontWeight: FontWeight.w800)),
          Text(label,
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
        ],
      ),
    );
  }
}

class _ListSection extends StatelessWidget {
  const _ListSection({
    required this.title,
    required this.subtitle,
    required this.child,
    required this.refresh,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final VoidCallback refresh;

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
          Row(
            children: [
              if (title.isNotEmpty) ...[
                Text(title,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800)),
                const Spacer(),
              ],
              RoundIconButton(
                icon: Icons.refresh_rounded,
                onTap: refresh,
              ),
            ],
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(subtitle!,
                style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class LogolessEmpty extends StatelessWidget {
  const LogolessEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 34),
      child: Text(
          "Nothing here yet  ·  Seed data will fill it up",
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5, color: AppColors.muted)),
    );
  }
}

class RoleDropdown extends StatelessWidget {
  const RoleDropdown(
      {super.key,
      required this.current,
      required this.onChange,
      this.minExtent = 1});

  final String current;
  final void Function(String?) onChange;
  final int minExtent;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: current,
        isDense: true,
        borderRadius: BorderRadius.circular(10),
        style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.brand),
        items: [
          for (final r in [
            "customer", "restaurant", "rider", "admin", "banned"
          ])
            DropdownMenuItem(value: r, child: Text(r)),
        ],
        onChanged: onChange,
      ),
    );
  }
}
