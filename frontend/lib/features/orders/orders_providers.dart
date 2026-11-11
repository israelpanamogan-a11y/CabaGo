/// Customer order list + recent-order (reorder band) providers.
library;

import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/models/models.dart";
import "../../core/network/api_client.dart";
import "../../core/network/api_endpoints.dart";

/// Optional status filter ("pending", "delivered", … or null for all).
final ordersFilterProvider = StateProvider<String?>((ref) => null);

/// Free-text search over the customer's orders (order id or restaurant name).
final ordersSearchProvider = StateProvider<String>((ref) => "");

class OrdersList extends AsyncNotifier<Page<OrderModel>> {
  @override
  Future<Page<OrderModel>> build() {
    ref.watch(ordersFilterProvider);
    ref.watch(ordersSearchProvider);
    return _fetch(page: 1);
  }

  Future<Page<OrderModel>> _fetch({required int page}) async {
    final status = ref.read(ordersFilterProvider);
    final search = ref.read(ordersSearchProvider).trim();
    final data = await ApiClient.instance.get(ApiEndpoints.orders, query: {
      "page": page,
      "per_page": 10,
      if (status != null) "status": status,
      if (search.isNotEmpty) "q": search,
    });
    return Page.from(data as Map<String, dynamic>, OrderModel.fromMap);
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || current.page >= current.pages) return;
    state = const AsyncLoading<Page<OrderModel>>().copyWithPrevious(state);
    try {
      final next = await _fetch(page: current.page + 1);
      state = AsyncValue.data(Page(
        items: [...current.items, ...next.items],
        page: next.page,
        pages: next.pages,
        total: next.total,
      ));
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
  }

  /// Re-fetches page 1 in the background while keeping the current list on
  /// screen (no loading flash) — used whenever the "My orders" tab reopens,
  /// so orders placed moments ago or status changes from the kitchen/riders
  /// show up without restarting the app.
  Future<void> silentRefresh() async {
    try {
      final next = await _fetch(page: 1);
      state = AsyncValue.data(next);
    } catch (_) {
      // Offline or a transient hiccup: keep whatever is displayed.
    }
  }
}

final ordersProvider =
    AsyncNotifierProvider<OrdersList, Page<OrderModel>>(OrdersList.new);

/// Latest order for the dashboard "order again" band.
final recentOrderProvider = FutureProvider.autoDispose<OrderModel?>(
    (ref) async {
  try {
    final data = await ApiClient.instance
        .get(ApiEndpoints.orders, query: {"page": 1, "per_page": 1});
    final items = (data["items"] as List?) ?? const [];
    if (items.isEmpty) return null;
    return OrderModel.fromMap(
        (items.first as Map).cast<String, dynamic>());
  } catch (_) {
    return null;
  }
});

/// Newest non-final order for the dashboard's "active order" banner.
/// The list is newest-first, so the first live one wins.
final activeOrderProvider = FutureProvider.autoDispose<OrderModel?>(
    (ref) async {
  try {
    final data = await ApiClient.instance
        .get(ApiEndpoints.orders, query: {"page": 1, "per_page": 5});
    for (final e in (data["items"] as List?) ?? const []) {
      final order =
          OrderModel.fromMap((e as Map).cast<String, dynamic>());
      if (order.status != "delivered" && order.status != "cancelled") {
        return order;
      }
    }
    return null;
  } catch (_) {
    return null; // banner is cosmetic — never block the dashboard
  }
});
