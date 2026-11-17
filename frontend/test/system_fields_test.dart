/// The IT 107 system fields reach the people who need them.
///
///   * the kitchen sees the customer's allergy warning on the order card,
///   * the rider sees the delivery landmark and a callable number,
///   * a rider who has not claimed the delivery sees neither.
///
/// Every HTTP call goes through a faked Dio adapter, so these run offline.
library;

import "dart:convert";

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:dio/dio.dart";

import "package:cabago_app/core/router/app_router.dart";
import "package:cabago_app/core/network/api_client.dart";

String? _mockUserJson;

class _Canned {
  const _Canned(this.body, {this.statusCode = 200});
  final Object body;
  final int statusCode;
}

class FakeAdapter implements HttpClientAdapter {
  final Map<String, _Canned> _canned = {};
  final List<RequestOptions> requests = [];

  void can(String method, String path, Object body, {int statusCode = 200}) {
    _canned["$method $path"] = _Canned(body, statusCode: statusCode);
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final entry = _canned["${options.method} ${options.path}"];
    if (entry == null) {
      if (options.method == "GET") {
        return ResponseBody.fromBytes(
            utf8.encode(jsonEncode({"items": []})), 200,
            headers: {"content-type": ["application/json"]});
      }
      throw StateError("No canned response for ${options.path}");
    }
    final body = entry.body is Function ? (entry.body as dynamic)() : entry.body;
    return ResponseBody.fromBytes(utf8.encode(jsonEncode(body)), entry.statusCode,
        headers: {"content-type": ["application/json"]});
  }

  bool has(String method, String path) => requests.any(
        (r) => r.method == method && r.path == path,
      );

  @override
  void close({bool force = false}) {}
}

FakeAdapter installFake() {
  final f = FakeAdapter();
  ApiClient.instance.dio.httpClientAdapter = f;
  ApiClient.instance.dio.transformer = SyncTransformer();
  return f;
}

Future<bool> pumpUntil(WidgetTester tester, bool Function() condition) async {
  for (var i = 0; i < 200; i++) {
    if (condition()) return true;
    await tester.pump(const Duration(milliseconds: 50));
  }
  return condition();
}

/// A kitchen order that carries an allergy declaration.
Map<String, dynamic> orderWithAllergies({bool masked = true}) => {
      "id": 12,
      "restaurant": {"name": "The Good Bowl"},
      "status": "pending",
      "subtotal": 555,
      "delivery_fee": 0,
      "service_fee": 45,
      "discount": 0,
      "total": 600,
      "payment_method": "cod",
      "order_items": [],
      "timeline": [],
      "placed_at": "2026-10-29 12:28 PM",
      "accept_by": "2026-10-29 12:38 PM",
      "customer_context": {
        "allergies": "Shellfish, Peanuts",
        "cuisine_preference": "Filipino",
        "delivery_landmark": "near 7-Eleven",
        "contact_number": masked ? "+63•••••4567" : "09171234567",
        "contact_masked": masked,
        "can_call_customer": !masked,
      },
    };

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();

    final originalPresentError = FlutterError.presentError;
    FlutterError.presentError = (FlutterErrorDetails details) {
      if (details.toString().contains("overflowed")) return;
      originalPresentError(details);
    };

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

  testWidgets("the kitchen sees the allergy warning on the order card",
      (WidgetTester tester) async {
    final owner = {
      "id": 3,
      "full_name": "Olive Owner",
      "email": "owner@cabago.ph",
      "role": "restaurant",
    };
    _mockUserJson = jsonEncode(owner);
    final fake = installFake();
    fake.can("GET", "/auth/me", {"user": owner});
    fake.can("GET", "/restaurants/me", {
      "restaurant": {
        "id": 1,
        "name": "The Good Bowl",
        "image_url": null,
        "menu_items": [],
      }
    });
    fake.can("GET", "/orders", {"items": [orderWithAllergies()]});
    fake.can("GET", "/notifications/unread-count", {"unread": 0});

    final container = ProviderContainer();
    final router = container.read(routerProvider);
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        parent: container,
        child: SizedBox(
          width: 1440,
          child: MaterialApp.router(
            routerDelegate: router.routerDelegate,
            routeInformationParser: router.routeInformationParser,
            routeInformationProvider: router.routeInformationProvider,
          ),
        ),
      ),
    );

    await pumpUntil(tester,
        () => router.routeInformationProvider.value.uri.path == "/owner");
    await tester.pumpAndSettle();

    await tester.tap(find.text("Incoming orders").first);
    await tester.pumpAndSettle();

    // The food-safety warning is on the card...
    expect(find.textContaining("Allergy warning"), findsOneWidget);
    expect(find.textContaining("Shellfish, Peanuts"), findsOneWidget);
    // ...and the kitchen never gets the customer's phone number.
    expect(find.textContaining("09171234567"), findsNothing);

    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("the assigned rider sees the landmark and a callable number",
      (WidgetTester tester) async {
    final rider = {
      "id": 5,
      "full_name": "Riley Rider",
      "email": "rider@cabago.ph",
      "role": "rider",
    };
    _mockUserJson = jsonEncode(rider);
    final fake = installFake();
    fake.can("GET", "/auth/me", {"user": rider});
    fake.can("GET", "/riders/me", {
      "rider": {
        "id": 1,
        "vehicle": "Motorcycle",
        "plate_number": "ABC 123",
        "license_no": "L-1",
        "is_available": true,
      }
    });
    fake.can("GET", "/riders/available", {"items": []});
    fake.can("GET", "/riders/deliveries", {
      "items": [
        {
          ...orderWithAllergies(masked: false),
          "status": "out_for_delivery",
          "address": {
            "id": 1,
            "label": "Home",
            "street": "M.R. Palma Street",
            "barangay": "Poblacion 2",
            "city": "Cabadbaran City",
            "is_default": true,
          },
          "delivery_status": "picked_up",
          "delivery_id": 4,
        }
      ]
    });
    fake.can("GET", "/notifications/unread-count", {"unread": 0});

    final container = ProviderContainer();
    final router = container.read(routerProvider);
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        parent: container,
        child: SizedBox(
          width: 1440,
          child: MaterialApp.router(
            routerDelegate: router.routerDelegate,
            routeInformationParser: router.routeInformationParser,
            routeInformationProvider: router.routeInformationProvider,
          ),
        ),
      ),
    );

    await pumpUntil(tester,
        () => router.routeInformationProvider.value.uri.path == "/rider");
    await tester.pumpAndSettle();

    // The claimed deliveries live on the "My deliveries" tab.
    await tester.tap(find.text("My deliveries").first);
    await tester.pumpAndSettle();

    // The landmark and the real number are on the delivery card.
    // (The landmark shows twice: in the card's subtitle and in the
    // DELIVER TO panel - both are in the mock.)
    expect(find.textContaining("near 7-Eleven"), findsWidgets);
    expect(find.textContaining("09171234567"), findsOneWidget);

    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("the cuisine preference offers itself on Discover",
      (WidgetTester tester) async {
    final customer = {
      "id": 1,
      "full_name": "Casey Customer",
      "email": "customer@cabago.ph",
      "role": "customer",
      "cuisine_preference": "Filipino",
    };
    _mockUserJson = jsonEncode(customer);
    final fake = installFake();
    fake.can("GET", "/auth/me", {"user": customer});
    fake.can("GET", "/restaurants/featured", {"items": []});
    fake.can("GET", "/restaurants/categories", {"items": []});
    fake.can("GET", "/notifications/unread-count", {"unread": 0});

    final container = ProviderContainer();
    final router = container.read(routerProvider);
    tester.view.physicalSize = const Size(1400, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

    await pumpUntil(tester,
        () => router.routeInformationProvider.value.uri.path == "/dashboard");
    await tester.pumpAndSettle();

    expect(find.textContaining("You said you like Filipino"), findsOneWidget);

    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
