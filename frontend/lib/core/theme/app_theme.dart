/// Central ThemeData — mirrors style.css (Plus Jakarta Sans + cream/orange).
library;

import "package:flutter/material.dart";
import "package:google_fonts/google_fonts.dart";

import "../router/page_transitions.dart";
import "app_colors.dart";
import "app_tokens.dart";

class AppTheme {
  /// One page transition everywhere: a quiet slide + fade rather than a zoom.
  /// Pinned to the same builder on every platform so web, desktop, Android
  /// and iOS all animate identically instead of following the platform.
  ///
  /// Exposed on its own so tests can check it without building the whole
  /// theme (which loads Google Fonts over the network).
  static const PageTransitionsTheme pageTransitions = PageTransitionsTheme(
    builders: <TargetPlatform, PageTransitionsBuilder>{
      TargetPlatform.android: SlideFadePageTransitionsBuilder(),
      TargetPlatform.iOS: SlideFadePageTransitionsBuilder(),
      TargetPlatform.macOS: SlideFadePageTransitionsBuilder(),
      TargetPlatform.fuchsia: SlideFadePageTransitionsBuilder(),
      TargetPlatform.linux: SlideFadePageTransitionsBuilder(),
      TargetPlatform.windows: SlideFadePageTransitionsBuilder(),
    },
  );

  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);

    final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme)
        .apply(bodyColor: AppColors.ink, displayColor: AppColors.ink);

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.cream,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.brand,
        onPrimary: Colors.white,
        primaryContainer: AppColors.brandSoft,
        onPrimaryContainer: AppColors.brandDark,
        secondary: AppColors.brandDark,
        surface: AppColors.card,
        onSurface: AppColors.ink,
        error: AppColors.errorInk,
        outline: AppColors.line,
        surfaceContainerHighest: AppColors.creamDeep,
      ),
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: pageTransitions,
      // .btn: pill radius, 13px 26px padding, 14.5px/700
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.brand,
          foregroundColor: Colors.white,
          // padding: 13px 26px; radius 999px; weight 700
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
          shape: const StadiumBorder(),
          elevation: 0,
          shadowColor: Colors.transparent,
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
      // .btn-ghost: transparent with 1.5px line border
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          side: const BorderSide(color: AppColors.line, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          shape: const StadiumBorder(),
          textStyle:
              const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.brand,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 4),
        ),
      ),
      // .field input: 1.5px border, radius 10, focus ring rgba(244,96,44,.12)
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: _fieldBorder(AppColors.line),
        enabledBorder: _fieldBorder(AppColors.line),
        focusedBorder: _fieldBorder(AppColors.brand),
        hintStyle:
            const TextStyle(color: AppColors.placeholder, fontSize: 14.5),
        labelStyle: const TextStyle(
            color: AppColors.inkSoft,
            fontSize: 13.5,
            fontWeight: FontWeight.w600),
        isDense: false,
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: Colors.white,
        side: const BorderSide(color: AppColors.line, width: 1.5),
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.inkSoft),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.card)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: TextStyle(color: Colors.white, fontSize: 14),
        behavior: SnackBarBehavior.floating,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1),
    );
  }

  static OutlineInputBorder _fieldBorder(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
        borderSide: BorderSide(color: color, width: 1.5),
      );
}
