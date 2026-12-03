/// Root widget — MaterialApp with the CSS-derived theme + go_router.
library;

import "package:flutter/material.dart";
import "package:flutter_localizations/flutter_localizations.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "core/router/app_router.dart";
import "core/session/session_guard.dart";
import "core/theme/app_theme.dart";
import "core/theme/motion_prefs.dart";

class CabagoApp extends ConsumerStatefulWidget {
  const CabagoApp({super.key});

  @override
  ConsumerState<CabagoApp> createState() => _CabagoAppState();
}

class _CabagoAppState extends ConsumerState<CabagoApp> {
  late final GoRouter _router;

  /// Lets the idle watchdog show its warning above whatever page is open.
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    // P4: restore the saved Reduce motion switch before the first frame.
    MotionPrefs.load();
    _router = ref.read(routerProvider);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: "CabaGo",
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      scaffoldMessengerKey: _messengerKey,
      // Idle session timeout (§8.4): warn one minute before the seeded
      // window, then sign the user out automatically.
      builder: (context, child) => SessionGuard(
        messengerKey: _messengerKey,
        child: child ?? const SizedBox.shrink(),
      ),
      // en_PH isn't in Flutter's defaults — US English + PH-appropriate
      // currency symbol handled by our formatters, so en_US material
      // localizations are used for widgets.
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale("en", "US"), Locale("en", "PH")],
      routerConfig: _router,
    );
  }
}
