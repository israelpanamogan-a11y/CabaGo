/// Regression: switching tabs inside the customer shell must not duplicate
/// go_router's `StatefulNavigationShell` `GlobalKey`.
///
/// `DashboardShell` hands every tab the *same* `StatefulNavigationShell`
/// (one `IndexedStack` survives across Discover / My orders / profile).
/// `TabSlideFade` used to cross-fade the outgoing and incoming tabs with an
/// `AnimatedSwitcher` keyed by `tabKey`, which keeps both copies mounted at
/// once. With a `GlobalKey`-carrying child that is fatal:
///
///   Duplicate GlobalKey detected in widget tree.
///   - [LabeledGlobalKey<StatefulNavigationShellState>#...]
///   ... parent that did not update: KeyedSubtree-[<'discover'>]
///
/// The broken render tree then spammed "object was given an infinite size
/// during layout" and `mouse_tracker.dart` assertions - which the user saw
/// as the app hanging after ordering and tapping back. `TabSlideFade` now
/// animates its child in place, so this can no longer happen.
library;

import "dart:convert";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "package:cabago_app/core/network/api_client.dart";
import "package:cabago_app/core/router/app_router.dart";
import "package:cabago_app/features/shared/widgets/layout.dart";

const _customer = {
  "id": 1,
  "full_name": "Casey Customer",
  "email": "customer@cabago.ph",
  "role": "customer",
};

String? _userJson;

/// Canned HTTP layer: `/auth/me` answers with the customer; every other read
/// gets an empty list, which is enough for the shell's chrome (featured,
/// categories, orders, cart, notifications).
class _FakeAdapter implements HttpClientAdapter {
  final Map<String, Object> _canned = {};

  void can(String method, String path, Object body) {
    _canned["$method $path"] = body;
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = _canned["${options.method} ${options.path}"] ??
        <String, Object>{"items": []};
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode(data)),
      200,
      headers: {
        "content-type": ["application/json"]
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();

    // Only the pre-existing narrow-viewport overflow noise is swallowed;
    // a duplicate-GlobalKey / layout assertion still fails the test.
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
          final key = (call.arguments as Map?)?["key"] as String?;
          if (key == "cabago.user") return _userJson;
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

  testWidgets(
      "switching customer shell tabs keeps the shell's GlobalKey unique",
      (WidgetTester tester) async {
    _userJson = jsonEncode(_customer);

    final fake = _FakeAdapter();
    ApiClient.instance.dio.httpClientAdapter = fake;
    ApiClient.instance.dio.transformer = SyncTransformer();
    fake.can("GET", "/auth/me", {"user": _customer});

    final container = ProviderContainer();
    final router = container.read(routerProvider);
    await tester.pumpWidget(ProviderScope(
      parent: container,
      child: MaterialApp.router(
        routerDelegate: router.routerDelegate,
        routeInformationParser: router.routeInformationParser,
        routeInformationProvider: router.routeInformationProvider,
      ),
    ));

    for (var i = 0; i < 200; i++) {
      if (router.routeInformationProvider.value.uri.path == "/dashboard") break;
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, "/dashboard");
    expect(tester.takeException(), isNull);

    // Discover -> My orders: this is the tab switch that used to collide.
    router.go("/dashboard/orders");
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // ...and back, the "tap back / home" the user reported.
    router.go("/dashboard");
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    container.dispose();
  });

  testWidgets(
      "TabSlideFade animates a GlobalKeyed child without reparenting it",
      (WidgetTester tester) async {
    final key = GlobalKey();
    // One child instance, reused across tab keys - exactly how the shell is
    // handed to every tab.
    final child = SizedBox(key: key, width: 10, height: 10);

    Widget wrap(String tab) => MaterialApp(
          home: Scaffold(
            body: Center(child: TabSlideFade(tabKey: tab, child: child)),
          ),
        );

    await tester.pumpWidget(wrap("discover"));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(wrap("orders"));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
