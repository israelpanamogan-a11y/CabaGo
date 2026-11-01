/// Reduced-motion switch (P4 accessibility — PLAN §3b).
///
/// One global listenable consulted by every motion that matters: page
/// transitions in `app_router.dart`, the shimmer skeletons, and the
/// press/hover lifts. Motion is collapsed when EITHER
///   • the user flips "Reduce motion" on the profile screen, or
///   • the OS asks for reduced animation (`MediaQuery.disableAnimations`).
///
/// The preference persists with `shared_preferences` (plain UI setting —
/// not a credential, so the secure storage would be overkill).
library;

import "package:flutter/material.dart";
import "package:shared_preferences/shared_preferences.dart";

class MotionPrefs {
  MotionPrefs._();

  /// True = minimize/collapse animations app-wide.
  static final ValueNotifier<bool> reduced = ValueNotifier<bool>(false);

  static const String _key = "cabago.reduced_motion";
  static SharedPreferences? _prefs;

  /// Call once during app boot (before the first frame ideally);
  /// safe to await — it only reads a tiny bool from local storage.
  static Future<void> load() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      reduced.value = _prefs?.getBool(_key) ?? false;
    } catch (_) {
      // Storage unavailable: run in-memory (default = full motion).
      reduced.value = false;
    }
  }

  /// Toggles the switch: updates the notifier immediately (UI responds
  /// without waiting) and persists best-effort.
  static Future<void> setReduced(bool value) async {
    reduced.value = value;
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs?.setBool(_key, value);
    } catch (_) {
      // Non-fatal: the toggle still works for this session.
    }
  }

  /// Gate any motion: true → skip/collapse the animation.
  ///
  /// Combine at the use site:
  /// ```dart
  /// if (MotionPrefs.gate(context)) return Motion.fast; // or no animation
  /// ```
  static bool gate(BuildContext context) =>
      reduced.value ||
      MediaQuery.maybeDisableAnimationsOf(context) == true;
}
