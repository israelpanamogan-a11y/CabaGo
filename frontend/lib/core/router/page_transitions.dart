/// One page transition for the whole app: the Material page transition.
///
/// Every route is built with [MaterialPage], so go_router hands Flutter a
/// page whose route mixes in `MaterialRouteTransitionMixin` - exactly the
/// machinery `Navigator.push(MaterialPageRoute(...))` uses. The transition
/// itself comes from `Theme.pageTransitionsTheme`, and `AppTheme.light()`
/// pins that to `ZoomPageTransitionsBuilder` on every platform, so web,
/// desktop, Android and iOS all animate the same way instead of changing
/// with the target platform.
///
/// Reduced motion still wins, two ways:
///   * the OS setting (`AccessibilityFeatures.disableAnimations`) is honoured
///     by Flutter's own animation controllers, and
///   * the in-app "Reduce motion" switch ([MotionPrefs]) turns the page into
///     a [NoTransitionPage] - an instant cut.
///
/// Sidebar tabs inside a persistent shell are not route pushes; `TabZoomFade`
/// (in `features/shared/widgets/layout.dart`) reproduces this same zoom +
/// fade for them so every navigation in the app looks the same.
library;

import "package:flutter/material.dart";
import "package:go_router/go_router.dart";

import "../theme/motion_prefs.dart";

/// The page builder every `GoRoute` uses.
Page<T> materialPage<T>(Widget child, GoRouterState state) => materialPageFor<T>(
      child,
      key: state.pageKey,
      reduced: MotionPrefs.reduced.value,
    );

/// Pure page builder: [MaterialPage] normally, [NoTransitionPage] when the
/// user asked for reduced motion. Split out so it can be tested without
/// constructing a [GoRouterState].
Page<T> materialPageFor<T>(
  Widget child, {
  required LocalKey key,
  required bool reduced,
}) {
  if (reduced) {
    return NoTransitionPage<T>(key: key, child: child);
  }
  return MaterialPage<T>(key: key, child: child);
}