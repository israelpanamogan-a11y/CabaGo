/// Customer dashboard shell (persistent tab bar).
///
/// One `DashShell` lives across Discover / My orders / Favorites & profile
/// (a `StatefulShellRoute`), so tapping the nav bar slides the *content*
/// while the sidebar/bottom-nav stay put — the transition is visible
/// because the same shell survives the switch. Sub-routes (restaurant,
/// checkout, tracking) hide the chrome and render full-screen, like before.
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../../core/theme/app_colors.dart";
import "../../../core/utils/order_status.dart";
import "../../../features/auth/auth_controller.dart";
import "../../../features/cart/cart_providers.dart";
import "../../../features/cart/widgets/basket_panel.dart";
import "../../../features/discover/catalog_providers.dart";
import "../../../features/orders/orders_providers.dart";
import "../../shared/widgets/layout.dart";

class DashboardShell extends ConsumerWidget {
  const DashboardShell({
    super.key,
    required this.navigationShell,
    required this.location,
  });

  final StatefulNavigationShell navigationShell;
  final String location;

  static const _tabs = ["discover", "orders", "profile"];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final index = navigationShell.currentIndex.clamp(0, _tabs.length - 1);
    final current = _tabs[index];
    // Sub-routes render full-screen (no sidebar/basket), matching the
    // pre-shell look for restaurant / checkout / tracking.
    final isSubRoute = location.startsWith("/dashboard/checkout") ||
        location.startsWith("/dashboard/restaurant/") ||
        location.contains("/dashboard/orders/");

    void nav(String key) {
      final target = _tabs.indexOf(key);
      if (target < 0) return;
      if (target != index) {
        navigationShell.goBranch(target, initialLocation: false);
      } else if (key == "discover") {
        ref.invalidate(restaurantsProvider);
        ref.invalidate(featuredRestaurantsProvider);
      }
    }

    if (isSubRoute) {
      // Full-screen sub-route (no sidebar/basket). The Scaffold here also
      // gives the pages underneath (Discover's search field, Profile's
      // inputs) the Material ancestor they need while covered.
      return Scaffold(
        backgroundColor: AppColors.cream,
        body: navigationShell,
      );
    }

    final orders = ref.watch(ordersProvider);
    final active = orders.valueOrNull == null
        ? 0
        : orders.valueOrNull!.items.where((o) => o.isCancellableFlow).length;

    return DashShell(
      current: current,
      userName: user?.fullName,
      userRole: user == null ? null : "Very good taste.",
      onLogout: () async => ref.read(authControllerProvider.notifier).logout(),
      basket: index == 0 ? const BasketPanel() : null,
      basketCount: ref.watch(cartProvider).valueOrNull?.itemCount,
      onBasketTap: () => context.go("/dashboard/checkout"),
      onSearch: (query) {
        // The header search box is the Discover feed's search box: typing
        // here and pressing enter takes you to Discover, filtered.
        ref.read(discoverFilterProvider.notifier).setSearch(query);
        if (index != 0) navigationShell.goBranch(0, initialLocation: false);
      },
      children: {
        "discover": DashEntry(Icons.explore_rounded, "Discover",
            (_) => navigationShell),
        "orders": DashEntry(Icons.inventory_2_outlined, "My orders",
            (_) => navigationShell, badgeCount: active),
        "profile": DashEntry(Icons.favorite_border_rounded,
            "Favorites & profile", (_) => navigationShell),
      },
      onNavigate: nav,
    );
  }
}
