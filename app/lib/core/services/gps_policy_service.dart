import 'dart:async';

import '../models/forms.dart';

class GpsPolicyOutcome {
  const GpsPolicyOutcome({
    required this.nextDelay,
  });

  final Duration nextDelay;
}

class GpsPolicyService {
  Timer? _timer;
  bool _running = false;
  bool _tickInFlight = false;

  void start({
    required AppSettings settings,
    required Future<GpsPolicyOutcome> Function() onTick,
  }) {
    _running = true;
    _schedule(Duration.zero, settings: settings, onTick: onTick);
  }

  void restart({
    required AppSettings settings,
    required Future<GpsPolicyOutcome> Function() onTick,
  }) {
    stop();
    start(settings: settings, onTick: onTick);
  }

  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  Future<void> triggerNow({
    required AppSettings settings,
    required Future<GpsPolicyOutcome> Function() onTick,
  }) async {
    if (_tickInFlight) {
      return;
    }
    _timer?.cancel();
    await _runTick(settings: settings, onTick: onTick);
  }

  void _schedule(
    Duration delay, {
    required AppSettings settings,
    required Future<GpsPolicyOutcome> Function() onTick,
  }) {
    if (!_running) {
      return;
    }

    _timer?.cancel();
    _timer = Timer(delay, () async {
      await _runTick(settings: settings, onTick: onTick);
    });
  }

  Future<void> _runTick({
    required AppSettings settings,
    required Future<GpsPolicyOutcome> Function() onTick,
  }) async {
    if (!_running || _tickInFlight) {
      return;
    }

    _tickInFlight = true;
    try {
      final outcome = await onTick();
      if (_running) {
        _schedule(outcome.nextDelay, settings: settings, onTick: onTick);
      }
    } finally {
      _tickInFlight = false;
    }
  }
}
