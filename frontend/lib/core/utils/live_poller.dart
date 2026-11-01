/// Shared live-refresh core for the three portals (P1 "make them live").
///
/// `LivePoller` runs a periodic background tick that keeps a board in sync
/// (owner incoming orders, rider pickup pool, admin orders/dashboard) and
/// **pauses automatically while the Flutter web tab / app window is not
/// visible** — hidden tabs must not hammer the API. When visibility comes
/// back it fires one immediate catch-up tick.
///
/// Usage inside a State:
///
/// ```dart
/// late final _poller = LivePoller(_silentReload, interval: 6InSeconds);
/// initState  -> _poller.start();
/// dispose    -> _poller.stop();
/// ```
///
/// The callback must be cheap, idempotent and swallow its own errors —
/// LivePoller simply retries on the next tick.
library;

import "dart:async";

import "package:flutter/widgets.dart";

class LivePoller with WidgetsBindingObserver {
  LivePoller(this.onTick, {required this.interval});

  final Future<void> Function() onTick;
  final Duration interval;

  Timer? _timer;
  bool _hidden = false;
  bool _busy = false;

  void start() {
    _hidden =
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _timer ??= Timer.periodic(interval, (_) => _run());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  /// Run one tick right now (manual refresh, or after a local action).
  void fireNow() => _run();

  Future<void> _run() async {
    if (_hidden || _busy) return;
    _busy = true;
    try {
      await onTick();
    } catch (_) {
      // Offline or a transient hiccup — the next tick retries.
    } finally {
      _busy = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasHidden = _hidden;
    _hidden = state != AppLifecycleState.resumed;
    if (wasHidden && !_hidden && _timer != null) _run();
  }
}
