/// One page transition for the whole app: a quiet slide + fade.
///
/// Every route is built with [MaterialPage], so go_router hands Flutter a
/// page whose route mixes in `MaterialRouteTransitionMixin` - exactly the
/// machinery `Navigator.push(MaterialPageRoute(...))` uses. The transition
/// itself comes from `Theme.pageTransitionsTheme`, and `AppTheme.light()`
/// pins that to [SlideFadePageTransitionsBuilder] on every platform, so web,
/// desktop, Android and iOS all animate the same way instead of changing
/// with the target platform.
///
/// Reduced motion still wins, two ways:
///   * the OS setting (`AccessibilityFeatures.disableAnimations`) is honoured
///     by Flutter's own animation controllers, and
///   * the in-app "Reduce motion" switch ([MotionPrefs]) turns the page into
///     a [NoTransitionPage] - an instant cut.
///
/// Sidebar tabs inside a persistent shell are not route pushes; `TabSlideFade`
/// (in `features/shared/widgets/layout.dart`) reproduces the same slide +
/// fade for them so every navigation in the app looks the same.
library;

import "package:flutter/material.dart";
import "package:go_router/go_router.dart";

import "../theme/motion_prefs.dart";

/// The route transition: the incoming page fades in while sliding 1.5% of
/// its width from the right, over 300 ms with [Curves.easeInOutCubic].
///
/// There is deliberately no scale (a scale reads as a new card appearing,
/// not a page arriving), and the outgoing page stays fully opaque
/// underneath, so the canvas never flashes through.
class SlideFadePageTransitionsBuilder extends PageTransitionsBuilder {
  const SlideFadePageTransitionsBuilder();

  static const Duration _duration = Duration(milliseconds: 300);
  static const Offset _from = Offset(0.015, 0);
  static const Curve _curve = Curves.easeInOutCubic;

  @override
  Duration get transitionDuration => _duration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curve = CurveTween(curve: _curve);
    return SlideTransition(
      position: animation.drive(
        Tween<Offset>(begin: _from, end: Offset.zero).chain(curve),
      ),
      child: FadeTransition(
        opacity: animation.drive(curve),
        child: child,
      ),
    );
  }
}

/// The page builder every `GoRoute` uses.
Page<T> materialPage<T>(Widget child, GoRouterState state) =>
    materialPageFor<T>(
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
