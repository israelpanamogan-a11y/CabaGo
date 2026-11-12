/// CabaGo color tokens — 1:1 with `static/style.css` `:root` variables.
///
/// Every value is copied verbatim from the original CSS design so the
/// Flutter UI renders identically.
library;

import "package:flutter/material.dart";

abstract class AppColors {
  // --brand #f4602c — primary orange
  static const Color brand = Color(0xFFF4602C);
  // --brand-dark #d94e1d — hover / pressed
  static const Color brandDark = Color(0xFFD94E1D);
  // --brand-soft #fdeee6 — tinted surfaces (hero card, welcome note)
  static const Color brandSoft = Color(0xFFFDEEE6);
  // --brand-line #f8d5c4 — orange-tinted borders
  static const Color brandLine = Color(0xFFF8D5C4);

  // --cream #faf6f2 — app background
  static const Color cream = Color(0xFFFAF6F2);
  // --cream-deep #f3ece4 — sidebar, basket column, category tiles
  static const Color creamDeep = Color(0xFFF3ECE4);

  // Text hierarchy
  // --ink #26221f
  static const Color ink = Color(0xFF26221F);
  // --ink-soft #4b453f (body text, secondary)
  static const Color inkSoft = Color(0xFF4B453F);
  // --muted #8d857c (captions, labels)
  static const Color muted = Color(0xFF8D857C);
  // input placeholder #b3aca3
  static const Color placeholder = Color(0xFFB3ACA3);

  // --line #ece5de — borders, dashed dividers
  static const Color line = Color(0xFFECE5DE);

  // --card #ffffff
  static const Color card = Colors.white;

  // --sage #edf3ea / --sage-line #dce8da — the "need a hand" band.
  // A soft, low-saturation green so the closing row reads as calm help,
  // not another orange call-to-action.
  static const Color sage = Color(0xFFEDF3EA);
  static const Color sageLine = Color(0xFFDCE8DA);

  // Errors (--error-bg / --error-ink / input border #f6c9c9)
  static const Color errorBg = Color(0xFFFDECEC);
  static const Color errorInk = Color(0xFFC0392B);
  static const Color errorLine = Color(0xFFF6C9C9);

  // Success (--success-bg / --success-ink / --success-line)
  static const Color successBg = Color(0xFFE8F8EF);
  static const Color successInk = Color(0xFF1E874B);
  static const Color successLine = Color(0xFFBFE6CF);

  // Dark surfaces (footer, admin topbar): #2d2723, footer text #cfc7bf
  static const Color dark = Color(0xFF2D2723);
  static const Color darkText = Color(0xFFCFC7BF);

  // Status colors (CSS .status-* on order selects)
  static const Color statusPending = Color(0xFFF0C36C);
  static const Color statusPreparing = Color(0xFFE8A04C);
  static const Color statusOnTheWay = brand;
  static const Color statusReady = Color(0xFFE8A04C);
  static const Color statusAccepted = Color(0xFFF0C36C);
  static const Color statusDelivered = Color(0xFF1E874B);
  static const Color statusCancelled = Color(0xFFB3423E); // text + border on #fdf1f1

  // Danger hover from .btn-mini.danger (#d64541 / bg #fdf1f1)
  static const Color danger = Color(0xFFD64541);
  static const Color dangerBg = Color(0xFFFDF1F1);

  // Gradient fallback used visually when an image can't load
  // (CSS: linear-gradient(140deg, #f8d9c7, #fdeee6 55%, #f3ece4))
  static const List<Color> photoFallback = [
    Color(0xFFF8D9C7),
    Color(0xFFFDEEE6),
    Color(0xFFF3ECE4),
  ];

  // Scrim behind auth page imagery
  // (linear-gradient rgba(20,14,10,.15) -> rgba(20,14,10,.72))
  static const Color authVeilTop = Color(0x2614_0E0A);
  static const Color authVeilBottom = Color(0xB814_0E0A);

  // ---- Role accent chips (PLAN §4: same brand family, different header
  // accent per portal so a person with two accounts never confuses them) ----
  // customer = orange (brand itself), restaurant = deep green,
  // rider = blue, admin = charcoal (matches the admin topbar).
  static const Color accentRestaurant = Color(0xFF1E874B);
  static const Color accentRider = Color(0xFF2C6FA6);
  static const Color accentAdmin = Color(0xFF2D2723);

  /// Header accent for the portal the given role lands in
  /// (null role → customer orange).
  static Color roleAccent(String? role) {
    switch (role) {
      case "restaurant":
        return accentRestaurant;
      case "rider":
        return accentRider;
      case "admin":
        return accentAdmin;
      default:
        return brand;
    }
  }
}
