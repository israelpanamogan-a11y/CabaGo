/// Cart state — server-side cart mirrored into widgets.
library;

import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/models/models.dart";
import "../../core/network/api_client.dart";
import "../../core/network/api_endpoints.dart";

/// Outcome of an add-to-cart attempt.
///
/// The API refuses to silently drop a basket from another restaurant: it
/// answers 409 CART_RESTAURANT_CONFLICT and the UI must ask before replacing.
class CartAddResult {
  const CartAddResult({
    this.error,
    this.code,
    this.currentRestaurant,
    this.requestedRestaurant,
  });

  final String? error;
  final String? code;
  final String? currentRestaurant;
  final String? requestedRestaurant;

  bool get ok => error == null;

  bool get isRestaurantConflict => code == "CART_RESTAURANT_CONFLICT";
}

/// Outcome of "Order again" (POST /orders/:id/reorder). The server clears
/// the basket, re-adds every still-available dish and reports what it had
/// to skip — the UI surfaces that instead of showing a different basket.
class ReorderResult {
  const ReorderResult({this.error, this.added = const [], this.skipped = const []});

  final String? error;

  /// Names of dishes that went back into the basket.
  final List<String> added;

  /// Unavailable dishes the server skipped, straight from the API.
  final List<ReorderSkip> skipped;

  bool get ok => error == null;
}

class ReorderSkip {
  const ReorderSkip({required this.name, required this.reason});

  final String name;
  final String reason;

  static ReorderSkip fromMap(Map<String, dynamic> m) => ReorderSkip(
        name: (m["name"] ?? "A dish") as String,
        reason: (m["reason"] ?? "Currently unavailable") as String,
      );
}

class CartController extends AsyncNotifier<CartModel?> {
  @override
  Future<CartModel?> build() async {
    try {
      final data = await ApiClient.instance.get(ApiEndpoints.cart);
      return CartModel.fromMap((data["cart"] as Map).cast<String, dynamic>());
    } on ApiException catch (e) {
      if (e.status == 401) return null; // signed-out: nothing to mirror
      rethrow;
    }
  }

  Future<CartModel?> _refresh() async {
    try {
      final data = await ApiClient.instance.get(ApiEndpoints.cart);
      final cart =
          CartModel.fromMap((data["cart"] as Map).cast<String, dynamic>());
      state = AsyncValue.data(cart);
      return cart;
    } on ApiException {
      state = const AsyncValue.data(null);
      return null;
    }
  }

  Future<CartAddResult> addItem(
    int menuItemId, {
    int quantity = 1,
    bool confirmReplace = false,
  }) async {
    try {
      await ApiClient.instance.post(ApiEndpoints.cartItems, body: {
        "menu_item_id": menuItemId,
        "quantity": quantity,
        // Explicit consent to clear a basket from another restaurant.
        "confirm_replace": confirmReplace,
      });
      await _refresh();
      return const CartAddResult();
    } on ApiException catch (e) {
      return CartAddResult(
        error: e.message,
        code: e.code,
        currentRestaurant: e.fieldError("current_restaurant"),
        requestedRestaurant: e.fieldError("requested_restaurant"),
      );
    }
  }

  /// Updates absolute quantity; 0 removes the line.
  Future<String?> setQuantity(int menuItemId, int quantity) async {
    try {
      if (quantity <= 0) {
        await ApiClient.instance.delete(ApiEndpoints.cartItem(menuItemId));
      } else {
        await ApiClient.instance
            .patch(ApiEndpoints.cartItem(menuItemId), body: {"quantity": quantity});
      }
      await _refresh();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> applyPromo(String code) async {
    try {
      await ApiClient.instance
          .post(ApiEndpoints.cartPromo, body: {"code": code});
      await _refresh();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<void> clear() async {
    try {
      await ApiClient.instance.delete(ApiEndpoints.cart);
    } finally {
      await _refresh();
    }
  }

  /// "Order again": server rebuilds the basket from a past order
  /// (clearing whatever is in it now) and reports added/skipped dishes.
  Future<ReorderResult> reorder(int orderId) async {
    try {
      final data = await ApiClient.instance
          .post(ApiEndpoints.orderReorder(orderId));
      await _refresh();
      return ReorderResult(
        added: [
          for (final name in data["added"] as List? ?? const [])
            "$name",
        ],
        skipped: [
          for (final s in data["skipped"] as List? ?? const [])
            ReorderSkip.fromMap((s as Map).cast<String, dynamic>()),
        ],
      );
    } on ApiException catch (e) {
      return ReorderResult(error: e.message);
    }
  }
}

final cartProvider =
    AsyncNotifierProvider<CartController, CartModel?>(CartController.new);
