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
import "../theme/app_tokens.dart";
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
    location.startsWith("/register");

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
      GoRoute(
        path: "/",
        pageBuilder: (_, state) => fadeUpPage(const LandingScreen(), state),
      ),
      GoRoute(
        path: "/login",
        pageBuilder: (_, state) => fadeUpPage(const LoginScreen(), state),
      ),
      GoRoute(
        path: "/register",
        pageBuilder: (_, state) => fadeUpPage(const RegisterScreen(), state),
      ),
      GoRoute(
        path: "/forgot-password",
        pageBuilder: (_, state) =>
            fadeUpPage(const ForgotPasswordScreen(), state),
      ),
      GoRoute(
        path: "/privacy-notice",
        pageBuilder: (_, state) =>
            fadeUpPage(const PrivacyNoticeScreen(), state),
      ),
      // Persistent shell: Discover / My orders / Favorites & profile are
      // StatefulShell branches sharing one DashShell, so the nav bar stays
      // put and the content slides between tabs (see DashboardShell).
      // Branch roots use NoTransitionPage — the slide comes from the
      // shell's TabFadeSlide; nested pushes keep their own transitions.
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => DashboardShell(
          navigationShell: navigationShell,
          location: state.uri.toString(),
        ),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: "/dashboard",
              pageBuilder: (_, state) => fadeThroughPage(
                const DiscoverScreen(),
                state,
              ),
              routes: [
                GoRoute(
                  // Shared-element Hero on the restaurant photo + slide-in (§3b).
                  path: "restaurant/:id",
                  pageBuilder: (_, state) => slideRightPage(
                    RestaurantScreen(
                      restaurantId: int.tryParse(state.pathParameters["id"] ?? "") ?? 0,
                    ),
                    state,
                  ),
                ),
                GoRoute(
                  // Slide from right (§3b): checkout is a forward push.
                  path: "checkout",
                  pageBuilder: (_, state) =>
                      slideRightPage(const CheckoutScreen(), state),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: "/dashboard/orders",
              pageBuilder: (_, state) => fadeThroughPage(
                const OrdersScreen(),
                state,
              ),
              routes: [
                // Order placed: fade-through with the slow token so the
                // tracker has a beat to settle (§3b "success checkmark").
                GoRoute(
                  path: ":id",
                  pageBuilder: (_, state) => fadeThroughPage(
                    TrackingScreen(
                      orderId:
                          int.tryParse(state.pathParameters["id"] ?? "") ?? 0,
                    ),
                    state,
                    token: Motion.slow,
                  ),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: "/dashboard/profile",
              pageBuilder: (_, state) => fadeThroughPage(
                const ProfileScreen(),
                state,
              ),
            ),
          ]),
        ],
      ),
      GoRoute(
        path: "/owner",
        pageBuilder: (_, state) =>
            fadeThroughPage(const OwnerScreen(), state),
      ),
      GoRoute(
        path: "/rider",
        pageBuilder: (_, state) =>
            fadeThroughPage(const RiderScreen(), state),
      ),
      GoRoute(
        path: "/admin",
        pageBuilder: (_, state) =>
            fadeThroughPage(const AdminScreen(), state),
      ),
    ],
  );
});
