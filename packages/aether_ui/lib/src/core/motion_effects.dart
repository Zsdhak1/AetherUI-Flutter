import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../motion/controller.dart';

/// Exact radial Gaussian alpha profile sampled from Qt AetherUI's
/// `assets/specular_glow.png` (128x128 RGBA centered radial glow).
const List<double> _specularStops = <double>[
  0.0,
  0.1,
  0.2,
  0.3,
  0.4,
  0.5,
  0.6,
  0.7,
  0.8,
  0.9,
  1.0,
];
const List<double> _specularAlphas = <double>[
  1.0,
  241 / 255,
  208 / 255,
  163 / 255,
  117 / 255,
  76 / 255,
  45 / 255,
  24 / 255,
  11 / 255,
  4 / 255,
  0.0,
];

/// Paints a clipped pointer-following radial specular glow matching Qt's
/// `specular_glow.png` layer without async asset flicker.
void drawAetherSpecularGlow(
  Canvas canvas,
  Rect bounds,
  BorderRadius borderRadius, {
  required Offset center,
  required double radius,
  required double opacity,
  Color color = const Color(0xFFFFFFFF),
  bool superellipse = false,
}) {
  if (opacity <= 0.002 || radius <= 0.5 || bounds.isEmpty || color.a <= 0) {
    return;
  }
  final a = (color.a * opacity).clamp(0.0, 1.0);
  if (a <= 0.002) return;
  final colors = <Color>[
    for (final s in _specularAlphas) color.withValues(alpha: a * s),
  ];
  final rect = Rect.fromCircle(center: center, radius: radius);
  final paint = Paint()
    ..shader = RadialGradient(
      stops: _specularStops,
      colors: colors,
    ).createShader(rect);
  canvas.save();
  if (superellipse) {
    canvas.clipRSuperellipse(borderRadius.toRSuperellipse(bounds));
  } else {
    canvas.clipRRect(borderRadius.toRRect(bounds));
  }
  canvas.drawRect(bounds, paint);
  canvas.restore();
}

/// Evaluates a smooth Hermite interpolation matching GLSL/C++ `smoothstep`.
double aetherSmoothstep(double edge0, double edge1, double x) {
  if (edge0 == edge1) return x < edge0 ? 0.0 : 1.0;
  final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}

/// Evaluates CSS/Qt cubic-bezier `y(x)` via Newton-Raphson with bisection
/// fallback, matching `LinearProgressPainter.cpp` and `CircularProgressPainter.cpp`.
double aetherCubicBezierY(
  double x,
  double x1,
  double y1,
  double x2,
  double y2,
) {
  if (x <= 0.0) return 0.0;
  if (x >= 1.0) return 1.0;
  double sampleX(double t) {
    final u = 1.0 - t;
    return 3.0 * u * u * t * x1 + 3.0 * u * t * t * x2 + t * t * t;
  }

  double sampleDX(double t) {
    final u = 1.0 - t;
    return 3.0 * u * u * x1 +
        6.0 * u * t * (x2 - x1) +
        3.0 * t * t * (1.0 - x2);
  }

  double sampleY(double t) {
    final u = 1.0 - t;
    return 3.0 * u * u * t * y1 + 3.0 * u * t * t * y2 + t * t * t;
  }

  var t = x;
  var lo = 0.0;
  var hi = 1.0;
  for (var i = 0; i < 8; i++) {
    final err = sampleX(t) - x;
    if (err.abs() < 1e-5) break;
    if (err < 0) {
      lo = t;
    } else {
      hi = t;
    }
    final d = sampleDX(t);
    if (d.abs() < 1e-6) {
      t = 0.5 * (lo + hi);
    } else {
      final next = t - err / d;
      t = (next > lo && next < hi) ? next : 0.5 * (lo + hi);
    }
  }
  return sampleY(t.clamp(0.0, 1.0));
}

/// Qt's `Easing.OutBack` with configurable overshoot (default 1.70158).
class AetherOutBackCurve extends Curve {
  const AetherOutBackCurve([this.overshoot = 1.70158]);
  final double overshoot;
  @override
  double transformInternal(double t) {
    final u = t - 1.0;
    return u * u * ((overshoot + 1.0) * u + overshoot) + 1.0;
  }
}

/// Lightweight duration-based scalar transition that paints directly via
/// [Listenable] without rebuilding widgets and honors `reduceMotion` and
/// `TickerMode` via [AetherMotionScheduler].
class AetherTimedScalar extends ChangeNotifier {
  AetherTimedScalar([double initial = 0.0, AetherMotionScheduler? scheduler])
    : scheduler = scheduler ?? AetherMotionScheduler.shared,
      _value = initial,
      _from = initial,
      _target = initial {
    _channel = AetherMotionChannel(
      onTick: _tick,
      onReduceMotion: () {
        if (!_disposed && _pending) snapTo(_target);
      },
    );
  }

  final AetherMotionScheduler scheduler;
  late final AetherMotionChannel _channel;
  double _value, _from, _target;
  Duration _duration = Duration.zero;
  Curve _curve = Curves.easeOutCubic;
  int? _originUs;
  int _elapsedUs = 0;
  bool _pending = false;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;
  bool _disposed = false;

  double get value => _value;
  double get target => _target;
  bool get isAnimating => _pending && _tickerEnabled;
  bool get reduceMotion => _reduceMotion || scheduler.reduceMotion;
  set reduceMotion(bool value) {
    if (_reduceMotion == value) return;
    _reduceMotion = value;
    if (reduceMotion && _pending) snapTo(_target);
  }

  bool get tickerEnabled => _tickerEnabled;
  set tickerEnabled(bool value) {
    if (_disposed || _tickerEnabled == value) return;
    if (!value) {
      if (_pending && _originUs != null) {
        final nowUs = scheduler.nowUs;
        _sampleCurrent(nowUs);
        _elapsedUs = (nowUs - _originUs!).clamp(
          0,
          math.max(1, _duration.inMicroseconds),
        );
        _originUs = null;
      }
      _tickerEnabled = false;
      _sync();
      return;
    }
    _tickerEnabled = true;
    if (_pending) {
      if (reduceMotion) {
        snapTo(_target);
      } else {
        _originUs = scheduler.nowUs - _elapsedUs;
        _sync();
      }
    }
  }

  void _sync() {
    _channel.isActive = !_disposed && _pending && _tickerEnabled;
    _channel.isPaused = !_disposed && _pending && !_tickerEnabled;
    scheduler.syncChannel(_channel);
  }

  void _sampleCurrent(int nowUs) {
    if (!isAnimating || _originUs == null) return;
    final dtUs = nowUs - _originUs!;
    final durUs = math.max(1, _duration.inMicroseconds);
    final t = (dtUs / durUs).clamp(0.0, 1.0);
    _value = _from + (_target - _from) * _curve.transform(t);
  }

  void animateTo(
    double target, {
    required Duration duration,
    Curve curve = Curves.easeOutCubic,
  }) {
    if (_disposed) return;
    if ((_target - target).abs() <= 1e-6 && !_pending) return;
    if (reduceMotion || duration <= Duration.zero) {
      snapTo(target);
      return;
    }
    if ((_target - target).abs() <= 1e-6 &&
        _duration == duration &&
        _curve == curve &&
        _pending) {
      return;
    }
    final nowUs = _tickerEnabled ? scheduler.nowUs : null;
    if (nowUs != null) _sampleCurrent(nowUs);
    _from = _value;
    _target = target;
    _duration = duration;
    _curve = curve;
    _elapsedUs = 0;
    _pending = true;
    _originUs = nowUs;
    _sync();
  }

  void snapTo(double value) {
    if (_disposed) return;
    _pending = false;
    _originUs = null;
    _elapsedUs = 0;
    _sync();
    final changed = (_value - value).abs() > 1e-6 || _target != value;
    _value = _from = _target = value;
    if (changed) notifyListeners();
  }

  void _tick(int nowUs) {
    if (_disposed || !_pending || !_tickerEnabled) return;
    final origin = _originUs ??= nowUs - _elapsedUs;
    final dtUs = nowUs - origin;
    final durUs = math.max(1, _duration.inMicroseconds);
    if (dtUs >= durUs) {
      _pending = false;
      _originUs = null;
      _elapsedUs = 0;
      _sync();
      _value = _from = _target;
      notifyListeners();
      return;
    }
    final t = (dtUs / durUs).clamp(0.0, 1.0);
    _value = _from + (_target - _from) * _curve.transform(t);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pending = false;
    _originUs = null;
    _elapsedUs = 0;
    _sync();
    super.dispose();
  }
}

/// Lightweight duration-based color transition matching QML `ColorAnimation`,
/// coalesced onto [AetherMotionScheduler].
class AetherTimedColor extends ChangeNotifier {
  AetherTimedColor(Color initial, {AetherMotionScheduler? scheduler})
    : scheduler = scheduler ?? AetherMotionScheduler.shared,
      _value = initial,
      _from = initial,
      _target = initial {
    _channel = AetherMotionChannel(
      onTick: _tick,
      onReduceMotion: () {
        if (!_disposed && _pending) snapTo(_target);
      },
    );
  }

  final AetherMotionScheduler scheduler;
  late final AetherMotionChannel _channel;
  Color _value, _from, _target;
  Duration _duration = Duration.zero;
  Curve _curve = Curves.easeOutCubic;
  int? _originUs;
  int _elapsedUs = 0;
  bool _pending = false;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;
  bool _disposed = false;

  Color get value => _value;
  Color get target => _target;
  bool get isAnimating => _pending && _tickerEnabled;
  bool get reduceMotion => _reduceMotion || scheduler.reduceMotion;
  set reduceMotion(bool value) {
    if (_reduceMotion == value) return;
    _reduceMotion = value;
    if (reduceMotion && _pending) snapTo(_target);
  }

  bool get tickerEnabled => _tickerEnabled;
  set tickerEnabled(bool value) {
    if (_disposed || _tickerEnabled == value) return;
    if (!value) {
      if (_pending && _originUs != null) {
        final nowUs = scheduler.nowUs;
        _sampleCurrent(nowUs);
        _elapsedUs = (nowUs - _originUs!).clamp(
          0,
          math.max(1, _duration.inMicroseconds),
        );
        _originUs = null;
      }
      _tickerEnabled = false;
      _sync();
      return;
    }
    _tickerEnabled = true;
    if (_pending) {
      if (reduceMotion) {
        snapTo(_target);
      } else {
        _originUs = scheduler.nowUs - _elapsedUs;
        _sync();
      }
    }
  }

  void _sync() {
    _channel.isActive = !_disposed && _pending && _tickerEnabled;
    _channel.isPaused = !_disposed && _pending && !_tickerEnabled;
    scheduler.syncChannel(_channel);
  }

  void _sampleCurrent(int nowUs) {
    if (!isAnimating || _originUs == null) return;
    final dtUs = nowUs - _originUs!;
    final durUs = math.max(1, _duration.inMicroseconds);
    final t = (dtUs / durUs).clamp(0.0, 1.0);
    _value = Color.lerp(_from, _target, _curve.transform(t)) ?? _target;
  }

  void animateTo(
    Color target, {
    Duration duration = const Duration(milliseconds: 120),
    Curve curve = Curves.easeOutCubic,
  }) {
    if (_disposed) return;
    if (_target == target && !_pending) return;
    if (reduceMotion || duration <= Duration.zero) {
      snapTo(target);
      return;
    }
    if (_target == target &&
        _duration == duration &&
        _curve == curve &&
        _pending) {
      return;
    }
    final nowUs = _tickerEnabled ? scheduler.nowUs : null;
    if (nowUs != null) _sampleCurrent(nowUs);
    _from = _value;
    _target = target;
    _duration = duration;
    _curve = curve;
    _elapsedUs = 0;
    _pending = true;
    _originUs = nowUs;
    _sync();
  }

  void snapTo(Color value) {
    if (_disposed) return;
    _pending = false;
    _originUs = null;
    _elapsedUs = 0;
    _sync();
    final changed = _value != value || _target != value;
    _value = _from = _target = value;
    if (changed) notifyListeners();
  }

  void _tick(int nowUs) {
    if (_disposed || !_pending || !_tickerEnabled) return;
    final origin = _originUs ??= nowUs - _elapsedUs;
    final dtUs = nowUs - origin;
    final durUs = math.max(1, _duration.inMicroseconds);
    if (dtUs >= durUs) {
      _pending = false;
      _originUs = null;
      _elapsedUs = 0;
      _sync();
      _value = _from = _target;
      notifyListeners();
      return;
    }
    final t = (dtUs / durUs).clamp(0.0, 1.0);
    _value = Color.lerp(_from, _target, _curve.transform(t)) ?? _target;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pending = false;
    _originUs = null;
    _elapsedUs = 0;
    _sync();
    super.dispose();
  }
}

typedef _ShakeSegment = ({double to, int ms, Curve curve});

/// Exact Qt/QML keyframe horizontal shake controller.
/// - [AetherShakeStyle.standard]: 250 ms 5-segment left-first shake used by
///   `FormField`, `SpinBox`, `DoubleSpinBox`, `ComboBox`, `KeySequenceInput`,
///   `DropZone`, and `DateTimePicker`.
/// - [AetherShakeStyle.dialog]: 295 ms 6-segment `InOutSine` shake used by
///   `Dialog`.
enum AetherShakeStyle { standard, dialog }

class AetherShakeController extends ChangeNotifier {
  AetherShakeController({
    this.style = AetherShakeStyle.standard,
    AetherMotionScheduler? scheduler,
  }) : scheduler = scheduler ?? AetherMotionScheduler.shared {
    _channel = AetherMotionChannel(
      onTick: _tick,
      onReduceMotion: () {
        if (!_disposed && _pending) stop();
      },
    );
  }

  final AetherShakeStyle style;
  final AetherMotionScheduler scheduler;
  late final AetherMotionChannel _channel;
  double _value = 0.0;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;
  bool _pending = false;
  bool _disposed = false;
  int? _originUs;
  int _elapsedUs = 0;

  static const _standardSegments = <_ShakeSegment>[
    (to: -7.0, ms: 48, curve: Curves.easeOutQuad),
    (to: 6.0, ms: 56, curve: Curves.easeInOutQuad),
    (to: -4.0, ms: 52, curve: Curves.easeInOutQuad),
    (to: 2.0, ms: 48, curve: Curves.easeInOutQuad),
    (to: 0.0, ms: 46, curve: Curves.easeOutQuad),
  ];

  static const _dialogSegments = <_ShakeSegment>[
    (to: 8.0, ms: 45, curve: Curves.easeInOutSine),
    (to: -7.0, ms: 55, curve: Curves.easeInOutSine),
    (to: 5.0, ms: 55, curve: Curves.easeInOutSine),
    (to: -3.0, ms: 50, curve: Curves.easeInOutSine),
    (to: 1.5, ms: 45, curve: Curves.easeInOutSine),
    (to: 0.0, ms: 45, curve: Curves.easeInOutSine),
  ];

  List<_ShakeSegment> get _segments =>
      style == AetherShakeStyle.dialog ? _dialogSegments : _standardSegments;

  double get value => _value;
  bool get isAnimating => _pending && _tickerEnabled;
  bool get reduceMotion => _reduceMotion || scheduler.reduceMotion;
  set reduceMotion(bool value) {
    if (_reduceMotion == value) return;
    _reduceMotion = value;
    if (reduceMotion) stop();
  }

  bool get tickerEnabled => _tickerEnabled;
  set tickerEnabled(bool value) {
    if (_disposed || _tickerEnabled == value) return;
    if (!value) {
      if (_pending && _originUs != null) {
        _elapsedUs = math.max(0, scheduler.nowUs - _originUs!);
        _originUs = null;
      }
      _tickerEnabled = false;
      _sync();
      return;
    }
    _tickerEnabled = true;
    if (_pending) {
      if (reduceMotion) {
        stop();
      } else {
        _originUs = scheduler.nowUs - _elapsedUs;
        _sync();
      }
    }
  }

  void _sync() {
    _channel.isActive = !_disposed && _pending && _tickerEnabled;
    _channel.isPaused = !_disposed && _pending && !_tickerEnabled;
    scheduler.syncChannel(_channel);
  }

  void trigger() {
    if (_disposed) return;
    if (reduceMotion) {
      stop();
      return;
    }
    _value = 0.0;
    _elapsedUs = 0;
    _pending = true;
    _originUs = _tickerEnabled ? scheduler.nowUs : null;
    _sync();
    notifyListeners();
  }

  void stop() {
    if (_disposed) return;
    _pending = false;
    _originUs = null;
    _elapsedUs = 0;
    _sync();
    if (_value != 0.0) {
      _value = 0.0;
      notifyListeners();
    }
  }

  void _tick(int nowUs) {
    if (_disposed || !_pending || !_tickerEnabled) return;
    final origin = _originUs ??= nowUs - _elapsedUs;
    var ms = (nowUs - origin) / 1000.0;
    var from = 0.0;
    for (final seg in _segments) {
      if (ms < seg.ms) {
        final t = (ms / seg.ms).clamp(0.0, 1.0);
        _value = from + (seg.to - from) * seg.curve.transform(t);
        notifyListeners();
        return;
      }
      ms -= seg.ms;
      from = seg.to;
    }
    _pending = false;
    _originUs = null;
    _elapsedUs = 0;
    _sync();
    _value = 0.0;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pending = false;
    _originUs = null;
    _elapsedUs = 0;
    _sync();
    super.dispose();
  }
}

/// Compact helper for QML `Behavior on color { ColorAnimation { ... } }`.
class AetherAnimatedColor extends StatelessWidget {
  const AetherAnimatedColor({
    super.key,
    required this.color,
    required this.builder,
    this.duration = const Duration(milliseconds: 120),
    this.curve = Curves.easeOutCubic,
    this.reduceMotion = false,
    this.child,
  });

  final Color color;
  final Duration duration;
  final Curve curve;
  final bool reduceMotion;
  final Widget? child;
  final Widget Function(BuildContext context, Color color, Widget? child)
  builder;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: color),
      duration: reduceMotion ? Duration.zero : duration,
      curve: curve,
      child: child,
      builder: (context, value, child) =>
          builder(context, value ?? color, child),
    );
  }
}
