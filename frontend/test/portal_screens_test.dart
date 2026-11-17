/// Layout regression tests for the rider and restaurant portals.
///
/// Both portals were rebuilt from the design mock, so this pins down what
/// the rebuild must keep: the chrome renders, the board/menu data shows up,
/// and nothing overflows at a desktop width or a phone width. A
/// `RenderFlex overflowed` fails the test.
library;

import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "package:cabago_app/core/network/api_client.dart";
import "package:cabago_app/core/router/app_router.dart";

String? _mockUserJson;

class _Canned {
  const _Canned(this.body, {this.statusCode = 200});
  final Object body;
  final int statusCode;
}

/// Same canned-response adapter as critical_flows_test: unmatched GETs
/// answer `{"items": []}` so optional widgets can load quietly.
class FakeApi implements HttpClientAdapter {
  final Map<String, _Canned> _canned = {};

  void can(String method, String path, Object body, {int statusCode = 200}) {
    _canned["$method $path"] = _Canned(body, statusCode: statusCode);
  }

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final entry = _canned["${options.method} ${options.path}"];
    if (entry == null) {
      if (options.method == "GET") {
        return ResponseBody.fromBytes(
            utf8.encode(jsonEncode({"items": []})), 200,
            headers: {
              "content-type": ["application/json"],
            });
      }
      throw StateError(
          "No canned response for ${options.method} ${options.path}");
    }
    return ResponseBody.fromBytes(
        utf8.encode(jsonEncode(entry.body)), entry.statusCode,
        headers: {
          "content-type": ["application/json"],
        });
  }

  @override
  void close({bool force = false}) {}
}

FakeApi installFake() {
  final f = FakeApi();
  ApiClient.instance.dio.httpClientAdapter = f;
  ApiClient.instance.dio.transformer = SyncTransformer();
  return f;
}

Map<String, dynamic> _address() => {
      "id": 1,
      "label": "Home",
      "street": "M.R. Palma Street",
      "apt": "Purok 2",
      "barangay": "Poblacion 2",
      "city": "Cabadbaran City",
      "is_default": true,
    };

Map<String, dynamic> _order({
  required int id,
  required String restaurant,
  required String status,
  num total = 270,
}) =>
    {
      "id": id,
      "customer_name": "Casey Grandma",
      "restaurant": {"name": restaurant},
      "status": status,
      "subtotal": total - 45,
      "delivery_fee": 35,
      "service_fee": 10,
      "discount": 0,
      "total": total,
      "payment_method": "cod",
      "placed_at": "2026-11-17T04:31:00Z",
      "address": _address(),
      "order_items": [
        {
          "id": id * 10,
          "name": "Margherita pizza",
          "quantity": 1,
          "unit_price": total - 45,
        },
      ],
      "customer_context": {"delivery_landmark": "near 7-Eleven"},
    };

Map<String, dynamic> _ownerRestaurant() => {
      "id": 3,
      "name": "The Good Bowl",
      "cuisine": "Filipino",
      "description": "Healthy bowls and feel-good food",
      "is_open": true,
      "is_active": true,
      "rating": 5.0,
      "rating_count": 2,
      "delivery_fee": 35,
      "opening_hours": "Open every day · 9:00 AM – 9:00 PM",
      "menu_items": [
        {
          "id": 7,
          "restaurant_id": 3,
          "name": "Salmon sunshine bowl",
          "description": "Lemon rice · citrus glaze",
          "price": 245,
          "calories": 620,
          "tag": "Bestseller",
          "is_available": true,
          "is_bestseller": true,
        },
        {
          "id": 8,
          "restaurant_id": 3,
          "name": "Harvest crunch salad",
          "description": "Crisper greens · citrus vinaigrette",
          "price": 195,
          "calories": 410,
          "tag": "Fresh pick",
          "is_available": false,
        },
      ],
    };

Map<String, dynamic> _ownerStats() => {
      "restaurant_id": 3,
      "orders": 9,
      "pending": 2,
      "accepted": 0,
      "preparing": 1,
      "ready_for_pickup": 0,
      "out_for_delivery": 1,
      "delivered": 5,
      "cancelled": 0,
      "revenue": 3577.5,
      "today_orders": 7,
      "open_orders": 3,
      "week": [2, 3, 1, 4, 3, 3, 7],
      "menu_items": 3,
      "unavailable_items": 1,
      "missing_photos": 1,
      "rating": 5.0,
      "rating_count": 2,
      "busy_extra_minutes": 0,
      "needs_accept": 2,
    };

Map<String, dynamic> _ownerOrders() => {
      "items": [
        _order(id: 12, restaurant: "The Good Bowl", status: "pending", total: 600),
        _order(id: 7, restaurant: "The Good Bowl", status: "pending", total: 600),
      ],
      "page": 1,
      "pages": 1,
    };

Map<String, dynamic> _ownerReviews() => {
      "items": [
        {
          "id": 1,
          "order_id": 12,
          "rating": 5,
          "comment": "The salmon bowl was still warm when it arrived.",
          "customer_name": "Casey Grandma",
          "dishes": ["Salmon sunshine bowl"],
          "created_at": DateTime.now().toUtc().toIso8601String(),
        },
      ],
      "page": 1,
      "pages": 1,
    };

Future<ProviderContainer> _signIn(WidgetTester tester, FakeApi fake,
    Map<String, dynamic> user, String path) async {
  _mockUserJson = jsonEncode(user);
  fake.can("GET", "/auth/me", {"user": user});
  fake.can("GET", "/notifications/unread-count", {"unread": 0});

  final container = ProviderContainer();
  final router = container.read(routerProvider);
  await tester.pumpWidget(
    ProviderScope(
      parent: container,
      child: MaterialApp.router(
        routerDelegate: router.routerDelegate,
        routeInformationParser: router.routeInformationParser,
        routeInformationProvider: router.routeInformationProvider,
      ),
    ),
  );
  // Let the auth restore + redirect settle.
  for (var i = 0; i < 200; i++) {
    if (router.routeInformationProvider.value.uri.path == path) break;
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(router.routeInformationProvider.value.uri.path, path);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
  return container;
}

/// Tears the tree down so portal pollers cannot outlive the test.
Future<void> _teardown(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox.shrink());
  container.dispose();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel("plugins.it_nomads.com/flutter_secure_storage"),
      (MethodCall call) async {
        if (call.method == "read") {
          final args = call.arguments as Map?;
          final key = args?["key"] as String?;
          if (key == "cabago.user") return _mockUserJson;
          if (key == "cabago.access") return "fake-access-token";
          if (key == "cabago.refresh") return "fake-refresh-token";
        }
        return null;
      },
    );
    messenger.setMockMethodCallHandler(
        const MethodChannel("flutter/systemsound"), (_) async => null);
    messenger.setMockMethodCallHandler(
        const MethodChannel("flutter/haptic"), (_) async => null);
  });

  setUp(() => _mockUserJson = null);

  const rider = {
    "id": 3,
    "full_name": "Rocky Patrolia",
    "email": "rider@cabago.ph",
    "role": "rider",
  };

  void setViewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets("rider portal renders the pickup board without overflow",
      (tester) async {
    setViewport(tester, const Size(1440, 900));
    final fake = installFake();
    fake.can("GET", "/riders/me", {
      "rider": {
        "vehicle": "Motorcycle",
        "plate_number": "AGN-4321",
        "license_no": "N01-23-456789",
        "is_available": true,
      },
      "stats": {
        "total_deliveries": 6,
        "earnings": 1180,
        "earnings_model": "per_delivery",
        "cash_to_remit": 1070,
      },
    });
    fake.can("GET", "/riders/available", {
      "items": [
        _order(id: 8, restaurant: "Plazza Kitchen", status: "ready_for_pickup"),
        _order(id: 7, restaurant: "The Good Bowl", status: "ready_for_pickup"),
      ],
    });
    fake.can("GET", "/riders/deliveries", {
      "items": [
        _order(id: 9, restaurant: "Kaon sa Cabadbaran", status: "out_for_delivery"),
      ],
    });
    fake.can("GET", "/riders/history", {
      "items": [
        {
          "order_id": 6,
          "restaurant_name": "Bun & Beyond",
          "total": 189,
          "delivered_at": "2026-11-16T09:10:00Z",
        },
      ],
    });

    final container = await _signIn(tester, fake, rider, "/rider");

    expect(tester.takeException(), isNull);
    expect(find.text("Pickup board"), findsWidgets);
    expect(find.text("#8 · Plazza Kitchen"), findsOneWidget);
    expect(find.text("Claim this pickup"), findsWidgets);
    // The remit band only exists when there is cash to hand over.
    expect(find.textContaining("to hand over"), findsOneWidget);

    // Vehicle lives in the rail (mock) and shows the three detail rows.
    await tester.tap(find.text("Vehicle").first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text("Your ride"), findsOneWidget);
    expect(find.text("Plate number"), findsOneWidget);

    await _teardown(tester, container);
  });

  testWidgets("rider portal fits a phone width", (tester) async {
    setViewport(tester, const Size(420, 900));
    final fake = installFake();
    fake.can("GET", "/riders/me", {
      "rider": {"vehicle": "Motorcycle", "is_available": true},
      "stats": {"total_deliveries": 6, "earnings": 1180, "cash_to_remit": 1070},
    });
    fake.can("GET", "/riders/available", {
      "items": [
        _order(id: 8, restaurant: "Plazza Kitchen", status: "ready_for_pickup"),
      ],
    });
    fake.can("GET", "/riders/deliveries", {"items": []});
    fake.can("GET", "/riders/history", {"items": []});

    final container = await _signIn(tester, fake, rider, "/rider");

    expect(tester.takeException(), isNull);
    expect(find.text("#8 · Plazza Kitchen"), findsOneWidget);

    await _teardown(tester, container);
  });

  const owner = {
    "id": 2,
    "full_name": "Maria Santos",
    "email": "owner@cabago.ph",
    "role": "restaurant",
  };

  testWidgets("restaurant portal renders the orders board without overflow",
      (tester) async {
    setViewport(tester, const Size(1440, 900));
    final fake = installFake();
    fake.can("GET", "/restaurants/me", {
      "restaurant": {
        "id": 3,
        "name": "The Good Bowl",
        "cuisine": "Filipino",
        "description": "Healthy bowls, made fresh.",
        "is_open": true,
        "is_active": true,
        "rating": 4.9,
        "rating_count": 7,
        "delivery_fee": 35,
        "delivery_time_min": 20,
        "delivery_time_max": 35,
        "menu_items": [
          {
            "id": 7,
            "restaurant_id": 3,
            "name": "Salmon sunshine bowl",
            "price": 245,
            "is_available": true,
            "is_bestseller": true,
          },
        ],
      },
    });
    fake.can("GET", "/orders", {
      "items": [
        _order(id: 12, restaurant: "The Good Bowl", status: "pending", total: 600),
      ],
      "page": 1,
      "pages": 1,
    });

    final container = await _signIn(tester, fake, owner, "/owner");

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    expect(find.text("Orders"), findsWidgets);
    expect(find.text("#12 · Casey Grandma"), findsOneWidget);
    expect(find.text("Accept order"), findsOneWidget);

    await _teardown(tester, container);
  });

  testWidgets("restaurant portal fits a phone width", (tester) async {
    setViewport(tester, const Size(420, 900));
    final fake = installFake();
    fake.can("GET", "/restaurants/me", {
      "restaurant": {
        "id": 3,
        "name": "The Good Bowl",
        "is_open": true,
        "menu_items": [],
      },
    });
    fake.can("GET", "/orders", {
      "items": [
        _order(id: 12, restaurant: "The Good Bowl", status: "pending", total: 600),
      ],
      "page": 1,
      "pages": 1,
    });

    final container = await _signIn(tester, fake, owner, "/owner");

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    expect(find.text("#12 · Casey Grandma"), findsOneWidget);

    await _teardown(tester, container);
  });

  testWidgets("restaurant overview renders the dashboard without overflow",
      (tester) async {
    setViewport(tester, const Size(1440, 900));
    final fake = installFake();
    fake.can("GET", "/restaurants/me", {"restaurant": _ownerRestaurant()});
    fake.can("GET", "/restaurants/me/stats", _ownerStats());
    fake.can("GET", "/orders", _ownerOrders());

    final container = await _signIn(tester, fake, owner, "/owner");
    await tester.pump(const Duration(milliseconds: 600));

    // The shell opens on the orders board — switch to the overview.
    await tester.tap(find.text("Overview"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    expect(find.text("How the kitchen is doing, at a glance"), findsOneWidget);
    expect(find.text("Orders today"), findsOneWidget);
    expect(find.text("Delivered revenue"), findsOneWidget);
    expect(find.text("Orders this week"), findsOneWidget);
    expect(find.text("Order status mix"), findsOneWidget);
    expect(find.text("Menu health"), findsOneWidget);
    expect(find.text("#12 · Casey Grandma"), findsOneWidget);

    await _teardown(tester, container);
  });

  testWidgets("restaurant overview fits a phone width", (tester) async {
    setViewport(tester, const Size(420, 900));
    final fake = installFake();
    fake.can("GET", "/restaurants/me", {"restaurant": _ownerRestaurant()});
    fake.can("GET", "/restaurants/me/stats", _ownerStats());
    fake.can("GET", "/orders", _ownerOrders());

    final container = await _signIn(tester, fake, owner, "/owner");
    await tester.pump(const Duration(milliseconds: 600));

    // On a phone the tab switcher shortens the label to "Stats".
    await tester.tap(find.text("Stats"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    expect(find.text("Orders this week"), findsOneWidget);
    expect(find.text("Menu health"), findsOneWidget);

    await _teardown(tester, container);
  });

  testWidgets("restaurant menu renders the dishes card without overflow",
      (tester) async {
    setViewport(tester, const Size(1440, 900));
    final fake = installFake();
    fake.can("GET", "/restaurants/me", {"restaurant": _ownerRestaurant()});
    fake.can("GET", "/restaurants/me/stats", _ownerStats());
    fake.can("GET", "/orders", _ownerOrders());

    final container = await _signIn(tester, fake, owner, "/owner");
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text("Menu"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.text("Your dishes"), findsOneWidget);
    expect(find.text("Salmon sunshine bowl"), findsOneWidget);
    expect(find.text("1 live"), findsOneWidget);
    expect(find.text("Out of stock"), findsOneWidget);

    await _teardown(tester, container);
  });

  testWidgets("restaurant menu fits a phone width", (tester) async {
    setViewport(tester, const Size(420, 900));
    final fake = installFake();
    fake.can("GET", "/restaurants/me", {"restaurant": _ownerRestaurant()});
    fake.can("GET", "/restaurants/me/stats", _ownerStats());
    fake.can("GET", "/orders", _ownerOrders());

    final container = await _signIn(tester, fake, owner, "/owner");
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text("Menu"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.text("Your dishes"), findsOneWidget);
    expect(find.text("Salmon sunshine bowl"), findsOneWidget);
    expect(find.text("Edit"), findsWidgets);

    await _teardown(tester, container);
  });

  testWidgets("restaurant settings renders the storefront form", (tester) async {
    setViewport(tester, const Size(1440, 900));
    final fake = installFake();
    fake.can("GET", "/restaurants/me", {"restaurant": _ownerRestaurant()});
    fake.can("GET", "/restaurants/me/stats", _ownerStats());
    fake.can("GET", "/orders", _ownerOrders());

    final container = await _signIn(tester, fake, owner, "/owner");
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text("Settings"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.text("Storefront settings"), findsOneWidget);
    expect(find.text("Shown to customers before they order."), findsOneWidget);
    expect(find.text("Save storefront"), findsOneWidget);
    expect(find.text("Storefront"), findsOneWidget);
    expect(find.text("Restaurant name"), findsOneWidget);
    expect(find.text("Storefront hours"), findsOneWidget);
    expect(find.text("Save hours"), findsOneWidget);
    // The single opening_hours line splits into the two clock fields.
    expect(find.widgetWithText(TextField, "9:00 AM"), findsOneWidget);
    expect(find.widgetWithText(TextField, "9:00 PM"), findsOneWidget);
    expect(find.text("Kitchen controls"), findsOneWidget);
    expect(find.text("Busy mode"), findsOneWidget);

    await _teardown(tester, container);
  });

  testWidgets("restaurant settings fits a phone width", (tester) async {
    setViewport(tester, const Size(420, 900));
    final fake = installFake();
    fake.can("GET", "/restaurants/me", {"restaurant": _ownerRestaurant()});
    fake.can("GET", "/restaurants/me/stats", _ownerStats());
    fake.can("GET", "/orders", _ownerOrders());

    final container = await _signIn(tester, fake, owner, "/owner");
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text("Settings"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.text("Storefront settings"), findsOneWidget);
    expect(find.text("Save storefront"), findsOneWidget);
    expect(find.text("Kitchen controls"), findsOneWidget);

    await _teardown(tester, container);
  });

  testWidgets("edit-dish dialog renders without overflow", (tester) async {
    setViewport(tester, const Size(1440, 900));
    final fake = installFake();
    fake.can("GET", "/restaurants/me", {"restaurant": _ownerRestaurant()});
    fake.can("GET", "/restaurants/me/stats", _ownerStats());
    fake.can("GET", "/orders", _ownerOrders());

    final container = await _signIn(tester, fake, owner, "/owner");
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text("Menu"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text("Edit").first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    expect(find.text("Edit dish"), findsOneWidget);
    expect(find.text("Dish name"), findsOneWidget);
    expect(find.text("Description"), findsOneWidget);
    expect(find.text("Photo"), findsOneWidget);
    expect(find.text("Add photo"), findsOneWidget);
    expect(find.text("Cancel"), findsOneWidget);
    expect(find.text("Save dish"), findsOneWidget);

    await _teardown(tester, container);
  });

  testWidgets("edit-dish dialog fits a phone width", (tester) async {
    setViewport(tester, const Size(420, 900));
    final fake = installFake();
    fake.can("GET", "/restaurants/me", {"restaurant": _ownerRestaurant()});
    fake.can("GET", "/restaurants/me/stats", _ownerStats());
    fake.can("GET", "/orders", _ownerOrders());

    final container = await _signIn(tester, fake, owner, "/owner");
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text("Menu"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text("Edit").first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    expect(find.text("Edit dish"), findsOneWidget);
    expect(find.text("Save dish"), findsOneWidget);

    await _teardown(tester, container);
  });

  testWidgets("restaurant reviews renders the mock's cards without overflow",
      (tester) async {
    setViewport(tester, const Size(1440, 900));
    final fake = installFake();
    fake.can("GET", "/restaurants/me", {"restaurant": _ownerRestaurant()});
    fake.can("GET", "/restaurants/me/stats", _ownerStats());
    fake.can("GET", "/restaurants/me/reviews", _ownerReviews());
    fake.can("GET", "/orders", _ownerOrders());

    final container = await _signIn(tester, fake, owner, "/owner");
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text("Reviews"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    expect(find.text("What customers say"), findsOneWidget);
    expect(find.text("Average across all reviews"), findsOneWidget);
    expect(find.text("Recent reviews"), findsOneWidget);
    expect(find.text("Casey Grandma"), findsOneWidget);
    expect(find.text("Today"), findsOneWidget);

    await _teardown(tester, container);
  });

  testWidgets("restaurant reviews fits a phone width", (tester) async {
    setViewport(tester, const Size(420, 900));
    final fake = installFake();
    fake.can("GET", "/restaurants/me", {"restaurant": _ownerRestaurant()});
    fake.can("GET", "/restaurants/me/stats", _ownerStats());
    fake.can("GET", "/restaurants/me/reviews", _ownerReviews());
    fake.can("GET", "/orders", _ownerOrders());

    final container = await _signIn(tester, fake, owner, "/owner");
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text("Reviews"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    expect(find.text("What customers say"), findsOneWidget);
    expect(find.text("Recent reviews"), findsOneWidget);
    expect(find.text("Casey Grandma"), findsOneWidget);

    await _teardown(tester, container);
  });
}

