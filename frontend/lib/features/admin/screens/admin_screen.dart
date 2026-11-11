/// Admin console — dashboard, orders, and riders portals.
///
/// Mirrors the CabaGo admin UI mocks: storefront overview ("Everything at a
/// glance"), order board (ORDER / RESTAURANT / TOTAL / STATUS / NEXT STEP),
/// and rider management (profile card + stats + "Ready for the next run").
library;

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../../core/models/models.dart";
import "../../../core/network/api_client.dart";
import "../../../core/network/api_endpoints.dart";
import "../../../core/theme/app_colors.dart";
import "../../../core/theme/app_tokens.dart";
import "../../../core/utils/formatters.dart";
import "../../../core/utils/live_poller.dart";
import "../../../core/utils/order_status.dart";
import "../../../features/auth/auth_controller.dart";
import "../../shared/widgets/cabago_button.dart";
import "../../shared/widgets/layout.dart";
import "../../shared/widgets/pills.dart";
import "../../shared/widgets/state_views.dart";

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  /// Users table column widths - shared by the header and every row so the
  /// EMAIL and ROLE columns line up exactly (a fixed ROLE/MORE width in the
  /// rows but a flex in the header used to shift them apart).
  ///
  /// USER is a fixed width too: the mock puts the USER label directly over
  /// the names, which only works if the column is sized to the avatar +
  /// name block instead of stretching across the leftover space.
  static const double _userColWidth = 260;
  static const double _userRoleColWidth = 132;
  static const double _userMoreColWidth = 56;

  String _tab = "dashboard";
  AdminStats? _stats;
  List<OrderModel> _orders = [];
  List<Map<String, dynamic>> _riders = [];
  String? _filter; // null = all, "open", "delivered" (client-side)
  bool _loading = true;
  int _selectedRider = 0;
  String _riderQuery = "";
  String _orderQuery = "";
  int? _expandedOrderId;
  // Dishes tab
  List<Map<String, dynamic>> _dishes = [];
  String _dishQuery = "";
  String _dishRestaurant = "all";
  // Users tab
  List<Map<String, dynamic>> _users = [];
  String _usersRole = "all"; // all | customer | restaurant | rider | admin
  String _usersQuery = "";
  final Set<int> _selectedUsers = {};
  // Restaurants tab
  List<Map<String, dynamic>> _restaurants = [];
  List<Map<String, dynamic>> _categories = [];
  String _restaurantsFilter = "all"; // all | featured | ownerless
  String _restaurantQuery = "";
  String _restaurantCategory = "all";
  String _restaurantStatus = "all";
  // Promo codes tab
  List<Map<String, dynamic>> _promos = [];
  String _promosFilter = "all"; // all | fixed | percent
  String _promoQuery = "";
  // Town setup tab
  List<Map<String, dynamic>> _barangays = [];
  Map<String, dynamic> _settings = {};
  bool _barangayActing = false;
  // Town profile (mock: Town setup) — full profile + edit buffer.
  Map<String, dynamic>? _townProfile;
  Map<String, dynamic>? _townBaseline;
  bool _townSaving = false;
  int _townRev = 0; // bump to rebuild initialValue fields on cancel/save/load
  // Audit log tab
  List<Map<String, dynamic>> _auditLogs = [];
  int _auditPage = 1;
  int _auditPages = 1;
  int _auditTotal = 0;
  int _auditPerPage = 20;
  bool _auditLoadingMore = false;
  String _auditQuery = "";
  String _auditTab = "all"; // all | access | config
  String _auditActionFilter = "all";
  String _auditActorFilter = "all";
  String _auditRange = "all"; // all | week | month
  final Set<int> _auditExpanded = {};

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
      });
    }
    try {
      if (tab == "dashboard") {
        // GET /admin/stats answers with the stats map directly.
        final data = await ApiClient.instance.get(ApiEndpoints.adminStats);
        _stats = AdminStats.fromMap((data as Map).cast<String, dynamic>());
        // Open orders list + sidebar badge share this fetch.
        final orders = await ApiClient.instance.get(
            ApiEndpoints.adminOrders,
            query: {"page": 1, "per_page": 50});
        _orders = [
          for (final e in (orders["items"] ?? const []) as List)
            OrderModel.fromMap((e as Map).cast<String, dynamic>()),
        ];
        final riders = await ApiClient.instance.get(ApiEndpoints.adminRiders);
        _riders = List<Map<String, dynamic>>.from(
            (riders["items"] ?? const []) as List);
      } else if (tab == "orders") {
        // Always fetch the latest 50; Open/Delivered filter client-side
        // so the pill counts stay correct (mock: All / Open / Delivered).
        final data = await ApiClient.instance.get(ApiEndpoints.adminOrders,
            query: {
              "page": 1,
              "per_page": 50,
            });
        _orders = [
          for (final e in (data["items"] ?? const []) as List)
            OrderModel.fromMap((e as Map).cast<String, dynamic>()),
        ];
      } else if (tab == "dishes") {
        final data = await ApiClient.instance.get(ApiEndpoints.adminMenuItems,
            query: {"page": 1, "per_page": 50});
        _dishes = List<Map<String, dynamic>>.from(
            (data["items"] ?? const []) as List);
        if (_restaurants.isEmpty) {
          try {
            final rests = await ApiClient.instance.get(
                ApiEndpoints.adminRestaurants,
                query: {"page": 1, "per_page": 50});
            _restaurants = List<Map<String, dynamic>>.from(
                (rests["items"] ?? const []) as List);
          } catch (_) {}
        }
      } else if (tab == "riders") {
        final data = await ApiClient.instance.get(ApiEndpoints.adminRiders);
        _riders = List<Map<String, dynamic>>.from(
          (data["items"] ?? const []) as List,
        );
      } else if (tab == "users") {
        final data =
            await ApiClient.instance.get(ApiEndpoints.adminUsers, query: {
          "page": 1,
          "per_page": 50,
        });
        _users = List<Map<String, dynamic>>.from(
            (data["items"] ?? const []) as List);
      } else if (tab == "restaurants") {
        final data = await ApiClient.instance.get(
            ApiEndpoints.adminRestaurants,
            query: {"page": 1, "per_page": 50});
        _restaurants = List<Map<String, dynamic>>.from(
            (data["items"] ?? const []) as List);
        // Users map resolves owner names for the Ownership column.
        if (_users.isEmpty) {
          final users = await ApiClient.instance.get(
              ApiEndpoints.adminUsers, query: {"page": 1, "per_page": 50});
          _users = List<Map<String, dynamic>>.from(
              (users["items"] ?? const []) as List);
        }
        if (_categories.isEmpty) {
          try {
            final cats = await ApiClient.instance.get(ApiEndpoints.adminCategories);
            _categories = List<Map<String, dynamic>>.from(
                (cats["items"] ?? const []) as List);
          } catch (_) {
            _categories = const [];
          }
        }
      } else if (tab == "promos") {
        final data = await ApiClient.instance.get(ApiEndpoints.adminPromos);
        _promos = List<Map<String, dynamic>>.from(
            (data["items"] ?? const []) as List);
      } else if (tab == "town") {
        final data = await ApiClient.instance.get(ApiEndpoints.adminBarangays);
        _barangays = List<Map<String, dynamic>>.from(
            (data["items"] ?? const []) as List);
        final settings = await ApiClient.instance.get(ApiEndpoints.adminSettings);
        _settings = (settings as Map).cast<String, dynamic>();
        // Town profile: don't clobber unsaved edits on the silent poll.
        final profileResp =
            await ApiClient.instance.get(ApiEndpoints.adminTownProfile);
        final profileMap = (profileResp is Map)
            ? (profileResp.cast<String, dynamic>())
            : <String, dynamic>{};
        final fresh = (profileMap["profile"] is Map)
            ? (profileMap["profile"] as Map).cast<String, dynamic>()
            : profileMap;
        if (!silent || !_townDirty()) {
          _townProfile = _cloneTownProfile(fresh);
          _townBaseline = _cloneTownProfile(fresh);
          _townRev++;
        }
      } else if (tab == "security") {
        await _loadSecurity();
      } else if (tab == "audit") {
        final page = silent ? _auditPage : 1;
        final data = await ApiClient.instance.get(ApiEndpoints.adminAuditLogs,
            query: {"page": page, "per_page": 20});
        _auditLogs = List<Map<String, dynamic>>.from(
            (data["items"] ?? const []) as List);
        _auditPage = (data["page"] as num?)?.toInt() ?? page;
        _auditPages = (data["pages"] as num?)?.toInt() ?? 1;
        _auditTotal = (data["total"] as num?)?.toInt() ?? _auditLogs.length;
        _auditPerPage = (data["per_page"] as num?)?.toInt() ?? 20;
        // Users map resolves actor names/emails (audit only stores ids).
        if (_users.isEmpty) {
          try {
            final users = await ApiClient.instance.get(ApiEndpoints.adminUsers,
                query: {"page": 1, "per_page": 100});
            _users = List<Map<String, dynamic>>.from(
                (users["items"] ?? const []) as List);
          } catch (_) {
            // Actor falls back to "#id" — table still renders.
          }
        }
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

  /// Exports the loaded orders as CSV (clipboard) — the console's own data,
  /// no extra backend round-trip needed.
  Future<void> _exportOrders() async {
    final buffer = StringBuffer(
        "order_id,restaurant,total,status\n");
    for (final o in _orders) {
      buffer.writeln(
          "${o.id},\"${o.restaurantName.replaceAll('"', '""')}\",${o.total},${o.status}");
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text("Orders CSV copied to clipboard.",
          style: TextStyle(fontSize: 13)),
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _setUserRole(int userId, String role) async {
    if (role.isEmpty) return;
    try {
      await ApiClient.instance.patch(
        ApiEndpoints.adminUserRole(userId),
        body: {"role": role},
      );
      await _load("users", silent: true);
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _deleteUser(Map<String, dynamic> u) async {
    final ok = await _confirmDialog(
      title: "Delete ${u["full_name"] ?? "this user"}?",
      message:
          "This permanently removes the account and its data. This cannot be undone.",
      confirmLabel: "Delete user",
    );
    if (ok != true) return;
    try {
      await ApiClient.instance.delete(ApiEndpoints.adminUser(u["id"] as int));
      await _load("users", silent: true);
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _patchRestaurant(int id, Map<String, dynamic> body,
      {bool reload = true}) async {
    try {
      await ApiClient.instance.patch(ApiEndpoints.adminRestaurant(id),
          body: body);
      if (reload) await _load("restaurants", silent: true);
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _assignOwner(int restaurantId, int ownerUserId) async {
    await _patchRestaurant(restaurantId, {"owner_user_id": ownerUserId});
  }

  Future<void> _toggleRestaurantFlag(
      int restaurantId, String flag, bool value) async {
    await _patchRestaurant(restaurantId, {flag: value});
  }

  Future<void> _createRestaurant({
    required String name,
    required int categoryId,
    required String cuisine,
    required num deliveryFee,
  }) async {
    try {
      await ApiClient.instance.post(ApiEndpoints.adminRestaurants, body: {
        "name": name,
        "category_id": categoryId,
        "cuisine": cuisine,
        "delivery_fee": deliveryFee,
        "delivery_time_min": 20,
        "delivery_time_max": 40,
      });
      await _load("restaurants");
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _togglePromo(String code) async {
    try {
      await ApiClient.instance
          .post(ApiEndpoints.adminPromoToggle(code), body: const {});
      await _load("promos", silent: true);
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _deletePromo(String code) async {
    final ok = await _confirmDialog(
      title: "Delete promo code $code?",
      message: "Customers will no longer be able to use this code at checkout.",
      confirmLabel: "Delete code",
    );
    if (ok != true) return;
    try {
      await ApiClient.instance.delete(ApiEndpoints.adminPromo(code));
      await _load("promos", silent: true);
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _createPromo({
    required String code,
    required String discountType,
    required num discountValue,
    required num minOrder,
    String? description,
  }) async {
    try {
      await ApiClient.instance.post(ApiEndpoints.adminPromos, body: {
        "code": code,
        "discount_type": discountType,
        "discount_value": discountValue,
        "min_order": minOrder,
        if (description != null && description.isNotEmpty)
          "description": description,
      });
      await _load("promos");
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _gotoAuditPage(int page) async {
    final target = page.clamp(1, _auditPages < 1 ? 1 : _auditPages);
    if (_auditLoadingMore || target == _auditPage) return;
    setState(() => _auditLoadingMore = true);
    try {
      final data = await ApiClient.instance.get(ApiEndpoints.adminAuditLogs,
          query: {"page": target, "per_page": 20});
      setState(() {
        _auditLogs = List<Map<String, dynamic>>.from(
            (data["items"] ?? const []) as List);
        _auditPage = (data["page"] as num?)?.toInt() ?? target;
        _auditPages = (data["pages"] as num?)?.toInt() ?? 1;
        _auditTotal = (data["total"] as num?)?.toInt() ?? _auditLogs.length;
        _auditPerPage = (data["per_page"] as num?)?.toInt() ?? 20;
        _auditLoadingMore = false;
        _auditExpanded.clear();
      });
    } catch (e) {
      setState(() => _auditLoadingMore = false);
      _showError(e);
    }
  }

  Future<void> _exportAudit() async {
    final rows = _visibleAuditLogs();
    final buffer = StringBuffer("id,timestamp,actor,action,resource,detail\n");
    for (final e in rows) {
      final csv = (Object? v) =>
          '"${(v ?? "").toString().replaceAll('"', '""')}"';
      buffer.writeln(
          "${e["id"]},${csv(e["created_at"])},${csv(_actorName(e))},${csv(e["action"])},${csv("${e["resource_type"] ?? ""}#${e["resource_id"] ?? ""}")},${csv(e["detail"])}");
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text("Audit log copied to clipboard (CSV).",
          style: TextStyle(fontSize: 13)),
      behavior: SnackBarBehavior.floating,
    ));
  }

  // ---- town profile helpers -------------------------------------------

  Map<String, dynamic> _cloneTownProfile(Map<String, dynamic> src) {
    final delivery =
        (src["delivery"] is Map ? (src["delivery"] as Map) : const {})
            .cast<String, dynamic>();
    final hours = (src["hours"] is List ? (src["hours"] as List) : const [])
        .map((h) => (h as Map).cast<String, dynamic>())
        .toList();
    return {
      "town_id": src["town_id"] ?? "TWN-001",
      "name": src["name"] ?? "Cabadbaran",
      "province": src["province"] ?? "Agusan del Norte",
      "country": src["country"] ?? "Philippines",
      "timezone": src["timezone"] ?? "Asia/Manila (UTC+8)",
      "accepting_orders": (src["accepting_orders"] as bool?) ?? true,
      "delivery": Map<String, dynamic>.from(delivery),
      "hours": hours,
    };
  }

  bool _townDirty() {
    final a = _townProfile;
    final b = _townBaseline;
    if (a == null || b == null) return false;
    if (a["name"] != b["name"] ||
        a["province"] != b["province"] ||
        a["country"] != b["country"] ||
        a["timezone"] != b["timezone"] ||
        a["accepting_orders"] != b["accepting_orders"]) {
      return true;
    }
    final da = (a["delivery"] as Map?) ?? {};
    final db = (b["delivery"] as Map?) ?? {};
    for (final k in {
      "base_delivery_fee",
      "minimum_order",
      "included_km",
      "fee_per_km",
      "eta_min",
      "eta_max",
      "last_order_minutes"
    }) {
      if ((da[k] as num?) != (db[k] as num?)) return true;
    }
    final ha = (a["hours"] as List?) ?? [];
    final hb = (b["hours"] as List?) ?? [];
    if (ha.length != hb.length) return true;
    for (var i = 0; i < ha.length; i++) {
      final x = (ha[i] as Map).cast<String, dynamic>();
      final y = (hb[i] as Map).cast<String, dynamic>();
      if (x["day"] != y["day"] ||
          x["open"] != y["open"] ||
          x["close"] != y["close"] ||
          ((x["enabled"] as bool?) ?? true) != ((y["enabled"] as bool?) ?? true)) {
        return true;
      }
    }
    return false;
  }

  Map<String, dynamic> _townDelivery() {
    final p = _townProfile!;
    return (p["delivery"] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
  }

  List<Map<String, dynamic>> _townHours() {
    final p = _townProfile!;
    return ((p["hours"] as List?) ?? const [])
        .map((h) => (h as Map).cast<String, dynamic>())
        .toList();
  }

  Future<void> _saveTownProfile() async {
    final p = _townProfile;
    if (p == null || _townSaving) return;
    final delivery = (p["delivery"] as Map?)?.cast<String, dynamic>() ?? {};
    final hours = _townHours();
    final timeRe = RegExp(r"^([01]\d|2[0-3]):[0-5]\d$");
    if ((p["name"] as String? ?? "").trim().isEmpty) {
      _showError("Town name is required.");
      return;
    }
    for (final h in hours) {
      final open = (h["open"] as String? ?? "").trim();
      final close = (h["close"] as String? ?? "").trim();
      if (!timeRe.hasMatch(open) || !timeRe.hasMatch(close)) {
        _showError("Hours must use HH:MM (00:00–23:59).");
        return;
      }
      if ((h["enabled"] as bool?) == true && open.compareTo(close) >= 0) {
        _showError("${h["day"]}: open must be before close.");
        return;
      }
    }
    final etaMin = (delivery["eta_min"] as num?)?.toInt() ?? 0;
    final etaMax = (delivery["eta_max"] as num?)?.toInt() ?? 0;
    if (etaMin < 1 || etaMax < 1 || etaMin > etaMax) {
      _showError("Estimated delivery needs min ≤ max (1–300 min).");
      return;
    }
    setState(() => _townSaving = true);
    try {
      final resp = await ApiClient.instance.patch(
        ApiEndpoints.adminTownProfile,
        body: {
          "name": (p["name"] as String).trim(),
          "province": (p["province"] as String).trim(),
          "country": (p["country"] as String).trim(),
          "timezone": (p["timezone"] as String).trim(),
          "accepting_orders": (p["accepting_orders"] as bool?) ?? true,
          "delivery": {
            "base_delivery_fee":
                (delivery["base_delivery_fee"] as num?)?.toDouble() ?? 0,
            "minimum_order":
                (delivery["minimum_order"] as num?)?.toDouble() ?? 0,
            "included_km": (delivery["included_km"] as num?)?.toInt() ?? 0,
            "fee_per_km": (delivery["fee_per_km"] as num?)?.toDouble() ?? 0,
            "eta_min": etaMin,
            "eta_max": etaMax,
            "last_order_minutes":
                (delivery["last_order_minutes"] as num?)?.toInt() ?? 15,
          },
          "hours": [
            for (final h in hours)
              {
                "day": h["day"],
                "open": (h["open"] as String).trim(),
                "close": (h["close"] as String).trim(),
                "enabled": (h["enabled"] as bool?) ?? true,
              },
          ],
        },
      );
      final saved = (resp is Map && resp["profile"] is Map)
          ? (resp["profile"] as Map).cast<String, dynamic>()
          : (p as Map).cast<String, dynamic>();
      setState(() {
        _townProfile = _cloneTownProfile(saved);
        _townBaseline = _cloneTownProfile(saved);
        _townRev++;
        _townSaving = false;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Town settings saved.",
            style: TextStyle(fontSize: 13)),
        behavior: SnackBarBehavior.floating,
      ));
    } catch (e) {
      setState(() => _townSaving = false);
      _showError(e);
    }
  }

  void _cancelTownEdits() {
    final b = _townBaseline;
    if (b == null) return;
    setState(() {
      _townProfile = _cloneTownProfile(b);
      _townRev++;
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text("Changes discarded.", style: TextStyle(fontSize: 13)),
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<bool> _toggleBarangayCoverage(int id, bool deliverable) async {
    try {
      final resp = await ApiClient.instance.patch(
        ApiEndpoints.adminBarangayCoverage(id),
        body: {"is_deliverable": deliverable},
      );
      final updated = (resp is Map && resp["barangay"] is Map)
          ? (resp["barangay"] as Map).cast<String, dynamic>()
          : null;
      setState(() {
        final idx = _barangays.indexWhere((b) => (b["id"] as num?)?.toInt() == id);
        if (updated != null && idx >= 0) _barangays[idx] = updated;
      });
      return true;
    } catch (e) {
      _showError(e);
      return false;
    }
  }

  Future<bool> _setBarangayFee(int id, num? fee) async {
    try {
      final resp = await ApiClient.instance.patch(
        ApiEndpoints.adminBarangayCoverage(id),
        body: {"delivery_fee": fee},
      );
      final updated = (resp is Map && resp["barangay"] is Map)
          ? (resp["barangay"] as Map).cast<String, dynamic>()
          : null;
      setState(() {
        final idx = _barangays.indexWhere((b) => (b["id"] as num?)?.toInt() == id);
        if (updated != null && idx >= 0) _barangays[idx] = updated;
      });
      return true;
    } catch (e) {
      _showError(e);
      return false;
    }
  }

  Future<void> _createBarangay({
    required String name,
    num? fee,
    required bool isDeliverable,
  }) async {
    try {
      await ApiClient.instance.post(ApiEndpoints.adminBarangays, body: {
        "name": name,
        if (fee != null) "delivery_fee": fee,
        "is_deliverable": isDeliverable,
      });
      await _load("town");
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _deleteBarangay(int id) async {
    try {
      await ApiClient.instance.delete(ApiEndpoints.adminBarangay(id));
      await _load("town");
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _saveTownSettings({
    required String deliveryMode,
    required num serviceFee,
    num? riderPayout,
    int? acceptTimeout,
    int? pickupTimeout,
  }) async {
    try {
      await ApiClient.instance.patch(ApiEndpoints.adminSettings, body: {
        "delivery_mode": deliveryMode,
        "service_fee": serviceFee,
        if (riderPayout != null) "rider_payout": riderPayout,
        if (acceptTimeout != null)
          "order_accept_timeout_min": acceptTimeout,
        if (pickupTimeout != null)
          "order_pickup_timeout_min": pickupTimeout,
      });
      final settings = await ApiClient.instance.get(ApiEndpoints.adminSettings);
      setState(() => _settings = (settings as Map).cast<String, dynamic>());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Operations settings saved.",
            style: TextStyle(fontSize: 13)),
        behavior: SnackBarBehavior.floating,
      ));
    } catch (e) {
      _showError(e);
    }
  }

  // ---- audit helpers (mock: Audit log) ----------------------------------

  String? _userEmail(int? id) {
    if (id == null) return null;
    for (final u in _users) {
      if ((u["id"] as num?)?.toInt() == id) {
        return u["email"] as String?;
      }
    }
    return null;
  }

  String _actorName(Map<String, dynamic> e) {
    final actor = (e["actor_user_id"] as num?)?.toInt();
    final name = _userName(actor);
    if (name != null && name.isNotEmpty) return name;
    if (actor == null) return "System";
    return "Admin #$actor";
  }

  String _auditVerb(Map<String, dynamic> e) {
    final action = (e["action"] as String? ?? "").toLowerCase();
    final detail = (e["detail"] as String? ?? "").toLowerCase();
    if (action.contains("auto_cancelled")) return "Cancelled";
    if (action.contains("deleted")) return "Deleted";
    if (action.contains("deactivated") || detail.contains("deactivat")) {
      return "Deactivated";
    }
    if (action.contains("assigned")) return "Assigned";
    if (action.contains("overridden")) return "Overridden";
    if (action.contains("created")) return "Created";
    if (action.contains("updated") ||
        action.contains("changed") ||
        action.contains("coverage")) {
      return "Updated";
    }
    return "Updated";
  }

  Color _auditVerbFg(String verb) {
    switch (verb) {
      case "Created":
        return AppColors.successInk;
      case "Deleted":
      case "Deactivated":
        return AppColors.errorInk;
      case "Assigned":
      case "Cancelled":
      case "Overridden":
        return AppColors.brandDark;
      default:
        return AppColors.statusPreparing;
    }
  }

  Color _auditVerbBg(String verb) {
    switch (verb) {
      case "Created":
        return AppColors.successBg;
      case "Deleted":
      case "Deactivated":
        return AppColors.errorBg;
      case "Assigned":
      case "Cancelled":
      case "Overridden":
        return AppColors.brandSoft;
      default:
        return const Color(0xFFFEF3E2);
    }
  }

  String _auditSummary(Map<String, dynamic> e) {
    final action = (e["action"] as String? ?? "").toLowerCase();
    final detail = (e["detail"] as String? ?? "—");
    if (action == "town_profile.updated" || action == "settings.updated") {
      if (detail.toLowerCase().contains("hours")) {
        return "Operating hours changed";
      }
      return "Delivery settings changed";
    }
    if (action.startsWith("barangay.")) return "Delivery area changed";
    if (action.startsWith("user.")) {
      if (action.contains("role")) return "User role changed";
      return "User account changed";
    }
    if (action.startsWith("order.")) {
      if (action.contains("rider")) return "Rider assigned";
      if (action.contains("auto")) return "Order auto-cancelled";
      return "Order status changed";
    }
    if (action.startsWith("restaurant.")) return "Restaurant changed";
    if (action.startsWith("review.")) return "Review removed";
    if (detail.isNotEmpty && detail != "—") return detail;
    return "Record changed";
  }

  (String title, String sub) _auditTarget(Map<String, dynamic> e) {
    final type = (e["resource_type"] as String?) ?? "record";
    final id = e["resource_id"]?.toString();
    final townName = _townBaseline?["name"] ?? _townProfile?["name"] ?? "Cabadbaran";
    if (type == "app_settings") {
      return ("$townName Town", "Town - TWN-001");
    }
    if (type == "barangay") {
      final found = _barangays.where((b) => "${b["id"]}" == id);
      final name = found.isEmpty ? "Barangay" : (found.first["name"] as String? ?? "Barangay");
      return (name, id == null ? "Delivery area" : "Barangay #$id");
    }
    if (type == "user") return ("User", id == null ? "User account" : "User #$id");
    if (type == "order") return ("Order", id == null ? "Order" : "Order #$id");
    if (type == "restaurant") return ("Restaurant", id == null ? "Restaurant" : "Restaurant #$id");
    if (type == "review") return ("Review", id == null ? "Review" : "Review #$id");
    final prettied = type.replaceAll("_", " ");
    return (prettied.isEmpty ? "Record" : prettied[0].toUpperCase() + prettied.substring(1),
        id == null ? "Record" : "$type #$id");
  }

  bool _auditIsAccess(Map<String, dynamic> e) =>
      ((e["action"] as String?) ?? "").startsWith("user.");

  bool _auditIsConfig(Map<String, dynamic> e) {
    final a = (e["action"] as String?) ?? "";
    return a.startsWith("town_profile.") ||
        a.startsWith("settings.") ||
        a.startsWith("barangay.") ||
        a.startsWith("restaurant.") ||
        a.startsWith("promo") ||
        a.startsWith("category");
  }

  List<Map<String, dynamic>> _visibleAuditLogs() {
    var list = _auditLogs;
    if (_auditTab == "access") {
      list = list.where(_auditIsAccess).toList();
    } else if (_auditTab == "config") {
      list = list.where(_auditIsConfig).toList();
    }
    if (_auditActionFilter != "all") {
      list = list.where((e) => _auditVerb(e) == _auditActionFilter).toList();
    }
    if (_auditActorFilter != "all") {
      list = list
          .where((e) => "${e["actor_user_id"]}" == _auditActorFilter)
          .toList();
    }
    if (_auditRange != "all") {
      final days = _auditRange == "week" ? 7 : 30;
      final cutoff = DateTime.now().subtract(Duration(days: days));
      list = list.where((e) {
        final dt = DateTime.tryParse((e["created_at"] as String?) ?? "");
        return dt != null && dt.isAfter(cutoff);
      }).toList();
    }
    final q = _auditQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((e) {
        final target = _auditTarget(e);
        final hay = [
          _actorName(e),
          _userEmail((e["actor_user_id"] as num?)?.toInt()) ?? "",
          e["action"] ?? "",
          e["detail"] ?? "",
          target.$1,
          target.$2,
          e["id"]?.toString() ?? "",
        ].join(" ").toLowerCase();
        return hay.contains(q);
      }).toList();
    }
    return list;
  }

  String _formatAuditDate(String? iso) {
    final dt = DateTime.tryParse(iso ?? "")?.toLocal();
    if (dt == null) return "—";
    const months = [
      "Jan", "Feb", "Mar", "Apr", "May", "Jun",
      "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"
    ];
    return "${dt.day.toString().padLeft(2, "0")} ${months[dt.month - 1]} ${dt.year}";
  }

  String _formatAuditTime(String? iso) {
    final dt = DateTime.tryParse(iso ?? "")?.toLocal();
    if (dt == null) return "";
    final h = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, "0");
    final ap = dt.hour < 12 ? "AM" : "PM";
    return "$h:$m $ap PHT";
  }

  Future<bool?> _confirmDialog({
    required String title,
    required String message,
    required String confirmLabel,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: Text(message,
            style: const TextStyle(fontSize: 13, color: AppColors.inkSoft)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text("Cancel"),
          ),
          CabagoButton(
            label: confirmLabel,
            small: true,
            style: CabagoButtonStyle.dangerGhost,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
  }

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
          e is ApiException ? e.message : "$e",
          style: const TextStyle(fontSize: 13)),
      backgroundColor: AppColors.errorInk,
      behavior: SnackBarBehavior.floating,
    ));
  }

  String _tabTitle(String t) {
    switch (t) {
      case "dashboard":
        return "Dashboard";
      case "orders":
        return "Orders";
      case "riders":
        return "Riders";
      case "users":
        return "Users";
      case "restaurants":
        return "Restaurants";
      case "dishes":
        return "Dishes";
      case "promos":
        return "Promo codes";
      case "town":
        return "Town setup";
      case "audit":
        return "Audit log";
      default:
        return t;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(currentUserProvider);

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
          ("restaurants", "Restaurants", Icons.storefront_rounded),
          ("dishes", "Dishes", Icons.restaurant_menu_rounded),
          ("users", "Users", Icons.people_alt_rounded),
          ("promos", "Promo codes", Icons.local_offer_rounded),
          ("town", "Town setup", Icons.map_rounded),
          ("audit", "Audit log", Icons.fact_check_rounded),
          ("security", "Security", Icons.security_rounded),
        ];

        final bodyContent = _tab == "dashboard"
            ? _buildDashboard()
            : _tab == "orders"
                ? _buildOrders()
                : _tab == "riders"
                    ? _buildRiders()
                    : _tab == "restaurants"
                        ? _buildRestaurants()
                        : _tab == "dishes"
                            ? _buildDishes()
                            : _tab == "users"
                                ? _buildUsers()
                                : _tab == "promos"
                                    ? _buildPromos()
                                    : _tab == "town"
                                        ? _buildTown()
                                        : _tab == "security"
                                            ? _buildSecurity()
                                            : _buildAudit();

        final body = SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(26, 22, 26, 44),
          child: TabFadeSlide(tabKey: _tab, child: bodyContent),
        );

        // Mock shell: dark WORKSPACE sidebar on the left, breadcrumb bar
        // across the top of the workspace on the right.
        final main = Column(
          children: [
            // Breadcrumb — "Admin console › <section>" + Administrator chip.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(26, 13, 26, 13),
              decoration: const BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: AppColors.line)),
              ),
              child: Row(
                children: [
                  const Text("Admin console",
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.muted)),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right_rounded,
                      size: 17, color: AppColors.muted),
                  const SizedBox(width: 8),
                  Text(_tabTitle(_tab),
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink)),
                  const Spacer(),
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == "logout") _logout();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: "logout",
                          child: Text("Sign out",
                              style:
                                  TextStyle(fontWeight: FontWeight.w700))),
                    ],
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: AppColors.brand.withValues(alpha: .14),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Text("A",
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.brand)),
                        ),
                        const SizedBox(width: 8),
                        const Text("Administrator",
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink)),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down_rounded,
                            size: 16, color: AppColors.muted),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (!wide) _mobileTabs(tabs),
            Expanded(child: body),
          ],
        );

        return Row(
          children: [
            if (wide) _rail(tabs),
            Expanded(child: main),
          ],
        );
      }),
    );
  }

  Future<void> _logout() async {
    await ref.read(authControllerProvider.notifier).logout();
    if (mounted) context.go("/");
  }

  // ---- sidebar rail (desktop) — dark WORKSPACE panel per mock ------

  Widget _rail(List tabs) {
    final totalOrders = _stats?.orders ?? _orders.length;
    final ridersOnline = _stats?.ridersOnline ?? 0;
    String? badgeFor(String key) {
      if (key == "orders" && totalOrders > 0) return "$totalOrders";
      if (key == "riders" && ridersOnline > 0) return "$ridersOnline";
      return null;
    }
    return Container(
      width: 240,
      color: AppColors.dark,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrandMark(light: true),
          const SizedBox(height: 26),
          Text("WORKSPACE",
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                  color: AppColors.darkText.withValues(alpha: .55))),
          const SizedBox(height: 10),
          for (final (key, label, icon) in tabs)
            _DarkNavTile(
              icon: icon,
              label: label,
              selected: _tab == key,
              badge: badgeFor(key),
              onTap: () {
                setState(() => _tab = key);
                _load(key);
              },
            ),
          const Spacer(),
          Divider(color: Colors.white.withValues(alpha: .09), height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.workspaces_rounded,
                    size: 16, color: AppColors.darkText),
              ),
              const SizedBox(width: 10),
              // Flexible so the label can never overflow the 240px rail.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text("CabaGo admin",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                    Text("Food delivery operations",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.darkText.withValues(alpha: .62))),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Dark sidebar nav row — rounded highlight when active, optional
  /// notification badge (e.g. open-order count on Orders).
  Widget _DarkNavTile({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    String? badge,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.field),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: selected
                  ? Colors.white.withValues(alpha: .09)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.field),
            ),
            child: Row(
              children: [
                Icon(icon,
                    size: 17,
                    color: selected ? AppColors.brand : AppColors.darkText),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(label,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected
                              ? Colors.white
                              : AppColors.darkText)),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.brand,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(badge,
                        style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- mobile tab row ---------------------------------------------------

  Widget _mobileTabs(List tabs) {
    return Container(
      color: AppColors.dark,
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
                  color: _tab == key ? AppColors.brand : Colors.white10,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(label,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _tab == key
                            ? Colors.white
                            : AppColors.darkText)),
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
    final users = s?.users ?? 0;
    final restaurants = s?.restaurants ?? 0;
    final dishes = s?.dishes ?? 0;
    final wideBody = MediaQuery.sizeOf(context).width > 1180;

    // "On the road" — reused under the open orders on narrow screens.
    final onTheRoad = _OnTheRoadPanel();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header row — title + Refresh action (mock: top-right).
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Everything, at a glance",
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02)),
                  const SizedBox(height: 4),
                  Text(
                      "Your Cabadbaran workplace, from the kitchen to the doorstep.",
                      style: TextStyle(
                          fontSize: 13.5, color: AppColors.muted)),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _load("dashboard"),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text("Refresh",
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.inkSoft,
                side: const BorderSide(color: AppColors.line),
                backgroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.field)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        // Stat cards row — dark revenue hero + three white cards.
        Row(
          children: [
            Expanded(
              flex: 2,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.dark,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  boxShadow: AppShadows.soft,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text("REVENUE",
                            style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                                color:
                                    AppColors.darkText.withValues(alpha: .65))),
                        const Spacer(),
                        Icon(Icons.trending_up_rounded,
                            size: 16,
                            color: AppColors.brand.withValues(alpha: .9)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(pesoCompact(revenue),
                        style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.02,
                            color: Colors.white)),
                    const SizedBox(height: 3),
                    Text("Record revenue",
                        style: TextStyle(
                            fontSize: 11.5, color: AppColors.darkText)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: _StatCard(
                    label: "Orders",
                    value: "$orders",
                    sub: "All orders",
                    color: AppColors.ink,
                    icon: Icons.receipt_long_rounded)),
            const SizedBox(width: 12),
            Expanded(
                child: _StatCard(
                    label: "Open orders",
                    value: "$openOrders",
                    sub: "Ready for attention",
                    color: AppColors.brand,
                    icon: Icons.pending_actions_rounded)),
            const SizedBox(width: 12),
            Expanded(
                child: _StatCard(
                    label: "Riders online",
                    value: "$ridersOnline",
                    sub: "Available delivery network",
                    color: AppColors.accentRider,
                    icon: Icons.pedal_bike_rounded)),
          ],
        ),
        const SizedBox(height: 12),
        // Secondary chips — users / restaurants / dishes totals.
        Row(
          children: [
            _StatChip(icon: Icons.people_alt_rounded, value: "$users", label: "Users"),
            const SizedBox(width: 12),
            _StatChip(icon: Icons.storefront_rounded, value: "$restaurants", label: "Restaurants"),
            const SizedBox(width: 12),
            _StatChip(icon: Icons.restaurant_menu_rounded, value: "$dishes", label: "Dishes"),
          ],
        ),
        const SizedBox(height: 22),
        // Open orders + On the road, side by side on wide screens.
        if (wideBody)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _OpenOrdersSection()),
              const SizedBox(width: 18),
              SizedBox(width: 320, child: onTheRoad),
            ],
          )
        else ...[
          _OpenOrdersSection(),
          const SizedBox(height: 18),
          onTheRoad,
        ],
        const SizedBox(height: 20),
        // Ops note strip (mock footer caption).
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.creamDeep,
            borderRadius: BorderRadius.circular(AppRadius.field),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded,
                  size: 15, color: AppColors.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                    "Review open orders and rider availability before assigning a delivery.",
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.muted)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOrders() {
    // Client-side search + All/Open/Delivered filter (search spans order
    // # and restaurant name; Open = everything not delivered/cancelled).
    final byFilter = _orders.where((o) {
      if (_filter == null) return true;
      if (_filter == "open") return o.status != "delivered" && o.status != "cancelled";
      if (_filter == "delivered") return o.status == "delivered";
      return true;
    }).toList();
    final q = _orderQuery.trim().toLowerCase();
    final visible = q.isEmpty
        ? byFilter
        : byFilter.where((o) {
            return o.id.toString().contains(q) ||
                "#${o.id}".contains(q) ||
                o.restaurantName.toLowerCase().contains(q);
          }).toList();
    final openCount = _orders
        .where((o) => o.status != "delivered" && o.status != "cancelled")
        .length;
    final deliveredCount =
        _orders.where((o) => o.status == "delivered").length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header row — title + Export action (mock: top-right).
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Orders",
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02)),
                  const SizedBox(height: 4),
                  Text(
                      "Review every order and move each delivery to its next step.",
                      style: TextStyle(
                          fontSize: 13.5, color: AppColors.muted)),
                ],
              ),
            ),
            CabagoButton(
              label: "Export orders",
              icon: Icons.download_rounded,
              small: true,
              onPressed: _exportOrders,
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Filter pills + search
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _PillChip(
              label: "All orders",
              count: _orders.length,
              selected: _filter == null,
              onTap: () {
                setState(() => _filter = null);
                _load("orders", silent: true);
              },
            ),
            const SizedBox(width: 8),
            _PillChip(
              label: "Open",
              count: openCount,
              selected: _filter == "open",
              onTap: () {
                setState(() => _filter = "open");
                _load("orders", silent: true);
              },
            ),
            const SizedBox(width: 8),
            _PillChip(
              label: "Delivered",
              count: deliveredCount,
              selected: _filter == "delivered",
              onTap: () {
                setState(() => _filter = "delivered");
                _load("orders", silent: true);
              },
            ),
            const Spacer(),
            // Search
            Container(
              width: 260,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.field),
                border: Border.all(color: AppColors.line),
              ),
              child: TextField(
                onChanged: (v) => setState(() => _orderQuery = v),
                decoration: const InputDecoration(
                  hintText: "Search order or restaurant",
                  hintStyle: TextStyle(
                      fontSize: 13, color: AppColors.muted),
                  border: InputBorder.none,
                  isDense: true,
                  prefixIcon: Icon(Icons.search_rounded,
                      size: 17, color: AppColors.muted),
                  contentPadding: EdgeInsets.symmetric(
                      horizontal: 4, vertical: 12),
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
              : visible.isEmpty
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
                        ...visible.map((order) => _OrderRow(order)),
                        // Footer — visible count + pagination placeholder.
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                          child: Row(
                            children: [
                              Text(
                                  (_filter == null && q.isEmpty)
                                      ? "Showing all ${_orders.length} orders"
                                      : "Showing ${visible.length} of ${_orders.length} orders",
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.muted)),
                              const Spacer(),
                              IconButton(
                                onPressed: null,
                                icon: const Icon(Icons.chevron_left_rounded,
                                    size: 18),
                                visualDensity: VisualDensity.compact,
                              ),
                              const Text("1 of 1",
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.inkSoft)),
                              IconButton(
                                onPressed: null,
                                icon: const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
        ),
        const SizedBox(height: 14),
        // Order workflow legend (mock footer breadcrumb).
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.creamDeep,
            borderRadius: BorderRadius.circular(AppRadius.field),
          ),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("Order workflow",
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink)),
                  const SizedBox(height: 2),
                  const Text("Use Update status to advance.",
                      style: TextStyle(
                          fontSize: 11, color: AppColors.muted)),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _WorkflowStep("Pending"),
                    _WorkflowStep("Confirmed"),
                    _WorkflowStep("Preparing"),
                    _WorkflowStep("Out for delivery"),
                    _WorkflowStep("Delivered", done: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =====================================================================
  // Dishes tab — mock sidebar entry ("Dishes"): menu catalog, read-only.
  // =====================================================================

  Widget _buildDishes() {
    final restName = <int, String>{
      for (final r in _restaurants)
        if ((r["id"] as num?) != null) (r["id"] as num).toInt(): (r["name"] as String?) ?? "Restaurant ${r["id"]}",
    };
    final byRest = _dishes.where((d) {
      if (_dishRestaurant != "all") {
        if ("${d["restaurant_id"]}" != _dishRestaurant) return false;
      }
      return true;
    }).toList();
    final q = _dishQuery.trim().toLowerCase();
    final visible = q.isEmpty
        ? byRest
        : byRest.where((d) {
            return ((d["name"] as String?) ?? "")
                    .toLowerCase()
                    .contains(q) ||
                (restName[(d["restaurant_id"] as num?)?.toInt()] ?? "")
                    .toLowerCase()
                    .contains(q);
          }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FilterBar(
          children: [
            _SearchBox(
                hint: "Search dish or restaurant",
                onChanged: (v) => setState(() => _dishQuery = v)),
            const SizedBox(width: 10),
            _FilterDropdown(
              value: _dishRestaurant,
              width: 180,
              options: [
                ("all", "All restaurants"),
                for (final r in _restaurants)
                  ("${r["id"]}", (r["name"] as String?) ?? "Restaurant"),
              ],
              onChanged: (v) =>
                  setState(() => _dishRestaurant = v ?? "all"),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _TableCard(
          children: [
            _TableHeader(
              children: [
                _HeaderCell("DISH", flex: 4),
                _HeaderCell("RESTAURANT", flex: 4, align: TextAlign.center),
                _HeaderCell("PRICE", flex: 2, align: TextAlign.center),
                const SizedBox(width: 32),
                _HeaderCell("STATUS", flex: 3, align: TextAlign.center),
              ],
            ),
            if (_loading)
              const PanelSkeleton(height: 240, tiles: 4)
            else if (visible.isEmpty)
              _EmptyTableRow(
                message: "No dishes found.",
                icon: Icons.restaurant_menu_rounded,
              )
            else
              ...visible.map((d) {
                final name = (d["name"] as String?) ?? "Dish";
                final rid = (d["restaurant_id"] as num?)?.toInt();
                final price = (d["price"] as num?) ?? 0;
                final available = (d["is_available"] as bool?) ?? true;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.line)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: AppColors.creamDeep,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                  Icons.restaurant_menu_rounded,
                                  size: 14,
                                  color: AppColors.muted),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink)),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Text(
                            restName[rid] ?? "Restaurant ${rid ?? ""}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 12.5, color: AppColors.inkSoft)),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(peso(price),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink)),
                      ),
                      const SizedBox(width: 32),
                      Expanded(
                        flex: 3,
                        child: _MonoPill(
                          label: available ? "Available" : "Out of stock",
                          tone: available ? _MonoTone.green : _MonoTone.amber,
                          alignment: Alignment.center,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            _TableFooter(
                text: "Showing ${visible.length} of ${_dishes.length} dishes"),
          ],
        ),
        const SizedBox(height: 14),
        _BottomNote(
          icon: Icons.info_outline_rounded,
          emphasis: true,
          text:
              "Availability is controlled by the restaurant from the owner portal. This board is read-only.",
        ),
      ],
    );
  }

  // =====================================================================
  // Dashboard sub-sections
  // =====================================================================

  Widget _OpenOrdersSection() {
    final open = _orders
        .where((o) => o.status == "pending" || o.status == "accepted")
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text("Open orders",
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800,
                    color: AppColors.ink)),
            const SizedBox(width: 10),
            if (open.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.brandSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text("${open.length} open",
                    style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brand)),
              ),
            const Spacer(),
            TextButton(
                onPressed: () => setState(() => _tab = "orders"),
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
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.card),
              boxShadow: AppShadows.soft,
            ),
            child: Column(
              children: [
                for (final o in open.take(3)) _DashboardOrderRow(order: o),
                if (open.length > 3)
                  TextButton(
                      onPressed: () => setState(() => _tab = "orders"),
                      child: Text("Manage all ${open.length} orders →",
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.brand))),
              ],
            ),
          ),
      ],
    );
  }

  /// Compact open-order row used inside the dashboard panel —
  /// order id + restaurant on the left, pill + total on the right.
  Widget _DashboardOrderRow({required OrderModel order}) {
    final status = OrderStatus.from(order.status);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.brandSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Icon(Icons.receipt_long_rounded,
                size: 15, color: AppColors.brand),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("#${order.id} · ${order.restaurantName}",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(order.address?.oneLine ?? "Address on receipt",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          StatusPill(label: status.label, color: status.pillColor, small: true),
          const SizedBox(width: 12),
          Text(peso(order.total),
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800,
                  color: AppColors.ink)),
        ],
      ),
    );
  }

  Widget _OnTheRoadPanel() {
    final rider = _riders.isNotEmpty ? _riders.first : null;
    final isOnline = rider?["is_available"] as bool? ?? false;
    final delivered = rider?["total_delivered"] as int? ?? 0;
    final activeRuns = rider?["active_deliveries"] as int? ?? 0;
    final cod = (rider?["cash_remitted"] as num? ?? 0);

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
              const Text("On the road",
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800,
                      color: AppColors.ink)),
              const Spacer(),
              if (rider != null && isOnline)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.successBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text("1 online",
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.successInk)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (rider == null)
            const EmptyView(
              icon: Icons.pedal_bike_rounded,
              title: "No riders",
              message: "No riders are signed up yet.",
              compact: true,
            )
          else ...[
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.creamDeep,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    (rider["full_name"] as String? ?? "R").isNotEmpty
                        ? (rider["full_name"] as String)[0].toUpperCase()
                        : "R",
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rider["full_name"] as String? ?? "Rider",
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink)),
                      const SizedBox(height: 2),
                      Text(
                          "${isOnline ? "Online" : "Offline"} · $delivered delivered",
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(color: AppColors.line, height: 1),
            const SizedBox(height: 12),
            Row(
              children: [
                _PanelStat(label: "Active runs", value: "$activeRuns"),
                const SizedBox(width: 18),
                _PanelStat(label: "Delivered", value: "$delivered"),
                const SizedBox(width: 18),
                _PanelStat(
                    label: "COD remittance", value: pesoCompact(cod)),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => setState(() => _tab = "riders"),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.inkSoft,
                  side: const BorderSide(color: AppColors.line),
                  backgroundColor: AppColors.cream,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.field)),
                ),
                child: const Text("View rider  →",
                    style: TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _PanelStat({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value,
            style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.ink)),
        const SizedBox(height: 2),
        Text(label,
            style: const TextStyle(
                fontSize: 11, color: AppColors.muted)),
      ],
    );
  }

  Widget _StatChip({
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
          boxShadow: AppShadows.soft,
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.brand),
            const SizedBox(width: 10),
            Text(value,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.muted)),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================================
  // Orders table row
  // =====================================================================

  // =====================================================================
  // Riders tab
  // =====================================================================

  Widget _buildRiders() {
    // Left-column search — filters by name or plate.
    final q = _riderQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _riders
        : _riders.where((r) {
            final name = (r["full_name"] as String? ?? "").toLowerCase();
            final plate = (r["plate_number"] as String? ?? "").toLowerCase();
            return name.contains(q) || plate.contains(q);
          }).toList();
    final selectedIndex = _riders.isEmpty
        ? 0
        : _selectedRider.clamp(0, _riders.length - 1);
    final rider = _riders.isEmpty ? null : _riders[selectedIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header row — title + Refresh action (mock: top-right).
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Riders",
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02)),
                  const SizedBox(height: 4),
                  Text(
                      "Availability, active runs, and COD remittance in one place.",
                      style: TextStyle(
                          fontSize: 13.5, color: AppColors.muted)),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _load("riders"),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text("Refresh",
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.inkSoft,
                side: const BorderSide(color: AppColors.line),
                backgroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.field)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        // Two-pane content — rider list on the left, detail on the right.
        LayoutBuilder(
          builder: (context, constraints) {
            final splitWide = constraints.maxWidth > 900;
            final list = _buildRiderList(filtered);
            final detail = rider == null
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.circular(AppRadius.card),
                      boxShadow: AppShadows.soft,
                    ),
                    child: const EmptyView(
                      icon: Icons.pedal_bike_rounded,
                      title: "No riders",
                      message: "No riders have signed up yet.",
                      compact: true,
                    ),
                  )
                : _buildRiderDetail(rider);
            if (splitWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 300, child: list),
                  const SizedBox(width: 16),
                  Expanded(child: detail),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                list,
                const SizedBox(height: 16),
                detail,
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildRiderList(List<Map<String, dynamic>> filtered) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                const Text("All riders",
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800)),
                const Spacer(),
                Text(
                    "${_riders.length} ${_riders.length == 1 ? "rider" : "riders"}",
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.muted)),
              ],
            ),
          ),
          // Search
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(AppRadius.field),
                border: Border.all(color: AppColors.line),
              ),
              child: TextField(
                onChanged: (v) => setState(() => _riderQuery = v),
                decoration: const InputDecoration(
                  hintText: "Search rider",
                  hintStyle:
                      TextStyle(fontSize: 12.5, color: AppColors.muted),
                  border: InputBorder.none,
                  isDense: true,
                  prefixIcon: Icon(Icons.search_rounded,
                      size: 16, color: AppColors.muted),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 2, vertical: 11),
                ),
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          ),
          const Divider(height: 1, color: AppColors.line),
          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text("No riders match your search.",
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
            )
          else
            for (final r in filtered) _buildRiderListItem(r),
          const Divider(height: 1, color: AppColors.line),
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(
                "Showing ${filtered.length} of ${_riders.length} riders",
                style: const TextStyle(
                    fontSize: 11, color: AppColors.muted)),
          ),
        ],
      ),
    );
  }

  Widget _buildRiderListItem(Map<String, dynamic> r) {
    final index = _riders.indexOf(r);
    final selected = index >= 0 && index == _selectedRider;
    final name = r["full_name"] as String? ?? "Rider";
    final isOnline = r["is_available"] as bool? ?? false;
    final activeRuns = r["active_deliveries"] as int? ?? 0;
    return InkWell(
      onTap: () => setState(() => _selectedRider = index),
      borderRadius: BorderRadius.circular(AppRadius.field),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.field),
          border: Border.all(
              color: selected ? AppColors.brand : Colors.transparent,
              width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.brand.withValues(alpha: .15)
                    : AppColors.creamDeep,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(name.isNotEmpty ? name[0].toUpperCase() : "R",
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? AppColors.brand
                          : AppColors.inkSoft)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink)),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: isOnline
                              ? AppColors.successInk
                              : AppColors.muted,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                          isOnline
                              ? "Online · $activeRuns active runs"
                              : "Offline",
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.muted)),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                size: 18, color: AppColors.muted),
          ],
        ),
      ),
    );
  }

  Widget _buildRiderDetail(Map<String, dynamic> rider) {
    final name = rider["full_name"] as String? ?? "Rider";
    final vehicle = rider["vehicle"] as String? ?? "Motorcycle";
    final plate = rider["plate_number"] as String? ?? "-";
    final isOnline = rider["is_available"] as bool? ?? false;
    final activeRuns = rider["active_deliveries"] as int? ?? 0;
    final delivered = rider["total_delivered"] as int? ?? 0;
    final cod = (rider["cash_remitted"] as num? ?? 0);
    final parts = name.trim().split(RegExp(r"\s+")).where((p) => p.isNotEmpty);
    final initials = parts.take(2).map((p) => p[0].toUpperCase()).join();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Profile card — avatar, vehicle/plate, online badge.
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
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
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.creamDeep,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    alignment: Alignment.center,
                    child: Text(initials.isEmpty ? "R" : initials,
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink)),
                        const SizedBox(height: 3),
                        Text("$vehicle  /  $plate",
                            style: const TextStyle(
                                fontSize: 13, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isOnline
                          ? AppColors.successBg
                          : AppColors.creamDeep,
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
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: isOnline
                                    ? AppColors.successInk
                                    : AppColors.muted)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: AppColors.line),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    isOnline
                        ? Icons.check_circle_rounded
                        : Icons.pause_circle_rounded,
                    size: 16,
                    color:
                        isOnline ? AppColors.successInk : AppColors.muted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      activeRuns > 0
                          ? "Online with $activeRuns active run${activeRuns == 1 ? "" : "s"}. They'll receive new orders in the queue."
                          : "Online with no active runs. Review open orders for the next assignment.",
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.muted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Stat cards — Active runs / Delivered / COD remitted.
        Row(
          children: [
            Expanded(
                child: _RiderStatCard(
                    label: "Active runs",
                    value: "$activeRuns",
                    sub: activeRuns == 0
                        ? "No deliveries in progress"
                        : "In progress now",
                    icon: Icons.electric_bike_rounded)),
            const SizedBox(width: 12),
            Expanded(
                child: _RiderStatCard(
                    label: "Delivered",
                    value: "$delivered",
                    sub: "Completed deliveries",
                    icon: Icons.check_circle_outline_rounded)),
            const SizedBox(width: 12),
            Expanded(
                child: _RiderStatCard(
                    label: "COD remitted",
                    value: pesoCompact(cod),
                    sub: "Recorded remittance",
                    icon: Icons.receipt_long_rounded)),
          ],
        ),
        const SizedBox(height: 16),
        // Active runs panel + COD remittance panel.
        LayoutBuilder(
          builder: (context, constraints) {
            final splitWide = constraints.maxWidth > 760;
            final activeRunsPanel = _ActiveRunsPanel(
              activeRuns: activeRuns,
              onReviewOrders: () => setState(() => _tab = "orders"),
            );
            final codPanel = _CodRemittancePanel(
              amount: cod,
              riderName: name,
            );
            if (splitWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: activeRunsPanel),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: codPanel),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                activeRunsPanel,
                const SizedBox(height: 16),
                codPanel,
              ],
            );
          },
        ),
      ],
    );
  }

  // =====================================================================
  // Dashboard: stat card
  // =====================================================================

  Widget _StatCard({
    required String label,
    required String value,
    required String sub,
    required Color color,
    IconData icon = Icons.attach_money,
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
                child: Icon(icon, size: 16, color: color),
              ),
              const Spacer(),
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
  // Riders tab — stat card, active runs panel, COD remittance panel
  // =====================================================================

  Widget _RiderStatCard({
    required String label,
    required String value,
    required String sub,
    required IconData icon,
  }) {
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
              Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted)),
              ),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.brand.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 15, color: AppColors.brand),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(value,
              style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.02,
                  color: AppColors.ink)),
          const SizedBox(height: 3),
          Text(sub,
              style: const TextStyle(
                  fontSize: 11, color: AppColors.muted)),
        ],
      ),
    );
  }

  Widget _ActiveRunsPanel({
    required int activeRuns,
    required VoidCallback onReviewOrders,
  }) {
    return Container(
      width: double.infinity,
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
              const Text("Active runs",
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink)),
              const Spacer(),
              Text("$activeRuns runs",
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 22),
          Center(
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: AppColors.line, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: Icon(Icons.electric_bike_rounded,
                      size: 26, color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                const Text("Ready for the next run",
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink)),
                const SizedBox(height: 6),
                const Text(
                    "There are no active deliveries assigned to this rider.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12.5, color: AppColors.muted)),
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: onReviewOrders,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.inkSoft,
                    side: const BorderSide(color: AppColors.line),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppRadius.field)),
                  ),
                  child: const Text("Review open orders  ->",
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _CodRemittancePanel({
    required num amount,
    required String riderName,
  }) {
    return Container(
      width: double.infinity,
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
              const Text("COD remittance",
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink)),
              const Spacer(),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.brand.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.receipt_long_rounded,
                    size: 15, color: AppColors.brand),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(peso(amount),
              style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.02,
                  color: AppColors.ink)),
          const SizedBox(height: 6),
          const Text(
              "No COD remittance has been recorded for this rider yet.",
              style: TextStyle(
                  fontSize: 12, color: AppColors.muted, height: 1.4)),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.line),
          const SizedBox(height: 10),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded,
                  size: 14, color: AppColors.muted),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                    "Remitted amount is separate from order revenue.",
                    style: TextStyle(
                        fontSize: 11, color: AppColors.muted)),
              ),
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
    final expanded = _expandedOrderId == order.id;
    return Container(
      decoration: BoxDecoration(
        color: expanded ? const Color(0xFFFFF7ED) : Colors.white,
        border:
            Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Expanded(flex: 2,
                    child: Text("#${order.id}",
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800,
                            color: AppColors.ink))),
                Expanded(flex: 2,
                    child: Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: AppColors.creamDeep,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Icon(Icons.shopping_basket_rounded,
                              size: 14, color: AppColors.muted),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(order.restaurantName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.inkSoft)),
                        ),
                      ],
                    )),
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
                        child: next == null
                            ? Text(
                                status == OrderStatus.delivered
                                    ? "Completed"
                                    : status == OrderStatus.cancelled
                                        ? "Cancelled"
                                        : "-",
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.muted))
                            : PopupMenuButton<String>(
                                onSelected: (v) =>
                                    _setOrderStatus(order, v),
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: next.apiValue,
                                    child: Text("Mark ${next.label}"),
                                  ),
                                ],
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                        color: AppColors.line),
                                    borderRadius: BorderRadius.circular(
                                        AppRadius.field),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text("Update status",
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.inkSoft)),
                                      const SizedBox(width: 4),
                                      const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 16,
                                          color: AppColors.muted),
                                    ],
                                  ),
                                ),
                              ))),
                SizedBox(
                  width: 28,
                  child: IconButton(
                    onPressed: () => setState(() {
                      _expandedOrderId =
                          expanded ? null : order.id;
                    }),
                    icon: Icon(
                        expanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.arrow_outward_rounded,
                        size: 17,
                        color: AppColors.muted),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ),
          if (expanded) _orderExpandedPane(order),
        ],
      ),
    );
  }

  Widget _orderExpandedPane(OrderModel order) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              "Order #${order.id} · ${order.restaurantName} · ${peso(order.total)} · ${order.paymentMethod.toUpperCase()}",
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink)),
          const SizedBox(height: 6),
          if (order.items.isEmpty)
            const Text("No items recorded for this order.",
                style: TextStyle(fontSize: 12, color: AppColors.muted))
          else
            for (final it in order.items)
              Row(
                children: [
                  Expanded(
                    child: Text("${it.quantity} × ${it.name}",
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.inkSoft)),
                  ),
                  Text(peso(it.quantity * it.unitPrice),
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ),
          const SizedBox(height: 6),
          Text(
              "Subtotal ${peso(order.subtotal)} · Delivery ${peso(order.deliveryFee)} · Service ${peso(order.serviceFee)} · Discount ${peso(order.discount)}",
              style: const TextStyle(
                  fontSize: 11.5, color: AppColors.muted)),
          if (order.placedAt != null)
            Text("Placed ${formatDateTime(order.placedAt)}",
                style: const TextStyle(
                    fontSize: 11.5, color: AppColors.muted)),
        ],
      ),
    );
  }

  Widget _WorkflowStep(String label, {bool done = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: done ? AppColors.successInk : AppColors.muted)),
        const SizedBox(width: 4),
        if (!done)
          const Icon(Icons.arrow_right_alt_rounded,
              size: 13, color: AppColors.muted),
      ],
    );
  }

  Widget _PillChip({required String label, int? count, required bool selected, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandSoft : Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
              color: selected ? AppColors.brandLine : AppColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: selected ? AppColors.brand : AppColors.inkSoft)),
            if (count != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: selected ? AppColors.brand : AppColors.creamDeep,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text("$count",
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? Colors.white
                            : AppColors.inkSoft)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // =====================================================================
  // Shared CRUD widgets — underline tabs, filter bar, tables, notes
  // =====================================================================

  Widget _UnderlineTabs({
    required List<(String key, String label, int count)> tabs,
    required String current,
    required ValueChanged<String> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      // A Wrap keeps every tab label visible and lets the row flow onto a
      // second line on narrow workspaces (a horizontal scroll view clipped
      // the labels, leaving only the active underline).
      child: Wrap(
        spacing: 24,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.end,
        children: [
          for (final (key, label, count) in tabs)
            GestureDetector(
              onTap: () => onChanged(key),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text.rich(
                      TextSpan(
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: current == key
                              ? AppColors.brand
                              : AppColors.muted,
                        ),
                        children: [
                          TextSpan(text: label),
                          TextSpan(
                              text: "  $count",
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    height: 2,
                    width: 36,
                    color: current == key
                        ? AppColors.brand
                        : Colors.transparent,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _FilterBar({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      // Wraps instead of overflowing when the workspace is narrow.
      child: Row(
        children: [
          Flexible(child: Wrap(spacing: 12, runSpacing: 8, children: children)),
          const Spacer(),
          IconButton(
            onPressed: () => _load(_tab, silent: true),
            tooltip: "Refresh",
            icon: const Icon(Icons.refresh_rounded,
                size: 19, color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _SearchBox({
    required String hint,
    required ValueChanged<String> onChanged,
    double width = 260,
  }) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: TextField(
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle:
              const TextStyle(fontSize: 13, color: AppColors.muted),
          border: InputBorder.none,
          isDense: true,
          prefixIcon: const Icon(Icons.search_rounded,
              size: 17, color: AppColors.muted),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
        ),
        style: const TextStyle(fontSize: 13),
      ),
    );
  }

  Widget _TableCard({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _TableHeader({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
      decoration: BoxDecoration(
        color: AppColors.creamDeep,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(AppRadius.card),
          topRight: Radius.circular(AppRadius.card),
        ),
      ),
      child: Row(children: children),
    );
  }

  Widget _HeaderCell(String label,
      {int flex = 1, TextAlign align = TextAlign.left, double? width}) {
    final text = Text(
      label,
      textAlign: align,
      style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: AppColors.muted,
          letterSpacing: .4),
    );
    // Fixed-width cells (width set) must match the row cells exactly,
    // otherwise the columns drift apart between the header and the rows.
    if (width != null) return SizedBox(width: width, child: text);
    return Expanded(flex: flex, child: text);
  }

  Widget _TableFooter({required String text}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
      child: Row(
        children: [
          Text(text,
              style: const TextStyle(
                  fontSize: 11.5, color: AppColors.muted)),
          const Spacer(),
          IconButton(
            onPressed: null,
            icon: const Icon(Icons.chevron_left_rounded,
                size: 18),
            visualDensity: VisualDensity.compact,
          ),
          const Text("1 of 1",
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.inkSoft)),
          IconButton(
            onPressed: null,
            icon: const Icon(Icons.chevron_right_rounded,
                size: 18),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _EmptyTableRow({
    required String message,
    IconData icon = Icons.inventory_2_rounded,
  }) {
    return Padding(
      padding: const EdgeInsets.all(36),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 34, color: AppColors.muted),
            const SizedBox(height: 10),
            Text(message,
                style: const TextStyle(
                    fontSize: 12.5, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }

  Widget _BottomNote({
    required String text,
    String? trailingLabel,
    VoidCallback? onTrailing,
    IconData icon = Icons.info_outline_rounded,
    bool emphasis = false,
  }) {
    // `emphasis` = solid brand band (mock: the users-tab note).
    final bg = emphasis ? AppColors.brand : AppColors.brandSoft.withValues(alpha: .55);
    final fg = emphasis ? AppColors.ink : AppColors.inkSoft;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.field),
      ),
      child: Row(
        children: [
          Icon(icon,
              size: 15,
              color: emphasis ? AppColors.ink : AppColors.brandDark),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: emphasis ? FontWeight.w600 : FontWeight.w400,
                    color: fg)),
          ),
          if (trailingLabel != null) ...[
            const SizedBox(width: 12),
            InkWell(
              onTap: onTrailing,
              borderRadius: BorderRadius.circular(6),
              child: Text(trailingLabel,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: emphasis ? AppColors.ink : AppColors.brand)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _Avatar(String name, {double size = 30}) {
    final parts =
        name.trim().split(RegExp(r"\s+")).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty
        ? "?"
        : parts.take(2).map((p) => p[0].toUpperCase()).join();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.creamDeep,
        borderRadius: BorderRadius.circular(size * .32),
      ),
      alignment: Alignment.center,
      child: Text(initials,
          style: TextStyle(
              fontSize: size * .36,
              fontWeight: FontWeight.w800,
              color: AppColors.inkSoft)),
    );
  }

  String? _userName(int? id) {
    if (id == null) return null;
    for (final u in _users) {
      if ((u["id"] as num?)?.toInt() == id) {
        return u["full_name"] as String?;
      }
    }
    return null;
  }

  // =====================================================================
  // Users tab — "Manage people and the roles that shape CabaGo's experience"
  // =====================================================================

  List<Map<String, dynamic>> get _visibleUsers {
    var list = _users;
    if (_usersRole != "all") {
      list = list.where((u) => u["role"] == _usersRole).toList();
    }
    final q = _usersQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((u) =>
              (u["full_name"] as String? ?? "").toLowerCase().contains(q) ||
              (u["email"] as String? ?? "").toLowerCase().contains(q))
          .toList();
    }
    return list;
  }

  int _userRoleCount(String role) =>
      _users.where((u) => u["role"] == role).length;

  Widget _buildUsers() {
    final visible = _visibleUsers;
    final counts = {
      "all": _users.length,
      "customer": _userRoleCount("customer"),
      "restaurant": _userRoleCount("restaurant"),
      "rider": _userRoleCount("rider"),
      "admin": _userRoleCount("admin"),
    };
    final visibleIds = visible
        .map((u) => (u["id"] as num?)?.toInt())
        .whereType<int>()
        .toList();
    final allSelected = visibleIds.isNotEmpty &&
        visibleIds.every(_selectedUsers.contains);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header — title + Add user (mock: top-right).
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Users",
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02)),
                  const SizedBox(height: 4),
                  Text(
                      "Manage people and the roles that shape their CabaGo experience.",
                      style: TextStyle(
                          fontSize: 13.5, color: AppColors.muted)),
                ],
              ),
            ),
            CabagoButton(
              label: "+ Add user",
              small: true,
              onPressed: _showAddUserInfo,
            ),
          ],
        ),
        const SizedBox(height: 16),
        _UnderlineTabs(
          tabs: [
            ("all", "All users", counts["all"]!),
            ("customer", "Customers", counts["customer"]!),
            ("restaurant", "Restaurants", counts["restaurant"]!),
            ("rider", "Riders", counts["rider"]!),
            ("admin", "Admins", counts["admin"]!),
          ],
          current: _usersRole,
          onChanged: (k) => setState(() => _usersRole = k),
        ),
        _FilterBar(
          children: [
            _SearchBox(
                hint: "Search name or email",
                onChanged: (v) => setState(() => _usersQuery = v)),
            const SizedBox(width: 12),
            _RoleDropdown(
              value: _usersRole == "all" ? null : _usersRole,
              onChanged: (v) => setState(() => _usersRole = v ?? "all"),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _TableCard(
          children: [
            _TableHeader(
              children: [
                SizedBox(
                  width: 40,
                  child: Checkbox(
                    value: allSelected,
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        _selectedUsers.addAll(visibleIds);
                      } else {
                        _selectedUsers.removeAll(visibleIds);
                      }
                    }),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                // USER header is centred over the fixed-width user column
                // (avatar + name), matching the mock.
                _HeaderCell("USER", width: _userColWidth,
                    align: TextAlign.center),
                _HeaderCell("EMAIL", flex: 4),
                // ROLE header is centred over the role dropdown column
                // (the pills sit centred in the same fixed-width cell).
                _HeaderCell("ROLE", width: _userRoleColWidth,
                    align: TextAlign.center),
                _HeaderCell("MORE", width: _userMoreColWidth,
                    align: TextAlign.right),
              ],
            ),
            if (visible.isEmpty)
              _EmptyTableRow(
                message: "No users match this filter.",
                icon: Icons.people_alt_rounded,
              )
            else
              ...visible.map(_UserRow),
            if (_selectedUsers.isNotEmpty)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Row(
                  children: [
                    Text("${_selectedUsers.length} selected",
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.inkSoft)),
                    const Spacer(),
                    TextButton(
                      onPressed: _deleteSelectedUsers,
                      child: const Text("Delete selected",
                          style: TextStyle(
                              color: AppColors.danger,
                              fontWeight: FontWeight.w800,
                              fontSize: 12)),
                    ),
                  ],
                ),
              ),
            _TableFooter(
                text: "Showing ${visible.length} of ${_users.length} users"),
          ],
        ),
        const SizedBox(height: 14),
        _BottomNote(
          icon: Icons.verified_user_rounded,
          emphasis: true,
          text:
              "The right access, for every person — roles manage what everyone can see. Review admin assignments carefully.",
          trailingLabel: "View audit log →",
          onTrailing: () {
            setState(() => _tab = "audit");
            _load("audit");
          },
        ),
      ],
    );
  }

  Widget _RoleDropdown({
    required String? value,
    required ValueChanged<String?> onChanged,
    double width = 150,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.field),
        border: Border.all(color: AppColors.line),
      ),
      child: DropdownButton<String?>(
        value: value,
        isDense: true,
        underline: const SizedBox(),
        isExpanded: true,
        style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.inkSoft,
            fontWeight: FontWeight.w600),
        items: const [
          DropdownMenuItem(value: null, child: Text("All roles")),
          DropdownMenuItem(value: "customer", child: Text("Customers")),
          DropdownMenuItem(value: "restaurant", child: Text("Restaurants")),
          DropdownMenuItem(value: "rider", child: Text("Riders")),
          DropdownMenuItem(value: "admin", child: Text("Admins")),
        ],
        onChanged: onChanged,
      ),
    );
  }

  Widget _UserRolePillDropdown({
    required String value,
    required ValueChanged<String> onChanged,
    double width = 112,
  }) {
    const roles = ["customer", "restaurant", "rider", "admin"];
    return Container(
      // Fixed width so every role pill starts and ends at the same x,
      // whatever the role name is (and the chevron stays put).
      key: const ValueKey("user-role-pill"),
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        // Mock: neutral grey pill for the standard roles, pink for admin.
        color: value == "admin" ? AppColors.errorBg : AppColors.creamDeep,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.line),
      ),
      child: DropdownButton<String>(
        value: roles.contains(value) ? value : "customer",
        isDense: true,
        isExpanded: true,
        underline: const SizedBox(),
        icon: const Icon(Icons.keyboard_arrow_down_rounded,
            size: 16, color: AppColors.muted),
        style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: value == "admin" ? AppColors.errorInk : AppColors.inkSoft),
        items: const [
          DropdownMenuItem(value: "customer", child: Text("Customer")),
          DropdownMenuItem(value: "restaurant", child: Text("Restaurant")),
          DropdownMenuItem(value: "rider", child: Text("Rider")),
          DropdownMenuItem(value: "admin", child: Text("Admin")),
        ],
        onChanged: (v) {
          if (v != null && v != value) onChanged(v);
        },
      ),
    );
  }

  Widget _UserRow(Map<String, dynamic> u) {
    final id = (u["id"] as num?)?.toInt();
    final name = u["full_name"] as String? ?? "User";
    final role = (u["role"] as String? ?? "customer");
    final email = u["email"] as String? ?? "";
    final selected = id != null && _selectedUsers.contains(id);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Checkbox(
              value: selected,
              visualDensity: VisualDensity.compact,
              onChanged: id == null
                  ? null
                  : (v) => setState(() {
                        if (v == true) {
                          _selectedUsers.add(id);
                        } else {
                          _selectedUsers.remove(id);
                        }
                      }),
            ),
          ),
          SizedBox(
            width: _userColWidth,
            child: Row(
              children: [
                _Avatar(name, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink)),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Text(email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12.5, color: AppColors.inkSoft)),
          ),
          SizedBox(
            width: _userRoleColWidth,
            // Centred in the cell so the ROLE header (also centred) lines
            // up with the middle of the dropdown, and every pill starts
            // at the same x with the same width.
            child: Align(
              alignment: Alignment.center,
              child: _UserRolePillDropdown(
                value: role,
                onChanged: (v) {
                  if (id != null) _setUserRole(id, v);
                },
              ),
            ),
          ),
          SizedBox(
            width: _userMoreColWidth,
            child: Align(
              alignment: Alignment.centerRight,
              child: PopupMenuButton<String>(
                tooltip: "More actions",
                icon: const Icon(Icons.more_horiz_rounded,
                    color: AppColors.muted),
                onSelected: (v) {
                  if (v == "delete") _deleteUser(u);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: "delete",
                    child: Text("Delete user",
                        style: TextStyle(color: AppColors.danger)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteSelectedUsers() async {
    final ids = _selectedUsers.toList();
    if (ids.isEmpty) return;
    final ok = await _confirmDialog(
      title: "Delete ${ids.length} user${ids.length == 1 ? "" : "s"}?",
      message:
          "This permanently removes the selected accounts. This cannot be undone.",
      confirmLabel: "Delete ${ids.length} user${ids.length == 1 ? "" : "s"}",
    );
    if (ok != true) return;
    var failures = 0;
    for (final id in ids) {
      try {
        await ApiClient.instance.delete(ApiEndpoints.adminUser(id));
      } catch (_) {
        failures += 1;
      }
    }
    await _load("users");
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
          failures == 0
              ? "Selected users deleted."
              : "$failures user(s) could not be deleted.",
          style: const TextStyle(fontSize: 13)),
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _showAddUserInfo() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Add a user",
            style:
                TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: const Text(
            "Accounts are created from the sign-up page (customers, restaurant owners, and riders). Once an account exists, change its role from this table to grant access.",
            style: TextStyle(
                fontSize: 13, color: AppColors.inkSoft, height: 1.45)),
        actions: [
          CabagoButton(
            label: "Got it",
            small: true,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
    );
  }

  // =====================================================================
  // Restaurants tab — "Manage restaurant availability, ownership, and
  // featured placement."
  // =====================================================================

  List<Map<String, dynamic>> get _visibleRestaurants {
    var list = _restaurants;
    if (_restaurantsFilter == "featured") {
      list = list.where((r) => r["is_featured"] == true).toList();
    } else if (_restaurantsFilter == "ownerless") {
      list = list.where((r) => r["owner_user_id"] == null).toList();
    }
    if (_restaurantStatus == "active") {
      list = list.where((r) => r["is_active"] == true).toList();
    } else if (_restaurantStatus == "inactive") {
      list = list.where((r) => r["is_active"] != true).toList();
    }
    if (_restaurantCategory != "all") {
      list = list.where((r) {
        final cat = r["category"] as Map<String, dynamic>?;
        return cat?["name"] == _restaurantCategory;
      }).toList();
    }
    final q = _restaurantQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((r) =>
              (r["name"] as String? ?? "").toLowerCase().contains(q) ||
              (r["cuisine"] as String? ?? "").toLowerCase().contains(q))
          .toList();
    }
    return list;
  }

  Widget _FilterDropdown({
    required String value,
    required double width,
    required List<(String, String)> options,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.field),
        border: Border.all(color: AppColors.line),
      ),
      child: DropdownButton<String>(
        value: options.any((o) => o.$1 == value) ? value : options.first.$1,
        isDense: true,
        underline: const SizedBox(),
        isExpanded: true,
        style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.inkSoft,
            fontWeight: FontWeight.w600),
        items: [
          for (final (v, label) in options)
            DropdownMenuItem(value: v, child: Text(label)),
        ],
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildRestaurants() {
    final visible = _visibleRestaurants;
    final featuredCount =
        _restaurants.where((r) => r["is_featured"] == true).length;
    final ownerlessCount =
        _restaurants.where((r) => r["owner_user_id"] == null).length;
    final categories = _restaurants
        .map((r) => (r["category"] as Map<String, dynamic>?)?["name"]
            as String?)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header — title + Add restaurant (mock: top-right).
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Restaurants",
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02)),
                  const SizedBox(height: 4),
                  Text(
                      "Manage restaurant availability, ownership, and featured placement.",
                      style: TextStyle(
                          fontSize: 13.5, color: AppColors.muted)),
                ],
              ),
            ),
            CabagoButton(
              label: "+ Add restaurant",
              small: true,
              onPressed: _showAddRestaurantDialog,
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Ownerless warning banner.
        if (ownerlessCount > 0) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.brandSoft.withValues(alpha: .6),
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.brandLine),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    size: 18, color: AppColors.brandDark),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text("$ownerlessCount restaurants need an owner",
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.brandDark)),
                      const SizedBox(height: 1),
                      const Text(
                          "Checkout is blocked until an owner is assigned.",
                          style: TextStyle(
                              fontSize: 12, color: AppColors.inkSoft)),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () =>
                      setState(() => _restaurantsFilter = "ownerless"),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 6),
                    child: Text("Review ownership →",
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.brand)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        _UnderlineTabs(
          tabs: [
            ("all", "All restaurants", _restaurants.length),
            ("featured", "Featured", featuredCount),
            ("ownerless", "Needs an owner", ownerlessCount),
          ],
          current: _restaurantsFilter,
          onChanged: (k) => setState(() => _restaurantsFilter = k),
        ),
        _FilterBar(
          children: [
            _SearchBox(
                hint: "Search restaurants",
                onChanged: (v) => setState(() => _restaurantQuery = v)),
            const SizedBox(width: 12),
            _FilterDropdown(
              value: _restaurantCategory,
              width: 160,
              options: [
                ("all", "All categories"),
                for (final c in categories) (c, c),
              ],
              onChanged: (v) =>
                  setState(() => _restaurantCategory = v ?? "all"),
            ),
            const SizedBox(width: 10),
            _FilterDropdown(
              value: _restaurantStatus,
              width: 140,
              options: const [
                ("all", "All statuses"),
                ("active", "Active"),
                ("inactive", "Closed"),
              ],
              onChanged: (v) =>
                  setState(() => _restaurantStatus = v ?? "all"),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _TableCard(
          children: [
            _TableHeader(
              children: [
                _HeaderCell("RESTAURANT", flex: 3),
                _HeaderCell("OWNERSHIP", flex: 3),
                _HeaderCell("STATUS", flex: 2),
                _HeaderCell("PLACEMENT", flex: 2),
                _HeaderCell("ACTIONS", flex: 2, align: TextAlign.right),
              ],
            ),
            if (visible.isEmpty)
              _EmptyTableRow(
                message: "No restaurants match this filter.",
                icon: Icons.storefront_rounded,
              )
            else
              ...visible.map(_RestaurantRow),
            _TableFooter(
                text:
                    "Showing ${visible.length} of ${_restaurants.length} restaurants"),
          ],
        ),
        const SizedBox(height: 14),
        _BottomNote(
          icon: Icons.info_outline_rounded,
          text:
              "Availability and checkout are separate: active restaurants still need an owner to accept checkout.",
        ),
      ],
    );
  }

  Widget _RestaurantRow(Map<String, dynamic> r) {
    final id = (r["id"] as num?)?.toInt();
    final name = r["name"] as String? ?? "Restaurant";
    final cuisine = r["cuisine"] as String? ?? "";
    final isActive = (r["is_active"] as bool?) ?? true;
    final isFeatured = (r["is_featured"] as bool?) ?? false;
    final ownerId = (r["owner_user_id"] as num?)?.toInt();
    final ownerName = _userName(ownerId);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          // RESTAURANT — letter tile + name + cuisine
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.brandSoft,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : "R",
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brandDark)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink)),
                      const SizedBox(height: 1),
                      Text(cuisine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11.5, color: AppColors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // OWNERSHIP — owner name or blocked state + Assign owner link
          Expanded(
            flex: 3,
            child: ownerName != null
                ? Text(ownerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.inkSoft))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text("No owner — checkout blocked",
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.errorInk)),
                      const SizedBox(height: 2),
                      InkWell(
                        onTap: id == null
                            ? null
                            : () => _showAssignOwnerDialog(id),
                        borderRadius: BorderRadius.circular(4),
                        child: const Text("Assign owner →",
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.brand)),
                      ),
                    ],
                  ),
          ),
          // STATUS
          Expanded(
            flex: 2,
            child: _MonoPill(
              label: isActive ? "Active" : "Closed",
              tone: isActive ? _MonoTone.green : _MonoTone.muted,
            ),
          ),
          // PLACEMENT
          Expanded(
            flex: 2,
            child: _MonoPill(
              label: isFeatured ? "Featured" : "Not featured",
              tone: isFeatured ? _MonoTone.brand : _MonoTone.muted,
            ),
          ),
          // ACTIONS — Feature / Unfeature + Deactivate / Activate
          Expanded(
            flex: 2,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: id == null
                      ? null
                      : () => _toggleRestaurantFlag(
                          id, "is_featured", !isFeatured),
                  style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 4),
                      visualDensity: VisualDensity.compact),
                  child: Text(isFeatured ? "Unfeature" : "Feature",
                      style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brand)),
                ),
                TextButton(
                  onPressed: id == null
                      ? null
                      : () => _toggleRestaurantFlag(
                          id, "is_active", !isActive),
                  style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 4),
                      visualDensity: VisualDensity.compact),
                  child: Text(isActive ? "Deactivate" : "Activate",
                      style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: isActive
                              ? AppColors.muted
                              : AppColors.successInk)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAssignOwnerDialog(int restaurantId) async {
    final candidates = _users
        .where((u) => u["role"] == "restaurant")
        .toList();
    final nameMatches = _restaurants.where((r) =>
        (r["id"] as num?)?.toInt() == restaurantId);
    final name = nameMatches.isEmpty
        ? "restaurant"
        : nameMatches.first["name"] as String? ?? "restaurant";
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Assign owner to $name",
            style: const TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 420,
          child: candidates.isEmpty
              ? const Text(
                  "No restaurant-owner accounts yet. Create the owner account from the sign-up page first, then assign it here.",
                  style: TextStyle(fontSize: 13, color: AppColors.inkSoft))
              : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final u in candidates)
                        ListTile(
                          leading: _Avatar(
                              u["full_name"] as String? ?? "R", size: 36),
                          title: Text(
                              u["full_name"] as String? ?? "Owner",
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              u["email"] as String? ?? "",
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.muted)),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _assignOwner(
                                restaurantId,
                                (u["id"] as num?)?.toInt() ?? 0);
                          },
                        ),
                    ],
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text("Cancel"),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddRestaurantDialog() async {
    final nameCtrl = TextEditingController();
    final cuisineCtrl = TextEditingController();
    final feeCtrl = TextEditingController(text: "0");
    int? categoryId = _categories.isEmpty
        ? null
        : (_categories.first["id"] as num?)?.toInt();
    if (_categories.isEmpty) {
      // Try to load categories once when the dialog opens.
      try {
        final cats =
            await ApiClient.instance.get(ApiEndpoints.adminCategories);
        _categories = List<Map<String, dynamic>>.from(
            (cats["items"] ?? const []) as List);
        if (categoryId == null && _categories.isNotEmpty) {
          categoryId = (_categories.first["id"] as num?)?.toInt();
        }
      } catch (_) {}
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Add restaurant",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 440,
          child: StatefulBuilder(
            builder: (context, setLocal) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: "Restaurant name",
                    hintText: "e.g. The Good Bowl",
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                if (_categories.isNotEmpty) ...[
                  DropdownButtonFormField<int>(
                    value: categoryId,
                    decoration: const InputDecoration(
                      labelText: "Category",
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      for (final c in _categories)
                        DropdownMenuItem(
                          value: (c["id"] as num?)?.toInt(),
                          child: Text(c["name"] as String? ?? "Category"),
                        ),
                    ],
                    onChanged: (v) => setLocal(() => categoryId = v),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: cuisineCtrl,
                  decoration: const InputDecoration(
                    labelText: "Cuisine",
                    hintText: "e.g. healthy, pizza, asian",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: feeCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: "Delivery fee (₱)",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text("Cancel"),
          ),
          CabagoButton(
            label: "Create restaurant",
            small: true,
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty || categoryId == null) return;
              final fee = num.tryParse(feeCtrl.text.trim()) ?? 0;
              Navigator.of(ctx).pop();
              _createRestaurant(
                name: name,
                categoryId: categoryId!,
                cuisine: cuisineCtrl.text.trim(),
                deliveryFee: fee,
              );
            },
          ),
        ],
      ),
    );
  }

  // Monochrome status pill used across the CRUD tables.
  // [alignment] places the pill inside its cell - left by default, but
  // callers whose column header is centered pass Alignment.center.
  Widget _MonoPill({
    required String label,
    required _MonoTone tone,
    Alignment alignment = Alignment.centerLeft,
  }) {
    late final Color bg;
    late final Color fg;
    switch (tone) {
      case _MonoTone.green:
        bg = AppColors.successBg;
        fg = AppColors.successInk;
      case _MonoTone.brand:
        bg = AppColors.brandSoft;
        fg = AppColors.brandDark;
      case _MonoTone.amber:
        bg = const Color(0xFFFDF0DC);
        fg = const Color(0xFF9A5B00);
      case _MonoTone.muted:
        bg = AppColors.creamDeep;
        fg = AppColors.muted;
    }
    return Align(
      alignment: alignment,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: fg)),
      ),
    );
  }

  // =====================================================================
  // Promo codes tab — "Make every day's a little sweeter."
  // =====================================================================

  List<Map<String, dynamic>> get _visiblePromos {
    var list = _promos;
    if (_promosFilter == "fixed") {
      list = list.where((p) => p["discount_type"] == "fixed").toList();
    } else if (_promosFilter == "percent") {
      list = list.where((p) => p["discount_type"] == "percent").toList();
    }
    final q = _promoQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((p) =>
              (p["code"] as String? ?? "").toLowerCase().contains(q) ||
              (p["description"] as String? ?? "").toLowerCase().contains(q))
          .toList();
    }
    return list;
  }

  Widget _buildPromos() {
    final visible = _visiblePromos;
    final fixedCount =
        _promos.where((p) => p["discount_type"] == "fixed").length;
    final percentCount =
        _promos.where((p) => p["discount_type"] == "percent").length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header — title + Create promo code (mock: top-right).
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Promo codes",
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02)),
                  const SizedBox(height: 4),
                  Text(
                      "Manage discounts and minimum order requirements.",
                      style: TextStyle(
                          fontSize: 13.5, color: AppColors.muted)),
                ],
              ),
            ),
            CabagoButton(
              label: "+ Create promo code",
              small: true,
              onPressed: _showCreatePromoDialog,
            ),
          ],
        ),
        const SizedBox(height: 16),
        _UnderlineTabs(
          tabs: [
            ("all", "All promo codes", _promos.length),
            ("fixed", "Fixed amount", fixedCount),
            ("percent", "Percentage", percentCount),
          ],
          current: _promosFilter,
          onChanged: (k) => setState(() => _promosFilter = k),
        ),
        _FilterBar(
          children: [
            _SearchBox(
                hint: "Search promo codes",
                onChanged: (v) => setState(() => _promoQuery = v)),
            const SizedBox(width: 12),
            _FilterDropdown(
              value: _promosFilter,
              width: 170,
              options: const [
                ("all", "All discount types"),
                ("fixed", "Fixed amount"),
                ("percent", "Percentage"),
              ],
              onChanged: (v) => setState(() => _promosFilter = v ?? "all"),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _TableCard(
          children: [
            _TableHeader(
              children: [
                _HeaderCell("PROMO CODE", flex: 3),
                _HeaderCell("DISCOUNT", flex: 3),
                _HeaderCell("MINIMUM ORDER", flex: 2),
                _HeaderCell("ACTIONS", flex: 3, align: TextAlign.right),
              ],
            ),
            if (visible.isEmpty)
              _EmptyTableRow(
                message: "No promo codes match this filter.",
                icon: Icons.local_offer_rounded,
              )
            else
              ...visible.map(_PromoRow),
            _TableFooter(
                text:
                    "Showing ${visible.length} of ${_promos.length} promo codes"),
          ],
        ),
        const SizedBox(height: 22),
        // Guard-rail section (mock: "A quick check before you activate").
        const Text("A quick check before you activate",
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.ink)),
        const SizedBox(height: 2),
        Text("Keep every offer clear for customers at the till.",
            style: TextStyle(fontSize: 12, color: AppColors.muted)),
        const SizedBox(height: 12),
        Row(
          children: [
            _PromoGuideCard(
              step: "1",
              title: "Set the discount",
              body:
                  "Choose a fixed peso amount or a percentage off the order. The code must be unique.",
            ),
            const SizedBox(width: 12),
            _PromoGuideCard(
              step: "2",
              title: "Review the minimum",
              body:
                  "Confirm the minimum spend customers need to use the code before it saves.",
            ),
            const SizedBox(width: 12),
            _PromoGuideCard(
              step: "3",
              title: "Control availability",
              body:
                  "Open Edit code to review details, and activate or deactivate an offer anytime.",
            ),
          ],
        ),
      ],
    );
  }

  Widget _PromoGuideCard({
    required String step,
    required String title,
    required String body,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
          boxShadow: AppShadows.soft,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: AppColors.brandSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Text(step,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brandDark)),
            ),
            const SizedBox(height: 10),
            Text(title,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink)),
            const SizedBox(height: 4),
            Text(body,
                style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.muted,
                    height: 1.4)),
          ],
        ),
      ),
    );
  }

  Widget _PromoRow(Map<String, dynamic> p) {
    final code = p["code"] as String? ?? "CODE";
    final type = (p["discount_type"] as String? ?? "percent");
    final value = (p["discount_value"] as num?) ?? 0;
    final minOrder = (p["min_order"] as num?) ?? 0;
    final isActive = (p["is_active"] as bool?) ?? true;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          // PROMO CODE - tag tile + code + Copy code link
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.brandSoft,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.local_offer_rounded,
                      size: 15, color: AppColors.brandDark),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(code,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: .3,
                              color: AppColors.ink)),
                      const SizedBox(height: 1),
                      InkWell(
                        onTap: () => _copyPromoCode(code),
                        borderRadius: BorderRadius.circular(4),
                        child: const Text("Copy code",
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.muted)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // DISCOUNT
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                    type == "fixed"
                        ? "₱${value.toStringAsFixed(2)} off"
                        : "${value % 1 == 0 ? value.toInt() : value}% off",
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink)),
                const SizedBox(height: 1),
                Text(
                    type == "fixed" ? "Fixed amount" : "Percentage",
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.muted)),
              ],
            ),
          ),
          // MINIMUM ORDER
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("₱${minOrder % 1 == 0 ? minOrder.toInt() : minOrder}",
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink)),
                const SizedBox(height: 1),
                const Text("Minimum spend",
                    style: TextStyle(
                        fontSize: 11, color: AppColors.muted)),
              ],
            ),
          ),
          // ACTIONS — Edit code + overflow menu
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: () => _showPromoDetailDialog(p),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.inkSoft,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.line),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppRadius.field)),
                  ),
                  child: const Text("Edit code",
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 6),
                PopupMenuButton<String>(
                  tooltip: "More actions",
                  icon: const Icon(Icons.more_horiz_rounded,
                      color: AppColors.muted),
                  onSelected: (v) {
                    if (v == "toggle") _togglePromo(code);
                    if (v == "delete") _deletePromo(code);
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: "toggle",
                      child: Text(isActive
                          ? "Deactivate code"
                          : "Activate code"),
                    ),
                    const PopupMenuItem(
                      value: "delete",
                      child: Text("Delete code",
                          style: TextStyle(color: AppColors.danger)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copyPromoCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text("Code $code copied to clipboard.",
          style: const TextStyle(fontSize: 13)),
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _showCreatePromoDialog() async {
    final codeCtrl = TextEditingController();
    final valueCtrl = TextEditingController();
    final minCtrl = TextEditingController(text: "0");
    final descCtrl = TextEditingController();
    String discountType = "percent";
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Create promo code",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 440,
          child: StatefulBuilder(
            builder: (context, setLocal) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: "Code",
                    hintText: "e.g. HELLOCABA",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: discountType,
                  decoration: const InputDecoration(
                    labelText: "Discount type",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: "percent", child: Text("Percentage")),
                    DropdownMenuItem(
                        value: "fixed", child: Text("Fixed amount")),
                  ],
                  onChanged: (v) =>
                      setLocal(() => discountType = v ?? "percent"),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: valueCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: discountType == "fixed"
                        ? "Discount (₱)"
                        : "Discount (%)",
                    hintText: discountType == "fixed" ? "100" : "25",
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: minCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: "Minimum spend (₱)",
                    hintText: "500",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(
                    labelText: "Description (optional)",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text("Cancel"),
          ),
          CabagoButton(
            label: "Create code",
            small: true,
            onPressed: () {
              final code = codeCtrl.text.trim().toUpperCase();
              final value = num.tryParse(valueCtrl.text.trim());
              if (code.isEmpty || value == null || value <= 0) return;
              if (discountType == "percent" && value > 100) return;
              Navigator.of(ctx).pop();
              _createPromo(
                code: code,
                discountType: discountType,
                discountValue: value,
                minOrder: num.tryParse(minCtrl.text.trim()) ?? 0,
                description: descCtrl.text.trim(),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showPromoDetailDialog(Map<String, dynamic> p) async {
    final code = p["code"] as String? ?? "";
    final type = (p["discount_type"] as String? ?? "percent");
    final value = (p["discount_value"] as num?) ?? 0;
    final minOrder = (p["min_order"] as num?) ?? 0;
    final isActive = (p["is_active"] as bool?) ?? true;
    final uses = (p["times_used"] as num?)?.toInt() ?? 0;
    final maxUses = (p["max_uses"] as num?)?.toInt();
    final description = p["description"] as String?;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.local_offer_rounded,
                size: 18, color: AppColors.brand),
            const SizedBox(width: 10),
            Text(code,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .5)),
            const SizedBox(width: 10),
            _MonoPill(
              label: isActive ? "Active" : "Inactive",
              tone: isActive ? _MonoTone.green : _MonoTone.muted,
            ),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _PromoDetailRow(label: "Discount",
                  value: type == "fixed"
                      ? "₱${value.toStringAsFixed(2)} fixed off"
                      : "$value% off"),
              _PromoDetailRow(label: "Minimum spend",
                  value: "₱${minOrder.toStringAsFixed(2)}"),
              _PromoDetailRow(label: "Times used",
                  value: maxUses == null ? "$uses" : "$uses of $maxUses"),
              if (description != null && description.isNotEmpty)
                _PromoDetailRow(label: "Description", value: description),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _deletePromo(code);
            },
            child: const Text("Delete code",
                style: TextStyle(color: AppColors.danger)),
          ),
          CabagoButton(
            label: isActive ? "Deactivate code" : "Activate code",
            small: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              _togglePromo(code);
            },
          ),
        ],
      ),
    );
  }

  Widget _PromoDetailRow({required String label, required String value}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label,
                style: const TextStyle(
                    fontSize: 12.5, color: AppColors.muted)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink)),
          ),
        ],
      ),
    );
  }


  // =====================================================================
  // Town setup tab — mock: "Town setup" (Town details / Delivery coverage /
  // Operating hours / Delivery settings) + operations settings.
  // Town fields edit _townProfile (saved atomically via Save changes);
  // barangay deliverability/fees patch immediately (audited separately).
  // =====================================================================

  Widget _townCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
    Widget? footer,
  }) {
    return _TableCard(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.brandSoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 16, color: AppColors.brand),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
          child: child,
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
            child: footer,
          ),
      ],
    );
  }

  Widget _townField({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.muted)),
        const SizedBox(height: 6),
        child,
      ],
    );
  }

  InputDecoration _townInput(String hint, {String? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: AppColors.muted),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.line)),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      suffixText: suffix,
      suffixStyle:
          const TextStyle(fontSize: 12, color: AppColors.muted),
    );
  }

  Widget _townDropdown({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) {
    final opts = options.contains(value) ? options : [value, ...options];
    return _townField(
      label: label,
      child: DropdownButtonFormField<String>(
        key: ValueKey("$label-$_townRev"),
        value: opts.contains(value) ? value : opts.first,
        decoration: _townInput(value),
        isDense: true,
        items: [
          for (final o in opts)
            DropdownMenuItem(value: o, child: Text(o, style: const TextStyle(fontSize: 13))),
        ],
        onChanged: (v) => onChanged(v ?? value),
      ),
    );
  }

  Widget _townMoneyField({
    required String label,
    required num value,
    required ValueChanged<num> onChanged,
  }) {
    return _townField(
      label: label,
      child: TextFormField(
        key: ValueKey("$label-$_townRev"),
        initialValue: value % 1 == 0 ? "${value.toInt()}" : "$value",
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration:
            _townInput("0", suffix: null).copyWith(prefixText: "₱"),
        style: const TextStyle(fontSize: 13),
        onChanged: (v) =>
            onChanged(num.tryParse(v.trim().replaceAll(",", "")) ?? 0),
      ),
    );
  }

  Widget _townIntField({
    required String label,
    required num value,
    required ValueChanged<num> onChanged,
    String? suffix,
  }) {
    return _townField(
      label: label,
      child: TextFormField(
        key: ValueKey("$label-$_townRev"),
        initialValue: "${value.toInt()}",
        keyboardType: TextInputType.number,
        decoration: _townInput("0", suffix: suffix),
        style: const TextStyle(fontSize: 13),
        onChanged: (v) =>
            onChanged(num.tryParse(v.trim()) ?? 0),
      ),
    );
  }

  Widget _townTextField({
    required String label,
    required String value,
    required ValueChanged<String> onChanged,
  }) {
    return _townField(
      label: label,
      child: TextFormField(
        key: ValueKey("$label-$_townRev"),
        initialValue: value,
        decoration: _townInput(label),
        style: const TextStyle(fontSize: 13),
        onChanged: onChanged,
      ),
    );
  }

  Widget _townHoursRow(Map<String, dynamic> h, int index) {
    final enabled = (h["enabled"] as bool?) ?? true;
    final day = (h["day"] as String?) ?? "";
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Switch(
              value: enabled,
              activeThumbColor: AppColors.brand,
              onChanged: (v) => setState(() {
                final hours = _townProfile!["hours"] as List;
                (hours[index] as Map)["enabled"] = v;
              }),
            ),
          ),
          SizedBox(
            width: 86,
            child: Text(day,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: enabled ? AppColors.ink : AppColors.muted)),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 92,
            child: Opacity(
              opacity: enabled ? 1 : 0.45,
              child: TextFormField(
                key: ValueKey("open-$day-$_townRev"),
                enabled: enabled,
                initialValue: (h["open"] as String?) ?? "08:00",
                decoration: _townInput("08:00").copyWith(
                  suffixIcon: const Icon(Icons.schedule_rounded,
                      size: 16, color: AppColors.muted),
                  suffixIconConstraints:
                      const BoxConstraints(minWidth: 0, minHeight: 0),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
                style: const TextStyle(fontSize: 12.5),
                onChanged: (v) => setState(() {
                  final hours = _townProfile!["hours"] as List;
                  (hours[index] as Map)["open"] = v.trim();
                }),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 92,
            child: Opacity(
              opacity: enabled ? 1 : 0.45,
              child: TextFormField(
                key: ValueKey("close-$day-$_townRev"),
                enabled: enabled,
                initialValue: (h["close"] as String?) ?? "21:00",
                decoration: _townInput("21:00").copyWith(
                  suffixIcon: const Icon(Icons.schedule_rounded,
                      size: 16, color: AppColors.muted),
                  suffixIconConstraints:
                      const BoxConstraints(minWidth: 0, minHeight: 0),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
                style: const TextStyle(fontSize: 12.5),
                onChanged: (v) => setState(() {
                  final hours = _townProfile!["hours"] as List;
                  (hours[index] as Map)["close"] = v.trim();
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _townCoverageCard(
      List<Map<String, dynamic>> deliverableList, int deliverableCount) {
    final chips = (<Map<String, dynamic>>[
      ...deliverableList,
    ])
      ..sort((a, b) =>
          ((a["name"] as String?) ?? "").compareTo((b["name"] as String?) ?? ""));
    final visible = chips.take(6).toList();
    final extra = chips.length - visible.length;
    return _townCard(
      icon: Icons.map_rounded,
      title: "Delivery coverage",
      subtitle: "Limit delivery to your selected service areas.",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text("$deliverableCount",
                  style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink)),
              const SizedBox(width: 6),
              const Text("Deliverable",
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkSoft)),
              const Spacer(),
              Text("${_barangays.length}",
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink)),
              const SizedBox(width: 4),
              const Text("barangays total",
                  style: TextStyle(
                      fontSize: 12.5, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            const Text("No deliverable areas yet. Tap Manage areas to enable.",
                style: TextStyle(fontSize: 12, color: AppColors.muted))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in visible)
                  Container(
                    padding: const EdgeInsets.only(left: 10, right: 6, top: 5, bottom: 5),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      border: Border.all(color: AppColors.line),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text((b["name"] as String?) ?? "Barangay",
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.inkSoft)),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: _barangayActing
                              ? null
                              : () async {
                                  final id = (b["id"] as num?)?.toInt();
                                  if (id == null) return;
                                  setState(() => _barangayActing = true);
                                  final ok = await _toggleBarangayCoverage(id, false);
                                  if (mounted) {
                                    setState(() => _barangayActing = false);
                                  }
                                  if (!ok && mounted) setState(() {});
                                },
                          borderRadius: BorderRadius.circular(999),
                          child: const Padding(
                            padding: EdgeInsets.all(3),
                            child: Icon(Icons.close_rounded,
                                size: 13, color: AppColors.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (extra > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.brandSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text("+$extra more",
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.brand)),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text("Other addresses cannot check out",
                    style: TextStyle(
                        fontSize: 12, color: AppColors.muted)),
              ),
              OutlinedButton.icon(
                onPressed: _showEditAreasDialog,
                icon: const Icon(Icons.tune_rounded, size: 14),
                label: const Text("Manage areas",
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.inkSoft,
                  side: const BorderSide(color: AppColors.line),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                          AppRadius.field)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTown() {
    final p = _townProfile;
    if (p == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Town setup",
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.02)),
          const SizedBox(height: 4),
          Text("Shape where, when, and how CabaGo delivers in your town.",
              style: TextStyle(fontSize: 13.5, color: AppColors.muted)),
          const SizedBox(height: 24),
          _TableCard(
            children: [
              Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 14),
                    const Text("Loading town setup...",
                        style:
                            TextStyle(fontSize: 13, color: AppColors.muted)),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => _load("town"),
                      child: const Text("Retry"),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    }
    final deliverableList = _barangays
        .where((b) => (b["is_deliverable"] as bool?) == true)
        .toList();
    final deliverableCount = deliverableList.length;
    final delivery = _townDelivery();
    final hours = _townHours();
    final accepting = (p["accepting_orders"] as bool?) ?? true;
    final townName = (p["name"] as String?) ?? "Cabadbaran";
    final mode = (_settings["delivery_mode"] as String?) ?? "flat";
    final wide = MediaQuery.sizeOf(context).width > 900;
    final statusPillBg = accepting ? AppColors.successBg : const Color(0xFFFEF3E2);
    final statusPillFg = accepting ? AppColors.successInk : AppColors.statusPreparing;

    final townDetailsCard = _townCard(
      icon: Icons.place_rounded,
      title: "Town details",
      subtitle: "The location customers see at checkout.",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _townTextField(
                label: "Town / city name",
                value: (p["name"] as String?) ?? "",
                onChanged: (v) => _townProfile!["name"] = v,
              )),
              const SizedBox(width: 12),
              Expanded(child: _townDropdown(
                label: "Province",
                value: (p["province"] as String?) ?? "Agusan del Norte",
                options: const [
                  "Agusan del Norte", "Agusan del Sur", "Surigao del Norte",
                  "Surigao del Sur", "Cebu", "Bohol", "Leyte",
                  "Davao del Norte", "Cotabato", "Metro Manila",
                ],
                onChanged: (v) => _townProfile!["province"] = v,
              )),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _townDropdown(
                label: "Country",
                value: (p["country"] as String?) ?? "Philippines",
                options: const ["Philippines", "Singapore", "Malaysia", "Indonesia"],
                onChanged: (v) => _townProfile!["country"] = v,
              )),
              const SizedBox(width: 12),
              Expanded(child: _townDropdown(
                label: "Time zone",
                value: (p["timezone"] as String?) ?? "Asia/Manila (UTC+8)",
                options: const [
                  "Asia/Manila (UTC+8)", "Asia/Manila", "UTC",
                  "Asia/Singapore", "Asia/Kuala_Lumpur",
                ],
                onChanged: (v) => _townProfile!["timezone"] = v,
              )),
            ],
          ),
        ],
      ),
    );
    final coverageCard = _townCoverageCard(deliverableList, deliverableCount);
    final hoursCard = _townCard(
      icon: Icons.schedule_rounded,
      title: "Operating hours",
      subtitle: "Order acceptance hours, in Philippine time.",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(width: 92),
              const SizedBox(
                width: 86,
                child: Text("DAY",
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.muted,
                        letterSpacing: .4)),
              ),
              const SizedBox(width: 8),
              const SizedBox(
                  width: 92,
                  child: Text("OPENS",
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.muted,
                          letterSpacing: .4))),
              const SizedBox(width: 8),
              const SizedBox(
                  width: 92,
                  child: Text("CLOSES",
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.muted,
                          letterSpacing: .4))),
            ],
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < hours.length; i++) _townHoursRow(hours[i], i),
        ],
      ),
      footer: const Text(
          "Outside these hours, customers can browse but cannot order.",
          style: TextStyle(fontSize: 12, color: AppColors.muted)),
    );
    final deliveryCard = _townCard(
      icon: Icons.pedal_bike_rounded,
      title: "Delivery settings",
      subtitle: "Default fees and timing for this service area.",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _townMoneyField(
                label: "Base delivery fee",
                value: (delivery["base_delivery_fee"] as num?) ?? 35,
                onChanged: (v) =>
                    (_townProfile!["delivery"] as Map)["base_delivery_fee"] = v,
              )),
              const SizedBox(width: 12),
              Expanded(child: _townMoneyField(
                label: "Minimum order",
                value: (delivery["minimum_order"] as num?) ?? 100,
                onChanged: (v) =>
                    (_townProfile!["delivery"] as Map)["minimum_order"] = v,
              )),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _townIntField(
                label: "Included distance",
                value: (delivery["included_km"] as num?) ?? 3,
                suffix: "km",
                onChanged: (v) =>
                    (_townProfile!["delivery"] as Map)["included_km"] = v,
              )),
              const SizedBox(width: 12),
              Expanded(child: _townMoneyField(
                label: "Additional fee / km",
                value: (delivery["fee_per_km"] as num?) ?? 10,
                onChanged: (v) =>
                    (_townProfile!["delivery"] as Map)["fee_per_km"] = v,
              )),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _townField(
                  label: "Estimated delivery",
                  child: Row(
                    children: [
                      Expanded(child: TextFormField(
                        key: ValueKey("eta-min-$_townRev"),
                        initialValue: "${(delivery["eta_min"] as num?)?.toInt() ?? 30}",
                        keyboardType: TextInputType.number,
                        decoration: _townInput("30"),
                        style: const TextStyle(fontSize: 13),
                        onChanged: (v) => setState(() =>
                            (_townProfile!["delivery"] as Map)["eta_min"] =
                                num.tryParse(v.trim()) ?? 30),
                      )),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text("-",
                            style: TextStyle(
                                fontSize: 13, color: AppColors.muted)),
                      ),
                      Expanded(child: TextFormField(
                        key: ValueKey("eta-max-$_townRev"),
                        initialValue: "${(delivery["eta_max"] as num?)?.toInt() ?? 45}",
                        keyboardType: TextInputType.number,
                        decoration: _townInput("45"),
                        style: const TextStyle(fontSize: 13),
                        onChanged: (v) => setState(() =>
                            (_townProfile!["delivery"] as Map)["eta_max"] =
                                num.tryParse(v.trim()) ?? 45),
                      )),
                      const SizedBox(width: 8),
                      const Text("min",
                          style: TextStyle(
                              fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: _townIntField(
                label: "Last order before closing",
                value: (delivery["last_order_minutes"] as num?) ?? 15,
                suffix: "min",
                onChanged: (v) =>
                    (_townProfile!["delivery"] as Map)["last_order_minutes"] = v,
              )),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text("Accept delivery orders",
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink)),
                    const SizedBox(height: 2),
                    Text(
                        accepting
                            ? "New orders are accepted in this town."
                            : "Paused. New orders cannot be placed.",
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.muted)),
                  ],
                ),
              ),
              Switch(
                value: accepting,
                activeThumbColor: AppColors.brand,
                onChanged: (v) =>
                    setState(() => _townProfile!["accepting_orders"] = v),
              ),
            ],
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Town setup",
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02)),
                  const SizedBox(height: 4),
                  Text("Shape where, when, and how CabaGo delivers in your town.",
                      style:
                          TextStyle(fontSize: 13.5, color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed:
                  (_townSaving || !_townDirty()) ? null : _cancelTownEdits,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.inkSoft,
                side: const BorderSide(color: AppColors.line),
              ),
              child: const Text("Cancel"),
            ),
            const SizedBox(width: 10),
            CabagoButton(
              label: "Save changes",
              small: true,
              icon: _townSaving ? null : Icons.check_rounded,
              onPressed: (_townSaving || !_townDirty()) ? null : _saveTownProfile,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: AppColors.line),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.location_city_rounded,
                      size: 14, color: AppColors.muted),
                  const SizedBox(width: 8),
                  Text(townName,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink)),
                  const SizedBox(width: 4),
                  const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 16, color: AppColors.muted),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: statusPillBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(accepting ? "Active" : "Paused",
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: statusPillFg)),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text("Live configuration · Saved to checkout",
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ),
            Text("Town ID: ${p["town_id"] ?? "TWN-001"}",
                style: const TextStyle(
                    fontSize: 12, color: AppColors.muted)),
          ],
        ),
        const SizedBox(height: 16),
        if (wide) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: townDetailsCard),
              const SizedBox(width: 16),
              Expanded(child: coverageCard),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: hoursCard),
              const SizedBox(width: 16),
              Expanded(child: deliveryCard),
            ],
          ),
        ] else ...[
          townDetailsCard,
          const SizedBox(height: 16),
          coverageCard,
          const SizedBox(height: 16),
          hoursCard,
          const SizedBox(height: 16),
          deliveryCard,
        ],
        const SizedBox(height: 16),
        _operationsSettingsCard(mode),
        const SizedBox(height: 14),
        _BottomNote(
          icon: Icons.info_outline_rounded,
          text:
              "Changes apply to new orders only. Existing orders keep their fees. Every saved update is recorded in the audit log.",
          trailingLabel: "View audit log  ->",
          onTrailing: () {
            setState(() => _tab = "audit");
            _load("audit");
          },
        ),
      ],
    );
  }

  Widget _operationsSettingsCard(String mode) {
    return _townCard(
      icon: Icons.settings_rounded,
      title: "Operations settings",
      subtitle: "Checkout pricing modes and rider operations.",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 230,
                child: DropdownButtonFormField<String>(
                  value: (mode == "flat" || mode == "per_barangay") ? mode : "flat",
                  decoration: const InputDecoration(
                    labelText: "Delivery mode",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: "flat", child: Text("Flat delivery fee")),
                    DropdownMenuItem(
                        value: "per_barangay", child: Text("Per-barangay fee")),
                  ],
                  onChanged: (v) =>
                      setState(() => _settings["delivery_mode"] = v ?? "flat"),
                ),
              ),
              SizedBox(
                width: 180,
                child: TextFormField(
                  key: ValueKey("svc-fee-$_townRev"),
                  initialValue: "${(_settings["service_fee"] as num?) ?? 0}",
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: "Service fee (₱)",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => _settings["service_fee"] =
                      num.tryParse(v.trim()) ?? 0,
                ),
              ),
              SizedBox(
                width: 180,
                child: TextFormField(
                  key: ValueKey("rider-payout-$_townRev"),
                  initialValue: "${(_settings["rider_payout"] as num?) ?? 30}",
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: "Rider payout (₱)",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => _settings["rider_payout"] =
                      num.tryParse(v.trim()) ?? 30,
                ),
              ),
              SizedBox(
                width: 180,
                child: TextFormField(
                  key: ValueKey("accept-timeout-$_townRev"),
                  initialValue:
                      "${(_settings["order_accept_timeout_min"] as num?)?.toInt() ?? 10}",
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: "Accept timeout (min)",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => _settings["order_accept_timeout_min"] =
                      num.tryParse(v.trim())?.toInt(),
                ),
              ),
              SizedBox(
                width: 180,
                child: TextFormField(
                  key: ValueKey("pickup-timeout-$_townRev"),
                  initialValue:
                      "${(_settings["order_pickup_timeout_min"] as num?)?.toInt() ?? 30}",
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: "Pickup timeout (min)",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => _settings["order_pickup_timeout_min"] =
                      num.tryParse(v.trim())?.toInt(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(
                child: Text(
                    "Save pricing and rider settings separately from town details.",
                    style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ),
              CabagoButton(
                label: "Save operations",
                small: true,
                onPressed: () => _saveTownSettings(
                  deliveryMode: mode == "per_barangay" ? "per_barangay" : "flat",
                  serviceFee: (_settings["service_fee"] as num?) ?? 0,
                  riderPayout: (_settings["rider_payout"] as num?),
                  acceptTimeout:
                      (_settings["order_accept_timeout_min"] as num?)?.toInt(),
                  pickupTimeout:
                      (_settings["order_pickup_timeout_min"] as num?)?.toInt(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }


  Future<void> _showEditAreasDialog() async {
    String query = "";
    String areaFilter = "all"; // all | deliverable | unavailable
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delivery areas",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 720,
          child: StatefulBuilder(
            builder: (context, setLocal) {
              final sorted = ([..._barangays])
                ..sort((a, b) => ((a["name"] as String?) ?? "")
                    .compareTo((b["name"] as String?) ?? ""));
              final deliverable =
                  sorted.where((b) => (b["is_deliverable"] as bool?) == true).length;
              final unavailable = sorted.length - deliverable;
              final visible = sorted.where((b) {
                if (areaFilter == "deliverable" &&
                    (b["is_deliverable"] as bool?) != true) {
                  return false;
                }
                if (areaFilter == "unavailable" &&
                    (b["is_deliverable"] as bool?) == true) {
                  return false;
                }
                final q = query.trim().toLowerCase();
                if (q.isEmpty) return true;
                return ((b["name"] as String?) ?? "").toLowerCase().contains(q);
              }).toList();
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                      "Manage barangay fees and availability in Cabadbaran.",
                      style:
                          TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      _AreaBadge(
                          label: "${sorted.length} barangays",
                          tone: "muted"),
                      _AreaBadge(
                          label: "$deliverable deliverable",
                          tone: "green"),
                      _AreaBadge(
                          label: "$unavailable unavailable",
                          tone: "muted"),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: "Search barangay",
                            prefixIcon: const Icon(Icons.search_rounded,
                                size: 17, color: AppColors.muted),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            isDense: true,
                          ),
                          onChanged: (v) => setLocal(() => query = v),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 150,
                        child: DropdownButtonFormField<String>(
                          value: areaFilter,
                          decoration: const InputDecoration(
                            labelText: "All areas",
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(
                                value: "all", child: Text("All areas")),
                            DropdownMenuItem(
                                value: "deliverable",
                                child: Text("Deliverable")),
                            DropdownMenuItem(
                                value: "unavailable",
                                child: Text("Unavailable")),
                          ],
                          onChanged: (v) =>
                              setLocal(() => areaFilter = v ?? "all"),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _TableHeader(
                    children: [
                      _HeaderCell("BARANGAY", flex: 3),
                      _HeaderCell("DELIVERY FEE", flex: 3),
                      _HeaderCell("DELIVERABLE", flex: 3),
                      _HeaderCell("", flex: 1),
                    ],
                  ),
                  SizedBox(
                    height: 380,
                    child: visible.isEmpty
                        ? const Center(
                            child: Text("No areas match.",
                                style:
                                    TextStyle(fontSize: 12, color: AppColors.muted)))
                        : ListView.separated(
                            itemCount: visible.length,
                            separatorBuilder: (_, __) => const Divider(
                                height: 1, color: AppColors.line),
                            itemBuilder: (_, i) {
                              final b = visible[i];
                              final id = (b["id"] as num?)?.toInt();
                              final name = (b["name"] as String?) ?? "Barangay";
                              final fee = b["delivery_fee"] as num?;
                              final on = (b["is_deliverable"] as bool?) ?? true;
                              final feeCtrl = TextEditingController(
                                  text: fee == null
                                      ? ""
                                      : (fee % 1 == 0
                                          ? "${fee.toInt()}"
                                          : "$fee"));
                              return Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.ink)),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 90,
                                          child: TextField(
                                            controller: feeCtrl,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                    decimal: true),
                                            decoration: const InputDecoration(
                                              prefixText: "₱ ",
                                              isDense: true,
                                              contentPadding:
                                                  EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 8),
                                              border: OutlineInputBorder(),
                                            ),
                                            style:
                                                const TextStyle(fontSize: 12.5),
                                            onSubmitted: (v) async {
                                              if (id == null) return;
                                              if (v.trim().isEmpty) return;
                                              final ok = await _setBarangayFee(
                                                  id,
                                                  num.tryParse(v.trim()) ??
                                                      0);
                                              if (ok) {
                                                setLocal(() {});
                                                if (mounted) setState(() {});
                                              }
                                            },
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: id == null
                                              ? null
                                              : () async {
                                                  final v =
                                                      feeCtrl.text.trim();
                                                  if (v.isEmpty) return;
                                                  final ok =
                                                      await _setBarangayFee(
                                                          id,
                                                          num.tryParse(v) ??
                                                              0);
                                                  if (ok) {
                                                    setLocal(() {});
                                                    if (mounted) {
                                                      setState(() {});
                                                    }
                                                  }
                                                },
                                          style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8),
                                              minimumSize:
                                                  const Size(0, 32),
                                              foregroundColor:
                                                  AppColors.brand),
                                          child: const Text("Apply",
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Row(
                                      children: [
                                        Switch(
                                          value: on,
                                          activeThumbColor: AppColors.brand,
                                          onChanged: id == null
                                              ? null
                                              : (v) async {
                                                  final ok =
                                                      await _toggleBarangayCoverage(
                                                          id, v);
                                                  if (ok) {
                                                    setLocal(() {});
                                                    if (mounted) setState(() {});
                                                  }
                                                },
                                        ),
                                        Text(on ? "On" : "Off",
                                            style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.inkSoft)),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 1,
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: IconButton(
                                        onPressed: id == null
                                            ? null
                                            : () async {
                                                final ok = await _confirmDialog(
                                                  title: "Remove $name?",
                                                  message:
                                                      "This area will no longer be available for delivery or checkout.",
                                                  confirmLabel: "Remove area",
                                                );
                                                if (ok == true) {
                                                  await _deleteBarangay(id);
                                                  setLocal(() {});
                                                }
                                              },
                                        tooltip: "Remove area",
                                        icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: AppColors.muted),
                                        visualDensity:
                                            VisualDensity.compact,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 10),
                  const Row(
                    children: [
                      Icon(Icons.info_outline_rounded,
                          size: 14, color: AppColors.muted),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                            "Apply a fee to its barangay. Turn delivery off to prevent checkout in that area.",
                            style: TextStyle(
                                fontSize: 11.5, color: AppColors.muted)),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              _showAddBarangayDialog();
            },
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text("Add area"),
          ),
          const Spacer(),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text("Cancel"),
          ),
          CabagoButton(
            label: "Save areas",
            small: true,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
    );
  }

  Widget _AreaBadge({required String label, required String tone}) {
    final bg = tone == "green" ? AppColors.successBg : AppColors.creamDeep;
    final fg = tone == "green" ? AppColors.successInk : AppColors.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
    );
  }

    Future<void> _showAddBarangayDialog() async {
    final nameCtrl = TextEditingController();
    final feeCtrl = TextEditingController();
    bool deliverable = true;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Add delivery area",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 400,
          child: StatefulBuilder(
            builder: (context, setLocal) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: "Barangay name",
                    hintText: "e.g. Poblacion 2",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: feeCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true),
                  decoration: const InputDecoration(
                    labelText: "Delivery fee (₱, optional)",
                    hintText: "Leave empty to use the default fee",
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  value: deliverable,
                  onChanged: (v) =>
                      setLocal(() => deliverable = v ?? true),
                  title: const Text("Deliverable",
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text("Cancel"),
          ),
          CabagoButton(
            label: "Add area",
            small: true,
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final fee = num.tryParse(feeCtrl.text.trim());
              Navigator.of(ctx).pop();
              _createBarangay(
                name: name,
                fee: fee,
                isDeliverable: deliverable,
              );
            },
          ),
        ],
      ),
    );
  }


  // =====================================================================
  // Audit log tab — mock: "Audit log" (expandable, read-only).
  // =====================================================================

  // =====================================================================
  // Security tab - the monitoring dashboard (handout §13)
  // =====================================================================

  Map<String, dynamic> _securitySummary = const {};
  List<Map<String, dynamic>> _securityHourly = const [];
  List<Map<String, dynamic>> _securityTopIps = const [];
  List<Map<String, dynamic>> _securityFlags = const [];
  List<Map<String, dynamic>> _securityEvents = const [];
  String _securityEventType = "";
  String _securityUsername = "";
  String _securityIp = "";

  Future<void> _loadSecurity() async {
    try {
      final summary =
          await ApiClient.instance.get(ApiEndpoints.adminSecurityDashboard);
      final hourly =
          await ApiClient.instance.get(ApiEndpoints.adminSecurityHourly);
      final ips = await ApiClient.instance.get(ApiEndpoints.adminSecurityTopIps);
      final flags =
          await ApiClient.instance.get(ApiEndpoints.adminSecurityFlags);
      final events = await ApiClient.instance.get(
        ApiEndpoints.adminSecurityActivity,
        query: {
          "page": 1,
          "per_page": 50,
          if (_securityEventType.isNotEmpty) "event_type": _securityEventType,
          if (_securityUsername.isNotEmpty) "username": _securityUsername,
          if (_securityIp.isNotEmpty) "ip_address": _securityIp,
        },
      );
      if (!mounted) return;
      setState(() {
        _securitySummary =
            ((summary["summary"] ?? const {}) as Map).cast<String, dynamic>();
        _securityHourly =
            List<Map<String, dynamic>>.from((hourly["items"] ?? const []) as List);
        _securityTopIps =
            List<Map<String, dynamic>>.from((ips["items"] ?? const []) as List);
        _securityFlags =
            List<Map<String, dynamic>>.from((flags["items"] ?? const []) as List);
        _securityEvents =
            List<Map<String, dynamic>>.from((events["items"] ?? const []) as List);
      });
    } catch (e) {
      _showError(e);
    }
  }

  Widget _buildSecurity() {
    final s = _securitySummary;
    final maxHour = _securityHourly.fold<int>(
            0, (best, row) => (row["count"] as int? ?? 0) > best ? row["count"] as int : best) +
        1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Security monitoring",
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.02)),
        const SizedBox(height: 4),
        Text("A read-only view of the activity log - nothing here can be edited or deleted.",
            style: TextStyle(fontSize: 13.5, color: AppColors.muted)),
        const SizedBox(height: 18),
        // 1. Today's summary cards (§13.2 element 1)
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _SecurityStat(
                label: "Successful log-ins",
                value: "${s["successful_logins"] ?? 0}",
                tone: "green"),
            _SecurityStat(
                label: "Failed log-ins",
                value: "${s["failed_logins"] ?? 0}",
                tone: "red"),
            _SecurityStat(
                label: "Lockouts today",
                value: "${s["accounts_locked_now"] ?? 0}",
                tone: "amber"),
            _SecurityStat(
                label: "IPs blocked",
                value: "${s["ips_blocked_now"] ?? 0}",
                tone: "red"),
            _SecurityStat(
                label: "OTPs sent",
                value: "${s["otps_sent"] ?? 0}",
                tone: "plain"),
            _SecurityStat(
                label: "OTPs failed",
                value: "${s["otps_failed"] ?? 0}",
                tone: "amber"),
            _SecurityStat(
                label: "Alert emails",
                value: "${s["alert_emails_sent"] ?? 0}",
                tone: "plain"),
          ],
        ),
        const SizedBox(height: 18),
        // 2 + 3. Failed log-ins per hour and the top IPs.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: _TableCard(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
                    child: Text("Failed log-ins per hour",
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                    child: SizedBox(
                      height: 150,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final row in _securityHourly)
                            Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Container(
                                      height:
                                          26 * ((row["count"] as int? ?? 0) / maxHour),
                                      decoration: BoxDecoration(
                                        color: (row["count"] as int? ?? 0) > 0
                                            ? AppColors.brand
                                            : AppColors.line,
                                        borderRadius:
                                            const BorderRadius.vertical(
                                                top: Radius.circular(3)),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      "${(row["hour"] as String? ?? "").split(" ").last}",
                                      style: const TextStyle(
                                          fontSize: 8.5,
                                          color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: _TableCard(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
                    child: Text("Top IP addresses",
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink)),
                  ),
                  if (_securityTopIps.isEmpty)
                    _EmptyTableRow(
                      message: "No failed log-ins in the last 24 hours.",
                      icon: Icons.public_rounded,
                    )
                  else
                    for (final row in _securityTopIps)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 7),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text("${row["ip_address"]}",
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink)),
                            ),
                            Text("${row["failures"]} failures",
                                style: const TextStyle(
                                    fontSize: 12, color: AppColors.muted)),
                            const SizedBox(width: 8),
                            _MonoPill(
                              label: (row["blocked"] == true) ? "Blocked" : "Open",
                              tone: (row["blocked"] == true)
                                  ? _MonoTone.amber
                                  : _MonoTone.muted,
                            ),
                          ],
                        ),
                      ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // 4. Flags written by scripts/monitor.py
        _TableCard(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Row(
                children: [
                  Icon(Icons.flag_rounded, size: 16, color: AppColors.brand),
                  SizedBox(width: 8),
                  Text("Findings from the monitoring script",
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink)),
                ],
              ),
            ),
            if (_securityFlags.isEmpty)
              _EmptyTableRow(
                message:
                    "No findings yet - run \"python scripts/monitor.py\" to scan the log.",
                icon: Icons.flag_outlined,
              )
            else
              for (final flag in _securityFlags)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  child: Row(
                    children: [
                      _MonoPill(
                        label: "${flag["severity"]}",
                        tone: (flag["severity"] == "HIGH")
                            ? _MonoTone.amber
                            : (flag["severity"] == "LOW")
                                ? _MonoTone.muted
                                : _MonoTone.brand,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text("${flag["pattern"]}",
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ink)),
                            Text("${flag["summary"] ?? ""}",
                                style: const TextStyle(
                                    fontSize: 11.5, color: AppColors.muted)),
                          ],
                        ),
                      ),
                      Text("${flag["target"]}",
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.inkSoft)),
                    ],
                  ),
                ),
            const SizedBox(height: 10),
          ],
        ),
        const SizedBox(height: 16),
        // 5. The latest events, with filters
        _TableCard(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text("Recent events",
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink)),
                  SizedBox(
                    width: 180,
                    child: TextField(
                      onChanged: (v) => setState(() => _securityUsername = v),
                      decoration: const InputDecoration(
                        hintText: "Username",
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: TextField(
                      onChanged: (v) => setState(() => _securityIp = v),
                      decoration: const InputDecoration(
                        hintText: "IP address",
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<String>(
                      value: _securityEventType.isEmpty ? null : _securityEventType,
                      isDense: true,
                      decoration: const InputDecoration(
                          labelText: "Event type", isDense: true),
                      items: const [
                        DropdownMenuItem(value: "", child: Text("All events")),
                        DropdownMenuItem(
                            value: "LOGIN_FAILED", child: Text("LOGIN_FAILED")),
                        DropdownMenuItem(
                            value: "LOGIN_SUCCESS",
                            child: Text("LOGIN_SUCCESS")),
                        DropdownMenuItem(
                            value: "OTP_FAILED", child: Text("OTP_FAILED")),
                        DropdownMenuItem(
                            value: "LOCKOUT_TIER_1",
                            child: Text("LOCKOUT_TIER_1")),
                        DropdownMenuItem(
                            value: "IP_BLOCKED", child: Text("IP_BLOCKED")),
                        DropdownMenuItem(
                            value: "ADMIN_ACCESS_DENIED",
                            child: Text("ADMIN_ACCESS_DENIED")),
                      ],
                      onChanged: (v) =>
                          setState(() => _securityEventType = v ?? ""),
                    ),
                  ),
                  CabagoButton(
                    label: "Apply",
                    small: true,
                    onPressed: _loadSecurity,
                  ),
                ],
              ),
            ),
            _TableHeader(
              children: [
                _HeaderCell("WHEN", flex: 2),
                _HeaderCell("EVENT", flex: 2),
                _HeaderCell("USERNAME TYPED", flex: 2),
                _HeaderCell("IP", flex: 2),
                _HeaderCell("DETAIL", flex: 3),
              ],
            ),
            if (_securityEvents.isEmpty)
              _EmptyTableRow(
                message: "No events match these filters.",
                icon: Icons.fact_check_outlined,
              )
            else
              for (final row in _securityEvents)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: const BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: AppColors.line)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          formatDateTime(row["created_at"] as String?),
                          style: const TextStyle(
                              fontSize: 11.5, color: AppColors.muted),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text("${row["event_type"]}",
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink)),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text("${row["username_typed"] ?? "-"}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.inkSoft)),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text("${row["ip_address"] ?? "-"}",
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.inkSoft)),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text("${row["details"] ?? ""}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11.5, color: AppColors.muted)),
                      ),
                    ],
                  ),
                ),
          ],
        ),
        const SizedBox(height: 14),
        _BottomNote(
          icon: Icons.lock_clock_rounded,
          text:
              "Audit events are read-only. Rows are only ever added - the dashboard never edits or deletes them.",
        ),
      ],
    );
  }

  Widget _buildAudit() {
    final visible = _visibleAuditLogs();
    final allCount = _auditLogs.length;
    final accessCount = _auditLogs.where(_auditIsAccess).length;
    final configCount = _auditLogs.where(_auditIsConfig).length;
    final actorIds = <int>{
      for (final v in _auditLogs.map((e) => (e["actor_user_id"] as num?)?.toInt()))
        if (v != null) v,
    };
    final verbs = <String>{
      for (final e in _auditLogs) _auditVerb(e),
    };
    final start = _auditLogs.isEmpty
        ? 0
        : ((_auditPage - 1) * _auditPerPage) + 1;
    final end = _auditLogs.isEmpty
        ? 0
        : (((_auditPage) * _auditPerPage) > _auditTotal
            ? _auditTotal
            : _auditPage * _auditPerPage);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Audit log",
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.02)),
                  const SizedBox(height: 4),
                  Text(
                      "A clear record of who changed what across your CabaGo workspace.",
                      style:
                          TextStyle(fontSize: 13.5, color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: _exportAudit,
              icon: const Icon(Icons.ios_share_rounded, size: 15),
              label: const Text("Export log",
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.inkSoft,
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.line),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.field)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _UnderlineTabs(
          tabs: [
            ("all", "All activity", allCount),
            ("access", "Access changes", accessCount),
            ("config", "Configuration changes", configCount),
          ],
          current: _auditTab,
          onChanged: (k) => setState(() => _auditTab = k),
        ),
        _FilterBar(
          children: [
            _SearchBox(
              hint: "Search activity or record",
              onChanged: (v) => setState(() => _auditQuery = v),
            ),
            const SizedBox(width: 10),
            _FilterDropdown(
              value: _auditRange,
              width: 140,
              options: const [
                ("all", "All time"),
                ("week", "Last 7 days"),
                ("month", "Last 30 days"),
              ],
              onChanged: (v) => setState(() => _auditRange = v ?? "all"),
            ),
            const SizedBox(width: 10),
            _FilterDropdown(
              value: _auditActionFilter,
              width: 160,
              options: [
                ("all", "All actions"),
                for (final v in verbs) (v.toLowerCase(), v),
              ],
              onChanged: (v) =>
                  setState(() => _auditActionFilter = v ?? "all"),
            ),
            const SizedBox(width: 10),
            _FilterDropdown(
              value: _auditActorFilter,
              width: 170,
              options: [
                ("all", "All actors"),
                for (final id in actorIds)
                  ("$id",
                      _auditLogs
                          .where((e) => (e["actor_user_id"] as num?)?.toInt() == id)
                          .map((e) => _actorName(e))
                          .firstWhere((n) => n.isNotEmpty, orElse: () => "Admin #$id")),
              ],
              onChanged: (v) =>
                  setState(() => _auditActorFilter = v ?? "all"),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _TableCard(
          children: [
            _TableHeader(
              children: [
                _HeaderCell("TIMESTAMP", flex: 2),
                _HeaderCell("ACTOR", flex: 3),
                _HeaderCell("ACTION", flex: 3),
                _HeaderCell("AFFECTED RECORD", flex: 3),
              ],
            ),
            if (_auditLogs.isEmpty)
              _EmptyTableRow(
                message: "No admin actions recorded yet.",
                icon: Icons.fact_check_rounded,
              )
            else if (visible.isEmpty)
              _EmptyTableRow(
                message: "No events match these filters.",
                icon: Icons.search_off_rounded,
              )
            else
              ...visible.map(_AuditRow),
            _auditFooter(start, end),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(Icons.info_outline_rounded,
                size: 14, color: AppColors.muted),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                  "Audit events are read-only. Expand an event to review the changes.",
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ),
            const Text("Live operational data",
                style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
          ],
        ),
      ],
    );
  }

  Widget _auditFooter(int start, int end) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
                "Showing $start–$end of $_auditTotal events · All times in PHT (UTC+8)",
                style: const TextStyle(
                    fontSize: 11.5, color: AppColors.muted)),
          ),
          IconButton(
            onPressed: (_auditLoadingMore || _auditPage <= 1)
                ? null
                : () => _gotoAuditPage(_auditPage - 1),
            icon: const Icon(Icons.chevron_left_rounded, size: 18),
            visualDensity: VisualDensity.compact,
          ),
          Text("$_auditPage of ${_auditPages < 1 ? 1 : _auditPages}",
              style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.inkSoft)),
          IconButton(
            onPressed: (_auditLoadingMore || _auditPage >= _auditPages)
                ? null
                : () => _gotoAuditPage(_auditPage + 1),
            icon: const Icon(Icons.chevron_right_rounded, size: 18),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _AuditRow(Map<String, dynamic> e) {
    final id = (e["id"] as num?)?.toInt();
    final verb = _auditVerb(e);
    final summary = _auditSummary(e);
    final target = _auditTarget(e);
    final actorName = _actorName(e);
    final actorEmail = _userEmail((e["actor_user_id"] as num?)?.toInt()) ?? "";
    final expanded = id != null && _auditExpanded.contains(id);

    return Container(
      decoration: BoxDecoration(
        color: expanded ? const Color(0xFFFFF7ED) : Colors.white,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(0),
          bottomRight: Radius.circular(0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              if (id == null) return;
              setState(() {
                if (_auditExpanded.contains(id)) {
                  _auditExpanded.remove(id);
                } else {
                  _auditExpanded.add(id);
                }
              });
            },
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.line)),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_formatAuditDate(e["created_at"] as String?),
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink)),
                        const SizedBox(height: 1),
                        Text(_formatAuditTime(e["created_at"] as String?),
                            style: const TextStyle(
                                fontSize: 11.5, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Row(
                      children: [
                        _Avatar(actorName, size: 28),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(actorName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink)),
                              if (actorEmail.isNotEmpty)
                                Text(actorEmail,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _auditVerbBg(verb),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(verb,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: _auditVerbFg(verb))),
                        ),
                        const SizedBox(height: 3),
                        Text(summary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11.5, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(target.$1,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink)),
                              const SizedBox(height: 1),
                              Text(target.$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.muted)),
                            ],
                          ),
                        ),
                        Icon(
                            expanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: AppColors.muted),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (expanded) _auditExpandedPane(e, target.$1),
        ],
      ),
    );
  }

  Widget _auditExpandedPane(Map<String, dynamic> e, String targetTitle) {
    final id = e["id"]?.toString() ?? "";
    final verb = _auditVerb(e);
    final actorName = _actorName(e);
    final detail = (e["detail"] as String?) ?? "—";
    final parts = detail
        .split(";")
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final action = (e["action"] as String?) ?? "";
    final isTown = action.startsWith("town_profile.") ||
        action.startsWith("settings.");
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                  isTown ? Icons.edit_note_rounded : Icons.history_rounded,
                  size: 15,
                  color: AppColors.brand),
              const SizedBox(width: 6),
              Text("$verb $targetTitle  EVT-$id",
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink)),
              const Spacer(),
              if (isTown)
                InkWell(
                  onTap: () {
                    setState(() => _tab = "town");
                    _load("town");
                  },
                  child: const Text("View town setup  ->",
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brand)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (parts.isEmpty)
            const Text("No change detail recorded.",
                style: TextStyle(fontSize: 12, color: AppColors.muted))
          else
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final part in parts) _auditChangeChip(part),
              ],
            ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  "Saved by $actorName on ${_formatAuditDate(e["created_at"] as String?)} at ${_formatAuditTime(e["created_at"] as String?)}.${isTown ? " Applies to new orders in $targetTitle." : ""}",
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColors.muted),
                ),
              ),
              const SizedBox(width: 12),
              const Text("Admin console · Successful",
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkSoft)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _auditChangeChip(String part) {
    const labels = {
      "base_delivery_fee": "BASE DELIVERY FEE",
      "fee_per_km": "ADDITIONAL FEE / KM",
      "minimum_order": "MINIMUM ORDER",
      "included_km": "INCLUDED DISTANCE",
      "eta_min": "ETA MIN",
      "eta_max": "ETA MAX",
      "last_order_minutes": "LAST ORDER BEFORE CLOSING",
      "name": "NAME",
      "province": "PROVINCE",
      "country": "COUNTRY",
      "timezone": "TIME ZONE",
      "accepting_orders": "ACCEPTING ORDERS",
      "hours": "OPERATING HOURS",
      "mode": "DELIVERY MODE",
      "fee": "SERVICE FEE",
    };
    final arrow = part.indexOf(" -> ");
    String label;
    String value;
    if (arrow >= 0) {
      final left = part.substring(0, arrow).trim();
      final right = part.substring(arrow + 4).trim();
      final sep = left.indexOf(" ");
      final key = sep >= 0 ? left.substring(0, sep) : left;
      final oldVal = sep >= 0 ? left.substring(sep + 1).trim() : "";
      label = labels[key] ?? (key.isEmpty ? "CHANGE" : key.replaceAll("_", " ").toUpperCase());
      final needsPeso = key.contains("fee") || key == "minimum_order";
      value = needsPeso && oldVal.isNotEmpty
          ? "₱$oldVal -> ₱$right"
          : "$oldVal -> $right";
    } else {
      label = "DETAIL";
      value = part;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColors.muted,
                  letterSpacing: .4)),
          const SizedBox(height: 2),
          Text(value,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink)),
        ],
      ),
    );
  }
}

class _SecurityStat extends StatelessWidget {
  const _SecurityStat({
    required this.label,
    required this.value,
    required this.tone,
  });

  final String label;
  final String value;
  final String tone;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      "green" => AppColors.successInk,
      "red" => AppColors.errorInk,
      "amber" => AppColors.statusPreparing,
      _ => AppColors.ink,
    };
    return Container(
      width: 150,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  color: color)),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.muted)),
        ],
      ),
    );
  }
}

enum _MonoTone { green, brand, amber, muted }
