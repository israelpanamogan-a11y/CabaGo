/// Restaurant owner portal — incoming orders with status actions,
/// menu management (add/edit/availability), storefront settings.
library;

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:google_fonts/google_fonts.dart";

import "../../../core/models/models.dart";
import "../../../core/network/api_client.dart";
import "../../../core/network/api_endpoints.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/theme/motion_prefs.dart";
import "../../shared/widgets/motion.dart";
import "../../../core/utils/formatters.dart";
import "../../../core/utils/image_upload.dart";
import "../../../core/utils/live_poller.dart";
import "../../../core/utils/order_status.dart";
import "../../../core/utils/validators.dart";
import "../../../features/auth/auth_controller.dart";
import "../../shared/notifications.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/cards.dart";
import "../../shared/widgets/layout.dart";
import "../../shared/widgets/portal_shell.dart";
import "../../shared/widgets/pills.dart";
import "../../shared/widgets/state_views.dart";

/// Count of pending orders on the owner board — drives the "Incoming
/// orders (2)" badge in both the side rail and the mobile tab row. The
/// orders portal keeps it in sync as it polls.
final ownerPendingCountProvider = StateProvider<int>((ref) => 0);

class OwnerScreen extends ConsumerStatefulWidget {
  const OwnerScreen({super.key});

  @override
  ConsumerState<OwnerScreen> createState() => _OwnerScreenState();
}

class _OwnerScreenState extends ConsumerState<OwnerScreen> {
  String _tab = "orders";
  Map<String, dynamic>? _restaurant;
  List<dynamic> _menuItems = [];
  bool _loading = true;
  String? _error;

  /// The header search box.
  final _searchCtl = TextEditingController();
  String _search = "";
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _reload();
  }

  /// Section switch: fade the new panel in and glide back to the top.
  void _setTab(String key) {
    if (_tab == key) return;
    setState(() => _tab = key);
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: MotionPrefs.gate(context) ? Duration.zero : Motion.base,
        curve: Motion.smooth,
      );
    }
  }

  @override
  void dispose() {
    _searchCtl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The kitchen's name and initial, for the rail and the header.
  String get _restaurantName =>
      (_restaurant?["name"] as String?) ?? "Your restaurant";

  /// "<name> · <tagline>" — the line under the Overview headline.
  String get _restaurantSubtitle {
    final name = _restaurantName;
    final tagline = (_restaurant?["description"] as String?)?.trim();
    if (tagline != null && tagline.isNotEmpty) return "$name · $tagline";
    final cuisine = (_restaurant?["cuisine"] as String?)?.trim();
    if (cuisine != null && cuisine.isNotEmpty) return "$name · $cuisine";
    return name;
  }

  String get _restaurantInitial {
    final name = _restaurantName;
    return name.isEmpty ? "R" : name.characters.first.toUpperCase();
  }

  /// The page name in the breadcrumb.
  String get _pageTitle {
    switch (_tab) {
      case "orders":
        return "Orders";
      case "menu":
        return "Menu";
      case "reviews":
        return "Reviews";
      case "settings":
        return "Settings";
      default:
        return "Overview";
    }
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ApiClient.instance.get(ApiEndpoints.myRestaurant);
      final view = data["restaurant"] as Map;
      setState(() {
        _restaurant = Map<String, dynamic>.from(view);
        _menuItems = (view["menu_items"] as List?) ?? const [];
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e is ApiException ? e.message : "$e";
        _loading = false;
      });
    }
  }

  /// Ends the session; the router guard then returns to /login.
  Future<void> _logout() async {
    await ref.read(authControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    if (user != null && user.role != "restaurant") {
      // Role guard already redirects; show wait state so we never render junk.
      return const LoadingView();
    }
    final pendingOrders = ref.watch(ownerPendingCountProvider);
    final tabDuration = MotionPrefs.gate(context) ? Duration.zero : Motion.base;

    return Scaffold(
      backgroundColor: AppColors.cream,
      // P4: skeleton board while the portal loads (spinner only as fallback
      // for the role-guard path, which should redirect instantly anyway).
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Shimmer(child: ListRowsSkeleton(rows: 5)),
            )
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: ErrorView(
                    error: _error!,
                    onRetry: () => _reload(),
                  ),
                )
              : LayoutBuilder(builder: (context, box) {
                  final wide = box.maxWidth > 860;
                  return Row(
                    children: [
                      if (wide) _rail(),
                      Expanded(
                        child: Column(
                          children: [
                            PortalTopBar(
                              portal: "Restaurant portal",
                              current: _pageTitle,
                              searchHint: "Search orders, dishes, reviews",
                              searchController: _searchCtl,
                              onSearch: (v) => setState(
                                  () => _search = v.trim().toLowerCase()),
                              onClearSearch: () {
                                _searchCtl.clear();
                                setState(() => _search = "");
                              },
                              identityName: _restaurantName,
                              identityInitial: _restaurantInitial,
                              identityColor: AppColors.accentRestaurant,
                              onLogout: _logout,
                            ),
                            // mobile tab switcher
                            if (!wide)
                              Container(
                                color: AppColors.creamDeep,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                child: Row(
                                  children: [
                                    for (final t in const [
                                      ("overview", "Stats"),
                                      ("orders", "Orders"),
                                      ("menu", "Menu"),
                                      ("reviews", "Reviews"),
                                      ("settings", "Settings"),
                                    ])
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 2),
                                          child: PressScale(
                                            onTap: () => _setTab(t.$1),
                                            selected: _tab == t.$1,
                                            child: AnimatedContainer(
                                              duration: tabDuration,
                                              curve: Motion.smooth,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 8),
                                              decoration: BoxDecoration(
                                                color: _tab == t.$1
                                                    ? AppColors.brand
                                                        .withValues(alpha: .10)
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        AppRadius.pill),
                                              ),
                                              child: AnimatedDefaultTextStyle(
                                                duration: tabDuration,
                                                curve: Motion.smooth,
                                                textAlign: TextAlign.center,
                                                style:
                                                    GoogleFonts.plusJakartaSans(
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: _tab == t.$1
                                                            ? AppColors.brand
                                                            : AppColors.muted),
                                                child: FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Text(
                                                    t.$2 +
                                                        (t.$1 == "orders" &&
                                                                pendingOrders >
                                                                    0
                                                            ? " ($pendingOrders)"
                                                            : ""),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    const SizedBox(width: 4),
                                    // §6.2 bell — owner portal (mobile row)
                                    const NotificationsBell(
                                        accent: AppColors.accentRestaurant),
                                  ],
                                ),
                              ),
                            Expanded(
                              child: SingleChildScrollView(
                                controller: _scroll,
                                padding:
                                    const EdgeInsets.fromLTRB(24, 20, 24, 40),
                                // Shared tab transition: fade + slide
                                // (instant under Reduce motion).
                                child: TabSlideFade(
                                  tabKey: "owner-tab-$_tab",
                                  child: _tab == "overview"
                                      ? _OverviewTab(
                                          subtitle: _restaurantSubtitle,
                                          onRefresh: _reload,
                                          onNewDish: () => _setTab("menu"),
                                          onViewOrders: () => _setTab("orders"),
                                        )
                                      : _tab == "orders"
                                          ? _OrdersPortal(
                                              restaurantName:
                                                  _restaurant?["name"]
                                                          as String? ??
                                                      "Your restaurant",
                                              search: _search)
                                          : _tab == "menu"
                                              ? _MenuPortal(
                                                  items: _menuItems,
                                                  search: _search,
                                                  restaurantId:
                                                      (_restaurant?["id"]
                                                                  as num?)
                                                              ?.toInt() ??
                                                          0,
                                                  onChanged: _reload)
                                              : _tab == "reviews"
                                                  ? const _ReviewsTab()
                                                  : _SettingsPortal(
                                                      restaurant: _restaurant ??
                                                          const {},
                                                      onChanged: _reload),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
    );
  }

  /// The dark rail on the left (desktop only).
  Widget _rail() {
    final pending = ref.watch(ownerPendingCountProvider);
    return PortalSidebar(
      portalLabel: "Restaurant portal",
      dotColor: AppColors.accentRestaurant,
      current: _tab,
      identityName: _restaurantName,
      identitySub: "Owner portal",
      identityInitial: _restaurantInitial,
      identityColor: AppColors.accentRestaurant,
      items: [
        const PortalNavItem(
            key: "overview", label: "Overview", icon: Icons.insights_rounded),
        PortalNavItem(
          key: "orders",
          label: "Orders",
          icon: Icons.soup_kitchen_rounded,
          badge: pending > 0 ? "$pending" : null,
        ),
        const PortalNavItem(
            key: "menu", label: "Menu", icon: Icons.restaurant_menu_rounded),
        const PortalNavItem(
            key: "reviews", label: "Reviews", icon: Icons.star_rounded),
        const PortalNavItem(
            key: "settings", label: "Settings", icon: Icons.storefront_rounded),
      ],
      onSelect: _setTab,
      bottom: _openForOrdersCard(),
    );
  }

  /// "Open for orders" - the opening hours and the accepting-orders
  /// switch, at the bottom of the rail.
  Widget _openForOrdersCard() {
    final isOpen = (_restaurant?["is_open"] ?? true) == true;
    final hours = (_restaurant?["opening_hours"] as String?) ?? "";
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(AppRadius.field),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isOpen ? "Open for orders" : "Closed",
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            hours.isEmpty ? "Open every day" : hours,
            maxLines: 3,
            style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: AppColors.darkText.withValues(alpha: .62)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Flexible(
                child: Text(
                  isOpen ? "Accepting orders" : "Not accepting orders",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkText.withValues(alpha: .8)),
                ),
              ),
              const Spacer(),
              Switch.adaptive(
                value: isOpen,
                activeColor: AppColors.successInk,
                onChanged: (value) => _setOpen(value),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Open or close the kitchen for new orders.
  Future<void> _setOpen(bool value) async {
    final id = (_restaurant?["id"] as num?)?.toInt();
    if (id == null) return;
    try {
      await ApiClient.instance
          .patch(ApiEndpoints.restaurant(id), body: {"is_open": value});
      await _reload();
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
}

// =====================================================================
// Incoming orders
// =====================================================================

class _OrdersPortal extends ConsumerStatefulWidget {
  const _OrdersPortal({required this.restaurantName, this.search = ""});

  final String restaurantName;

  /// The top-bar search term ("" when the box is empty). Filters the
  /// loaded board by customer, id, restaurant or dish.
  final String search;

  @override
  ConsumerState<_OrdersPortal> createState() => _OrdersPortalState();
}

class _OrdersPortalState extends ConsumerState<_OrdersPortal> {
  List<OrderModel> _orders = [];
  String? _filter; // null = live ones first
  bool _loading = true;
  String? _error;

  /// Board stays live: polls the kitchen list every 6 s (paused while the
  /// tab/window is hidden). See core/utils/live_poller.dart.
  late final LivePoller _poller = LivePoller(
    () => _load(silent: true),
    interval: const Duration(seconds: 6),
  );

  /// Order ids revealed by the very first load — they never flash.
  final Set<int> _seenIds = {};

  /// Orders that arrived while the screen was open: tinted + "NEW" chip
  /// until they leave the pending/accepted state.
  final Set<int> _flashIds = {};

  @override
  void initState() {
    super.initState();
    _load();
    _poller.start();
  }

  @override
  void dispose() {
    _poller.stop();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final data = await ApiClient.instance.get(ApiEndpoints.orders, query: {
        "page": 1,
        "per_page": 30,
        if (_filter != null) "status": _filter,
      });
      final fresh = [
        for (final e in data["items"] as List? ?? const [])
          OrderModel.fromMap((e as Map).cast<String, dynamic>()),
      ];

      // --- new-order alert ------------------------------------------------
      final justArrived = [
        for (final order in fresh)
          if (!_seenIds.contains(order.id) && order.status == "pending") order,
      ];
      _seenIds.addAll([for (final o in fresh) o.id]);
      Set<int>? flashDelta;
      if (silent && justArrived.isNotEmpty && mounted) {
        // The blink-audio alert (works on web + desktop, silently ignored
        // where haptics/sound aren't available).
        SystemSound.play(SystemSoundType.alert);
        flashDelta = {for (final o in justArrived) o.id};
        final messenger = ScaffoldMessenger.maybeOf(context);
        messenger?.showSnackBar(SnackBar(
          duration: const Duration(seconds: 4),
          content: Text(
            "🔔 New order #${justArrived.first.id} — ${peso(justArrived.first.total)} "
            "· ${justArrived.first.restaurantName}",
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          backgroundColor: AppColors.brand,
          behavior: SnackBarBehavior.floating,
        ));
      }

      if (!mounted) return;
      setState(() {
        _orders = fresh;
        _flashIds.removeAll([for (final o in fresh) o.id]);
        if (flashDelta != null) _flashIds.addAll(flashDelta);
        if (!silent) _loading = false;
      });
      ref.read(ownerPendingCountProvider.notifier).state =
          fresh.where((o) => o.status == "pending").length;
    } catch (e) {
      if (silent) return; // keep the board as-is; next tick retries
      setState(() {
        _error = e is ApiException ? e.message : "$e";
        _loading = false;
      });
    }
  }

  Future<void> _setStatus(OrderModel order, String status,
      {String? note}) async {
    try {
      await ApiClient.instance.patch(ApiEndpoints.orderStatus(order.id), body: {
        "status": status,
        if (note != null && note.isNotEmpty) "note": note,
      });
      await _load(silent: true);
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

  /// Reject-with-reason sheet (P1): pending orders can't silently
  /// disappear — the customer gets the reason in their inbox + timeline.
  Future<void> _rejectSheet(OrderModel order) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _RejectReasonSheet(order: order),
    );
    if (reason == null || reason.isEmpty) return;
    await _setStatus(order, "cancelled", note: reason);
  }

  /// True when the order matches the top-bar search term.
  bool _matchesSearch(OrderModel o, String term) {
    if ("#${o.id}".contains(term)) return true;
    if ((o.customerName ?? "").toLowerCase().contains(term)) return true;
    if (o.restaurantName.toLowerCase().contains(term)) return true;
    for (final item in o.items) {
      if ((item.name ?? "").toLowerCase().contains(term)) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // The top-bar search narrows the loaded board without a re-fetch.
    final shown = widget.search.isEmpty
        ? _orders
        : _orders.where((o) => _matchesSearch(o, widget.search)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ---- header + the mock's own Refresh (no top-bar refresh) -----
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Incoming orders",
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02)),
                  SizedBox(height: 4),
                  Text("Accept, cook, and send them to the riders.",
                      style: TextStyle(fontSize: 13.5, color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 16),
            CabagoButton(
              label: "Refresh",
              style: CabagoButtonStyle.ghost,
              icon: Icons.refresh_rounded,
              onPressed: _loading ? null : () => _load(),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (key, label) in const [
              (null, "All"),
              ("pending", "Pending"),
              ("accepted", "Accepted"),
              ("preparing", "Cooking"),
              ("ready_for_pickup", "Ready"),
              ("out_for_delivery", "On the way"),
              ("delivered", "Delivered"),
            ])
              CravingChip(
                label: label,
                icon: "",
                selected: _filter == key,
                onTap: () {
                  setState(() => _filter = key);
                  _load();
                },
              ),
          ],
        ),
        const SizedBox(height: 18),
        if (_loading)
          const PanelSkeleton()
        else if (_error != null)
          Text(_error!,
              style: const TextStyle(fontSize: 13, color: AppColors.errorInk))
        else if (shown.isEmpty)
          const EmptyView(
            icon: Icons.pending_actions_rounded,
            title: "No orders in this view",
            message: "They'll appear the moment a customer checks out.",
            compact: true,
          )
        else
          ...shown.map((order) => _OwnerOrderCard(
                order: order,
                highlight: _flashIds.contains(order.id),
                onAdvance: () => _setStatus(
                  order,
                  OrderStatusMeta.nextStatus(
                              OrderStatus.from(order.status), "restaurant")
                          ?.apiValue ??
                      "",
                ),
                onCancel: () =>
                    OrderStatus.from(order.status) == OrderStatus.pending
                        ? _rejectSheet(order)
                        : _setStatus(order, "cancelled",
                            note: "Cancelled by the restaurant."),
              )),
      ],
    );
  }
}

class _OwnerOrderCard extends StatelessWidget {
  const _OwnerOrderCard({
    required this.order,
    required this.onAdvance,
    required this.onCancel,
    this.highlight = false,
  });

  final OrderModel order;
  final VoidCallback onAdvance;
  final VoidCallback onCancel;

  /// True when the order just arrived (polling alert) — tinted border +
  /// "NEW" chip until the kitchen acts on it.
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final status = OrderStatus.from(order.status);
    final next = OrderStatusMeta.nextStatus(status, "restaurant");
    final canCancel = OrderStatusMeta.canCancel(status, "restaurant") &&
        status != OrderStatus.cancelled;

    // The kitchen knows the customer by name (or, for a guest order, by the
    // first letter of whatever we have) — the mock shows it in an avatar.
    final customer = (order.customerName ?? "").trim();
    final initial =
        customer.isEmpty ? "#" : customer.characters.first.toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
            color: highlight || status == OrderStatus.pending
                ? AppColors.brandLine
                : AppColors.line,
            width: highlight ? 1.6 : 1),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---- who + status + total (mock) ------------------------------
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                    color: AppColors.brandSoft, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text(initial,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brand)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            "#${order.id}"
                            "${customer.isEmpty ? "" : " · $customer"}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (highlight) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.brand,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text("NEW",
                                style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    letterSpacing: .5)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      order.address?.oneLine ??
                          "Delivery address appears on the order.",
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
                  Text(peso(order.total),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          // ---- the bag (mock's cream box) -------------------------------
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final item in order.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      "${item.name ?? "Item"} ×${item.quantity}",
                      style: const TextStyle(fontSize: 13.5, height: 1.45),
                    ),
                  ),
                if (order.customerNote != null &&
                    order.customerNote!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text("Note: ${order.customerNote}",
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                          color: AppColors.inkSoft,
                          height: 1.45)),
                ],
                // --- IT 107 system field: food-safety warning -------------
                // The customer told us at registration that they cannot eat
                // something. The kitchen must see it before it cooks.
                if (order.customerContext.hasAllergies)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(Icons.warning_amber_rounded,
                              size: 15, color: AppColors.errorInk),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            "Allergy warning: "
                            "${order.customerContext.allergies}",
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.errorInk,
                                height: 1.45),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (status == OrderStatus.pending && order.acceptBy != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                  "Auto-cancels at ${formatClock(order.acceptBy)}"
                  " if it isn't accepted",
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.errorInk)),
            ),
          if (next != null || canCancel) ...[
            const SizedBox(height: 14),
            // ---- actions (mock: the primary move on the left) ----------
            // A Wrap so a long label ("Mark ready for pickup") stacks under
            // the primary move on a phone instead of running off the card.
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (next != null)
                  CabagoButton(
                    label: next == OrderStatus.accepted
                        ? "Accept order"
                        : next == OrderStatus.readyForPickup
                            ? "Mark ready for pickup"
                            : next.label,
                    small: true,
                    onPressed: onAdvance,
                  ),
                if (canCancel)
                  CabagoButton(
                    label: status == OrderStatus.pending
                        ? "Reject order"
                        : "Cancel",
                    style: status == OrderStatus.pending
                        ? CabagoButtonStyle.dangerGhost
                        : CabagoButtonStyle.ghost,
                    small: true,
                    onPressed: onCancel,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Bottom sheet for rejecting a pending order with a reason (P1).
/// Chips fill the note field; "Other" leaves it free-form. Popping with
/// empty text means "dismissed — no action".
class _RejectReasonSheet extends StatefulWidget {
  const _RejectReasonSheet({required this.order});

  final OrderModel order;

  static const List<String> _chips = [
    "Out of stock",
    "Too busy right now",
    "Closing soon",
    "Other…",
  ];

  @override
  State<_RejectReasonSheet> createState() => _RejectReasonSheetState();
}

class _RejectReasonSheetState extends State<_RejectReasonSheet> {
  String? _selected;
  final _otherController = TextEditingController();

  @override
  void dispose() {
    _otherController.dispose();
    super.dispose();
  }

  void _pop() {
    final reason =
        _selected == "Other…" ? _otherController.text.trim() : _selected ?? "";
    if (reason.isEmpty) {
      Navigator.of(context).pop(); // dismissed
    } else {
      Navigator.of(context).pop(reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reasonReady = _selected != null &&
        (_selected != "Other…" || _otherController.text.trim().isNotEmpty);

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
          Text("Reject order #${widget.order.id}",
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            "The customer is told why, in their inbox and order timeline.",
            style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final chip in _RejectReasonSheet._chips)
                GestureDetector(
                  onTap: () => setState(() => _selected = chip),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: _selected == chip
                          ? AppColors.brand
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: _selected == chip
                              ? AppColors.brand
                              : AppColors.line),
                    ),
                    child: Text(chip,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _selected == chip
                              ? Colors.white
                              : AppColors.inkSoft,
                        )),
                  ),
                ),
            ],
          ),
          if (_selected == "Other…") ...[
            const SizedBox(height: 12),
            TextField(
              controller: _otherController,
              autofocus: true,
              maxLines: 2,
              maxLength: 200,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: "Tell the customer what happened…",
                counterText: "",
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text("Never mind"),
              ),
              const SizedBox(width: 8),
              CabagoButton(
                label: "Reject order",
                style: CabagoButtonStyle.dangerGhost,
                small: true,
                onPressed: reasonReady ? _pop : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// Menu management
// =====================================================================

class _MenuPortal extends StatelessWidget {
  const _MenuPortal({
    required this.items,
    required this.restaurantId,
    required this.onChanged,
    this.search = "",
  });

  final List<dynamic> items;
  final int restaurantId;
  final VoidCallback onChanged;

  /// The top-bar search term — filters the dish list by name/description.
  final String search;

  Future<void> _toggle(int id, bool available, BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ApiClient.instance.patch(ApiEndpoints.menuItemAvailability(id),
          body: {"is_available": available});
      onChanged();
    } catch (e) {
      showOwnerSnack(messenger, e);
    }
  }

  Future<void> _delete(int id, BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ApiClient.instance.delete(ApiEndpoints.menuItem(id));
      onChanged();
    } catch (e) {
      showOwnerSnack(messenger, e);
    }
  }

  Future<void> _openEditor(BuildContext context, MenuItem? existing) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (ctx) =>
          _MenuItemDialog(restaurantId: restaurantId, existing: existing),
    );
    if (changed == true) onChanged();
  }

  void showOwnerSnack(ScaffoldMessengerState messenger, Object e) {
    messenger.showSnackBar(SnackBar(
      content: Text(e is ApiException ? e.message : "$e",
          style: const TextStyle(fontSize: 13)),
      backgroundColor: AppColors.errorInk,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final all = [
      for (final raw in items)
        MenuItem.fromMap((raw as Map).cast<String, dynamic>()),
    ];
    final dishes = search.isEmpty
        ? all
        : [
            for (final d in all)
              if (d.name.toLowerCase().contains(search) ||
                  (d.description ?? "").toLowerCase().contains(search))
                d,
          ];
    final live = dishes.where((d) => d.isAvailable).length;

    return LayoutBuilder(builder: (context, box) {
      final narrow = box.maxWidth < 700;
      final heading = const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Your dishes",
              style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.03,
                  height: 1.14)),
          SizedBox(height: 6),
          Text("Mark things off when the kitchen runs dry.",
              style: TextStyle(fontSize: 13.5, color: AppColors.muted)),
        ],
      );
      final newDish = CabagoButton(
        label: "New dish",
        icon: Icons.add_rounded,
        onPressed: () => _openEditor(context, null),
      );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PortalEyebrow("Menu"),
          const SizedBox(height: 8),
          if (narrow) ...[
            heading,
            const SizedBox(height: 14),
            newDish,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: heading),
                const SizedBox(width: 16),
                newDish,
              ],
            ),
          const SizedBox(height: 20),
          if (dishes.isEmpty)
            const EmptyView(
              icon: Icons.restaurant_menu_rounded,
              title: "No dishes yet",
              message: "Add your first dish and it goes live instantly.",
              compact: true,
            )
          else
            _OverviewCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text("Dishes",
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w800)),
                      ),
                      _SoftPill("$live live"),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < dishes.length; i++) ...[
                    if (i > 0) const Divider(height: 1, color: AppColors.line),
                    _DishRow(
                      dish: dishes[i],
                      narrow: narrow,
                      onToggle: (v) => _toggle(dishes[i].id, v, context),
                      onEdit: () => _openEditor(context, dishes[i]),
                      onDelete: () => _delete(dishes[i].id, context),
                    ),
                  ],
                ],
              ),
            ),
        ],
      );
    });
  }
}

/// One dish line in the owner's menu card (restaurant/03-menu.png).
class _DishRow extends StatelessWidget {
  const _DishRow({
    required this.dish,
    required this.narrow,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final MenuItem dish;
  final bool narrow;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tag = (dish.tag ?? "").trim();
    final meta = [
      if ((dish.description ?? "").trim().isNotEmpty) dish.description!.trim(),
      if (dish.calories != null) "${dish.calories} cal",
    ].join(" · ");

    final identity = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 56,
          height: 56,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: FoodImage(url: dish.imageUrl),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // name + its tag pill wrap together on a narrow card
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(dish.name,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800)),
                  if (tag.isNotEmpty || dish.isBestseller)
                    _SoftPill(
                        (tag.isNotEmpty ? tag : "Bestseller").toUpperCase()),
                ],
              ),
              if (meta.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(meta,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12.5, color: AppColors.muted)),
                ),
            ],
          ),
        ),
      ],
    );

    final controls = Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(pesoCompact(dish.price),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.scale(
              scale: 0.9,
              child: Switch(
                value: dish.isAvailable,
                activeThumbColor: AppColors.brand,
                onChanged: onToggle,
              ),
            ),
            Text(dish.isAvailable ? "Available" : "Out of stock",
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted)),
          ],
        ),
        CabagoButton(
          label: "Edit",
          style: CabagoButtonStyle.ghost,
          small: true,
          onPressed: onEdit,
        ),
        IconButton(
          onPressed: onDelete,
          iconSize: 17,
          tooltip: "Remove dish",
          icon:
              const Icon(Icons.delete_outline_rounded, color: AppColors.muted),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [identity, const SizedBox(height: 12), controls],
            )
          : Row(
              children: [
                Expanded(child: identity),
                const SizedBox(width: 16),
                controls,
              ],
            ),
    );
  }
}

class _MenuItemDialog extends StatefulWidget {
  const _MenuItemDialog({required this.restaurantId, required this.existing});

  final int restaurantId;
  final MenuItem? existing;

  @override
  State<_MenuItemDialog> createState() => _MenuItemDialogState();
}

class _MenuItemDialogState extends State<_MenuItemDialog> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _price;
  late final TextEditingController _tag;

  // P5: uploaded dish photo — kept separate from the text fields so an
  // unchanged image never re-sends image_url on edit.
  String? _imageUrl;
  bool _uploadingImg = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.existing?.name ?? "");
    _description =
        TextEditingController(text: widget.existing?.description ?? "");
    _price = TextEditingController(
        text:
            widget.existing == null ? "" : (widget.existing!.price.toString()));
    _tag = TextEditingController(text: widget.existing?.tag ?? "");
    _imageUrl = widget.existing?.imageUrl;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _tag.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (Validators.notEmpty(_name.text, "Dish name", min: 2) != null ||
        Validators.menuPrice(_price.text) != null) {
      return;
    }
    final body = {
      "name": _name.text.trim(),
      "description": _description.text.trim(),
      "price": double.tryParse(_price.text.trim().replaceFirst("₱", "")) ?? 0,
      if (_tag.text.trim().isNotEmpty) "tag": _tag.text.trim(),
      // P5: only send when a fresh upload replaced the old image.
      if (_imageUrl != null && _imageUrl != widget.existing?.imageUrl)
        "image_url": _imageUrl,
    };
    try {
      if (widget.existing == null) {
        await ApiClient.instance.post(ApiEndpoints.menuItems,
            body: {...body, "restaurant_id": widget.restaurantId});
      } else {
        await ApiClient.instance
            .patch(ApiEndpoints.menuItem(widget.existing!.id), body: body);
      }
      if (mounted) Navigator.pop(context, true);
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
  }

  /// P5: pick → POST /uploads (menu_items) → hold the URL for _save().
  Future<void> _uploadImg() async {
    setState(() => _uploadingImg = true);
    try {
      final url = await pickAndUploadImage(folder: "menu_items");
      if (url != null) setState(() => _imageUrl = url);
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
    if (mounted) setState(() => _uploadingImg = false);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.existing == null ? "New dish" : "Edit dish",
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.02)),
              const SizedBox(height: 18),
              _Field(
                  controller: _name,
                  label: "Dish name",
                  hint: "Salmon sunshine bowl"),
              const SizedBox(height: 14),
              _Field(
                  controller: _description,
                  label: "Description",
                  hint: "Lemon rice · citrus glaze · 620 cal",
                  maxLines: 4),
              const SizedBox(height: 14),
              _priceAndTag(),
              const SizedBox(height: 14),
              const Text("Photo",
                  style:
                      TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              // P5: dish photo — preview + picker.
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: FoodImage(url: _imageUrl, width: 72, height: 72),
                  ),
                  const SizedBox(width: 14),
                  CabagoButton(
                    label: _uploadingImg
                        ? "Uploading…"
                        : (_imageUrl == null ? "Add photo" : "Change photo"),
                    style: CabagoButtonStyle.ghost,
                    small: true,
                    icon: Icons.photo_camera_rounded,
                    onPressed: _uploadingImg ? null : _uploadImg,
                  ),
                ],
              ),
              const SizedBox(height: 22),
              _footer(),
            ],
          ),
        ),
      ),
    );
  }

  /// Price and tag sit side by side, and stack on a narrow dialog.
  Widget _priceAndTag() {
    final price = _Field(
        controller: _price,
        label: "Price (₱, optional)",
        hint: "245",
        isNumber: true);
    final tag = _Field(
        controller: _tag, label: "Tag pill (optional)", hint: "BESTSELLER");
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 380) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [price, const SizedBox(height: 14), tag],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: price),
          const SizedBox(width: 14),
          Expanded(child: tag),
        ],
      );
    });
  }

  Widget _footer() {
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 10,
      runSpacing: 10,
      children: [
        CabagoButton(
          label: "Cancel",
          style: CabagoButtonStyle.ghost,
          onPressed: () => Navigator.pop(context, false),
        ),
        CabagoButton(label: "Save dish", onPressed: _save),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    required this.hint,
    this.isNumber = false,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final bool isNumber;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The mock puts a bold label above a plain bordered field.
        Text(label,
            style:
                const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: isNumber ? TextInputType.number : null,
          maxLines: maxLines,
          style: const TextStyle(fontSize: 13.5),
          decoration: InputDecoration(
            hintText: hint,
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            hintStyle: const TextStyle(color: AppColors.muted, fontSize: 13.5),
            border: _border(),
            enabledBorder: _border(),
            focusedBorder: _border(color: AppColors.brand),
          ),
        ),
      ],
    );
  }

  OutlineInputBorder _border({Color color = AppColors.line}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.field),
      borderSide: BorderSide(color: color),
    );
  }
}

// =====================================================================
// Settings
// =====================================================================

class _SettingsPortal extends ConsumerStatefulWidget {
  const _SettingsPortal({required this.restaurant, required this.onChanged});

  final Map<String, dynamic> restaurant;
  final VoidCallback onChanged;

  @override
  ConsumerState<_SettingsPortal> createState() => _SettingsPortalState();
}

class _SettingsPortalState extends ConsumerState<_SettingsPortal> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _deliveryFee;
  late final TextEditingController _timeMin;
  late final TextEditingController _timeMax;
  late final TextEditingController _opens;
  late final TextEditingController _closes;

  /// The part of `opening_hours` before the clock window, e.g.
  /// "Open every day ·" — kept so saving the two times doesn't drop it.
  String _hoursPrefix = "";
  bool _saving = false;
  String? _msg;
  bool _isErr = false;
  bool get _isOpen => (widget.restaurant["is_open"] ?? true) == true;

  // P5: busy-mode buffer (0–180 min, backend validates the range).
  int _busy = 0;

  // P5: photo upload feedback (its own card, so its own message row).
  bool _uploadingPhoto = false;
  String? _photoMsg;
  bool _photoErr = false;

  // P5: per-card messages for the hours and busy-mode saves (each card
  // shows its own feedback so "Saved." never lands in the wrong place).
  String? _hoursMsg;
  bool _hoursErr = false;
  String? _busyMsg;
  bool _busyErr = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.restaurant["name"] ?? "");
    _description =
        TextEditingController(text: widget.restaurant["description"] ?? "");
    _deliveryFee = TextEditingController(
        text: "${(widget.restaurant["delivery_fee"] ?? 0)}");
    _timeMin = TextEditingController(
        text: "${widget.restaurant["delivery_time_min"] ?? 20}");
    _timeMax = TextEditingController(
        text: "${widget.restaurant["delivery_time_max"] ?? 40}");
    final rawHours =
        (widget.restaurant["opening_hours"] as String? ?? "").trim();
    final times = RegExp(r"\d{1,2}:\d{2}\s*(?:AM|PM)", caseSensitive: false)
        .allMatches(rawHours)
        .toList();
    if (times.length >= 2) {
      _hoursPrefix = rawHours.substring(0, times[0].start).trim();
      _opens = TextEditingController(text: times[0].group(0)!.trim());
      _closes = TextEditingController(text: times[1].group(0)!.trim());
    } else {
      // Nothing to split — keep the whole line in "Opens".
      _hoursPrefix = "";
      _opens = TextEditingController(text: rawHours);
      _closes = TextEditingController();
    }
    _busy = ((widget.restaurant["busy_extra_minutes"] ?? 0) as num).toInt();
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _deliveryFee.dispose();
    _timeMin.dispose();
    _timeMax.dispose();
    _opens.dispose();
    _closes.dispose();
    super.dispose();
  }

  Future<void> _patch(Map<String, dynamic> body,
      {void Function(String msg, bool isErr)? onDone}) async {
    final id = (widget.restaurant["id"] as num).toInt();
    setState(() {
      _saving = true;
      _msg = null;
    });
    try {
      await ApiClient.instance.patch(ApiEndpoints.restaurant(id), body: body);
      widget.onChanged();
      setState(() {
        _isErr = false;
        _msg = "Saved.";
      });
      onDone?.call("Saved.", false);
    } catch (e) {
      final m = e is ApiException ? e.message : "$e";
      setState(() {
        _isErr = true;
        _msg = m;
      });
      onDone?.call(m, true);
    }
    if (mounted) setState(() => _saving = false);
  }

  /// P5 photo flow: pick → POST /uploads → PATCH image_url.
  Future<void> _uploadPhoto() async {
    setState(() {
      _uploadingPhoto = true;
      _photoMsg = null;
    });
    try {
      final url = await pickAndUploadImage(folder: "restaurants");
      if (url == null) {
        // Picker cancelled — no message, no state change needed.
        return;
      }
      await _patch({"image_url": url},
          onDone: (m, e) => setState(() {
                _photoMsg = m;
                _photoErr = e;
              }));
    } catch (e) {
      if (mounted) {
        setState(() {
          _photoMsg = e is ApiException ? e.message : "$e";
          _photoErr = true;
        });
      }
    }
    if (mounted) setState(() => _uploadingPhoto = false);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final narrow = box.maxWidth < 700;
      final heading = const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Storefront settings",
              style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.03,
                  height: 1.14)),
          SizedBox(height: 6),
          Text("Shown to customers before they order.",
              style: TextStyle(fontSize: 13.5, color: AppColors.muted)),
        ],
      );
      final saveStorefront = CabagoButton(
        label: _saving ? "Saving…" : "Save storefront",
        onPressed: _saving ? null : _saveStorefront,
      );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PortalEyebrow("Settings"),
          const SizedBox(height: 8),
          if (narrow) ...[
            heading,
            const SizedBox(height: 14),
            saveStorefront,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: heading),
                const SizedBox(width: 16),
                saveStorefront,
              ],
            ),
          const SizedBox(height: 20),
          _OverviewCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Storefront",
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                _photoRow(),
                const SizedBox(height: 16),
                _Field(
                    controller: _name,
                    label: "Restaurant name",
                    hint: "The Good Bowl"),
                const SizedBox(height: 14),
                _Field(
                    controller: _description,
                    label: "Description",
                    hint: "Healthy bowls and feel-good food",
                    maxLines: 4),
                const SizedBox(height: 14),
                _feeRow(narrow),
                if (_msg != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_msg!,
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _isErr
                                ? AppColors.errorInk
                                : AppColors.successInk)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _hoursCard(narrow),
          const SizedBox(height: 14),
          _kitchenCard(),
        ],
      );
    });
  }

  /// The card photo: preview, then the picker and its guidance.
  Widget _photoRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: FoodImage(
            url: widget.restaurant["image_url"] as String?,
            width: 96,
            height: 96,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CabagoButton(
                label: _uploadingPhoto ? "Uploading…" : "Upload photo",
                style: CabagoButtonStyle.ghost,
                small: true,
                onPressed: _uploadingPhoto ? null : _uploadPhoto,
              ),
              const SizedBox(height: 10),
              const Text(
                  "The card photo in the discover grid — JPG, PNG or WEBP, up to 5 MB.",
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
              if (_photoMsg != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_photoMsg!,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _photoErr
                              ? AppColors.errorInk
                              : AppColors.successInk)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Price and the two ETA bounds; they stack on a narrow page.
  Widget _feeRow(bool narrow) {
    final fee = _Field(
        controller: _deliveryFee,
        label: "Delivery fee (₱)",
        hint: "0 = free",
        isNumber: true);
    final min = _Field(
        controller: _timeMin, label: "ETA min", hint: "20", isNumber: true);
    final max = _Field(
        controller: _timeMax, label: "ETA max", hint: "40", isNumber: true);
    if (narrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          fee,
          const SizedBox(height: 14),
          min,
          const SizedBox(height: 14),
          max,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: fee),
        const SizedBox(width: 14),
        Expanded(child: min),
        const SizedBox(width: 14),
        Expanded(child: max),
      ],
    );
  }

  /// Opening hours, split into the two clock fields the mock shows.
  Widget _hoursCard(bool narrow) {
    final opens =
        _Field(controller: _opens, label: "Opens", hint: "e.g. 9:00 AM");
    final closes =
        _Field(controller: _closes, label: "Closes", hint: "e.g. 9:00 PM");
    return _OverviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text("Storefront hours",
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              CabagoButton(
                label: _saving ? "Saving…" : "Save hours",
                style: CabagoButtonStyle.ghost,
                small: true,
                onPressed: _saving ? null : _saveHours,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (narrow) ...[
            opens,
            const SizedBox(height: 14),
            closes,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: opens),
                const SizedBox(width: 14),
                Expanded(child: closes),
              ],
            ),
          if (_hoursMsg != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_hoursMsg!,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _hoursErr
                          ? AppColors.errorInk
                          : AppColors.successInk)),
            ),
        ],
      ),
    );
  }

  /// The two switches that govern the kitchen.
  Widget _kitchenCard() {
    return _OverviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Kitchen controls",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          _SwitchRow(
            title: "Open for orders",
            sub: "Close it whenever the kitchen needs to catch up.",
            value: _isOpen,
            accent: AppColors.successInk,
            onChanged: (v) => _patch({"is_open": v}),
          ),
          const Divider(height: 26, color: AppColors.line),
          _SwitchRow(
            title: "Busy mode",
            sub: "Adds a buffer to every delivery estimate while the kitchen "
                "is slammed.",
            value: _busy > 0,
            onChanged: (v) {
              setState(() => _busy = v ? (_busy > 0 ? _busy : 20) : 0);
              _patch({"busy_extra_minutes": _busy},
                  onDone: (m, e) => setState(() {
                        _busyMsg = m;
                        _busyErr = e;
                      }));
            },
          ),
          if (_busy > 0) ...[
            const SizedBox(height: 4),
            Slider(
              value: _busy.clamp(0, 180).toDouble(),
              min: 0,
              max: 180,
              divisions: 12,
              label: "+$_busy min",
              activeColor: AppColors.brand,
              inactiveColor: AppColors.creamDeep,
              onChanged: (v) => setState(() => _busy = v.round()),
              onChangeEnd: (v) => _patch({"busy_extra_minutes": _busy},
                  onDone: (m, e) => setState(() {
                        _busyMsg = m;
                        _busyErr = e;
                      })),
            ),
          ],
          if (_busyMsg != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(_busyMsg!,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _busyErr
                          ? AppColors.errorInk
                          : AppColors.successInk)),
            ),
        ],
      ),
    );
  }

  void _saveStorefront() {
    _patch({
      "name": _name.text.trim(),
      "description": _description.text.trim(),
      "delivery_fee": double.tryParse(_deliveryFee.text.trim()) ?? 0,
      "delivery_time_min": int.tryParse(_timeMin.text.trim()) ?? 20,
      "delivery_time_max": int.tryParse(_timeMax.text.trim()) ?? 40,
    });
  }

  void _saveHours() {
    _patch({"opening_hours": _composeHours()},
        onDone: (m, e) => setState(() {
              _hoursMsg = m;
              _hoursErr = e;
            }));
  }

  /// Rebuilds the stored hours line from the two clock fields.
  String _composeHours() {
    final opens = _opens.text.trim();
    final closes = _closes.text.trim();
    if (opens.isEmpty && closes.isEmpty) return "";
    final window = closes.isEmpty ? opens : "$opens – $closes";
    return _hoursPrefix.isEmpty ? window : "$_hoursPrefix $window";
  }
}

/// A settings row: title + explanation on the left, a switch on the right
/// (the "Kitchen controls" card in restaurant/06-settings.png).
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.sub,
    required this.value,
    required this.onChanged,
    this.accent,
  });

  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(sub,
                  style:
                      const TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Switch(
          value: value,
          activeThumbColor: accent ?? AppColors.brand,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

// =====================================================================
// Overview — owner dashboard numbers (P3)
// =====================================================================

class _OverviewTab extends StatefulWidget {
  const _OverviewTab({
    required this.subtitle,
    required this.onRefresh,
    required this.onNewDish,
    required this.onViewOrders,
  });

  /// "<name> · <tagline>" under the headline.
  final String subtitle;

  /// Reload the shell's own restaurant copy (name, hours, menu).
  final Future<void> Function() onRefresh;

  final VoidCallback onNewDish;
  final VoidCallback onViewOrders;

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  Map<String, dynamic>? _stats;
  List<OrderModel> _incoming = [];
  bool _loading = true;
  bool _refreshing = false;
  String? _error;

  /// Quiet refresh every 12 s — the tiles stay current while the
  /// kitchen keeps working (paused when the tab/window is hidden).
  late final LivePoller _poller = LivePoller(
    () => _load(silent: true),
    interval: const Duration(seconds: 12),
  );

  @override
  void initState() {
    super.initState();
    _load();
    _poller.start();
  }

  @override
  void dispose() {
    _poller.stop();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait([
        ApiClient.instance.get(ApiEndpoints.myRestaurantStats),
        // A few recent orders feed the "Incoming orders" card.
        ApiClient.instance
            .get(ApiEndpoints.orders, query: {"page": 1, "per_page": 6}),
      ]);
      if (!mounted) return;
      final orders = [
        for (final e in (results[1]["items"] as List? ?? const []))
          OrderModel.fromMap((e as Map).cast<String, dynamic>()),
      ];
      setState(() {
        _stats = Map<String, dynamic>.from(results[0] as Map);
        // "Incoming" means still in the kitchen → the plate is on it.
        _incoming = [
          for (final o in orders)
            if (o.isCancellableFlow) o,
        ].take(3).toList();
        _loading = false;
      });
    } catch (e) {
      if (silent) return; // keep last good numbers; next tick retries
      setState(() {
        _error = e is ApiException ? e.message : "$e";
        _loading = false;
      });
    }
  }

  /// The header's Refresh: the shell's restaurant copy + these numbers.
  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    await widget.onRefresh();
    await _load(silent: true);
    if (mounted) setState(() => _refreshing = false);
  }

  int _num(String key) => (_stats?[key] as num?)?.toInt() ?? 0;

  // The legend groups the kitchen's statuses the way the mock does.
  List<(String, Color, int)> get _mix => [
        ("Pending", AppColors.statusPending, _num("pending")),
        (
          "Cooking",
          AppColors.statusPreparing,
          _num("accepted") + _num("preparing") + _num("ready_for_pickup")
        ),
        ("On the way", AppColors.accentRider, _num("out_for_delivery")),
        ("Delivered", AppColors.statusDelivered, _num("delivered")),
        ("Cancelled", AppColors.statusCancelled, _num("cancelled")),
      ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PortalEyebrow("Restaurant portal"),
        const SizedBox(height: 8),
        _header(),
        const SizedBox(height: 20),
        if (_loading)
          const PanelSkeleton()
        else if (_error != null)
          Text(_error!,
              style: const TextStyle(fontSize: 13, color: AppColors.errorInk))
        else ...[
          _statRow(),
          const SizedBox(height: 14),
          _weekAndMix(),
          const SizedBox(height: 14),
          _incomingAndMenu(),
        ],
      ],
    );
  }

  // ---- headline + the page's own Refresh / New dish ------------------
  Widget _header() {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("How the kitchen is doing, at a glance",
            style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.03,
                height: 1.15)),
        const SizedBox(height: 6),
        Text(widget.subtitle,
            style: const TextStyle(fontSize: 13.5, color: AppColors.muted)),
      ],
    );
    final actions = Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        CabagoButton(
          label: "Refresh",
          style: CabagoButtonStyle.ghost,
          icon: Icons.refresh_rounded,
          onPressed: _refreshing ? null : _refresh,
        ),
        CabagoButton(label: "New dish", onPressed: widget.onNewDish),
      ],
    );
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 720) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [heading, const SizedBox(height: 14), actions],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: heading),
          const SizedBox(width: 16),
          actions,
        ],
      );
    });
  }

  // ---- the four stat cards ------------------------------------------
  Widget _statRow() {
    final cards = <Widget>[
      _OverviewStat(
        icon: Icons.receipt_long_rounded,
        value: "${_num("today_orders")}",
        label: "Orders today",
        sub: "${_num("open_orders")} still open",
        surface: AppColors.brandSoft,
        valueColor: AppColors.brand,
        iconBg: Colors.white.withValues(alpha: .6),
        border: false,
      ),
      _OverviewStat(
        icon: Icons.payments_rounded,
        value: peso(_num("revenue").toDouble()),
        label: "Delivered revenue",
        sub: "All delivered orders",
        surface: AppColors.dark,
        valueColor: Colors.white,
        labelColor: Colors.white,
        subColor: AppColors.darkText,
        iconBg: Colors.white.withValues(alpha: .1),
        iconFg: Colors.white,
        border: false,
      ),
      _OverviewStat(
        icon: Icons.star_rounded,
        value:
            "${(_stats?["rating"] as num?)?.toDouble().toStringAsFixed(1) ?? "0.0"} ★",
        label: "Rating",
        sub: "From ${_num("rating_count")} reviews",
      ),
      _OverviewStat(
        icon: Icons.notifications_active_rounded,
        value: "${_num("needs_accept")}",
        label: "Needs you",
        sub: "Incoming orders waiting",
      ),
    ];
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final cols = w >= 880 ? 4 : (w >= 440 ? 2 : 1);
      const gap = 14.0;
      final cardW = (w - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final card in cards) SizedBox(width: cardW, child: card),
        ],
      );
    });
  }

  // ---- "Orders this week" + "Order status mix" ----------------------
  Widget _weekAndMix() {
    final week = [
      for (final v in (_stats?["week"] as List? ?? const []))
        (v as num?)?.toInt() ?? 0,
    ];
    while (week.length < 7) {
      week.add(0);
    }
    var peak = 1;
    for (final v in week) {
      if (v > peak) peak = v;
    }
    final todayIndex = DateTime.now().weekday - 1; // Mon = 0
    const dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

    final weekCard = _OverviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text("Orders this week",
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              _SoftPill("${_num("today_orders")} today"),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 148,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          height: 6 + (week[i] / peak) * 108,
                          margin: const EdgeInsets.symmetric(horizontal: 5),
                          decoration: BoxDecoration(
                            color: i == todayIndex
                                ? AppColors.brand
                                : AppColors.brandSoft,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(8),
                              bottom: Radius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(i == todayIndex ? "Today" : dayNames[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: i == todayIndex
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: i == todayIndex
                                    ? AppColors.brand
                                    : AppColors.muted)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    final mixCard = _OverviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Order status mix",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          _MixBar(mix: _mix, total: _num("orders")),
          const SizedBox(height: 16),
          for (final (label, color, count) in _mix)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.inkSoft)),
                  ),
                  Text("$count",
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
        ],
      ),
    );

    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 880) {
        return Column(
          children: [weekCard, const SizedBox(height: 14), mixCard],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: weekCard),
          const SizedBox(width: 14),
          Expanded(flex: 2, child: mixCard),
        ],
      );
    });
  }

  // ---- "Incoming orders" + "Menu health" ----------------------------
  Widget _incomingAndMenu() {
    final incoming = _OverviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text("Incoming orders",
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              LinkArrow(label: "View all", onPressed: widget.onViewOrders),
            ],
          ),
          const SizedBox(height: 8),
          if (_incoming.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8, bottom: 4),
              child: Text("No incoming orders right now.",
                  style: TextStyle(fontSize: 13, color: AppColors.muted)),
            )
          else
            for (var i = 0; i < _incoming.length; i++) ...[
              if (i > 0) const Divider(height: 22, color: AppColors.line),
              _IncomingRow(order: _incoming[i]),
            ],
        ],
      ),
    );

    final menu = _OverviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Menu health",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          _MenuHealthRow(
            label: "Live dishes",
            sub: "Shown to customers",
            value: "${_num("menu_items") - _num("unavailable_items")}",
          ),
          const Divider(height: 22, color: AppColors.line),
          _MenuHealthRow(
            label: "Out of stock",
            sub: "Mark things off when the kitchen runs dry.",
            value: "${_num("unavailable_items")}",
          ),
          const Divider(height: 22, color: AppColors.line),
          _MenuHealthRow(
            label: "Missing photos",
            sub: "Dishes without a photo sell less.",
            value: "${_num("missing_photos")}",
          ),
        ],
      ),
    );

    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 880) {
        return Column(
          children: [incoming, const SizedBox(height: 14), menu],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: incoming),
          const SizedBox(width: 14),
          Expanded(flex: 2, child: menu),
        ],
      );
    });
  }
}

/// A white panel: the standard card the overview is built from.
class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.soft,
      ),
      child: child,
    );
  }
}

/// One of the four dashboard numbers (mock: icon chip, big value, label,
/// muted sub-line). `surface` flips it to the cream or the dark card.
class _OverviewStat extends StatelessWidget {
  const _OverviewStat({
    required this.icon,
    required this.value,
    required this.label,
    this.sub,
    this.surface = Colors.white,
    this.valueColor = AppColors.ink,
    this.labelColor,
    this.subColor,
    this.iconBg = AppColors.brandSoft,
    this.iconFg = AppColors.brand,
    this.border = true,
  });

  final IconData icon;
  final String value;
  final String label;
  final String? sub;
  final Color surface;
  final Color valueColor;
  final Color? labelColor;
  final Color? subColor;
  final Color iconBg;
  final Color iconFg;
  final bool border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: border ? Border.all(color: AppColors.line) : null,
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 18, color: iconFg),
          ),
          const SizedBox(height: 14),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  letterSpacing: -0.02,
                  color: valueColor)),
          const SizedBox(height: 6),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: labelColor ?? AppColors.ink)),
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(sub!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, color: subColor ?? AppColors.muted)),
            ),
        ],
      ),
    );
  }
}

/// The week chart's "N today" pill.
class _SoftPill extends StatelessWidget {
  const _SoftPill(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.brandSoft,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(label,
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.brand)),
    );
  }
}

/// The one stacked bar above the "Order status mix" legend.
class _MixBar extends StatelessWidget {
  const _MixBar({required this.mix, required this.total});

  final List<(String, Color, int)> mix;
  final int total;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: SizedBox(
        height: 12,
        child: total <= 0
            ? Container(color: AppColors.line)
            : Row(
                children: [
                  for (final (_, color, count) in mix)
                    if (count > 0)
                      Expanded(flex: count, child: Container(color: color)),
                ],
              ),
      ),
    );
  }
}

/// One line in "Incoming orders": who + what, with the status pill.
class _IncomingRow extends StatelessWidget {
  const _IncomingRow({required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    final status = OrderStatus.from(order.status);
    final who = (order.customerName ?? "").trim();
    final title = who.isEmpty ? "#${order.id}" : "#${order.id} · $who";

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(_itemsSummary(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        StatusPill(label: status.label, color: status.pillColor, small: true),
      ],
    );
  }

  /// "Salmon bowl ×2", or "A, B" when the plate has more than one dish.
  String _itemsSummary() {
    if (order.items.isEmpty) {
      final note = order.customerNote?.trim();
      return note != null && note.isNotEmpty ? note : "Tap to see the items";
    }
    if (order.items.length == 1) {
      final item = order.items.first;
      return "${item.name ?? "Item"} ×${item.quantity}";
    }
    return order.items.map((i) => i.name ?? "Item").join(", ");
  }
}

/// One row of "Menu health": label + sub on the left, count on the right.
class _MenuHealthRow extends StatelessWidget {
  const _MenuHealthRow({
    required this.label,
    required this.sub,
    required this.value,
  });

  final String label;
  final String sub;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      ],
    );
  }
}

// =====================================================================
// Reviews — what customers say about the food (P3)
// =====================================================================

class _ReviewsTab extends StatefulWidget {
  const _ReviewsTab();

  @override
  State<_ReviewsTab> createState() => _ReviewsTabState();
}

class _ReviewsTabState extends State<_ReviewsTab> {
  List<Map<String, dynamic>> _reviews = [];
  Map<String, dynamic> _stats = const {};
  int _page = 1;
  int _pages = 1;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiClient.instance.get(ApiEndpoints.myRestaurantReviews,
            query: {"page": 1, "per_page": 10}),
        // The rating + delivered tallies for the cards up top.
        ApiClient.instance.get(ApiEndpoints.myRestaurantStats),
      ]);
      if (!mounted) return;
      final data = results[0];
      setState(() {
        _reviews = [
          for (final e in data["items"] as List? ?? const [])
            (e as Map).cast<String, dynamic>(),
        ];
        _stats = Map<String, dynamic>.from(results[1] as Map);
        _page = (data["page"] as num?)?.toInt() ?? 1;
        _pages = (data["pages"] as num?)?.toInt() ?? 1;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e is ApiException ? e.message : "$e";
        _loading = false;
      });
    }
  }

  int _num(String key) => (_stats[key] as num?)?.toInt() ?? 0;

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    try {
      final data = await ApiClient.instance.get(
          ApiEndpoints.myRestaurantReviews,
          query: {"page": _page + 1, "per_page": 10});
      if (!mounted) return;
      setState(() {
        _reviews.addAll([
          for (final e in data["items"] as List? ?? const [])
            (e as Map).cast<String, dynamic>(),
        ]);
        _page = (data["page"] as num?)?.toInt() ?? _page;
        _pages = (data["pages"] as num?)?.toInt() ?? _pages;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e is ApiException ? e.message : "$e",
            style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.errorInk,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rating = (_stats["rating"] as num?)?.toDouble() ?? 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PortalEyebrow("Reviews"),
        const SizedBox(height: 8),
        const Text("What customers say",
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.03,
                height: 1.14)),
        const SizedBox(height: 6),
        const Text("Deliver an order and customers can rate it.",
            style: TextStyle(fontSize: 13.5, color: AppColors.muted)),
        const SizedBox(height: 20),
        if (_loading)
          const PanelSkeleton()
        else if (_error != null)
          Text(_error!,
              style: const TextStyle(fontSize: 13, color: AppColors.errorInk))
        else ...[
          _statRow(rating),
          const SizedBox(height: 14),
          if (_reviews.isEmpty)
            const EmptyView(
              icon: Icons.star_rounded,
              title: "No reviews yet",
              message: "Deliver an order and customers can rate it.",
              compact: true,
            )
          else
            _OverviewCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Recent reviews",
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  for (var i = 0; i < _reviews.length; i++) ...[
                    if (i > 0) const Divider(height: 1, color: AppColors.line),
                    _ReviewRow(review: _reviews[i]),
                  ],
                ],
              ),
            ),
          if (_page < _pages) ...[
            const SizedBox(height: 14),
            Center(
              child: CabagoButton(
                label: _loadingMore ? "Loading…" : "Load more",
                style: CabagoButtonStyle.ghost,
                small: true,
                onPressed: _loadingMore ? null : _loadMore,
              ),
            ),
          ],
        ],
      ],
    );
  }

  // ---- the three numbers: rating · reviews · delivered ---------------
  Widget _statRow(double rating) {
    final cards = <Widget>[
      _OverviewStat(
        icon: Icons.star_rounded,
        value: "${rating.toStringAsFixed(1)} ★",
        label: "Rating",
        sub: "Average across all reviews",
        surface: AppColors.brandSoft,
        valueColor: AppColors.brand,
        iconBg: Colors.white.withValues(alpha: .6),
        border: false,
      ),
      _OverviewStat(
        icon: Icons.rate_review_rounded,
        value: "${_num("rating_count")}",
        label: "Reviews",
        sub: "Total received",
      ),
      _OverviewStat(
        icon: Icons.task_alt_rounded,
        value: "${_num("delivered")}",
        label: "Delivered",
        sub: "Orders that can be rated",
      ),
    ];
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final cols = w >= 720 ? 3 : (w >= 440 ? 2 : 1);
      const gap = 14.0;
      final cardW = (w - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final card in cards) SizedBox(width: cardW, child: card),
        ],
      );
    });
  }
}

/// One review line (avatar initial, name + stars, the comment, the date).
class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.review});

  final Map<String, dynamic> review;

  @override
  Widget build(BuildContext context) {
    final rating = (review["rating"] as num?)?.toInt() ?? 0;
    final dishes = (review["dishes"] as List?)?.cast<String>() ?? const [];
    final comment = (review["comment"] as String?)?.trim();
    final customer = (review["customer_name"] as String? ?? "Customer").trim();
    final createdAt = review["created_at"] as String?;
    final initial =
        customer.isEmpty ? "?" : customer.characters.first.toUpperCase();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
                color: AppColors.brandSoft, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(initial,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brand)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(customer,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800)),
                    Text("★" * rating + "☆" * (5 - rating).clamp(0, 5),
                        style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.brand,
                            letterSpacing: 1.5)),
                  ],
                ),
                if (comment != null && comment.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(comment,
                        style: const TextStyle(
                            fontSize: 13, color: AppColors.inkSoft)),
                  ),
                if (dishes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(dishes.join(", "),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.muted)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (createdAt != null)
            Text(formatDayLabel(createdAt),
                style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        ],
      ),
    );
  }
}
