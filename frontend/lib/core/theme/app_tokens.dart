/// Spacing, radius, and breakpint constants matching the CSS design.
library;

import "package:flutter/material.dart";

abstract class AppSpacing {
  /// Baseline rhythm used across paddings (CSS mostly 10/12/16/18).
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double section = 26;
  static const double band = 56; // .section horizontal padding at desktop

  /// Max page width (`.section, .hero … max-width: 1240px`).
  static const double pageMax = 1240;
}

abstract class AppRadius {
  /// --radius: 16px (cards, category tiles, basket rows)
  static const double card = 16;
  /// --radius-sm: 10px (inputs, flash banners, small surfaces)
  static const double field = 10;
  /// 24px rounded hero/CTA images.
  static const double hero = 24;
  /// 20px dashboard hero card.
  static const double heroCard = 20;
  /// 999px = fully rounded pill (buttons, chips, badges).
  static const double pill = 999;
  /// 9px brand badge square.
  static const double badge = 9;
}

/// Layout breakpoints copied from the CSS media queries.
abstract class AppBreakpoints {
  /// `@media (max-width: 960px)` — nav collapses, auth visual hides,
  /// basket column hides, dashboard goes 2-column.
  static const double tablet = 960;
  /// `@media (max-width: 700px)` — everything stacks single-column.
  static const double mobile = 700;
  /// Admin `@media (max-width: 900px)` — stat grid 2 columns.
  static const double adminCompact = 900;
}

abstract class AppShadows {
  /// --shadow: 0 1px 2px rgba(38,34,31,.04), 0 10px 30px -12px rgba(38,34,31,.12)
  static const List<BoxShadow> soft = [
    BoxShadow(offset: Offset(0, 1), blurRadius: 2, color: Color(0x0A26221F)),
    BoxShadow(offset: Offset(0, 10), blurRadius: 30, spreadRadius: -12, color: Color(0x1F26221F)),
  ];

  /// --shadow-lg: 0 2px 4px rgba(38,34,31,.05), 0 24px 60px -20px rgba(38,34,31,.25)
  static const List<BoxShadow> large = [
    BoxShadow(offset: Offset(0, 2), blurRadius: 4, color: Color(0x0D26221F)),
    BoxShadow(offset: Offset(0, 24), blurRadius: 60, spreadRadius: -20, color: Color(0x4026221F)),
  ];

  /// .btn-primary glow: 0 8px 20px -8px rgba(244,96,44,.55)
  static const List<BoxShadow> primary = [
    BoxShadow(offset: Offset(0, 8), blurRadius: 20, spreadRadius: -8, color: Color(0x8CF4602C)),
  ];
}

/// The app's one motion language (PLAN §3b).
///
/// | token | duration / curve        | used for                                    |
/// |-------|-------------------------|---------------------------------------------|
/// | fast  | 150 ms / easeOut        | hover/press, chip select, tab cross-fade    |
/// | base  | 250 ms / easeInOutCubic | page transitions, panel open/close          |
/// | slow  | 400 ms / easeOutCubic   | tracker progress, success checkmark         |
///
/// Any animation may be suppressed by `Motion.gate` in `motion_prefs.dart`
/// (user's Reduce motion switch) or the OS-level reduced-motion setting.
abstract class Motion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration base = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);

  static const Curve fastCurve = Curves.easeOut;
  static const Curve baseCurve = Curves.easeInOutCubic;
  static const Curve slowCurve = Curves.easeOutCubic;
}


// ignore_for_file: constant_identifier_names
