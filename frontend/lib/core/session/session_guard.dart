/// Idle session watchdog (handout §8.4, protection 6).
///
/// The server owns the idle timeout. The seeded value is 6 minutes, but
/// the live demo shortens it to **10 seconds** (warning at 5) so "signed
/// out because you were idle" can be shown instantly. It applies to every
/// signed-in account - customer, restaurant, rider and admin - because it
/// wraps the whole app.
///
/// This widget watches pointer/keyboard activity across the whole app and:
///
///   * shows a warning a few seconds before the deadline, and
///   * signs the user out automatically when the window elapses.
///
/// The window is read from `/auth/session-policy`, whose numbers come from
/// `backend/api/core/seed_values.py`, so the client can never drift from
/// the configured value. If the policy cannot be fetched the compiled-in
/// defaults (10s / 5s) are used.
library;

import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../features/auth/auth_controller.dart";
import "../network/api_client.dart";
import "../network/api_endpoints.dart";
import "../theme/app_colors.dart";

class SessionGuard extends ConsumerStatefulWidget {
  const SessionGuard({
    super.key,
    required this.child,
    this.messengerKey,
    this.idleTimeout = const Duration(seconds: 10),
    this.warningAt = const Duration(seconds: 5),
    this.tick = const Duration(seconds: 1),
  });

  /// The app subtree (normally the router's Navigator).
  final Widget child;

  /// Used to show/clear the inactivity warning.
  final GlobalKey<ScaffoldMessengerState>? messengerKey;

  /// Overridable for tests; refreshed from the server on first build.
  final Duration idleTimeout;
  final Duration warningAt;

  /// How often activity is checked. Tests drive this much faster.
  final Duration tick;

  @override
  ConsumerState<SessionGuard> createState() => _SessionGuardState();
}

class _SessionGuardState extends ConsumerState<SessionGuard> {
  late Duration _idleTimeout = widget.idleTimeout;
  late Duration _warningAt = widget.warningAt;

  Timer? _ticker;
  DateTime _lastActivity = DateTime.now();
  bool _warned = false;
  bool _policyRequested = false;

  @override
  void initState() {
    super.initState();
    _loadPolicy();
    _ticker = Timer.periodic(widget.tick, (_) => _check());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _loadPolicy() async {
    if (_policyRequested) return;
    _policyRequested = true;
    try {
      final data = await ApiClient.instance.get(ApiEndpoints.sessionPolicy);
      if (!mounted || data is! Map) return;
      // The demo policy is expressed in seconds; fall back to the seeded
      // minutes if only those are present.
      final idleSec = (data["idle_timeout_seconds"] as num?)?.toInt();
      final warnSec = (data["idle_warning_seconds"] as num?)?.toInt();
      final idleMin = (data["idle_timeout_minutes"] as num?)?.toInt();
      final warnMin = (data["idle_warning_minutes"] as num?)?.toInt();
      setState(() {
        // A value of 0 means "disabled" (seed has IDLE_LOGOUT_ENABLED =
        // False); seconds win over minutes when both are present.
        if (idleSec != null) {
          _idleTimeout = Duration(seconds: idleSec);
        } else if (idleMin != null) {
          _idleTimeout = Duration(minutes: idleMin);
        }
        if (warnSec != null) {
          _warningAt = Duration(seconds: warnSec);
        } else if (warnMin != null) {
          _warningAt = Duration(minutes: warnMin);
        }
      });
    } catch (_) {
      // Keep the compiled-in defaults if the policy cannot be read.
    }
  }

  void _markActive() {
    _lastActivity = DateTime.now();
    if (_warned) {
      _warned = false;
      widget.messengerKey?.currentState?.hideCurrentSnackBar();
    }
  }

  void _check() {
    if (!mounted) return;
    // Disabled (IDLE_LOGOUT_ENABLED = False -> policy reports 0): never
    // warn, never sign anyone out.
    if (_idleTimeout <= Duration.zero) return;
    final auth = ref.read(authControllerProvider).valueOrNull;
    if (auth == null || auth.phase != AuthPhase.signedIn) {
      _warned = false;
      return;
    }
    final idle = DateTime.now().difference(_lastActivity);
    if (idle >= _idleTimeout) {
      _signOut();
    } else if (idle >= _warningAt) {
      _warn();
    }
  }

  void _warn() {
    if (_warned) return;
    _warned = true;
    final total = _idleTimeout.inSeconds;
    final left = (_idleTimeout - _warningAt).inSeconds;
    widget.messengerKey?.currentState?.showSnackBar(
      SnackBar(
        duration: const Duration(minutes: 5),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        content: Text(
          "👋 Still there, kababayan? For your security this session ends "
          "after $total seconds of inactivity — you have $left second"
          "${left == 1 ? "" : "s"} left.",
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        action: SnackBarAction(
          label: "STAY SIGNED IN",
          textColor: AppColors.brand,
          onPressed: () => _markActive(),
        ),
      ),
    );
  }

  Future<void> _signOut() async {
    if (!mounted) return;
    final messenger = widget.messengerKey?.currentState;
    final seconds = _idleTimeout.inSeconds;
    messenger?.hideCurrentSnackBar();
    _warned = false;
    await ref.read(authControllerProvider.notifier).logout();
    if (!mounted) return;
    // Notify after the redirect so the message shows on the log-in screen.
    messenger?.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        content: Text(
          "🔒 You were signed out after $seconds seconds of inactivity. "
          "Log in again to pick up where you left off.",
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _markActive(),
      onPointerMove: (_) => _markActive(),
      onPointerSignal: (_) => _markActive(),
      child: Focus(
        onKeyEvent: (_, __) {
          _markActive();
          return KeyEventResult.ignored;
        },
        child: widget.child,
      ),
    );
  }
}
