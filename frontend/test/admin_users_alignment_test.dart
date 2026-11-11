/// Admin users table - column alignment regression test.
///
/// Guards the fix for the EMAIL / ROLE misalignment: the header row and
/// the data rows must use identical column math, so every email starts at
/// the same x and every role dropdown starts (and ends) at the same x.
///
/// The test measures real render positions with `tester.getTopLeft`, so it
/// fails if the columns ever drift apart again.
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
      throw StateError(
          "No canned response for ${options.method} ${options.path}");
    }
    final bytes = utf8.encode(jsonEncode(entry.body));
    return ResponseBody.fromBytes(bytes, entry.statusCode,
        headers: {"content-type": ["application/json"]});
  }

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

  testWidgets("users table EMAIL and ROLE columns align with their headers",
      (WidgetTester tester) async {
    final admin = {
      "id": 9,
      "full_name": "Ada Admin",
      "email": "admin@cabago.ph",
      "role": "admin",
    };
    _mockUserJson = jsonEncode(admin);

    final fake = installFake();
    fake.can("GET", "/auth/me", {"user": admin});
    fake.can("GET", "/admin/stats", {
      "users": 4,
      "restaurants": 2,
      "dishes": 8,
      "orders": 6,
      "open_orders": 1,
      "revenue": 1234.5,
      "riders": 2,
      "riders_online": 1,
      "orders_needing_rider": 0,
    });
    fake.can("GET", "/admin/orders", {"items": []});
    fake.can("GET", "/admin/riders", {"items": []});
    fake.can("GET", "/notifications/unread-count", {"unread": 0});
    // Deliberately different email lengths: if the column were sized by
    // content, these would start at different x positions.
    fake.can("GET", "/admin/users", {
      "items": [
        {
          "id": 1,
          "full_name": "Casey Customer",
          "email": "c@example.com",
          "role": "customer",
          "is_active": true,
        },
        {
          "id": 2,
          "full_name": "Olive Owner",
          "email": "olive.owner@cabago.ph",
          "role": "restaurant",
          "is_active": true,
        },
        {
          "id": 3,
          "full_name": "Riley Rider",
          "email": "r@x.co",
          "role": "rider",
          "is_active": true,
        },
      ]
    });

    final container = ProviderContainer();
    final router = container.read(routerProvider);
    // Realistic admin-desktop viewport: the users tab's underline tabs need
    // the width (a 800px test viewport overflows them - pre-existing).
    tester.view.physicalSize = const Size(1600, 1000);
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

    await pumpUntil(tester, () =>
        router.routeInformationProvider.value.uri.path == "/admin");
    await tester.pumpAndSettle();

    // Open the Users tab from the sidebar.
    await tester.tap(find.text("Users").first);
    await tester.pumpAndSettle();

    expect(find.text("EMAIL"), findsOneWidget);
    expect(find.text("ROLE"), findsOneWidget);

    final emailHeaderX = tester.getTopLeft(find.text("EMAIL")).dx;
    final roleHeaderX = tester.getTopLeft(find.text("ROLE")).dx;
    final roleHeaderWidth = tester.getSize(find.text("ROLE")).width;

    // Every email must start at exactly the same x, and under the header.
    final emails = ["c@example.com", "olive.owner@cabago.ph", "r@x.co"];
    final emailXs = <double>[];
    for (final email in emails) {
      final finder = find.text(email);
      expect(finder, findsOneWidget, reason: "missing email $email");
      emailXs.add(tester.getTopLeft(finder).dx);
    }
    for (final x in emailXs) {
      expect(x, emailXs.first,
          reason: "emails must share one left edge");
      // The EMAIL header must sit exactly on the email column's left edge.
      expect(emailHeaderX, closeTo(x, 0.5),
          reason:
              "EMAIL header must align with the email column (header $emailHeaderX vs column $x)");
    }

    // Every role dropdown must start at the same x as the ROLE header and
    // share one width. Measure the pill widget itself (the label text has
    // a different intrinsic width per role).
    final roleLabels = ["Customer", "Restaurant", "Rider"];
    final roleXs = <double>[];
    final roleWidths = <double>[];
    for (final role in roleLabels) {
      final label = find.text(role);
      expect(label, findsOneWidget, reason: "missing role pill $role");
      final pill = find.ancestor(
        of: label,
        matching: find.byKey(const ValueKey("user-role-pill")),
      );
      expect(pill, findsOneWidget, reason: "missing pill for $role");
      roleXs.add(tester.getTopLeft(pill.first).dx);
      roleWidths.add(tester.getSize(pill.first).width);
    }
    for (final x in roleXs) {
      expect(x, roleXs.first, reason: "role pills must share one left edge");
    }
    for (final w in roleWidths) {
      expect(w, roleWidths.first,
          reason: "role dropdowns must share one width");
    }
    // The ROLE header is centred over the dropdown column: the header's
    // centre must land on the column's centre (the gap between the pill
    // edges), i.e. header centre == pill centre.
    final pillCentre = roleXs.first + roleWidths.first / 2;
    final headerCentre = roleHeaderX + roleHeaderWidth / 2;
    expect(headerCentre, closeTo(pillCentre, 0.5),
        reason:
            "ROLE header must be centred over the dropdown column (header centre $headerCentre vs pill centre $pillCentre)");

    // The USER header must sit over the names (mock), not float away from
    // them: its centre must land inside the name column's span.
    final userHeaderX = tester.getTopLeft(find.text("USER")).dx;
    final userHeaderWidth = tester.getSize(find.text("USER")).width;
    final firstName = find.text("Casey Customer");
    expect(firstName, findsOneWidget);
    final nameX = tester.getTopLeft(firstName).dx;
    final nameWidth = tester.getSize(firstName).width;
    final userHeaderCentre = userHeaderX + userHeaderWidth / 2;
    expect(userHeaderCentre, greaterThanOrEqualTo(nameX - 1),
        reason: "USER header must start at or after the name column");
    expect(userHeaderCentre, lessThanOrEqualTo(nameX + nameWidth + 1),
        reason: "USER header must sit over the name column");

    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
