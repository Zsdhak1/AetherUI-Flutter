import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';

import 'simulation.dart';
import 'spring_spec.dart';

/// One frame callback per active set. Paused segments use no frame callbacks.
final class AetherMotionScheduler {
  /// Creates an [AetherMotionScheduler].
  AetherMotionScheduler({TickerProvider? vsync}) {
    _ticker =
        vsync?.createTicker(_tick) ?? Ticker(_tick, debugLabel: 'AetherMotion');
  }

  /// The shared configuration.
  static final shared = AetherMotionScheduler();
  late final Ticker _ticker;
  final _active = <AetherSpringController>{};
  final _paused = <AetherSpringController>{};
  final _batch = <AetherSpringController>[];
  // An idle scheduler may outlive its sampling clock (e.g. a test binding
  // replacing fake time). Paused segments resume from sampled position/velocity.
  Stopwatch? _clock;
  int get _now =>
      _frameTime ??
      (_clock ??= GestureBinding.instance.samplingClock.stopwatch()..start())
          .elapsedMicroseconds;

  void _releaseIdleClock() {
    if (_active.isEmpty && _frameTime == null) {
      _clock?.stop();
      _clock = null;
    }
  }

  int? _frameTime;
  bool _disposed = false;
  bool _reduceMotion = false;

  /// Whether reduce motion is active.
  bool get reduceMotion => _reduceMotion;

  /// Sets the reduce motion value.
  set reduceMotion(bool value) {
    _reduceMotion = value;
    if (value) {
      for (final c in [..._active, ..._paused]) {
        if (c._segment != null) c.snapTo(c.target);
      }
    }
  }

  /// The active count value.
  int get activeCount => _active.length;

  /// The paused count value.
  int get pausedCount => _paused.length;

  /// Whether ticking is active.
  bool get isTicking => _ticker.isActive;

  void _sync(AetherSpringController c) {
    if (_disposed) throw StateError('Scheduler disposed');
    if (c.isAnimating) {
      _active.add(c);
      _paused.remove(c);
    } else {
      _active.remove(c);
      if (c._segment != null) {
        _paused.add(c);
      } else {
        _paused.remove(c);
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
        if (_active.contains(c)) c._tick(_now);
      }
    } finally {
      _batch.clear();
      _frameTime = null;
      _releaseIdleClock();
    }
  }

  /// Performs dispose.
  void dispose() {
    if (_active.isNotEmpty || _paused.isNotEmpty) {
      throw StateError('Dispose controllers before their scheduler');
    }
    _disposed = true;
    _clock?.stop();
    _ticker.dispose();
  }
}

/// Controller managing spring controller state.
final class AetherSpringController extends ChangeNotifier {
  /// Creates an [AetherSpringController].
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
  }

  /// The scheduler configuration.
  final AetherMotionScheduler scheduler;
  AetherSpringSpec _spec;

  /// The spec value.
  AetherSpringSpec get spec => _spec;
  AetherSpringSimulation? _segment;
  int _origin = 0;
  double _value, _target, _velocity = 0;
  bool _paused = false, _reduceMotion;

  /// The value value.
  double get value => _value;

  /// The target value.
  double get target => _target;

  /// The velocity value.
  double get velocity => _velocity;

  /// Whether animating is active.
  bool get isAnimating => _segment != null && !_paused;

  /// Whether paused is active.
  bool get isPaused => _paused;

  /// Whether reduce motion is active.
  bool get reduceMotion => _reduceMotion || scheduler.reduceMotion;

  /// Sets the reduce motion value.
  set reduceMotion(bool value) {
    _reduceMotion = value;
    if (reduceMotion && _segment != null) snapTo(_target);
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
    scheduler._sync(this);
    notifyListeners();
  }

  /// Performs animate to.
  void animateTo(double target) {
    if (!target.isFinite) throw ArgumentError.value(target);
    if (_target == target) return;
    final now = scheduler._now;
    _sample(now);
    _target = target;
    _restart(now);
  }

  /// Performs snap to.
  void snapTo(double value) {
    if (!value.isFinite) throw ArgumentError.value(value);
    _target = _value = value;
    _velocity = 0;
    _paused = false;
    _segment = null;
    scheduler._sync(this);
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

  /// Performs update spec.
  void updateSpec(AetherSpringSpec spec) {
    if (identical(spec, _spec)) return;
    final now = scheduler._now;
    _sample(now);
    _spec = spec;
    if (_segment != null) _restart(now);
  }

  /// Performs pause.
  void pause() {
    if (!isAnimating) return;
    _sample(scheduler._now);
    _paused = true;
    scheduler._sync(this);
    notifyListeners();
  }

  /// Performs resume.
  void resume() {
    if (!_paused) return;
    _paused = false;
    _restart(scheduler._now);
  }

  @override
  void dispose() {
    _segment = null;
    scheduler._sync(this);
    super.dispose();
  }
}
