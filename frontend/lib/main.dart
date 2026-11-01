/// App entry: bootstrap Riverpod, apply the CabaGo theme, mount the router.
library;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:google_fonts/google_fonts.dart";

import "app.dart";

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Match the HTML app: Plus Jakarta Sans is bundled once, not per-style.
  GoogleFonts.config.allowRuntimeFetching = true;
  runApp(const ProviderScope(child: CabagoApp()));
}
