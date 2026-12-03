/// API base URL + every endpoint path (single source of truth).
///
/// The FastAPI backend runs on port 8000 (Flask, during migration, on 5001).
/// Override without editing this file:
///
///   flutter run -d chrome \
///     --dart-define=API_BASE_URL=http://localhost:8000/api/v1 \
///     --dart-define=API_SERVER_URL=http://localhost:8000
///
/// Handy physical-device hosts:
///  - Android emulator:  http://10.0.2.2:8000/api/v1
///  - Android device:    `http://<your-LAN-ip>:8000/api/v1`
///
/// Which host spelling reaches the backend differs per machine and per
/// browser: on Windows `localhost` may resolve to IPv6 `::1` while the
/// backend listens on IPv4 only, and some Chrome profiles refuse
/// `127.0.0.1` but accept `localhost`. Rather than betting on one, the
/// client starts with [baseUrl] and transparently falls back through
/// [fallbackBaseUrls] on a refused connection (see `_ResilienceInterceptor`).
abstract class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    "API_BASE_URL",
    defaultValue: "http://localhost:8000/api/v1",
  );

  /// Absolute URL prefix to resolve relative /uploads/... image paths.
  static const String defaultServerUrl = String.fromEnvironment(
    "API_SERVER_URL",
    defaultValue: "http://localhost:8000",
  );

  /// Every loopback spelling tried in order when a connection is refused.
  static const List<String> fallbackBaseUrls = <String>[
    "http://localhost:8000/api/v1",
    "http://127.0.0.1:8000/api/v1",
    "http://[::1]:8000/api/v1",
  ];

  /// The base URL currently known to answer, kept in sync by the API client
  /// so later requests (and image URLs) skip the dead hosts.
  static String activeBaseUrl = baseUrl;

  /// Origin (scheme://host:port) matching [activeBaseUrl].
  static String get serverUrl {
    final uri = Uri.tryParse(activeBaseUrl);
    if (uri == null || uri.host.isEmpty) return defaultServerUrl;
    return uri.replace(path: "", query: null, fragment: null).toString();
  }
}

abstract class ApiEndpoints {
  // auth
  static const String register = "/auth/register";
  static const String registerVerify = "/auth/register/verify";
  static const String login = "/auth/login";
  static const String loginVerify = "/auth/login/verify";
  static const String loginResend = "/auth/login/resend";
  static const String registerResend = "/auth/register/resend";
  static const String resetResend = "/auth/reset/resend";
  static const String forgotPassword = "/auth/forgot-password";
  static const String changePassword = "/auth/change-password";
  static const String captcha = "/auth/captcha";
  static const String securityQuestions = "/auth/security-questions";
  static const String refresh = "/auth/refresh";
  static const String logout = "/auth/logout";
  static const String me = "/auth/me";
  static const String sessionPolicy = "/auth/session-policy";

  // users
  static const String myProfile = "/users/me";
  static String favorites() => "/users/me/favorites";
  static String favorite(int restaurantId) => "/users/me/favorites/$restaurantId";

  // restaurant catalog
  static const String categories = "/restaurants/categories";
  static const String featured = "/restaurants/featured";
  static const String restaurants = "/restaurants";
  static String restaurant(int id) => "/restaurants/$id";
  static String restaurantMenu(int id) => "/restaurants/$id/menu-items";
  static String toggleFavorite(int restaurantId) =>
      "/restaurants/$restaurantId/favorite";
  static const String uploads = "/uploads";

  // cart
  static const String cart = "/cart";
  static const String cartItems = "/cart/items";
  static String cartItem(int id) => "/cart/items/$id";
  static const String cartPromo = "/cart/promo";

  // orders (customer + restaurant portal)
  static const String orders = "/orders";
  static String order(int id) => "/orders/$id";
  static String orderTimeline(int id) => "/orders/$id/timeline";
  static String orderStatus(int id) => "/orders/$id/status";
  static String orderCancel(int id) => "/orders/$id/cancel";
  static String orderReview(int id) => "/orders/$id/review";
  static String orderReorder(int id) => "/orders/$id/reorder";

  // addresses
  static const String addresses = "/addresses";
  static String address(int id) => "/addresses/$id";
  static String addressDefault(int id) => "/addresses/$id/default";

  // public delivery-area lookup (Cabadbaran City barangays)
  static const String barangays = "/barangays";

  // rider
  static const String riderMe = "/riders/me";
  static const String riderUpdate = "/riders/me";
  static const String riderAvailable = "/riders/available";
  static const String riderClaim = "/riders/claim";
  static const String ridersDeliveries = "/riders/deliveries";
  static String riderDelivery(int id) => "/riders/deliveries/$id";
  static const String riderHistory = "/riders/history";
  static const String riderStats = "/riders/stats";
  static const String riderRemit = "/riders/me/remit";

  // restaurant portal
  static const String myRestaurant = "/restaurants/me";
  static const String menuItems = "/menu-items";
  static String menuItem(int id) => "/menu-items/$id";
  static String menuItemAvailability(int id) => "/menu-items/$id/availability";

  static String myRestaurantStats = "/restaurants/me/stats";
  static String myRestaurantReviews = "/restaurants/me/reviews";

  // notifications (§6.2 bell — every logged-in role)
  static const String notifications = "/notifications";
  static const String notificationsUnreadCount =
      "/notifications/unread-count";
  static String notificationRead(int id) => "/notifications/$id/read";
  static const String notificationsReadAll = "/notifications/read-all";

  // admin
  static const String adminStats = "/admin/stats";
  static const String adminSecurityDashboard = "/admin/security/dashboard";
  static const String adminSecurityActivity = "/admin/security/activity";
  static const String adminSecurityFlags = "/admin/security/flags";
  static const String adminSecurityTopIps = "/admin/security/top-ips";
  static const String adminSecurityHourly = "/admin/security/failed-logins-per-hour";
  static const String adminSecurityEventTypes = "/admin/security/event-types";
  static const String adminRiders = "/admin/riders";
  static const String adminAuditLogs = "/admin/audit-logs";
  static const String adminUsers = "/admin/users";
  static String adminUserRole(int id) => "/admin/users/$id/role";
  static String adminUserStatus(int id) => "/admin/users/$id/status";
  static String adminUser(int id) => "/admin/users/$id";
  static const String adminRestaurants = "/admin/restaurants";
  static String adminRestaurant(int id) => "/admin/restaurants/$id";
  static const String adminMenuItems = "/admin/menu-items";
  static const String adminOrders = "/admin/orders";
  static String adminOrderStatus(int id) => "/admin/orders/$id/status";
  static String adminOrder(int id) => "/admin/orders/$id";
  static const String adminPromos = "/admin/promos";
  static String adminPromoToggle(String code) => "/admin/promos/$code/toggle";
  static String adminPromo(String code) => "/admin/promos/$code";
  static const String adminCategories = "/admin/categories";
  static String adminCategory(int id) => "/admin/categories/$id";
  static const String adminBarangays = "/admin/barangays";
  static String adminBarangay(int id) => "/admin/barangays/$id";
  static String adminBarangayCoverage(int id) =>
      "/admin/barangays/$id/coverage";
  static const String adminTownProfile = "/admin/town-profile";
  static const String adminSettings = "/admin/settings";
  static const String adminReviews = "/admin/reviews";
  static String adminReview(int id) => "/admin/reviews/$id";
}
