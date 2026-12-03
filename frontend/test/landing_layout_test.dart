/// The public landing page has to survive a phone. It is the first screen a
/// signed-out visitor sees (and the router shows it for a frame while auth
/// restores), so a `RenderFlex overflowed` here would leak into every
/// portal test at a phone width.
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

class _SilentApi implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    return ResponseBody.fromBytes(utf8.encode(jsonEncode({"items": []})), 200,
        headers: {
          "content-type": ["application/json"],
        });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel("plugins.it_nomads.com/flutter_secure_storage"),
      (MethodCall call) async => null,
    );
  });

  Future<void> pumpLanding(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // The hero headline is built word-by-word for the masked reveal, so
    // it is one semantics label rather than one Text widget.
    final semantics = tester.ensureSemantics();

    ApiClient.instance.dio.httpClientAdapter = _SilentApi();
    ApiClient.instance.dio.transformer = SyncTransformer();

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
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // An overflow is reported through takeException, so this fails the test.
    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel(RegExp("Your next great")), findsOneWidget);
    semantics.dispose();

    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets("landing page fits a phone width", (tester) async {
    await pumpLanding(tester, const Size(390, 844));
  });

  testWidgets("landing page renders on desktop", (tester) async {
    await pumpLanding(tester, const Size(1440, 900));
  });
}
