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
    BoxShadow(
        offset: Offset(0, 10),
        blurRadius: 30,
        spreadRadius: -12,
        color: Color(0x1F26221F)),
  ];

  /// --shadow-lg: 0 2px 4px rgba(38,34,31,.05), 0 24px 60px -20px rgba(38,34,31,.25)
  static const List<BoxShadow> large = [
    BoxShadow(offset: Offset(0, 2), blurRadius: 4, color: Color(0x0D26221F)),
    BoxShadow(
        offset: Offset(0, 24),
        blurRadius: 60,
        spreadRadius: -20,
        color: Color(0x4026221F)),
  ];

  /// .btn-primary glow: 0 8px 20px -8px rgba(244,96,44,.55)
  static const List<BoxShadow> primary = [
    BoxShadow(
        offset: Offset(0, 8),
        blurRadius: 20,
        spreadRadius: -8,
        color: Color(0x8CF4602C)),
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

  /// Reference-site entrance: content rises for half a second.
  static const Duration reveal = Duration(milliseconds: 500);

  static const Curve fastCurve = Curves.easeOut;
  static const Curve baseCurve = Curves.easeInOutCubic;
  static const Curve slowCurve = Curves.easeOutCubic;

  /// `--ease: cubic-bezier(0.44, 0, 0.56, 1)` from the reference.
  static const Curve smooth = Cubic(0.44, 0, 0.56, 1);

  /// `--ease-out: cubic-bezier(0.22, 1, 0.36, 1)` from the reference —
  /// the fast-out, long-settle curve used by every reveal.
  static const Curve outExpo = Cubic(0.22, 1, 0.36, 1);

  // ---------------------------------------------------------------------
  // Premium results / press motion (PLAN §3b)
  // ---------------------------------------------------------------------

  /// Route body settle (kept alongside the zoom page transition).
  static const Duration pageIn = Duration(milliseconds: 350);
  static const Duration pageOut = Duration(milliseconds: 200);
  static const Duration navSlide = Duration(milliseconds: 300);

  /// Filtered/sorted results: hold the old list, dim slowly, then cross-fade.
  static const Duration resultsFade = Duration(milliseconds: 320);
  static const Duration resultsSize = Duration(milliseconds: 300);
  static const Duration resultsDim = Duration(milliseconds: 180);
  static const Duration slowLoadDelay = Duration(milliseconds: 120);
  static const double resultsDimOpacity = 0.55;
  static const double resultsSlidePx = 10;

  /// Heading reveal: 520 ms, 18 px rise, a whisper of blur.
  static const Duration revealFade = Duration(milliseconds: 520);
  static const double revealOffset = 18;
  static const double revealBlur = 8;

  /// First six cards enter in a quiet cascade.
  static const Duration staggerDelay = Duration(milliseconds: 45);
  static const int maxStaggered = 6;
  static const Duration staggerItem = Duration(milliseconds: 300);
  static const double staggerSlidePx = 12;

  /// Press: shrink fast, release on a spring that overshoots gently.
  static const double pressScale = 0.94;
  static const double hoverScale = 1.03;
  static const Duration pressDuration = Duration(milliseconds: 90);
  static const Duration releaseDuration = Duration(milliseconds: 180);
  static const Duration springSettle = Duration(milliseconds: 130);

  /// Artwork hover tilt.
  static const Duration tiltDuration = Duration(milliseconds: 180);
  static const double tiltMax = 5; // degrees
  static const double tiltScale = 1.01;
}

// ignore_for_file: constant_identifier_names
