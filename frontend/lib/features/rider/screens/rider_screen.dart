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
  bool _isAvailable = true;
  List<OrderModel> _available = [];
  List<OrderModel> _deliveries = [];
  bool _loading = true;
  String? _error;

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
        _isAvailable = (profile?["is_available"] ?? true) == true;
        _stats = me["stats"] is Map
            ? RiderStats.fromMap((me["stats"] as Map).cast<String, dynamic>())
            : null;
      });
      await _loadBoards();
      setState(() => _loading = false);
    } catch (e) {
      setState(() {
        _error = e is ApiException ? e.message : "$e";
        _loading = false;
      });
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
      setState(() {
        _available = freshPool;
        _deliveries = [
          for (final e in claimed["items"] as List? ?? const [])
            OrderModel.fromMap((e as Map).cast<String, dynamic>()),
        ];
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

    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: const Padding(
          padding: EdgeInsets.all(10),
          child: BrandMark(fontSize: 14),
        ),
        leadingWidth: 150,
        title: const SizedBox.shrink(),
        actions: [
          // §6.2 bell — rider portal
          const NotificationsBell(accent: AppColors.accentRider),
          const SizedBox(width: 4),
          TextButton(
              onPressed: () async {
                await ref.read(authControllerProvider.notifier).logout();
                if (context.mounted) context.go("/");
              },
              child: Text("Log out",
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted))),
        ],
      ),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Shimmer(child: ListRowsSkeleton(rows: 5)),
            )
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: ErrorView(error: _error!, onRetry: () => _reload()),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 40),
                      children: [
                        // ---- stats band -------------------------------
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      "Hey ${user?.firstName ?? "rider"}, moped's warm.",
                                      style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.02)),
                                  const SizedBox(height: 4),
                                  Text(
                                      "Every delivered order puts ₱ in your pocket.",
                                      style: const TextStyle(
                                          fontSize: 13.5,
                                          color: AppColors.muted)),
                                ],
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: _reload,
                              icon: const Icon(Icons.refresh_rounded,
                                  size: 16),
                              label: const Text("Refresh",
                                  style: TextStyle(fontSize: 13)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppColors.ink,
                                elevation: 0,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: _StatCard(
                                  icon: Icons.local_shipping_rounded,
                                  label: "Total deliveries",
                                  value:
                                      "${_stats?.totalDeliveries ?? 0}"),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _StatCard(
                                  icon: Icons.payments_rounded,
                                  label: "Earnings",
                                  value: pesoCompact(
                                      _stats?.earnings ?? 0)),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _StatCard(
                                  icon: Icons.moped_rounded,
                                  label: "Vehicle",
                                  value: _vehicle ?? "—"),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        // ---- online / offline toggle -------------------
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(AppRadius.card),
                            border: Border.all(
                              color: _isAvailable
                                  ? AppColors.successInk
                                  : AppColors.line,
                            ),
                            boxShadow: AppShadows.soft,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: _isAvailable
                                      ? AppColors.successInk
                                      : AppColors.muted,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _isAvailable
                                      ? "Online — visible on the pickup board"
                                      : "Offline — you won't see new pickups",
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: _isAvailable
                                          ? AppColors.ink
                                          : AppColors.muted),
                                ),
                              ),
                              Switch.adaptive(
                                value: _isAvailable,
                                activeTrackColor: AppColors.successInk,
                                onChanged: _toggleAvailability,
                              ),
                            ],
                          ),
                        ),
                        if (!_isAvailable) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.card),
                              border: Border.all(color: AppColors.line),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.snooze_rounded,
                                    size: 16, color: AppColors.muted),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    "Claiming is disabled while you're offline. "
                                    "Existing deliveries stay on your board.",
                                    style: TextStyle(
                                        fontSize: 12.5, color: AppColors.muted),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        // ---- tabs --------------------------------------
                        Row(
                          children: [
                            for (final (key, label) in const [
                              ("available", "Available pickups"),
                              ("mine", "My deliveries"),
                            ])
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() => _tab = key),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    decoration: BoxDecoration(
                                      color: _tab == key
                                          ? AppColors.brand
                                          : Colors.white,
                                      borderRadius:
                                          BorderRadius.horizontal(
                                        left: Radius.circular(
                                            key == "available" ? 14 : 0),
                                        right: Radius.circular(
                                            key == "mine" ? 14 : 0),
                                      ),
                                      border:
                                          Border.all(color: AppColors.line),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Flexible(
                                          child: Text(label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: _tab == key
                                                      ? Colors.white
                                                      : AppColors.inkSoft)),
                                        ),
                                        if (key == "available" &&
                                            _available.isNotEmpty) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets
                                                .symmetric(
                                                horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: _tab == key
                                                  ? Colors.white
                                                  : AppColors.brand,
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              "${_available.length}",
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                color: _tab == key
                                                    ? AppColors.brand
                                                    : Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),

                        const SizedBox(height: 18),
                        TabFadeSlide(
                          tabKey: _tab,
                          child: Column(
                            children: [
                              if (_tab == "available")
                                if (!_isAvailable)
                                  const EmptyView(
                                    icon: Icons.snooze_rounded,
                                    title: "You're offline",
                                    message:
                                        "Switch back online to see and claim pickups.",
                                    compact: true,
                                  )
                                else if (_available.isEmpty)
                                  const EmptyView(
                                    icon: Icons.moped_rounded,
                                    title: "No pickups waiting",
                                    message:
                                        "The moment an order hits 'ready for pickup' it lands here.",
                                    compact: true,
                                  )
                                else
                                  ..._available.map((order) => _RiderOrderCard(
                                        order: order,
                                        actionLabel: "Claim this pickup",
                                        actionColor: AppColors.brand,
                                        enabled: _isAvailable,
                                        onAction: () => _claim(order),
                                      ))
                              else if (_deliveries.isEmpty)
                                const EmptyView(
                                  icon: Icons.inventory_rounded,
                                  title: "Nothing claimed yet",
                                  message:
                                      "Claim a pickup from the other tab and it moves here.",
                                  compact: true,
                                )
                              else
                                ..._deliveries.map((order) {
                                  final status = order.deliveryStatus ?? "assigned";
                                  return _RiderOrderCard(
                                    order: order,
                                    actionLabel: status == "picked_up"
                                        ? "Mark delivered"
                                        : "Mark picked up",
                                    actionColor:
                                        status == "picked_up"
                                            ? AppColors.successInk
                                            : AppColors.brand,
                                    enabled: true,
                                    onAction: () => _updateDelivery(
                                        order.deliveryId ?? 0,
                                        status == "picked_up"
                                            ? "delivered"
                                            : "picked_up"),
                                  );
                                }),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(
      {required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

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
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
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
                  children: [
                    Text("#${order.id} · ${order.restaurantName}",
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                        order.address?.oneLine ?? "Address on the receipt",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5, color: AppColors.inkSoft)),
                    // --- IT 107 system field: the delivery landmark ------
                    // "near 7-Eleven" - the one detail that turns a vague
                    // street into a findable place.
                    if (order.customerContext.hasLandmark)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            const Icon(Icons.place_rounded,
                                size: 13, color: AppColors.brand),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                order.customerContext.deliveryLandmark!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12.5,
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
              StatusPill(
                  label: OrderStatus.from(order.status).label,
                  color: OrderStatus.from(order.status).pillColor,
                  small: true),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(pesoCompact(order.total),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800)),
              const Spacer(),
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 10),
                decoration:
                    BoxDecoration(color: actionColor, shape: BoxShape.circle),
              ),
              // --- IT 107 system field: the contact number ---------------
              // Only the rider carrying this bag gets a callable number;
              // the server sends everyone else a masked one.
              if (order.customerContext.canCallCustomer) ...[
                _CallCustomerButton(order: order),
                const SizedBox(width: 10),
              ],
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
