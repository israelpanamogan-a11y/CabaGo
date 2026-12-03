/// go_router configuration with role-aware guards.
///
/// Route map (mirrors the old system):
///   / (landing) /login /register
///   /dashboard            customer shell    (old /dashboard)
///     /restaurant/:id                       (old restaurant detail)
///     /checkout
///     /orders  /orders/:id                  (old "My orders" + tracking)
///     /profile
///   /owner   restaurant portal               (new role)
///   /rider   rider portal                    (new role)
///   /admin   admin console                   (old /admin)
library;

import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../features/auth/auth_controller.dart";
import "../../features/auth/screens/forgot_password_screen.dart";
import "../../features/auth/screens/login_screen.dart";
import "../../features/auth/screens/privacy_notice_screen.dart";
import "../../features/auth/screens/register_screen.dart";
import "../../features/customer/screens/checkout_screen.dart";
import "../../features/customer/screens/dashboard_shell.dart";
import "../../features/customer/screens/discover_screen.dart";
import "../../features/customer/screens/orders_screen.dart";
import "../../features/customer/screens/profile_screen.dart";
import "../../features/customer/screens/restaurant_screen.dart";
import "../../features/customer/screens/tracking_screen.dart";
import "../../features/shared/screens/landing_screen.dart";
import "../../features/admin/screens/admin_screen.dart";
import "../../features/rider/screens/rider_screen.dart";
import "../../features/owner/screens/owner_screen.dart";
import "page_transitions.dart";

/// Home route per role (where triggers send people back).
String homeFor(String role) {
  switch (role) {
    case "admin":
      return "/admin";
    case "restaurant":
      return "/owner";
    case "rider":
      return "/rider";
    default:
      return "/dashboard";
  }
}

bool _isLanding(String location) =>
    location == "/" ||
    location.startsWith("/login") ||
    location.startsWith("/register") ||
    // Visitor-facing pages a signed-out user must be able to open:
    // the recovery flow (§10) and the Privacy Notice linked from
    // registration (§4.3). Without these the redirect bounces the tap
    // straight back to /login.
    location.startsWith("/forgot-password") ||
    location.startsWith("/privacy-notice");

/// Broadcasts auth changes so GoRouter re-evaluates redirects.
class _AuthListenable extends ChangeNotifier {
  _AuthListenable(Ref ref) {
    ref.listen<AuthState?>(authControllerProvider.select((s) => s.valueOrNull),
        (_, __) => notifyListeners());
  }
}

String? _authRedirect(AuthState? auth, String location) {
  final phase = auth?.phase ?? AuthPhase.loading;
  final role = auth?.user?.role;

  // Still restoring the session — show wherever we are (blank shells just
  // render splash widgets) and decide after the first auth result.
  if (phase == AuthPhase.loading) return null;

  if (phase == AuthPhase.signedOut) {
    // Visitors may only see the landing + auth screens.
    return _isLanding(location) ? null : "/login";
  }

  // Signed-in users never linger on auth screens.
  if (_isLanding(location)) return homeFor(role ?? "customer");

  // Role fencing per route family.
  String? requiredRole;
  if (location.startsWith("/dashboard") ||
      location.startsWith("/restaurant/")) {
    requiredRole = "customer";
  } else if (location.startsWith("/owner")) {
    requiredRole = "restaurant";
  } else if (location.startsWith("/rider")) {
    requiredRole = "rider";
  } else if (location.startsWith("/admin")) {
    requiredRole = "admin";
  }
  if (requiredRole != null && role != requiredRole) {
    return homeFor(role ?? "customer");
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final listenable = _AuthListenable(ref);

  return GoRouter(
    initialLocation: "/",
    debugLogDiagnostics: false,
    refreshListenable: listenable,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider).valueOrNull;
      return _authRedirect(auth, state.matchedLocation);
    },
    routes: [
      // Every route is a MaterialPage, so navigation always uses the same
      // Material page transition (see page_transitions.dart).
      GoRoute(
        path: "/",
        pageBuilder: (_, state) => materialPage(const LandingScreen(), state),
      ),
      GoRoute(
        path: "/login",
        pageBuilder: (_, state) => materialPage(const LoginScreen(), state),
      ),
      GoRoute(
        path: "/register",
        pageBuilder: (_, state) => materialPage(const RegisterScreen(), state),
      ),
      GoRoute(
        path: "/forgot-password",
        pageBuilder: (_, state) =>
            materialPage(const ForgotPasswordScreen(), state),
      ),
      GoRoute(
        path: "/privacy-notice",
        pageBuilder: (_, state) =>
            materialPage(const PrivacyNoticeScreen(), state),
      ),
      // Persistent shell: Discover / My orders / Favorites & profile share
      // one DashShell, so the rail and top bar stay put. Tab switches are not
      // route pushes - TabSlideFade gives them the same slide + fade as the
      // route transition; pushes inside a branch are Material pages.
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => DashboardShell(
          navigationShell: navigationShell,
          location: state.uri.toString(),
        ),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: "/dashboard",
              pageBuilder: (_, state) => materialPage(
                const DiscoverScreen(),
                state,
              ),
              routes: [
                GoRoute(
                  path: "restaurant/:id",
                  pageBuilder: (_, state) => materialPage(
                    RestaurantScreen(
                      restaurantId:
                          int.tryParse(state.pathParameters["id"] ?? "") ?? 0,
                    ),
                    state,
                  ),
                ),
                GoRoute(
                  path: "checkout",
                  pageBuilder: (_, state) =>
                      materialPage(const CheckoutScreen(), state),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: "/dashboard/orders",
              pageBuilder: (_, state) => materialPage(
                const OrdersScreen(),
                state,
              ),
              routes: [
                GoRoute(
                  path: ":id",
                  pageBuilder: (_, state) => materialPage(
                    TrackingScreen(
                      orderId:
                          int.tryParse(state.pathParameters["id"] ?? "") ?? 0,
                    ),
                    state,
                  ),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: "/dashboard/profile",
              pageBuilder: (_, state) => materialPage(
                const ProfileScreen(),
                state,
              ),
            ),
          ]),
        ],
      ),
      GoRoute(
        path: "/owner",
        pageBuilder: (_, state) => materialPage(const OwnerScreen(), state),
      ),
      GoRoute(
        path: "/rider",
        pageBuilder: (_, state) => materialPage(const RiderScreen(), state),
      ),
      GoRoute(
        path: "/admin",
        pageBuilder: (_, state) => materialPage(const AdminScreen(), state),
      ),
    ],
  );
});
