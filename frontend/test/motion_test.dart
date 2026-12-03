/// The entrance/hover primitives borrowed from the reference site.
///
/// These guard the two promises every animation in the app makes:
///   * content actually moves in (and settles), and
///   * "Reduce motion" collapses it to a plain, immediate render.
library;

import "package:flutter/gestures.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "package:cabago_app/core/theme/app_tokens.dart";
import "package:cabago_app/core/theme/motion_prefs.dart";
import "package:cabago_app/features/shared/widgets/layout.dart";
import "package:cabago_app/features/shared/widgets/motion.dart";
import "package:cabago_app/features/shared/widgets/portal_shell.dart";

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  tearDown(() {
    MotionPrefs.reduced.value = false;
  });

  testWidgets("Reveal rises into place and settles", (tester) async {
    await tester.pumpWidget(_host(const Reveal(child: Text("hello"))));

    final start = tester.getTopLeft(find.text("hello")).dy;
    await tester.pumpAndSettle();
    final end = tester.getTopLeft(find.text("hello")).dy;

    expect(start, greaterThan(end), reason: "the copy starts below its slot");
    expect(start - end, closeTo(34, 0.5));

    // Once settled there is no animation left to run.
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets("Reveal respects Reduce motion", (tester) async {
    MotionPrefs.reduced.value = true;
    await tester.pumpWidget(_host(const Reveal(child: Text("still"))));

    // It is already in its final spot on the first frame.
    final start = tester.getTopLeft(find.text("still")).dy;
    await tester.pumpAndSettle();
    final end = tester.getTopLeft(find.text("still")).dy;
    expect(start, closeTo(end, 0.5));
  });

  testWidgets("Reveal with a delay waits before moving", (tester) async {
    await tester.pumpWidget(_host(const Reveal(
      delay: Duration(milliseconds: 200),
      duration: Duration(milliseconds: 200),
      child: Text("later"),
    )));

    final start = tester.getTopLeft(find.text("later")).dy;
    await tester.pump(const Duration(milliseconds: 100));
    // Still parked below while the delay runs.
    expect(tester.getTopLeft(find.text("later")).dy, closeTo(start, 0.5));

    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text("later")).dy, lessThan(start));
  });

  testWidgets("TextReveal splits copy into words and settles", (tester) async {
    await tester.pumpWidget(_host(const TextReveal(
      "Hungry in three easy moves",
      style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
    )));

    for (final word in ["Hungry", "in", "three", "easy", "moves"]) {
      expect(find.text(word), findsOneWidget);
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets("TextReveal keeps one readable semantics label", (tester) async {
    final semantics = tester.ensureSemantics();
    await tester
        .pumpWidget(_host(const TextReveal("Hungry in three easy moves")));
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel(RegExp("Hungry in three easy moves")),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets("TextReveal is a single Text under Reduce motion",
      (tester) async {
    MotionPrefs.reduced.value = true;
    await tester
        .pumpWidget(_host(const TextReveal("Hungry in three easy moves")));

    expect(find.text("Hungry in three easy moves"), findsOneWidget);
    expect(find.text("Hungry"), findsNothing);
  });

  testWidgets("TextReveal reflows when its copy changes", (tester) async {
    await tester.pumpWidget(_host(const TextReveal("Let's get you back in")));
    await tester.pumpAndSettle();
    expect(find.text("Let's"), findsOneWidget);

    // Same position in the tree, shorter copy (the forgot-password step
    // swap). It must not throw an index error rebuilding its timings.
    await tester.pumpWidget(_host(const TextReveal("Set a new password")));
    await tester.pumpAndSettle();
    expect(find.text("Set"), findsOneWidget);
    expect(find.text("password"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("HoverScale scales up on pointer hover", (tester) async {
    await tester.pumpWidget(_host(const HoverScale(
      child: SizedBox(key: Key("target"), width: 80, height: 40),
    )));

    AnimatedScale scaleWidget() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale));

    expect(scaleWidget().scale, 1);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.byKey(const Key("target"))));
    await tester.pump();

    expect(scaleWidget().scale, 1.04);
    await tester.pumpAndSettle();
  });

  testWidgets("PortalSidebar eases the selected section instead of snapping",
      (tester) async {
    var current = "a";
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => PortalSidebar(
            portalLabel: "Test portal",
            dotColor: Colors.red,
            items: const [
              PortalNavItem(key: "a", label: "Alpha", icon: Icons.home_rounded),
              PortalNavItem(key: "b", label: "Beta", icon: Icons.star_rounded),
            ],
            current: current,
            onSelect: (key) => setState(() => current = key),
          ),
        ),
      ),
    ));

    await tester.tap(find.text("Beta"));
    await tester.pump();
    // The highlight tween is still in flight; it did not jump to the end.
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpAndSettle();
    expect(current, "b");
  });

  testWidgets("TabSlideFade slides and fades the incoming section in",
      (tester) async {
    Widget host(String tab) => MaterialApp(
          home: Scaffold(
            body: TabSlideFade(
              tabKey: tab,
              child: const SizedBox(width: 10, height: 10),
            ),
          ),
        );

    await tester.pumpWidget(host("a"));
    await tester.pumpAndSettle();

    await tester.pumpWidget(host("b"));
    final fade = tester.widget<FadeTransition>(
      find
          .descendant(
            of: find.byType(TabSlideFade),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, lessThan(0.5));

    final slide = tester.widget<SlideTransition>(
      find
          .descendant(
            of: find.byType(TabSlideFade),
            matching: find.byType(SlideTransition),
          )
          .first,
    );
    expect(slide.position.value.dx, closeTo(0.015, .001));

    await tester.pump(const Duration(milliseconds: 150));
    expect(fade.opacity.value, greaterThan(0.5));
    expect(slide.position.value.dx, lessThan(0.015));
    await tester.pumpAndSettle();
  });

  testWidgets("HoverScale stays put under Reduce motion", (tester) async {
    MotionPrefs.reduced.value = true;
    await tester.pumpWidget(_host(const HoverScale(
      child: SizedBox(key: Key("target"), width: 80, height: 40),
    )));

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.byKey(const Key("target"))));
    await tester.pumpAndSettle();

    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1);
  });

  testWidgets("PressScale shrinks on press and springs back on tap",
      (tester) async {
    var taps = 0;
    var pressed = false;
    await tester.pumpWidget(_host(PressScale(
      onTap: () => taps++,
      onPressedChanged: (value) => pressed = value,
      child: const SizedBox(key: Key("target"), width: 80, height: 40),
    )));

    Transform pressTransform() => tester.widget<Transform>(
          find
              .descendant(
                of: find.byType(PressScale),
                matching: find.byType(Transform),
              )
              .first,
        );

    // Matrix4.getMaxScaleOnAxis() includes the untouched z axis (1.0), so
    // read the x scale directly.
    double scaleX() => pressTransform().transform.entry(0, 0);

    expect(scaleX(), closeTo(1, .001));

    final gesture = await tester
        .startGesture(tester.getCenter(find.byKey(const Key("target"))));
    // TapGestureRecognizer may hold onTapDown until its press deadline.
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 90));
    // Flush the frame that applied the last animation tick.
    await tester.pump();
    expect(pressed, isTrue, reason: "the press callback fires on tap down");
    expect(scaleX(), lessThan(1));
    expect(taps, 0);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(scaleX(), closeTo(1, .01));
  });

  testWidgets("TiltOnHover tilts toward the pointer and settles back",
      (tester) async {
    await tester.pumpWidget(_host(const TiltOnHover(
      child: SizedBox(key: Key("art"), width: 200, height: 100),
    )));

    Matrix4 tiltMatrix() => tester
        .widget<Transform>(
          find
              .descendant(
                of: find.byType(TiltOnHover),
                matching: find.byType(Transform),
              )
              .first,
        )
        .transform;

    final neutral = List<double>.from(tiltMatrix().storage);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();

    // Top-left of the artwork: a real tilt, not the neutral centre.
    final corner =
        tester.getTopLeft(find.byKey(const Key("art"))) + const Offset(8, 8);
    await gesture.moveTo(corner);
    await tester.pumpAndSettle();
    expect(tiltMatrix().storage, isNot(equals(neutral)));

    // Leaving the artwork returns to level.
    await gesture.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(tiltMatrix().storage, equals(neutral));
  });

  testWidgets("SlidingNavHighlight slides the shared panel to the new item",
      (tester) async {
    var current = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => SlidingNavHighlight(
            itemCount: 3,
            currentIndex: current,
            itemExtent: 40,
            highlightHeight: 36,
            itemBuilder: (context, index) => PressScale(
              onTap: () => setState(() => current = index),
              child: SizedBox(
                height: 40,
                child: Center(child: Text("item $index")),
              ),
            ),
          ),
        ),
      ),
    ));

    double panelTop() => tester
        .getTopLeft(
          find
              .descendant(
                of: find.byType(AnimatedPositioned),
                matching: find.byType(Container),
              )
              .first,
        )
        .dy;

    expect(panelTop(), 0);

    await tester.tap(find.text("item 2"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    // Mid-flight: the one shared panel is between the old and new rows.
    expect(panelTop(), greaterThan(0));
    expect(panelTop(), lessThan(80));

    await tester.pumpAndSettle();
    expect(panelTop(), 80);
  });

  testWidgets("AnimatedResults holds the old list, then cross-fades",
      (tester) async {
    late StateSetter setHost;
    AsyncValue<int> value = const AsyncValue.data(1);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) {
            setHost = setState;
            return AnimatedResults<int>(
              value: value,
              filtersKey: "all",
              firstLoad: (context) => const Text("first load"),
              builder: (context, data) => Text("data $data"),
            );
          },
        ),
      ),
    ));

    expect(find.text("data 1"), findsOneWidget);
    expect(
      tester
          .widget<AnimatedOpacity>(find.byKey(const Key("results-progress")))
          .opacity,
      0,
    );

    // Refresh with the previous data still available.
    setHost(() {
      value = const AsyncValue<int>.loading()
          .copyWithPrevious(const AsyncValue.data(1));
    });
    await tester.pump();

    // No blank moment: the old list is still there.
    expect(find.text("data 1"), findsOneWidget);
    expect(find.text("first load"), findsNothing);
    expect(
      tester
          .widget<AnimatedOpacity>(find.byKey(const Key("results-progress")))
          .opacity,
      0,
      reason: "fast responses never dim",
    );

    // Slower than 120 ms: dim + progress line.
    await tester.pump(const Duration(milliseconds: 130));
    expect(
      tester
          .widget<AnimatedOpacity>(find.byKey(const Key("results-progress")))
          .opacity,
      1,
    );
    expect(
      tester
          .widget<AnimatedOpacity>(find.byKey(const Key("results-dim")))
          .opacity,
      Motion.resultsDimOpacity,
    );
    expect(find.text("data 1"), findsOneWidget);

    // New data arrives: cross-fade, then settle on the new list.
    setHost(() => value = const AsyncValue.data(2));
    await tester.pump();
    expect(
      tester
          .widget<AnimatedOpacity>(find.byKey(const Key("results-progress")))
          .opacity,
      0,
    );
    await tester.pumpAndSettle();
    expect(find.text("data 2"), findsOneWidget);
    expect(find.text("data 1"), findsNothing);
  });
}
