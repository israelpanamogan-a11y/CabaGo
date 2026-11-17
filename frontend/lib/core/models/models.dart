/// Plain Dart models mirroring the backend JSON shapes (app/schemas.py).
///
/// Kept hand-written (no codegen) to keep the dependency surface tiny and
/// the field names readable next to the Flask serializers.
library;

// ---------------------------------------------------------------------
// Auth / users
// ---------------------------------------------------------------------

class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    required this.role,
    this.cuisinePreference,
    this.allergies,
    this.deliveryLandmark,
  });

  final int id;
  final String fullName;
  final String email;
  final String? phone;

  /// customer | restaurant | rider | admin
  final String role;

  // --- IT 107 system fields --------------------------------------------
  /// "Filipino" - what the customer said they like. Drives the Discover
  /// feed so the system field actually does something.
  final String? cuisinePreference;

  /// "Shellfish, Peanuts" - shown to the kitchen on every order.
  final String? allergies;

  /// "near 7-Eleven" - the default landmark for new addresses.
  final String? deliveryLandmark;

  String get firstName => fullName.split(" ").first;

  /// True when the customer has a real preference (not "None"/blank).
  bool get hasCuisinePreference {
    final value = cuisinePreference?.trim() ?? "";
    return value.isNotEmpty && value.toLowerCase() != "none";
  }

  static AppUser fromMap(Map<String, dynamic> m) => AppUser(
        id: (m["id"] as num).toInt(),
        fullName: (m["full_name"] ?? m["name"] ?? "") as String,
        email: (m["email"] ?? "") as String,
        phone: m["phone"] as String?,
        role: (m["role"] ?? "customer") as String,
        cuisinePreference: m["cuisine_preference"] as String?,
        allergies: m["allergies"] as String?,
        deliveryLandmark: m["delivery_landmark"] as String?,
      );

  Map<String, dynamic> toMap() => {
        "id": id,
        "full_name": fullName,
        "email": email,
        "phone": phone,
        "role": role,
        "cuisine_preference": cuisinePreference,
        "allergies": allergies,
        "delivery_landmark": deliveryLandmark,
      };
}

class AddressModel {
  const AddressModel({
    required this.id,
    required this.label,
    required this.street,
    this.apt,
    this.barangay,
    required this.city,
    this.landmark,
    required this.isDefault,
  });

  final int id;
  final String label;
  final String street;
  final String? apt;
  final String? barangay;
  final String city;

  /// The IT 107 "Delivery Landmark" for this address ("near 7-Eleven").
  final String? landmark;

  final bool isDefault;

  /// One-line display like the "deliver to" box on the dashboard.
  String get oneLine {
    final parts = [
      if (apt != null && apt!.isNotEmpty) apt!,
      street,
      if (barangay != null && barangay!.isNotEmpty) barangay!,
      city,
    ];
    return parts.join(", ");
  }

  static AddressModel fromMap(Map<String, dynamic> m) => AddressModel(
        id: (m["id"] as num).toInt(),
        label: (m["label"] ?? "Home") as String,
        street: (m["street"] ?? "") as String,
        apt: m["apt"] as String?,
        barangay: m["barangay"] as String?,
        city: (m["city"] ?? "Cabadbaran City") as String,
        landmark: m["landmark"] as String?,
        isDefault: (m["is_default"] ?? false) == true,
      );

  Map<String, dynamic> toMap() => {
        "label": label,
        "street": street,
        "apt": apt,
        "barangay": barangay,
        "city": city,
        "landmark": landmark,
        "is_default": isDefault,
      };
}

// ---------------------------------------------------------------------
// Catalog
// ---------------------------------------------------------------------

class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    required this.icon,
  });

  final int? id;
  final String name;
  final String icon;

  static CategoryModel fromMap(Map<String, dynamic> m) => CategoryModel(
        id: m["id"] == null ? null : (m["id"] as num).toInt(),
        name: (m["name"] ?? "") as String,
        icon: (m["icon"] ?? "🍽️") as String,
      );
}

class Restaurant {
  const Restaurant({
    required this.id,
    required this.name,
    this.category,
    required this.cuisine,
    this.tags,
    this.description,
    this.imageUrl,
    this.badge,
    required this.rating,
    required this.ratingCount,
    this.priceRange,
    required this.deliveryFee,
    required this.deliveryTimeMin,
    required this.deliveryTimeMax,
    required this.isFeatured,
    required this.isOpen,
    this.openingHours,
    this.busyExtraMinutes = 0,
    this.menuItems = const [],
  });

  final int id;
  final String name;
  final CategoryModel? category;
  final String cuisine;
  final String? tags;
  final String? description;
  final String? imageUrl;
  final String? badge;
  final num rating;
  final num ratingCount;
  final String? priceRange;
  final num deliveryFee;
  final num deliveryTimeMin;
  final num deliveryTimeMax;
  final bool isFeatured;
  final bool isOpen;

  /// Owner-set storefront hours — free text like
  /// "Mon–Fri · 8:00 AM – 8:00 PM · Sat–Sun · 9:00 AM – 3:00 PM"
  /// (backend stores Text; a schedule parser comes later).
  final String? openingHours;

  /// Owner's "kitchen is slammed" buffer in minutes (0–180, backend
  /// validates the range); added to delivery-time bands.
  final num busyExtraMinutes;
  final List<MenuItem> menuItems;

  /// "Healthy · Bowls · Feel-good food" split into the CSS meta row.
  List<String> get tagList =>
      (tags ?? "").split("·").map((t) => t.trim()).where((t) => t.isNotEmpty).toList();

  static Restaurant fromMap(Map<String, dynamic> m) => Restaurant(
        id: (m["id"] as num).toInt(),
        name: (m["name"] ?? "") as String,
        category: m["category"] is Map
            ? CategoryModel.fromMap((m["category"] as Map).cast<String, dynamic>())
            : null,
        cuisine: (m["cuisine"] ?? "") as String,
        tags: m["tags"] as String?,
        description: m["description"] as String?,
        imageUrl: m["image_url"] as String?,
        badge: m["badge"] as String?,
        rating: (m["rating"] ?? 0) as num,
        ratingCount: (m["rating_count"] ?? 0) as num,
        priceRange: m["price_range"] as String?,
        deliveryFee: (m["delivery_fee"] ?? 0) as num,
        deliveryTimeMin: (m["delivery_time_min"] ?? 20) as num,
        deliveryTimeMax: (m["delivery_time_max"] ?? 40) as num,
        isFeatured: (m["is_featured"] ?? false) == true,
        isOpen: (m["is_open"] ?? true) == true,
        openingHours: m["opening_hours"] as String?,
        busyExtraMinutes: (m["busy_extra_minutes"] ?? 0) as num,
        menuItems: ((m["menu_items"] ?? const []) as List)
            .whereType<Map>()
            .map((e) => MenuItem.fromMap(e.cast<String, dynamic>()))
            .toList(),
      );
}

class MenuItem {
  const MenuItem({
    required this.id,
    required this.restaurantId,
    required this.name,
    this.description,
    required this.price,
    this.calories,
    this.imageUrl,
    this.tag,
    required this.isBestseller,
    required this.isAvailable,
  });

  final int id;
  final int restaurantId;
  final String name;
  final String? description;
  final num price;
  final int? calories;
  final String? imageUrl;
  final String? tag;
  final bool isBestseller;
  final bool isAvailable;

  static MenuItem fromMap(Map<String, dynamic> m) => MenuItem(
        id: (m["id"] as num).toInt(),
        restaurantId: (m["restaurant_id"] as num).toInt(),
        name: (m["name"] ?? "") as String,
        description: m["description"] as String?,
        price: (m["price"] ?? 0) as num,
        calories: m["calories"] == null ? null : (m["calories"] as num).toInt(),
        imageUrl: m["image_url"] as String?,
        tag: m["tag"] as String?,
        isBestseller: (m["is_bestseller"] ?? false) == true,
        isAvailable: (m["is_available"] ?? true) == true,
      );
}

// ---------------------------------------------------------------------
// Cart
// ---------------------------------------------------------------------

class CartItemModel {
  const CartItemModel({
    required this.id,
    required this.menuItem,
    required this.quantity,
    required this.lineTotal,
  });

  /// Server uses menu_item id as the cart item key in the payload.
  final int id;
  final MenuItem menuItem;
  final int quantity;
  final num lineTotal;

  static CartItemModel fromMap(Map<String, dynamic> m) {
    // Cart payload: id = cart-item PK (the PATCH/DELETE target),
    // menu_item_id = dish id. Menu-item fields are flattened at top level.
    final menuMap = Map<String, dynamic>.from(m);
    if (m["menu_item_id"] != null) menuMap["id"] = m["menu_item_id"];
    return CartItemModel(
      id: (m["id"] as num).toInt(),
      menuItem: MenuItem.fromMap(menuMap),
      quantity: (m["quantity"] ?? 1) as int,
      lineTotal: (m["line_total"] ?? 0) as num,
    );
  }
}

class CartTotals {
  const CartTotals({
    required this.subtotal,
    required this.deliveryFee,
    required this.serviceFee,
    required this.discount,
    required this.total,
  });

  final num subtotal;
  final num deliveryFee;
  final num serviceFee;
  final num discount;
  final num total;

  static CartTotals fromMap(Map<String, dynamic> m) => CartTotals(
        subtotal: (m["subtotal"] ?? 0) as num,
        deliveryFee: (m["delivery_fee"] ?? 0) as num,
        serviceFee: (m["service_fee"] ?? 0) as num,
        discount: (m["discount"] ?? 0) as num,
        total: (m["total"] ?? 0) as num,
      );
}

class CartModel {
  const CartModel({
    this.restaurantId,
    this.restaurantName,
    required this.items,
    required this.itemCount,
    this.promoCode,
    required this.totals,
    this.eta,
  });

  final int? restaurantId;
  final String? restaurantName;
  final List<CartItemModel> items;
  final int itemCount;
  final String? promoCode;
  final CartTotals totals;
  final EtaModel? eta;

  bool get isEmpty => items.isEmpty;

  static CartModel fromMap(Map<String, dynamic> m) => CartModel(
        restaurantId:
            m["restaurant_id"] == null ? null : (m["restaurant_id"] as num).toInt(),
        restaurantName: m["restaurant_name"] as String?,
        items: ((m["items"] ?? const []) as List)
            .whereType<Map>()
            .map((e) => CartItemModel.fromMap(e.cast<String, dynamic>()))
            .toList(),
        itemCount: (m["item_count"] ?? 0) as int,
        promoCode: m["promo_code"] as String?,
        totals: CartTotals.fromMap(
            ((m["totals"] ?? const {}) as Map).cast<String, dynamic>()),
        eta: m["eta"] is Map
            ? EtaModel.fromMap((m["eta"] as Map).cast<String, dynamic>())
            : null,
      );
}

class EtaModel {
  const EtaModel({required this.min, required this.max, required this.label});

  final num min;
  final num max;
  final String label;

  static EtaModel fromMap(Map<String, dynamic> m) => EtaModel(
        min: (m["min"] ?? 20) as num,
        max: (m["max"] ?? 40) as num,
        label: (m["label"] ?? "") as String,
      );
}

// ---------------------------------------------------------------------
// Orders
// ---------------------------------------------------------------------

class OrderItemModel {
  const OrderItemModel({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unitPrice,
  });

  final int id;
  final String? name;
  final int quantity;
  final num unitPrice;

  static OrderItemModel fromMap(Map<String, dynamic> m) => OrderItemModel(
        id: (m["id"] as num).toInt(),
        name: m["name"] as String?,
        quantity: (m["quantity"] ?? 1) as int,
        unitPrice: (m["unit_price"] ?? 0) as num,
      );
}

class TimelineEntry {
  const TimelineEntry({
    required this.status,
    this.note,
    required this.createdAt,
  });

  final String status;
  final String? note;
  final String? createdAt;

  static TimelineEntry fromMap(Map<String, dynamic> m) => TimelineEntry(
        status: (m["status"] ?? "") as String,
        note: m["note"] as String?,
        createdAt: m["created_at"] as String?,
      );
}

/// The IT 107 system-defined fields, filtered by who is asking.
///
/// The server decides what each role may see; the client just renders
/// whatever it is given. An allergy is food-safety information the kitchen
/// needs; the contact number is confidential and only the rider carrying
/// the bag gets a callable one.
class CustomerContext {
  const CustomerContext({
    this.allergies,
    this.cuisinePreference,
    this.deliveryLandmark,
    this.contactNumber,
    this.contactMasked = false,
    this.canCallCustomer = false,
  });

  /// "Shellfish, Peanuts" - shown to the kitchen as a warning.
  final String? allergies;

  /// "Filipino" - the customer's stated cuisine preference.
  final String? cuisinePreference;

  /// "near 7-Eleven" - shown to the rider who delivers here.
  final String? deliveryLandmark;

  /// The contact number, masked for everyone except the assigned rider.
  final String? contactNumber;

  /// True when [contactNumber] is masked, so the UI can say so.
  final bool contactMasked;

  /// True when the viewer may dial the customer (the assigned rider).
  final bool canCallCustomer;

  bool get hasAllergies =>
      allergies != null && allergies!.trim().isNotEmpty;

  bool get hasLandmark =>
      deliveryLandmark != null && deliveryLandmark!.trim().isNotEmpty;

  static CustomerContext fromMap(Map<String, dynamic>? m) {
    if (m == null) return const CustomerContext();
    return CustomerContext(
      allergies: m["allergies"] as String?,
      cuisinePreference: m["cuisine_preference"] as String?,
      deliveryLandmark: m["delivery_landmark"] as String?,
      contactNumber: m["contact_number"] as String?,
      contactMasked: (m["contact_masked"] ?? false) == true,
      canCallCustomer: (m["can_call_customer"] ?? false) == true,
    );
  }
}

class OrderModel {
  const OrderModel({
    required this.id,
    required this.restaurantName,
    this.restaurantImage,
    this.customerName,
    this.address,
    required this.status,
    required this.subtotal,
    required this.deliveryFee,
    required this.serviceFee,
    required this.discount,
    required this.total,
    this.promoCode,
    required this.paymentMethod,
    this.customerNote,
    this.placedAt,
    this.deliveredAt,
    this.acceptBy,
    this.items = const [],
    this.timeline = const [],
    this.riderName,
    this.deliveryStatus,
    this.deliveryId,
    this.customerContext = const CustomerContext(),
  });

  final int id;
  final String restaurantName;
  final String? restaurantImage;

  /// Who the order is for — the kitchen greets them by name at the counter.
  final String? customerName;
  final AddressModel? address;
  final String status;
  final num subtotal;
  final num deliveryFee;
  final num serviceFee;
  final num discount;
  final num total;
  final String? promoCode;
  final String paymentMethod;
  final String? customerNote;
  final String? placedAt;
  final String? deliveredAt;

  /// When an unaccepted pending order dies (set at checkout for new
  /// orders; null on older rows). Shown as a countdown on the owner board.
  final String? acceptBy;
  final List<OrderItemModel> items;
  final List<TimelineEntry> timeline;
  final String? riderName;
  final String? deliveryStatus;

  /// Set when the payload came from the rider feed (Delivery row id).
  final int? deliveryId;

  /// The IT 107 system fields, already filtered by the server for the
  /// role that is looking at this order.
  final CustomerContext customerContext;

  bool get isCancellableFlow => status != "delivered" && status != "cancelled";
  bool get isDelivered => status == "delivered";
  bool get isCancelled => status == "cancelled";

  static OrderModel fromMap(Map<String, dynamic> m) {
    OrderItemModel item(Map e) {
      // cart payload style has full menu payload; order payload style has name
      final name = (e["name"] ?? e["menu_item"]?["name"]) as String?;
      return OrderItemModel(
        id: (e["id"] as num).toInt(),
        name: name,
        quantity: (e["quantity"] ?? 1) as int,
        unitPrice: (e["unit_price"] ?? e["price"] ?? 0) as num,
      );
    }

    TimelineEntry timeline(Map e) =>
        TimelineEntry.fromMap(e.cast<String, dynamic>());

    return OrderModel(
      id: (m["id"] as num).toInt(),
      restaurantName:
          m["restaurant"] is Map ? (m["restaurant"]["name"] ?? "") as String : "",
      restaurantImage: m["restaurant"] is Map
          ? m["restaurant"]["image_url"] as String?
          : null,
      customerName: m["customer_name"] as String?,
      address: m["address"] is Map
          ? AddressModel.fromMap((m["address"] as Map).cast<String, dynamic>())
          : null,
      status: (m["status"] ?? "pending") as String,
      subtotal: (m["subtotal"] ?? 0) as num,
      deliveryFee: (m["delivery_fee"] ?? 0) as num,
      serviceFee: (m["service_fee"] ?? 0) as num,
      discount: (m["discount"] ?? 0) as num,
      total: (m["total"] ?? 0) as num,
      promoCode: m["promo_code"] as String?,
      paymentMethod: (m["payment_method"] ?? "cod") as String,
      customerNote: m["customer_note"] as String?,
      placedAt: m["placed_at"] as String?,
      deliveredAt: m["delivered_at"] as String?,
      acceptBy: m["accept_by"] as String?,
      items: ((m["order_items"] ?? const []) as List)
          .whereType<Map>()
          .map(item)
          .toList(),
      timeline: ((m["timeline"] ?? const []) as List)
          .whereType<Map>()
          .map(timeline)
          .toList(),
      riderName: m["delivery"] is Map ? m["delivery"]["rider_name"] as String? : null,
      deliveryStatus: (m["delivery_status"] as String?) ??
          (m["delivery"] is Map ? m["delivery"]["status"] as String? : null),
      deliveryId: m["delivery_id"] == null
          ? null
          : (m["delivery_id"] as num).toInt(),
      customerContext: CustomerContext.fromMap(
        (m["customer_context"] as Map?)?.cast<String, dynamic>(),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Rider / admin payloads
// ---------------------------------------------------------------------

class RiderProfile {
  const RiderProfile({
    required this.vehicle,
    required this.plateNumber,
    required this.licenseNo,
    required this.isAvailable,
  });

  final String vehicle;
  final String plateNumber;
  final String licenseNo;

  final bool isAvailable;

  static RiderProfile fromMap(Map<String, dynamic> m) => RiderProfile(
        vehicle: (m["vehicle"] ?? "Motorcycle") as String,
        plateNumber: (m["plate_number"] ?? "") as String,
        licenseNo: (m["license_no"] ?? "") as String,
        isAvailable: (m["is_available"] ?? true) == true,
      );
}

class RiderStats {
  const RiderStats({
    required this.totalDeliveries,
    required this.earnings,
    required this.earningsModel,
    this.grossValue,
    this.cashToRemit,
    this.cashCollected,
    this.cashRemitted,
  });

  final int totalDeliveries;
  final num earnings;
  final String earningsModel;
  final num? grossValue;

  /// COD cash in the rider's pocket that hasn't been remitted yet (P2).
  final num? cashToRemit;

  /// Total COD cash collected from cash-on-delivery orders.
  final num? cashCollected;

  /// How much of the collected cash has already been handed over.
  final num? cashRemitted;

  static RiderStats fromMap(Map<String, dynamic> m) => RiderStats(
        totalDeliveries: (m["total_deliveries"] ?? 0) as int,
        earnings: (m["earnings"] ?? 0) as num,
        earningsModel: (m["earnings_model"] ?? "") as String,
        grossValue: m["gross_value_delivered"] as num?,
        cashToRemit: m["cash_to_remit"] as num?,
        cashCollected: m["cash_collected"] as num?,
        cashRemitted: m["cash_remitted"] as num?,
      );
}

/// One finished delivery in the rider's history.
class RiderHistoryEntry {
  const RiderHistoryEntry({
    required this.orderId,
    required this.restaurantName,
    required this.total,
    required this.deliveredAt,
  });

  final int orderId;
  final String restaurantName;
  final num total;
  final String? deliveredAt;

  static RiderHistoryEntry fromMap(Map<String, dynamic> m) => RiderHistoryEntry(
        orderId: (m["order_id"] ?? 0) as int,
        restaurantName: (m["restaurant_name"] ?? "A kitchen") as String,
        total: (m["total"] ?? 0) as num,
        deliveredAt: m["delivered_at"] as String?,
      );
}

class PromoCode {
  const PromoCode({
    required this.code,
    required this.discountType,
    required this.discountValue,
    required this.minOrder,
    required this.isActive,
    this.description,
  });

  final String code;
  final String discountType;
  final num discountValue;
  final num minOrder;
  final bool isActive;
  final String? description;

  String get display =>
      discountType == "percent" ? "${_trim(discountValue)}% off" : "₱${_trim(discountValue)} off";

  static String _trim(num value) =>
      value == value.roundToDouble() ? "${value.round()}" : "$value";

  static PromoCode fromMap(Map<String, dynamic> m) => PromoCode(
        code: (m["code"] ?? "") as String,
        discountType: (m["discount_type"] ?? "percent") as String,
        discountValue: (m["discount_value"] ?? 0) as num,
        minOrder: (m["min_order"] ?? 0) as num,
        isActive: (m["is_active"] ?? true) == true,
        description: m["description"] as String?,
      );
}

class AdminStats {
  const AdminStats({
    required this.users,
    required this.restaurants,
    required this.dishes,
    required this.orders,
    required this.openOrders,
    required this.revenue,
    required this.riders,
    this.ridersOnline = 0,
    this.ordersNeedingRider = 0,
  });

  final int users;
  final int restaurants;
  final int dishes;
  final int orders;
  final int openOrders;
  final num revenue;
  final int riders;

  /// P2 ops: riders currently visible on the pickup board, and food that
  /// nobody has claimed yet (the admin "needs attention" number).
  final int ridersOnline;
  final int ordersNeedingRider;

  static AdminStats fromMap(Map<String, dynamic> m) => AdminStats(
        users: (m["users"] ?? 0) as int,
        restaurants: (m["restaurants"] ?? 0) as int,
        dishes: (m["dishes"] ?? 0) as int,
        orders: (m["orders"] ?? 0) as int,
        openOrders: (m["open_orders"] ?? 0) as int,
        revenue: (m["revenue"] ?? 0) as num,
        riders: (m["riders"] ?? 0) as int,
        ridersOnline: (m["riders_online"] ?? 0) as int,
        ordersNeedingRider: (m["orders_needing_rider"] ?? 0) as int,
      );
}

class BarangayModel {
  const BarangayModel({
    required this.id,
    required this.name,
    required this.deliveryFee,
    required this.isDeliverable,
  });

  final int id;
  final String name;
  final num? deliveryFee;
  final bool isDeliverable;

  static BarangayModel fromMap(Map<String, dynamic> m) => BarangayModel(
        id: (m["id"] as num).toInt(),
        name: (m["name"] ?? "") as String,
        deliveryFee: m["delivery_fee"] as num?,
        isDeliverable: (m["is_deliverable"] ?? true) == true,
      );
}

/// §6.2 bell notification (backend `notifications` table). Newest-first;
/// [orderId] links most items to a tracker screen.
class NotificationModel {
  const NotificationModel({
    required this.id,
    required this.title,
    this.body,
    this.orderId,
    required this.isRead,
    this.createdAt,
  });

  final int id;
  final String title;
  final String? body;
  final int? orderId;
  final bool isRead;
  final String? createdAt;

  static NotificationModel fromMap(Map<String, dynamic> m) =>
      NotificationModel(
        id: (m["id"] as num).toInt(),
        title: (m["title"] ?? "") as String,
        body: m["body"] as String?,
        orderId: (m["order_id"] as num?)?.toInt(),
        isRead: (m["is_read"] ?? false) == true,
        createdAt: m["created_at"] as String?,
      );
}

class Page<T> {
  const Page({
    required this.items,
    required this.page,
    required this.pages,
    required this.total,
  });

  final List<T> items;
  final int page;
  final int pages;
  final int total;

  static Page<T> from<T>(
      Map<String, dynamic> m, T Function(Map<String, dynamic>) parse) {
    return Page(
      items: ((m["items"] ?? const []) as List)
          .whereType<Map>()
          .map((e) => parse(e.cast<String, dynamic>()))
          .toList(),
      page: (m["page"] ?? 1) as int,
      pages: (m["pages"] ?? 1) as int,
      total: (m["total"] ?? 0) as int,
    );
  }
}
