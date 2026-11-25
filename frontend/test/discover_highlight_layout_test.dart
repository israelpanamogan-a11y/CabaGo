/// Regression: the Discover highlight row stacks its cards in a plain
/// `Column` on narrow content widths, which gives the cuisine-preference
/// card an unbounded height. That card's `Column` used `MainAxisSize.max`
/// with a `Flexible` child, so every layout pass asserted
///
///   RenderFlex children have non-zero flex but incoming height
///   constraints are unbounded
///
/// and the broken render tree then flooded the console with
/// "RenderBox was not laid out" errors — perceived as the app freezing
/// after navigating (e.g. the back arrow from a tracked order).
///
/// This locks the fix (`mainAxisSize: MainAxisSize.min`). Without it the
/// reported layout exception fails the test below.
library;

import "dart:convert";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "package:cabago_app/core/network/api_client.dart";
import "package:cabago_app/core/router/app_router.dart";

const _user = {
  "id": 1,
  "full_name": "Casey Customer",
  "email": "customer@cabago.ph",
  "role": "customer",
  // A preference is what makes the cuisine card render at all.
  "cuisine_preference": "Ilocano",
};

String? _userJson;

/// Minimal fake HTTP layer: canned answers, empty lists otherwise.
class _FakeAdapter implements HttpClientAdapter {
  final Map<String, Object Function()> _body = {};

  void can(String method, String path, Object body) {
    _body["$method $path"] = () => body;
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final entry = _body["${options.method} ${options.path}"];
    final data = entry != null ? entry() : <String, Object>{"items": []};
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

    // Keep unrelated narrow-viewport overflow noise out of the way, exactly
    // like critical_flows_test does. Layout assertions go through
    // FlutterError.onError (not presentError), so the bug under test still
    // fails the test.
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
      "Discover renders the cuisine card without a layout assert "
      "on a narrow content column", (WidgetTester tester) async {
    _userJson = jsonEncode(_user);

    // A desktop window (rail 230 + basket 320) leaves ~676px of content,
    // below the 720px at which the highlight row stacks its cards.
    tester.view.physicalSize = const Size(1226, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final fake = _FakeAdapter();
    ApiClient.instance.dio.httpClientAdapter = fake;
    ApiClient.instance.dio.transformer = SyncTransformer();
    fake.can("GET", "/auth/me", {"user": _user});
    fake.can("GET", "/restaurants/featured", {"items": []});
    fake.can("GET", "/restaurants/categories", {"items": []});
    fake.can("GET", "/notifications/unread-count", {"unread": 0});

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
    expect(find.textContaining("You said you like"), findsOneWidget);

    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
