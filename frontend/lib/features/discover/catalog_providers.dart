/// Restaurant catalog providers — list, featured, categories, detail, menu.
library;

import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/models/models.dart";
import "../../core/network/api_client.dart";
import "../../core/network/api_endpoints.dart";

/// Discover filters (search box + craving chips).
class DiscoverFilter {
  const DiscoverFilter({this.search = "", this.categoryId, this.cuisine});

  final String search;
  final int? categoryId;

  /// The IT 107 "Cuisine Preference" applied to the feed.
  final String? cuisine;

  bool get isDefault =>
      search.isEmpty && categoryId == null && cuisine == null;

  DiscoverFilter copyWith(
          {String? search, int? categoryId, bool clearCategory = false, String? cuisine, bool clearCuisine = false}) =>
      DiscoverFilter(
        search: search ?? this.search,
        categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
        cuisine: clearCuisine ? null : (cuisine ?? this.cuisine),
      );
}

class DiscoverFilterNotifier extends StateNotifier<DiscoverFilter> {
  DiscoverFilterNotifier() : super(const DiscoverFilter());

  void setSearch(String value) =>
      state = (value.isEmpty && state.search.isEmpty)
          ? state
          : state.copyWith(search: value);

  void setCategory(int? id) {
    if (id == null) {
      state = state.copyWith(clearCategory: true);
    } else {
      state = state.copyWith(categoryId: id);
    }
  }

  /// Apply the customer's own cuisine preference to the feed.
  void setCuisine(String? value) {
    if (value == null || value.isEmpty) {
      state = state.copyWith(clearCuisine: true);
    } else {
      state = state.copyWith(cuisine: value);
    }
  }
}

final discoverFilterProvider =
    StateNotifierProvider<DiscoverFilterNotifier, DiscoverFilter>(
        (_) => DiscoverFilterNotifier());

/// Paginated restaurant feed living inside one AsyncValue provider.
class RestaurantsList extends AsyncNotifier<Page<Restaurant>> {
  @override
  Future<Page<Restaurant>> build() async {
    // Re-run whenever the discover filters change.
    final filter = ref.watch(discoverFilterProvider);
    return _fetch(filter, page: 1);
  }

  Future<Page<Restaurant>> _fetch(DiscoverFilter filter,
      {required int page}) async {
    final data = await ApiClient.instance
        .get(ApiEndpoints.restaurants, query: {
      "page": page,
      "per_page": 12,
      "sort": "rating",
      if (filter.search.isNotEmpty) "q": filter.search,
      if (filter.categoryId != null) "category": filter.categoryId,
      if (filter.cuisine != null && filter.cuisine!.isNotEmpty)
        "cuisine": filter.cuisine,
    });
    return Page.from(data as Map<String, dynamic>, Restaurant.fromMap);
  }

  /// Appends the next page; no-op when exhausted.
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || current.page >= current.pages) return;
    state = const AsyncLoading<Page<Restaurant>>().copyWithPrevious(state);
    try {
      final filter = ref.read(discoverFilterProvider);
      final next = await _fetch(filter, page: current.page + 1);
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
}

final restaurantsProvider =
    AsyncNotifierProvider<RestaurantsList, Page<Restaurant>>(RestaurantsList.new);

final categoriesProvider = FutureProvider.autoDispose<List<CategoryModel>>(
    (ref) async {
  final data = await ApiClient.instance.get(ApiEndpoints.categories);
  return (data["items"] as List)
      .whereType<Map>()
      .map((e) => CategoryModel.fromMap(e.cast<String, dynamic>()))
      .toList();
});

final featuredRestaurantsProvider =
    FutureProvider.autoDispose<List<Restaurant>>((ref) async {
  final data = await ApiClient.instance
      .get(ApiEndpoints.featured, query: {"limit": 3});
  return (data["items"] as List)
      .whereType<Map>()
      .map((e) => Restaurant.fromMap(e.cast<String, dynamic>()))
      .toList();
});

/// One restaurant + its full public menu.
class RestaurantDetailArgs {
  const RestaurantDetailArgs(this.restaurantId);
  final int restaurantId;

  @override
  bool operator ==(Object other) =>
      other is RestaurantDetailArgs && other.restaurantId == restaurantId;

  @override
  int get hashCode => restaurantId;
}

typedef RestaurantDetailArgsProvider = FutureProvider<Restaurant>;

final restaurantDetailProvider = FutureProvider.autoDispose
    .family<Restaurant, int>((ref, id) async {
  final data = await ApiClient.instance.get(ApiEndpoints.restaurant(id));
  return Restaurant.fromMap((data["restaurant"] as Map).cast<String, dynamic>());
});

final restaurantMenuProvider =
    FutureProvider.autoDispose.family<List<MenuItem>, int>((ref, id) async {
  final data = await ApiClient.instance.get(ApiEndpoints.restaurantMenu(id));
  return (data["items"] as List)
      .whereType<Map>()
      .map((e) => MenuItem.fromMap(e.cast<String, dynamic>()))
      .toList();
});

/// Favorites set (heart states on cards).
class FavoritesNotifier extends StateNotifier<Set<int>> {
  FavoritesNotifier() : super(const {});

  Future<void> load() async {
    try {
      final data = await ApiClient.instance.get(ApiEndpoints.favorites());
      state = (data["items"] as List)
          .whereType<Map>()
          .map((e) => (e["id"] as num).toInt())
          .toSet();
    } catch (_) {
      state = const {};
    }
  }

  /// Optimistic heart toggle, rolled back if the server disagrees.
  Future<void> toggle(int restaurantId) async {
    final had = state.contains(restaurantId);
    final optimistic = Set<int>.from(state);
    if (had) {
      optimistic.remove(restaurantId);
    } else {
      optimistic.add(restaurantId);
    }
    state = optimistic;
    try {
      final data = await ApiClient.instance
          .post(ApiEndpoints.favorite(restaurantId));
      final saved = data is Map && data["saved"] == true;
      if (saved != had) {
        // Server already agrees with our optimistic value.
        state = saved ? {...state, restaurantId} : {...state}..remove(restaurantId);
      }
    } catch (_) {
      // Leave optimistic value; favorites are cosmetic.
    }
  }

  /// Removes a favorite via the canonical DELETE endpoint (profile).
  Future<void> remove(int restaurantId) async {
    await ApiClient.instance.delete(ApiEndpoints.favorite(restaurantId));
    final without = Set<int>.from(state)..remove(restaurantId);
    state = without;
  }
}

final favoritesProvider =
    StateNotifierProvider<FavoritesNotifier, Set<int>>((ref) {
  final notifier = FavoritesNotifier();
  notifier.load();
  return notifier;
});

/// Full restaurant cards for the dashboard favorites shelf — same endpoint
/// the hearts use, but with everything RestaurantCard needs. Re-reads
/// whenever a heart toggles so the shelf keeps up instantly.
final favoriteRestaurantsProvider =
    FutureProvider.autoDispose<List<Restaurant>>((ref) async {
  ref.watch(favoritesProvider);
  try {
    final data = await ApiClient.instance.get(ApiEndpoints.favorites());
    return [
      for (final e in (data["items"] as List?) ?? const [])
        Restaurant.fromMap((e as Map).cast<String, dynamic>()),
    ];
  } catch (_) {
    return const <Restaurant>[];
  }
});

