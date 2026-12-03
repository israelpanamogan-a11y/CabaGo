/// Locks in the single page transition: the Material one, on every route
/// and every platform.
library;

import "package:cabago_app/core/router/page_transitions.dart";
import "package:cabago_app/core/theme/app_theme.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:go_router/go_router.dart";

void main() {
  // Assert on the theme's transition map directly: AppTheme.light() also
  // loads Google Fonts, which hits the network and fails in a plain test.
  test("the theme pins the slide + fade transition on every platform", () {
    for (final platform in TargetPlatform.values) {
      expect(
        AppTheme.pageTransitions.builders[platform],
        isA<SlideFadePageTransitionsBuilder>(),
        reason: "no slide transition builder for $platform",
      );
    }
  });

  test("the slide transition runs for 300 ms", () {
    const builder = SlideFadePageTransitionsBuilder();
    expect(builder.transitionDuration, const Duration(milliseconds: 300));
  });

  test("routes are MaterialPages so MaterialPageRoute drives the motion", () {
    final page = materialPageFor(
      const SizedBox.shrink(),
      key: const ValueKey("/"),
      reduced: false,
    );
    expect(page, isA<MaterialPage<dynamic>>());
  });

  test("the in-app reduce-motion switch turns pages into instant cuts", () {
    final page = materialPageFor(
      const SizedBox.shrink(),
      key: const ValueKey("/"),
      reduced: true,
    );
    expect(page, isA<NoTransitionPage<dynamic>>());
  });
}
