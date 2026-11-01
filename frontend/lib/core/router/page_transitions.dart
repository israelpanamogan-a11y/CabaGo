/// CustomTransitionPage helpers implementing the PLAN §3b motion table.
///
/// Every navigation class gets exactly one transition:
///   • auth pages (landing ↔ login ↔ register): fade + 12 px upward slide
///   • discover → restaurant: shared-element Hero photo + slide from right
///   • restaurant → checkout (and other forward pushes): slide from right
///   • checkout → tracking (order placed): fade-through, slow
///   • everything else (shells, orders, profile, portals): fade-through
///
/// Motion is gated: with the user's Reduce motion switch on (persisted in
/// `motion_prefs.dart`) the transition duration collapses to zero; with
/// the OS reduced-motion setting on (`MediaQuery.disableAnimations`) the
/// builder short-circuits to an instant cut. Both paths keep navigation
/// working — they just don't animate.
library;

import "package:flutter/material.dart";
import "package:go_router/go_router.dart";

import "../theme/app_tokens.dart";
import "../theme/motion_prefs.dart";

/// User-switched reduced motion zeroes the duration; the OS-level gate is
/// checked again inside each builder (it needs a build context).
Duration _dur(Duration token) =>
    MotionPrefs.reduced.value ? Duration.zero : token;

/// Fade + 12 px upward slide — landing / login / register.
CustomTransitionPage<T> fadeUpPage<T>(Widget child, GoRouterState state) =>
    CustomTransitionPage<T>(
      key: state.pageKey,
      child: child,
      transitionDuration: _dur(Motion.base),
      transitionsBuilder: (context, animation, secondaryAnimation, node) {
        if (MotionPrefs.gate(context)) {
          return FadeTransition(opacity: animation, child: node);
        }
        final curved = CurvedAnimation(parent: animation, curve: Motion.baseCurve);
        return FadeTransition(
          opacity: curved,
          child: AnimatedBuilder(
            animation: curved,
            builder: (context, _) => Transform.translate(
              offset: Offset(0, 12 * (1 - curved.value)),
              child: node,
            ),
          ),
        );
      },
    );

/// Slide in from the right — restaurant/checkout style forward pushes.
CustomTransitionPage<T> slideRightPage<T>(Widget child, GoRouterState state) =>
    CustomTransitionPage<T>(
      key: state.pageKey,
      child: child,
      transitionDuration: _dur(Motion.base),
      transitionsBuilder: (context, animation, secondaryAnimation, node) {
        if (MotionPrefs.gate(context)) {
          return FadeTransition(opacity: animation, child: node);
        }
        final curved = CurvedAnimation(parent: animation, curve: Motion.baseCurve);
        return SlideTransition(
          position: curved.drive(
              Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)),
          child: node,
        );
      },
    );

/// Fade-through (fade + gentle scale-up) — shells, dashboards, portals.
/// Pass [token] = `Motion.slow` for the checkout → tracking jump so the
/// tracker has a beat to settle after an order is placed.
CustomTransitionPage<T> fadeThroughPage<T>(
  Widget child,
  GoRouterState state, {
  Duration token = Motion.base,
}) =>
    CustomTransitionPage<T>(
      key: state.pageKey,
      child: child,
      transitionDuration: _dur(token),
      transitionsBuilder: (context, animation, secondaryAnimation, node) {
        if (MotionPrefs.gate(context)) {
          return FadeTransition(opacity: animation, child: node);
        }
        final curved = CurvedAnimation(parent: animation, curve: Motion.slowCurve);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: curved.drive(Tween<double>(begin: 0.94, end: 1)),
            child: node,
          ),
        );
      },
    );
