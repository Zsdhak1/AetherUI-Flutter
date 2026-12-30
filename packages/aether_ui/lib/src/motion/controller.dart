import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';

import 'simulation.dart';
import 'spring_spec.dart';

/// Package-internal channel registration for [AetherMotionScheduler].
@internal
final class AetherMotionChannel {
  AetherMotionChannel({required this.onTick, required this.onReduceMotion});

  final void Function(int nowUs) onTick;
  final VoidCallback onReduceMotion;
  bool isActive = false;
  bool isPaused = false;
}

/// One frame callback per active set. Paused segments use no frame callbacks.
final class AetherMotionScheduler {
  AetherMotionScheduler({TickerProvider? vsync}) {
    _ticker =
        vsync?.createTicker(_tick) ?? Ticker(_tick, debugLabel: 'AetherMotion');
  }
  static final shared = AetherMotionScheduler();
  late final Ticker _ticker;
  final _active = <AetherMotionChannel>{};
  final _paused = <AetherMotionChannel>{};
  final _batch = <AetherMotionChannel>[];
  // An idle scheduler may outlive its sampling clock (e.g. a test binding
  // replacing fake time). Paused segments resume from sampled position/velocity.
  Stopwatch? _clock;
  int get _now =>
      _frameTime ??
      (_clock ??= GestureBinding.instance.samplingClock.stopwatch()..start())
          .elapsedMicroseconds;

  @internal
  int get nowUs => _now;

  void _releaseIdleClock() {
    if (_active.isEmpty && _frameTime == null) {
      _clock?.stop();
      _clock = null;
    }
  }

  int? _frameTime;
  bool _disposed = false;
  bool _reduceMotion = false;
  bool get reduceMotion => _reduceMotion;
  set reduceMotion(bool value) {
    _reduceMotion = value;
    if (value) {
      for (final c in [..._active, ..._paused]) {
        c.onReduceMotion();
      }
    }
  }

  int get activeCount => _active.length;
  int get pausedCount => _paused.length;
  bool get isTicking => _ticker.isActive;

  @internal
  void syncChannel(AetherMotionChannel channel) {
    if (_disposed) throw StateError('Scheduler disposed');
    if (channel.isActive) {
      _active.add(channel);
      _paused.remove(channel);
    } else {
      _active.remove(channel);
      if (channel.isPaused) {
        _paused.add(channel);
      } else {
        _paused.remove(channel);
      }
    }
    if (_active.isEmpty && _ticker.isActive) _ticker.stop();
    _releaseIdleClock();
    if (_active.isNotEmpty && !_ticker.isActive) _ticker.start();
  }

  void _tick(Duration elapsed) {
    _frameTime = _now;
    try {
      // Listeners may retarget, stop or dispose any controller during this pass.
      _batch.addAll(_active);
      for (final c in _batch) {
        if (_active.contains(c)) c.onTick(_now);
      }
    } finally {
      _batch.clear();
      _frameTime = null;
      _releaseIdleClock();
    }
  }

  void dispose() {
    if (_active.isNotEmpty || _paused.isNotEmpty) {
      throw StateError('Dispose controllers before their scheduler');
    }
    _disposed = true;
    _clock?.stop();
    _ticker.dispose();
  }
}

final class AetherSpringController extends ChangeNotifier {
  AetherSpringController({
    AetherMotionScheduler? scheduler,
    AetherSpringSpec? spec,
    double value = 0,
    this._reduceMotion = false,
  }) : scheduler = scheduler ?? AetherMotionScheduler.shared,
       _spec = spec ?? AetherSpringSpec.microSnappy,
       _value = value,
       _target = value {
    if (!value.isFinite) throw ArgumentError.value(value);
    _channel = AetherMotionChannel(
      onTick: _tick,
      onReduceMotion: () {
        if (_segment != null) snapTo(_target);
      },
    );
  }
  final AetherMotionScheduler scheduler;
  late final AetherMotionChannel _channel;
  AetherSpringSpec _spec;
  AetherSpringSpec get spec => _spec;
  AetherSpringSimulation? _segment;
  int _origin = 0;
  double _value, _target, _velocity = 0;
  bool _paused = false, _reduceMotion, _tickerEnabled = true;
  double get value => _value;
  double get target => _target;
  double get velocity => _velocity;
  bool get isAnimating => _segment != null && !_paused && _tickerEnabled;
  bool get isPaused => _paused;
  bool get tickerEnabled => _tickerEnabled;
  set tickerEnabled(bool value) {
    if (_tickerEnabled == value) return;
    if (!value) {
      if (isAnimating) _sample(scheduler._now);
      _tickerEnabled = false;
      _sync();
      return;
    }
    _tickerEnabled = true;
    if (_segment != null && !_paused) {
      if (reduceMotion) {
        snapTo(_target);
      } else {
        _origin = scheduler._now;
        _segment = AetherSpringSimulation(_spec, _value, _target, _velocity);
        _sync();
      }
    }
  }

  bool get reduceMotion => _reduceMotion || scheduler.reduceMotion;
  set reduceMotion(bool value) {
    _reduceMotion = value;
    if (reduceMotion && _segment != null) snapTo(_target);
  }

  void _sync() {
    _channel.isActive = isAnimating;
    _channel.isPaused = _segment != null && !isAnimating;
    scheduler.syncChannel(_channel);
  }

  void _sample(int now) {
    if (!isAnimating) return;
    final state = _segment!.sample(
      (now - _origin) / Duration.microsecondsPerSecond,
    );
    _value = state.position;
    _velocity = state.velocity;
  }

  void _tick(int now) {
    _sample(now);
    if (_segment!.settled((position: _value, velocity: _velocity))) {
      snapTo(_target);
    } else {
      notifyListeners();
    }
  }

  void _restart(int now) {
    if (reduceMotion || (_value == _target && _velocity == 0)) {
      snapTo(_target);
      return;
    }
    _origin = now;
    _segment = AetherSpringSimulation(_spec, _value, _target, _velocity);
    _sync();
    notifyListeners();
  }

  void animateTo(double target) {
    if (!target.isFinite) throw ArgumentError.value(target);
    if (_target == target) return;
    final now = scheduler._now;
    _sample(now);
    _target = target;
    _restart(now);
  }

  void snapTo(double value) {
    if (!value.isFinite) throw ArgumentError.value(value);
    _target = _value = value;
    _velocity = 0;
    _paused = false;
    _segment = null;
    _sync();
    notifyListeners();
  }

  /// Add an instantaneous velocity impulse without changing the rest target.
  void kick(double velocity) {
    if (!velocity.isFinite) throw ArgumentError.value(velocity);
    final now = scheduler._now;
    _sample(now);
    _velocity += velocity;
    _restart(now);
  }

  void updateSpec(AetherSpringSpec spec) {
    if (identical(spec, _spec)) return;
    final now = scheduler._now;
    _sample(now);
    _spec = spec;
    if (_segment != null) _restart(now);
  }

  void pause() {
    if (_segment == null || _paused) return;
    if (isAnimating) _sample(scheduler._now);
    _paused = true;
    _sync();
    notifyListeners();
  }

  void resume() {
    if (!_paused) return;
    _paused = false;
    _restart(scheduler._now);
  }

  @override
  void dispose() {
    _segment = null;
    _paused = false;
    _sync();
    super.dispose();
  }
}
