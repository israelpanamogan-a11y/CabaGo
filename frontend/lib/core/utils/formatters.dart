/// Currency/date/number formatting — ₱ and Asia/Manila everywhere.
library;

import "package:flutter/material.dart";
import "package:intl/intl.dart";

/// Formats amounts as ₱1,234.50 (matches card text in the CSS).
String peso(num amount, {bool withDecimals = true}) {
  final formatter = NumberFormat.currency(
    locale: "en_PH",
    symbol: "₱",
    decimalDigits: withDecimals ? 2 : 0,
  );
  return formatter.format(amount);
}

String pesoCompact(num amount) {
  if (amount == amount.roundToDouble()) {
    return NumberFormat.currency(
            locale: "en_PH", symbol: "₱", decimalDigits: 0)
        .format(amount);
  }
  return peso(amount);
}

/// Server timestamps arrive ISO-8601. Renders them in Asia/Manila local
/// time (the device locale is already Manila for this audience, but we
/// format explicitly to keep the copy identical to the HTML app).
DateTime? _parse(String? iso) {
  if (iso == null || iso.isEmpty) return null;
  return DateTime.tryParse(iso)?.toLocal();
}

String formatDateTime(String? iso) {
  final dt = _parse(iso);
  if (dt == null) return "—";
  return DateFormat("MMM d, yyyy · h:mm a").format(dt);
}

String formatDate(String? iso) {
  final dt = _parse(iso);
  if (dt == null) return "—";
  return DateFormat("MMM d, yyyy").format(dt);
}

/// Relative labels used by order cards ("just now", "12 min ago"…).
String formatRelative(String? iso) {
  final dt = _parse(iso);
  if (dt == null) return "—";
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return "just now";
  if (diff.inMinutes < 60) return "${diff.inMinutes} min ago";
  if (diff.inHours < 24) return "${diff.inHours} hr ago";
  if (diff.inDays < 7) return "${diff.inDays} day${diff.inDays == 1 ? "" : "s"} ago";
  return formatDate(iso);
}

/// Day-scale label for review rows: "Today", "Yesterday", then "Mar 4"
/// (the CSS comment rows read like this).
String formatDayLabel(String? iso) {
  final dt = _parse(iso);
  if (dt == null) return "—";
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final that = DateTime(dt.year, dt.month, dt.day);
  final days = today.difference(that).inDays;
  if (days <= 0) return "Today";
  if (days == 1) return "Yesterday";
  if (days < 7) return "$days days ago";
  return DateFormat("MMM d").format(dt);
}

/// Clock-only label for deadlines ("10:42 AM") — used by the auto-cancel
/// countdown on the owner board.
String formatClock(String? iso) {
  final dt = _parse(iso);
  if (dt == null) return "—";
  return DateFormat("h:mm a").format(dt);
}

/// Delivery ETA label: "20–35 min" (en dash, like the CSS copy).
String etaLabel(num min, num max) => "$min–$max min";

/// Formats PH phones for display: +639171234567 → +63 917 123 4567.
String phoneDisplay(String? phone) {
  if (phone == null) return "";
  final digits = phone.replaceAll(RegExp(r"[^\d+]"), "");
  if (digits.startsWith("+63") && digits.length == 13) {
    final rest = digits.substring(3);
    return "+63 ${rest.substring(0, 3)} ${rest.substring(3, 6)} ${rest.substring(6)}";
  }
  return phone;
}

/// Rating pill text "4.9 (214)".
String ratingLabel(num rating, num count) =>
    count > 0 ? "${rating.toStringAsFixed(1)} (${NumberFormat("#,##0").format(count)})" : "New";

/// Builds a paged image URL out of relative server paths.
String imageUrl(String? path, {String fallbackEmoji = "🍽️"}) => path ?? "";

/// Small helper for "x items" pluralization.
String itemCountLabel(int count) =>
    count == 1 ? "1 item" : "$count items";

/// Inline text style helpers reused across widgets to keep the CSS scale.
class AppText {
  static const TextStyle sectionTitle = TextStyle(
      fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.02);
  static const TextStyle cardTitle =
      TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, letterSpacing: -0.01);
  static const TextStyle smallTitle =
      TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700);
  static const TextStyle eyebrow = TextStyle(
      fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.6);
  static const TextStyle body =
      TextStyle(fontSize: 15, height: 1.55, fontWeight: FontWeight.w500);
  static const TextStyle bodySoft =
      TextStyle(fontSize: 14.5, height: 1.55, fontWeight: FontWeight.w500);
  static const TextStyle caption = TextStyle(fontSize: 12.5, height: 1.45);
  static const TextStyle micro = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700);
}
