/// Rider portal — available pickups (claim), my deliveries
/// (picked up / delivered), profile + earnings stats.
library;

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:google_fonts/google_fonts.dart";
import "package:url_launcher/url_launcher.dart";

import "../../../core/models/models.dart";
import "../../../core/network/api_client.dart";
import "../../../core/network/api_endpoints.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/utils/formatters.dart";
import "../../../core/utils/live_poller.dart";
import "../../../core/utils/order_status.dart";
import "../../../features/auth/auth_controller.dart";
import "../../shared/notifications.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/layout.dart";
import "../../shared/widgets/portal_shell.dart";
import "../../shared/widgets/pills.dart";
import "../../shared/widgets/state_views.dart";

class RiderScreen extends ConsumerStatefulWidget {
  const RiderScreen({super.key});

  @override
  ConsumerState<RiderScreen> createState() => _RiderScreenState();
}

class _RiderScreenState extends ConsumerState<RiderScreen> {
  String _tab = "available";
  RiderStats? _stats;
  String? _vehicle;
  String? _plate;
  String? _license;
  bool _isAvailable = true;
  List<OrderModel> _available = [];
  List<OrderModel> _deliveries = [];
  List<RiderHistoryEntry> _history = [];
  bool _loading = true;
  String? _error;

  /// The header search box.
  final _searchCtl = TextEditingController();
  String _search = "";

  /// Pickups board stays live: polls every 8 s (paused while the tab is
  /// hidden). Available + claimed boards refresh together so claiming moves
  /// a card across without a manual refresh.
  late final LivePoller _poller = LivePoller(
    () => _loadBoards(silent: true),
    interval: const Duration(seconds: 8),
  );

  /// Pickup ids revealed by the very first load — they never alert.
  final Set<int> _seenPickups = {};

  @override
  void initState() {
    super.initState();
    _reload();
    _poller.start();
  }

  @override
  void dispose() {
    _poller.stop();
    _searchCtl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final me = await ApiClient.instance.get(ApiEndpoints.riderMe);
      final profile = (me["rider"] as Map?)?.cast<String, dynamic>();
      setState(() {
        _vehicle = profile?["vehicle"] as String?;
        _plate = profile?["plate_number"] as String?;
        _license = profile?["license_no"] as String?;
        _isAvailable = (profile?["is_available"] ?? true) == true;
        _stats = me["stats"] is Map
            ? RiderStats.fromMap((me["stats"] as Map).cast<String, dynamic>())
            : null;
      });
      await _loadBoards();
      await _loadHistory();
      setState(() => _loading = false);
    } catch (e) {
      setState(() {
        _error = e is ApiException ? e.message : "$e";
        _loading = false;
      });
    }
  }

  /// The rider's finished deliveries. The stat card says "6 total
  /// deliveries" - this is where the rider actually sees them.
  Future<void> _loadHistory() async {
    try {
      final data = await ApiClient.instance.get(ApiEndpoints.riderHistory);
      if (!mounted) return;
      setState(() {
        _history = [
          for (final e in data["items"] as List? ?? const [])
            RiderHistoryEntry.fromMap((e as Map).cast<String, dynamic>()),
        ];
      });
    } catch (_) {
      // History is a nice-to-have; the boards still work without it.
    }
  }

  /// Hand the collected COD cash over to the admin ticker.
  Future<void> _remitCash() async {
    final amount = _stats?.cashToRemit ?? 0;
    if (amount <= 0) return;
    try {
      final data = await ApiClient.instance.post(
        ApiEndpoints.riderRemit,
        body: {"amount": amount},
      );
      final stats = data["stats"];
      if (!mounted) return;
      setState(() {
        if (stats is Map) {
          _stats = RiderStats.fromMap(stats.cast<String, dynamic>());
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("${peso(amount)} handed over. Thank you!",
            style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.successInk,
        behavior: SnackBarBehavior.floating,
      ));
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

  /// Edit the vehicle and plate the admin sees on the pickup board.
  Future<void> _editVehicle() async {
    final vehicleCtl = TextEditingController(text: _vehicle ?? "");
    final plateCtl = TextEditingController(text: _plate ?? "");
    final licenseCtl = TextEditingController(text: _license ?? "");
    final saved = await showCabagoSheet<Map<String, dynamic>?>(
      context,
      _VehicleSheet(
        vehicle: vehicleCtl,
        plate: plateCtl,
        license: licenseCtl,
      ),
    );
    vehicleCtl.dispose();
    plateCtl.dispose();
    licenseCtl.dispose();
    if (saved == null || !mounted) return;
    try {
      await ApiClient.instance.patch(ApiEndpoints.riderUpdate, body: saved);
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Vehicle details updated.",
            style: TextStyle(fontSize: 13)),
        backgroundColor: AppColors.successInk,
        behavior: SnackBarBehavior.floating,
      ));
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

  /// Silent-capable boards refresh — used both at start-up and by the
  /// poller. Errors keep the current cards (board as-is; ticker retries).
  Future<void> _loadBoards({bool silent = false}) async {
    if (silent) {
      // availability can change elsewhere; keep it fresh too.
      try {
        final me = await ApiClient.instance.get(ApiEndpoints.riderMe);
        final profile = (me["rider"] as Map?)?.cast<String, dynamic>();
        if (mounted) {
          setState(() {
            _isAvailable = (profile?["is_available"] ?? true) == true;
            if (me["stats"] is Map) {
              _stats = RiderStats.fromMap(
                  (me["stats"] as Map).cast<String, dynamic>());
            }
          });
        }
      } catch (_) {
        // stats/availability drift is cosmetic — boards still refresh.
      }
    }
    try {
      final pool = await ApiClient.instance.get(ApiEndpoints.riderAvailable);
      final claimed = await ApiClient.instance.get(ApiEndpoints.ridersDeliveries);
      if (!mounted) return;
      final freshPool = [
        for (final e in pool["items"] as List? ?? const [])
          OrderModel.fromMap((e as Map).cast<String, dynamic>()),
      ];
      // --- new-pickup alert -------------------------------------------
      final arrivals = [
        for (final order in freshPool)
          if (!_seenPickups.contains(order.id)) order,
      ];
      _seenPickups.addAll([for (final o in freshPool) o.id]);
      if (_seenPickups.isNotEmpty && silent && arrivals.isNotEmpty) {
        SystemSound.play(SystemSoundType.alert);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
          duration: const Duration(seconds: 4),
          content: Text(
            "🔔 New pickup ready — #${arrivals.first.id} · "
            "${arrivals.first.restaurantName}",
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          backgroundColor: AppColors.brand,
          behavior: SnackBarBehavior.floating,
        ));
      }
      final deliveries = [
        for (final e in claimed["items"] as List? ?? const [])
          OrderModel.fromMap((e as Map).cast<String, dynamic>()),
      ];
      setState(() {
        _available = freshPool;
        _deliveries = deliveries;
      });
    } catch (e) {
      if (silent) return; // keep the boards as-is; next tick retries
      rethrow; // surfaced by _reload's catch on initial load
    }
  }

  Future<void> _toggleAvailability(bool value) async {
    final was = _isAvailable;
    setState(() => _isAvailable = value); // optimistic — flip right away
    try {
      await ApiClient.instance
          .patch(ApiEndpoints.riderUpdate, body: {"is_available": value});
      final messenger = mounted ? ScaffoldMessenger.maybeOf(context) : null;
      messenger?.showSnackBar(SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          value ? "You're back online — pickups incoming." : "You're offline.",
          style: const TextStyle(fontSize: 13),
        ),
        backgroundColor: value ? AppColors.brand : AppColors.muted,
        behavior: SnackBarBehavior.floating,
      ));
      await _loadBoards(silent: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isAvailable = was); // put it back on failure
      _toast(e);
    }
  }

  Future<void> _claim(OrderModel order) async {
    try {
      await ApiClient.instance
          .post(ApiEndpoints.riderClaim, body: {"order_id": order.id});
      await _loadBoards(silent: true);
    } catch (e) {
      _toast(e);
    }
  }

  Future<void> _updateDelivery(int deliveryId, String status) async {
    try {
      await ApiClient.instance
          .patch(ApiEndpoints.riderDelivery(deliveryId), body: {"status": status});
      await _reload();
    } catch (e) {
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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final fullName = user?.fullName ?? "Rider";
    final firstName = user?.firstName ?? "rider";
    final initial =
        fullName.isEmpty ? "R" : fullName.characters.first.toUpperCase();

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth > AppBreakpoints.tablet;
          return Row(
            children: [
              if (wide) _rail(),
              Expanded(
                child: Column(
                  children: [
                    _topBar(fullName, firstName, initial),
                    Expanded(
                      child: _loading
                          ? const Padding(
                              padding: EdgeInsets.all(24),
                              child: Shimmer(child: ListRowsSkeleton(rows: 5)),
                            )
                          : _error != null
                              ? Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: ErrorView(
                                      error: _error!, onRetry: () => _reload()),
                                )
                              : SingleChildScrollView(
                                  padding:
                                      const EdgeInsets.fromLTRB(28, 24, 28, 44),
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                          maxWidth: 980),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          PortalEyebrow(
                                              _tab == "vehicle"
                                                  ? "Vehicle"
                                                  : "Hey $firstName, moped's warm."),
                                          const SizedBox(height: 8),
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      _tab == "vehicle"
                                                          ? "Your ride"
                                                          : _pageTitle,
                                                      style: const TextStyle(
                                                          fontSize: 32,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          letterSpacing:
                                                              -0.025),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      _pageSubtitle,
                                                      style: const TextStyle(
                                                          fontSize: 13.5,
                                                          color:
                                                              AppColors.muted),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (_tab == "vehicle") ...[
                                                const SizedBox(width: 12),
                                                CabagoButton(
                                                  label: "Edit vehicle",
                                                  small: true,
                                                  onPressed: _editVehicle,
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 20),
                                          if (_tab != "vehicle") ...[
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: PortalStatCard(
                                                    icon: Icons
                                                        .local_shipping_rounded,
                                                    value:
                                                        "${_stats?.totalDeliveries ?? 0}",
                                                    label: "Total deliveries",
                                                    sub: "All time",
                                                  ),
                                                ),
                                                const SizedBox(width: 14),
                                                Expanded(
                                                  child: PortalStatCard(
                                                    icon: Icons.payments_rounded,
                                                    value: pesoCompact(
                                                        _stats?.earnings ?? 0),
                                                    label: "Earnings",
                                                    sub: "From delivered orders",
                                                  ),
                                                ),
                                                const SizedBox(width: 14),
                                                Expanded(
                                                  child: GestureDetector(
                                                    onTap: _editVehicle,
                                                    child: PortalStatCard(
                                                      icon: Icons.moped_rounded,
                                                      value: _vehicle ?? "—",
                                                      label: "Vehicle",
                                                      sub: _plate == null ||
                                                              _plate!.isEmpty
                                                          ? "Tap to edit"
                                                          : "Plate $_plate",
                                                      action: "Edit",
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 18),
                                            // ---- cash to remit (P2) ---------
                                            if ((_stats?.cashToRemit ?? 0) > 0)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    bottom: 14),
                                                child: _CashToRemitBand(
                                                  amount: _stats!.cashToRemit!,
                                                  onRemit: _remitCash,
                                                ),
                                              ),
                                            // ---- tabs ----------------------
                                            PortalTabPills(
                                              current: _tab,
                                              onSelect: (key) =>
                                                  setState(() => _tab = key),
                                              tabs: [
                                                ("available", "Available pickups",
                                                    _available.length),
                                                ("mine", "My deliveries",
                                                    _deliveries.length),
                                                ("history", "History",
                                                    _history.length),
                                              ],
                                            ),
                                            const SizedBox(height: 18),
                                          ],
                                          TabFadeSlide(
                                            tabKey: _tab,
                                            child: Column(
                                              children: [
                                                ..._buildTabBody(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The page name in the breadcrumb.
  String get _pageTitle {
    switch (_tab) {
      case "mine":
        return "My deliveries";
      case "history":
        return "Finished deliveries";
      case "vehicle":
        return "Vehicle";
      default:
        return "Pickup board";
    }
  }

  String get _pageSubtitle {
    switch (_tab) {
      case "mine":
        return "The bags you are carrying right now.";
      case "history":
        return "Once you mark a delivery as done it lands here.";
      case "vehicle":
        return "Details shown to the kitchen and the admin.";
      default:
        return "Every delivered order puts \u20b1 in your pocket.";
    }
  }

  /// The dark rail on the left (desktop only).
  Widget _rail() {
    final user = ref.watch(currentUserProvider);
    final fullName = user?.fullName ?? "Rider";
    return PortalSidebar(
      portalLabel: "Rider portal",
      dotColor: AppColors.accentRider,
      current: _tab,
      identityName: fullName,
      identitySub: _vehicle == null
          ? null
          : (_plate == null || _plate!.isEmpty
              ? _vehicle
              : "$_vehicle \u00b7 $_plate"),
      identityInitial:
          fullName.isEmpty ? "R" : fullName.characters.first.toUpperCase(),
      identityColor: AppColors.accentRider,
      items: [
        PortalNavItem(
          key: "available",
          label: "Pickup board",
          icon: Icons.inbox_rounded,
          badge: _available.isEmpty ? null : "${_available.length}",
        ),
        PortalNavItem(
          key: "mine",
          label: "My deliveries",
          icon: Icons.local_shipping_rounded,
          badge: _deliveries.isEmpty ? null : "${_deliveries.length}",
        ),
        const PortalNavItem(
          key: "history",
          label: "History",
          icon: Icons.history_rounded,
        ),
        const PortalNavItem(
          key: "vehicle",
          label: "Vehicle",
          icon: Icons.two_wheeler_rounded,
        ),
      ],
      onSelect: (key) => setState(() => _tab = key),
      bottom: _onlineCard(),
    );
  }

  /// The "Online / Available" card at the bottom of the rail.
  Widget _onlineCard() {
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
            _isAvailable ? "Online" : "Offline",
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            _isAvailable
                ? "Visible on the pickup board"
                : "Hidden from the pickup board",
            style: TextStyle(
                fontSize: 11.5,
                color: AppColors.darkText.withValues(alpha: .62)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                _isAvailable ? "Available" : "Unavailable",
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkText.withValues(alpha: .8)),
              ),
              const Spacer(),
              Switch.adaptive(
                value: _isAvailable,
                activeColor: AppColors.successInk,
                onChanged: _toggleAvailability,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The breadcrumb header.
  Widget _topBar(String fullName, String firstName, String initial) {
    return PortalTopBar(
      portal: "Rider portal",
      current: _pageTitle,
      searchHint: "Search orders, restaurants, addresses",
      searchController: _searchCtl,
      onSearch: (v) => setState(() => _search = v.trim().toLowerCase()),
      onClearSearch: () {
        _searchCtl.clear();
        setState(() => _search = "");
      },
      identityName: fullName,
      identityInitial: initial,
      identityColor: AppColors.accentRider,
      trailing: _refreshButton(),
    );
  }

  Widget _refreshButton() {
    return GestureDetector(
      onTap: _reload,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.line),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.refresh_rounded, size: 15, color: AppColors.ink),
            SizedBox(width: 6),
            Text("Refresh",
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink)),
          ],
        ),
      ),
    );
  }

  /// Does this order match the header search box?
  bool _matches(OrderModel order) {
    if (_search.isEmpty) return true;
    final haystack = [
      order.restaurantName,
      order.address?.oneLine ?? "",
      order.address?.landmark ?? "",
      order.customerContext.deliveryLandmark ?? "",
      order.id.toString(),
      for (final item in order.items) item.name ?? "",
    ].join(" ").toLowerCase();
    return haystack.contains(_search);
  }

  /// The body of the selected tab.
  ///
  /// Kept as a method so the if/else chain is unambiguous — a nested
  /// if/else inside an `else if` would swallow the next branch.
  List<Widget> _buildTabBody() {
    if (_tab == "vehicle") {
      return [
        _VehicleCard(
          vehicle: _vehicle,
          plate: _plate,
          license: _license,
        ),
      ];
    }

    if (_tab == "available") {
      if (!_isAvailable) {
        return const [
          EmptyView(
            icon: Icons.snooze_rounded,
            title: "You're offline",
            message: "Switch back online to see and claim pickups.",
            compact: true,
          ),
        ];
      }
      if (_available.isEmpty) {
        return const [
          EmptyView(
            icon: Icons.moped_rounded,
            title: "No pickups waiting",
            message:
                "The moment an order hits 'ready for pickup' it lands here.",
            compact: true,
          ),
        ];
      }
      final visible = [
        for (final order in _available)
          if (_matches(order)) order
      ];
      if (visible.isEmpty) {
        return const [
          EmptyView(
            icon: Icons.search_off_rounded,
            title: "Nothing matches that search",
            message: "Try a different word, or clear the search box.",
            compact: true,
          ),
        ];
      }
      return [
        for (final order in visible)
          _RiderOrderCard(
            order: order,
            actionLabel: "Claim this pickup",
            actionColor: AppColors.brand,
            enabled: _isAvailable,
            onAction: () => _claim(order),
          ),
      ];
    }

    if (_tab == "history") {
      if (_history.isEmpty) {
        return const [
          EmptyView(
            icon: Icons.history_rounded,
            title: "No finished deliveries yet",
            message: "Once you mark a delivery as done it lands here.",
            compact: true,
          ),
        ];
      }
      return [
        for (final entry in _history)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _HistoryRow(entry: entry),
          ),
      ];
    }

    // "My deliveries" — the deliveries this rider is carrying right now.
    if (_deliveries.isEmpty) {
      return const [
        EmptyView(
          icon: Icons.inventory_rounded,
          title: "Nothing claimed yet",
          message: "Claim a pickup from the other tab and it moves here.",
          compact: true,
        ),
      ];
    }
    return [
      for (final order in _deliveries) _buildDeliveryCard(order),
    ];
  }

  /// One delivery the rider is carrying, with its next action.
  Widget _buildDeliveryCard(OrderModel order) {
    final status = order.deliveryStatus ?? "assigned";
    return _RiderOrderCard(
      order: order,
      actionLabel: status == "picked_up" ? "Mark delivered" : "Mark picked up",
      actionColor:
          status == "picked_up" ? AppColors.successInk : AppColors.brand,
      enabled: true,
      onAction: () => _updateDelivery(
          order.deliveryId ?? 0,
          status == "picked_up" ? "delivered" : "picked_up"),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    this.hint,
    this.action,
  });

  final IconData icon;
  final String label;
  final String value;

  /// A second line under the value (the plate number).
  final String? hint;

  /// A small link under the card (e.g. "Edit").
  final String? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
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
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w800)),
          Text(label,
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(hint!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.inkSoft)),
            ),
          if (action != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(action!,
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brand)),
            ),
        ],
      ),
    );
  }
}

/// One finished delivery in the rider's history.
class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});

  final RiderHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: AppColors.successBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_rounded,
                size: 19, color: AppColors.successInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("#${entry.orderId} · ${entry.restaurantName}",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(
                  entry.deliveredAt == null
                      ? "Delivered"
                      : "Delivered ${entry.deliveredAt!}",
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(peso(entry.total),
              style: const TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

/// The mock's "Your ride" card: vehicle, plate and licence rows.
class _VehicleCard extends StatelessWidget {
  const _VehicleCard({
    required this.vehicle,
    required this.plate,
    required this.license,
  });

  final String? vehicle;
  final String? plate;
  final String? license;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String? value) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(
            value == null || value.trim().isEmpty ? "Not added yet" : value,
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ],
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row("Vehicle", vehicle),
          const Divider(height: 26, color: AppColors.line),
          row("Plate number", plate),
          const Divider(height: 26, color: AppColors.line),
          row("Licence number", license),
        ],
      ),
    );
  }
}

/// Edit the vehicle, plate and licence the admin sees on the pickup board.
class _VehicleSheet extends StatefulWidget {
  const _VehicleSheet({
    required this.vehicle,
    required this.plate,
    required this.license,
  });

  final TextEditingController vehicle;
  final TextEditingController plate;
  final TextEditingController license;

  @override
  State<_VehicleSheet> createState() => _VehicleSheetState();
}

class _VehicleSheetState extends State<_VehicleSheet> {
  final _form = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Vehicle details",
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text(
              "The kitchen and the admin see these on the pickup board.",
              style: TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            _SheetField(
              label: "Vehicle",
              controller: widget.vehicle,
              hint: "Motorcycle",
            ),
            const SizedBox(height: 12),
            _SheetField(
              label: "Plate number",
              controller: widget.plate,
              hint: "AGN-4321",
            ),
            const SizedBox(height: 12),
            _SheetField(
              label: "Licence number",
              controller: widget.license,
              hint: "L-1",
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: CabagoButton(
                label: "Save",
                onPressed: () {
                  if (!_form.currentState!.validate()) return;
                  Navigator.pop(context, {
                    "vehicle": widget.vehicle.text.trim(),
                    "plate_number": widget.plate.text.trim(),
                    "license_no": widget.license.text.trim(),
                  });
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A labelled field inside the sheet.
class _SheetField extends StatelessWidget {
  const _SheetField({
    required this.label,
    required this.controller,
    required this.hint,
  });

  final String label;
  final TextEditingController controller;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          decoration: InputDecoration(hintText: hint),
          validator: (v) => (v == null || v.trim().isEmpty)
              ? "$label is required."
              : null,
        ),
      ],
    );
  }
}

/// "₱1,070.00 to hand over" - the COD cash the rider collected but has
/// not handed to the admin yet.
class _CashToRemitBand extends StatelessWidget {
  const _CashToRemitBand({required this.amount, required this.onRemit});

  final num amount;
  final VoidCallback onRemit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "${peso(amount)} to hand over",
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                const Text(
                  "Cash you collected on delivery. Hand it to the admin to close the loop.",
                  style: TextStyle(
                      fontSize: 12.5, color: AppColors.inkSoft, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          CabagoButton(
            label: "Hand over",
            small: true,
            onPressed: onRemit,
          ),
        ],
      ),
    );
  }
}

class _RiderOrderCard extends StatelessWidget {
  const _RiderOrderCard({
    required this.order,
    required this.actionLabel,
    required this.actionColor,
    required this.onAction,
    this.enabled = true,
  });

  final OrderModel order;
  final String actionLabel;
  final Color actionColor;
  final VoidCallback onAction;

  /// False while the rider is offline — the card greys out and the
  /// claim button stops responding (server enforces it too).
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final address = order.address;
    final landmark = order.customerContext.deliveryLandmark;
    final status = OrderStatus.from(order.status);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Opacity(
        opacity: enabled ? 1.0 : 0.55,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "#${order.id} · ${order.restaurantName}",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          _itemsSummary(order),
                          if (landmark != null && landmark.isNotEmpty) landmark,
                        ].join(" · "),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                StatusPill(
                    label: status.label,
                    color: status.pillColor,
                    small: true),
                const SizedBox(width: 12),
                Text(pesoCompact(order.total),
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 14),
            // ---- pick up / deliver to ----------------------------------
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(AppRadius.field),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text("PICK UP",
                            style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                                color: AppColors.muted)),
                        const SizedBox(height: 6),
                        Text(
                          order.restaurantName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(status.label,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text("DELIVER TO",
                            style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                                color: AppColors.muted)),
                        const SizedBox(height: 6),
                        Text(
                          address?.oneLine ?? "Address on the receipt",
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        if (landmark != null && landmark.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              landmark,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.brand),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                // The rider who carries the bag can call the customer.
                if (order.customerContext.canCallCustomer)
                  _CallCustomerButton(order: order),
                const Spacer(),
                CabagoButton(
                  label: actionLabel,
                  small: true,
                  onPressed: enabled ? onAction : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "Salmon sunshine bowl ×2" - a one-line summary of what is in the bag.
String _itemsSummary(OrderModel order) {
  if (order.items.isEmpty) return "view receipt";
  final first = order.items.first.name ?? "your order";
  return order.items.length > 1
      ? "$first ×${order.items.first.quantity}"
      : first;
}

/// "Call customer" — dials the number the server decrypted for this rider.
class _CallCustomerButton extends StatelessWidget {
  const _CallCustomerButton({required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    final number = order.customerContext.contactNumber;
    if (number == null || number.isEmpty) return const SizedBox.shrink();

    return GestureDetector(
      onTap: () async {
        final uri = Uri(scheme: "tel", path: number);
        final messenger = ScaffoldMessenger.of(context);
        final ok = await launchUrl(uri);
        if (!ok && messenger.mounted) {
          messenger.showSnackBar(SnackBar(
            content: Text("Call $number from your phone.",
                style: const TextStyle(fontSize: 13)),
            backgroundColor: AppColors.ink,
            behavior: SnackBarBehavior.floating,
          ));
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.brandSoft,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.brandLine),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.call_rounded, size: 13, color: AppColors.brand),
            const SizedBox(width: 5),
            Text(
              number,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brand),
            ),
          ],
        ),
      ),
    );
  }
}
