/// Layout regression tests for the shared portal chrome.
///
/// The customer shell (dark rail + breadcrumb header + basket column) is
/// rendered at a desktop width and at a phone width. A `RenderFlex
/// overflowed` fails the test here, so a card that grows past its column
/// shows up as a failure instead of shipping as a yellow-and-black stripe.
library;

import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "package:cabago_app/core/network/api_client.dart";
import "package:cabago_app/features/shared/widgets/layout.dart";

/// Answers every request with `{"unread": 0}` — enough for the bell that
/// lives in the header.
class _QuietAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode({"unread": 0})),
      200,
      headers: {
        "content-type": ["application/json"],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

DashShell _shell({String current = "discover"}) {
  return DashShell(
    current: current,
    userName: "Casey Grandma",
    userRole: "Very good taste.",
    // Only Discover carries the basket column, like the mock.
    basket: current == "discover"
        ? const Padding(
            padding: EdgeInsets.all(18),
            child: Text("Your basket"),
          )
        : null,
    basketCount: 2,
    onBasketTap: () {},
    onSearch: (_) {},
    onNavigate: (_) {},
    children: {
      "discover": DashEntry(
          Icons.explore_rounded, "Discover", (_) => const Text("feed")),
      "orders": DashEntry(Icons.inventory_2_outlined, "My orders",
          (_) => const Text("orders"), badgeCount: 1),
      "profile": DashEntry(Icons.favorite_border_rounded,
          "Favorites & profile", (_) => const Text("profile")),
    },
  );
}

Future<void> _pump(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(home: widget),
    ),
  );
  // The header bell fetches the unread count right after the first frame;
  // let that request settle so no timer outlives the test.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUpAll(() {
    ApiClient.instance.dio.httpClientAdapter = _QuietAdapter();
    ApiClient.instance.dio.transformer = SyncTransformer();
  });

  testWidgets("desktop shell shows the rail, breadcrumb and basket",
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, _shell());

    expect(tester.takeException(), isNull);
    // The rail's portal label and the identity row.
    expect(find.text("Customer portal"), findsOneWidget);
    expect(find.text("Casey Grandma"), findsWidgets);
    // Breadcrumb: "CabaGo" + the page name (the rail also says Discover).
    // The wordmark in the rail and the breadcrumb both say it.
    expect(find.text("CabaGo"), findsNWidgets(2));
    expect(find.text("Discover"), findsNWidgets(2));
    // The basket column only exists on Discover.
    expect(find.text("Your basket"), findsOneWidget);

    // Every tab renders inside the same chrome, and only Discover carries
    // the basket (matching the mock: profile has its own Settings column).
    for (final tab in const ["orders", "profile"]) {
      await _pump(tester, _shell(current: tab));
      expect(tester.takeException(), isNull);
      expect(find.text("Customer portal"), findsOneWidget);
      expect(find.text("Your basket"), findsNothing);
    }
  });

  testWidgets("phone shell drops the rail and keeps the bottom nav",
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, _shell());

    expect(tester.takeException(), isNull);
    expect(find.text("Customer portal"), findsNothing);
    // The breadcrumb drops on a phone, so the label comes from the
    // bottom nav alone.
    expect(find.text("Discover"), findsOneWidget);
    expect(find.text("Favorites & profile"), findsOneWidget);
  });
}


