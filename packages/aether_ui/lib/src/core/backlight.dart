import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:material_color_utilities/material_color_utilities.dart'
    show Hct;

import '../color/palette.dart';
import '../controls/controls.dart' show AetherTone;
import '../motion/viewport_activity.dart';
import '../rendering/runtime_shader.dart';
import '../theme/theme.dart';

/// Visual presentation mode for an [AetherBacklight].
enum AetherBacklightMode {
  /// No backlight spill.
  off,

  /// Even ambient underlight glowing softly from beneath all edges.
  solid,

  /// Smooth continuous light pool orbiting clockwise beneath the control.
  orbit,

  /// Diagonal light sweep gliding across the substrate beneath the control.
  shimmer,

  /// Soft light pool shuttling smoothly back and forth horizontally.
  pendulum,

  /// Three analogous hues drifting continuously around the perimeter.
  aurora,

  /// Organic slow inhale / exhale breathing in brightness and spread.
  breathe,

  /// Outward-propagating underlight ripple wave across the substrate.
  pulse,

  /// Determinate underlight arc spilling out from 12 o'clock clockwise.
  progress;

  /// Whether this mode drives continuous frame animation.
  bool get isAnimated =>
      this == orbit ||
      this == shimmer ||
      this == pendulum ||
      this == aurora ||
      this == breathe ||
      this == pulse;

  /// Whether this mode paints visible illumination.
  bool get isVisible => this != off;
}

/// Immutable optical and timing configuration for [AetherBacklight].
@immutable
class AetherBacklightStyle {
  const AetherBacklightStyle({
    required this.mode,
    this.tone = AetherTone.primary,
    this.color,
    this.period = const Duration(milliseconds: 1800),
    this.spread = 14.0,
    this.intensity = 0.85,
    this.sweepFraction = 0.36,
    this.beamCount = 1,
    this.progress,
    this.semanticStatus,
  }) : assert(spread >= 0),
       assert(intensity >= 0 && intensity <= 1),
       assert(sweepFraction > 0 && sweepFraction <= 1),
       assert(beamCount >= 1 && beamCount <= 4),
       assert(progress == null || (progress >= 0 && progress <= 1));

  /// Disabled backlight style.
  const AetherBacklightStyle.off({this.semanticStatus})
    : mode = AetherBacklightMode.off,
      tone = AetherTone.primary,
      color = null,
      period = const Duration(milliseconds: 1800),
      spread = 14.0,
      intensity = 0.85,
      sweepFraction = 0.36,
      beamCount = 1,
      progress = null;

  /// Constant uniform ambient underlight spilling out beneath the control.
  const AetherBacklightStyle.solid({
    this.tone = AetherTone.primary,
    this.color,
    this.spread = 14.0,
    this.intensity = 0.85,
    this.semanticStatus,
  }) : mode = AetherBacklightMode.solid,
       period = const Duration(milliseconds: 1800),
       sweepFraction = 0.36,
       beamCount = 1,
       progress = null,
       assert(spread >= 0),
       assert(intensity >= 0 && intensity <= 1);

  /// Smooth orbiting underlight pool moving clockwise beneath the edge.
  const AetherBacklightStyle.orbit({
    this.tone = AetherTone.primary,
    this.color,
    this.period = const Duration(milliseconds: 1800),
    this.spread = 14.0,
    this.intensity = 0.85,
    this.sweepFraction = 0.36,
    this.beamCount = 1,
    this.semanticStatus,
  }) : mode = AetherBacklightMode.orbit,
       progress = null,
       assert(spread >= 0),
       assert(intensity >= 0 && intensity <= 1),
       assert(sweepFraction > 0 && sweepFraction <= 1),
       assert(beamCount >= 1 && beamCount <= 4);

  /// Diagonal light sweep gliding smoothly underneath the control.
  const AetherBacklightStyle.shimmer({
    this.tone = AetherTone.primary,
    this.color,
    this.period = const Duration(milliseconds: 2000),
    this.spread = 14.0,
    this.intensity = 0.85,
    this.semanticStatus,
  }) : mode = AetherBacklightMode.shimmer,
       sweepFraction = 0.36,
       beamCount = 1,
       progress = null,
       assert(spread >= 0),
       assert(intensity >= 0 && intensity <= 1);

  /// Light pool shuttling smoothly left and right underneath the control.
  const AetherBacklightStyle.pendulum({
    this.tone = AetherTone.primary,
    this.color,
    this.period = const Duration(milliseconds: 2200),
    this.spread = 14.0,
    this.intensity = 0.85,
    this.semanticStatus,
  }) : mode = AetherBacklightMode.pendulum,
       sweepFraction = 0.36,
       beamCount = 1,
       progress = null,
       assert(spread >= 0),
       assert(intensity >= 0 && intensity <= 1);

  /// Multi-hue analogous underlight flowing continuously around the edge.
  const AetherBacklightStyle.aurora({
    this.tone = AetherTone.primary,
    this.color,
    this.period = const Duration(milliseconds: 3600),
    this.spread = 14.0,
    this.intensity = 0.85,
    this.semanticStatus,
  }) : mode = AetherBacklightMode.aurora,
       sweepFraction = 0.36,
       beamCount = 1,
       progress = null,
       assert(spread >= 0),
       assert(intensity >= 0 && intensity <= 1);

  /// Organic asymmetric breathing varying luminance and spread radius.
  const AetherBacklightStyle.breathe({
    this.tone = AetherTone.primary,
    this.color,
    this.period = const Duration(milliseconds: 2800),
    this.spread = 14.0,
    this.intensity = 0.85,
    this.semanticStatus,
  }) : mode = AetherBacklightMode.breathe,
       sweepFraction = 0.36,
       beamCount = 1,
       progress = null,
       assert(spread >= 0),
       assert(intensity >= 0 && intensity <= 1);

  /// Outward-propagating underlight ripple wave across the substrate.
  const AetherBacklightStyle.pulse({
    this.tone = AetherTone.warning,
    this.color,
    this.period = const Duration(milliseconds: 1400),
    this.spread = 14.0,
    this.intensity = 0.85,
    this.semanticStatus,
  }) : mode = AetherBacklightMode.pulse,
       sweepFraction = 0.36,
       beamCount = 1,
       progress = null,
       assert(spread >= 0),
       assert(intensity >= 0 && intensity <= 1);

  /// Determinate underlight strip spilling clockwise from top center.
  const AetherBacklightStyle.progress({
    required double this.progress,
    this.tone = AetherTone.primary,
    this.color,
    this.spread = 14.0,
    this.intensity = 0.85,
    this.semanticStatus,
  }) : mode = AetherBacklightMode.progress,
       period = const Duration(milliseconds: 1800),
       sweepFraction = 0.36,
       beamCount = 1,
       assert(spread >= 0),
       assert(intensity >= 0 && intensity <= 1),
       assert(progress >= 0 && progress <= 1);

  final AetherBacklightMode mode;
  final AetherTone tone;
  final Color? color;
  final Duration period;
  final double spread;
  final double intensity;
  final double sweepFraction;
  final int beamCount;
  final double? progress;
  final String? semanticStatus;

  /// Whether this style casts visible backlight illumination.
  bool get isVisible =>
      mode != AetherBacklightMode.off &&
      spread > 0 &&
      intensity > 0 &&
      (color?.a ?? 1) > 0;

  /// Resolves the light color against [palette].
  Color resolveColor(AetherColorPalette palette) =>
      color ??
      (tone == AetherTone.neutral
          ? palette.onSurfaceVariant
          : tone.resolve(palette).base);

  /// Returns a copy with selectively overridden properties.
  AetherBacklightStyle copyWith({
    AetherBacklightMode? mode,
    AetherTone? tone,
    Color? color,
    bool clearColor = false,
    Duration? period,
    double? spread,
    double? intensity,
    double? sweepFraction,
    int? beamCount,
    double? progress,
    bool clearProgress = false,
    String? semanticStatus,
    bool clearSemanticStatus = false,
  }) => AetherBacklightStyle(
    mode: mode ?? this.mode,
    tone: tone ?? this.tone,
    color: clearColor ? null : (color ?? this.color),
    period: period ?? this.period,
    spread: spread ?? this.spread,
    intensity: intensity ?? this.intensity,
    sweepFraction: sweepFraction ?? this.sweepFraction,
    beamCount: beamCount ?? this.beamCount,
    progress: clearProgress ? null : (progress ?? this.progress),
    semanticStatus: clearSemanticStatus
        ? null
        : (semanticStatus ?? this.semanticStatus),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AetherBacklightStyle &&
          other.mode == mode &&
          other.tone == tone &&
          other.color == color &&
          other.period == period &&
          other.spread == spread &&
          other.intensity == intensity &&
          other.sweepFraction == sweepFraction &&
          other.beamCount == beamCount &&
          other.progress == progress &&
          other.semanticStatus == semanticStatus;

  @override
  int get hashCode => Object.hash(
    mode,
    tone,
    color,
    period,
    spread,
    intensity,
    sweepFraction,
    beamCount,
    progress,
    semanticStatus,
  );
}

/// Zero-layout underlight / backlight spill decorator.
///
/// Renders indirect illumination behind [child], or as a sibling layer
/// when [child] is null. The hidden emitter follows the live surface shape,
/// or an arbitrary contour supplied via [pathBuilder].
class AetherBacklight extends StatefulWidget {
  const AetherBacklight({
    super.key,
    this.child,
    this.style,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    this.radiusListenable,
    this.radiusResolver,
    this.inflateResolver,
    this.maxInflate = 0.0,
    this.superellipse = false,
    this.pathBuilder,
    this.pathKey,
    this.forceFallback = false,
    this.opaqueSurface = true,
    this.includeSemantics = true,
    this.pauseAnimationsWhenHidden,
  }) : assert(maxInflate >= 0);

  final Widget? child;
  final AetherBacklightStyle? style;
  final BorderRadius borderRadius;
  final Listenable? radiusListenable;
  final BorderRadius Function()? radiusResolver;

  /// Live expansion of the painted surface, driven by [radiusListenable].
  final double Function()? inflateResolver;

  /// Extra room for [inflateResolver] at its peak, including overshoot.
  final double maxInflate;
  final bool superellipse;

  /// Optional custom contour builder in local `Offset.zero & size`
  /// coordinates. Supports both closed contours (including concave paths such
  /// as edge-docked G3 fillets) and open paths (rendered as an open strip
  /// without a closing bridge segment).
  ///
  /// Single-contour contract: if the returned [Path] contains multiple
  /// contours, only the single longest non-degenerate contour is sampled.
  ///
  /// When non-null, overrides [borderRadius] / [superellipse] and routes
  /// rendering through the contour mesh (GPU shader with `uContour = 1.0`
  /// or Canvas fallback) instead of the analytic `RRect` fast path.
  final Path Function(Size size)? pathBuilder;

  /// Optional value cache key used with [pathBuilder].
  ///
  /// When non-null, [pathKey] (together with the widget size) is authoritative
  /// for contour caching and repaint checks, allowing inline [pathBuilder]
  /// closures inside `build()` without redundant contour recomputations or
  /// repaints on parent rebuilds. Update [pathKey] whenever the path geometry
  /// changes. When `null`, cache matching and repaint checks fall back to
  /// [pathBuilder] closure identity.
  final Object? pathKey;

  /// Use the Canvas path even when the runtime program is available.
  final bool forceFallback;

  /// Set to false for a narrow diffuse band under a transparent border.
  final bool opaqueSurface;

  final bool includeSemantics;
  final bool? pauseAnimationsWhenHidden;

  @override
  AetherBacklightState createState() => AetherBacklightState();
}

class AetherBacklightState extends State<AetherBacklight>
    with TickerProviderStateMixin, RuntimeShader<AetherBacklight> {
  static const Duration _fadeDuration = Duration(milliseconds: 220);

  AnimationController? _fade;
  Ticker? _ticker;
  _Contour? _contour;
  ValueNotifier<double>? _phase;
  (Color, bool)? _emitterKey;
  Color? _emitterColor;
  List<int>? _auroraTones;

  @visibleForTesting
  int debugHctComputations = 0;

  @visibleForTesting
  int debugContourComputations = 0;

  @visibleForTesting
  bool? get debugContourIsClosed => _contour?.isClosed;

  @visibleForTesting
  int? get debugContourPointCount => _contour?.count;

  @visibleForTesting
  Uint16List? get debugMeshIndices => _contour?._cached?.indices;

  AetherBacklightStyle? _lastVisibleStyle;
  Duration _lastElapsed = Duration.zero;
  double? _fadeTarget;
  bool _viewportActive = false;
  bool _reduce = false;
  bool _decorative = true;

  /// Whether the internal backlight animation ticker is currently active.
  bool get isTicking => _ticker?.isActive ?? false;

  /// Current normalized animation phase in `[0, 1)`.
  double get phase => _phase?.value ?? 0;

  bool get _hasVisibleTarget => widget.style?.isVisible ?? false;

  AetherBacklightStyle? get _activeStyle =>
      _hasVisibleTarget ? widget.style : _lastVisibleStyle;

  AetherBacklightMode _effectiveMode(AetherBacklightStyle style) =>
      (_reduce || !_decorative) && style.mode.isAnimated
      ? AetherBacklightMode.solid
      : style.mode;

  bool get _needsLight => _hasVisibleTarget || (_fade?.value ?? 0) > 0;

  @override
  void initState() {
    super.initState();
    if (_hasVisibleTarget) {
      _lastVisibleStyle = widget.style;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = AetherTheme.motionOf(context).reduceMotion;
    _decorative = AetherTheme.performanceOf(context).decorativeMotionEnabled;
    _syncFade();
    _syncTicker();
  }

  @override
  void didUpdateWidget(AetherBacklight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_hasVisibleTarget) {
      _lastVisibleStyle = widget.style;
    }
    _syncFade();
    _syncTicker();
  }

  void _onFadeStatus(AnimationStatus status) {
    if (!_hasVisibleTarget &&
        _fade!.value <= 0.0 &&
        (status == AnimationStatus.dismissed ||
            status == AnimationStatus.completed)) {
      _contour = null;
      _lastVisibleStyle = null;
      _viewportActive = false;
      _syncTicker();
      if (mounted) setState(() {});
    }
  }

  void _syncFade() {
    final next = _hasVisibleTarget ? 1.0 : 0.0;
    // A button that has never emitted light needs no animation resources.
    if (next == 0 && _fade == null) {
      _fadeTarget = next;
      return;
    }
    final fade = _fade ??= AnimationController(
      vsync: this,
      duration: _fadeDuration,
    )..addStatusListener(_onFadeStatus);
    if (_fadeTarget == null || _reduce || widget.style?.color?.a == 0) {
      fade.value = next;
      if (next == 0.0) {
        _contour = null;
        _lastVisibleStyle = null;
        _viewportActive = false;
      }
    } else if (next != _fadeTarget) {
      fade.animateTo(next, duration: _fadeDuration, curve: Curves.easeOutCubic);
    }
    _fadeTarget = next;
  }

  void _tick(Duration elapsed) {
    final style = _activeStyle;
    if (style == null) return;
    final periodUs = style.period.inMicroseconds;
    if (periodUs <= 0) return;
    final dt = math.min(0.05, (elapsed - _lastElapsed).inMicroseconds / 1e6);
    _lastElapsed = elapsed;
    if (dt <= 0) return;
    _phase!.value = (phase + dt / (periodUs / 1e6)) % 1.0;
  }

  void _syncTicker() {
    final style = _activeStyle;
    final run =
        style != null &&
        _needsLight &&
        _viewportActive &&
        _effectiveMode(style).isAnimated &&
        style.period.inMicroseconds > 0;
    if (run == isTicking) return;
    if (run) {
      _lastElapsed = Duration.zero;
      (_ticker ??= createTicker(_tick)).start();
    } else {
      _ticker?.stop();
    }
  }

  void _onViewportChanged(bool active) {
    if (_viewportActive == active) return;
    _viewportActive = active;
    _syncTicker();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _fade?.dispose();
    _phase?.dispose();
    super.dispose();
  }

  _Contour _geometry(RRect box, bool superellipse) {
    final old = _contour;
    if (old != null &&
        !old.isPath &&
        old.box == box &&
        old.superellipse == superellipse) {
      return old;
    }
    debugContourComputations++;
    return _contour = _Contour(box, superellipse);
  }

  _Contour? _pathGeometry(
    Size size,
    Path Function(Size) pathBuilder,
    Object? pathKey,
  ) {
    final old = _contour;
    if (old != null && old.matchesPath(size, pathBuilder, pathKey)) {
      return old;
    }
    final next = _Contour.tryFromPath(
      size,
      pathBuilder(size),
      pathBuilder,
      pathKey,
    );
    if (next == null) {
      _contour = null;
      return null;
    }
    debugContourComputations++;
    return _contour = next;
  }

  Color _resolveEmitterColor(Color color, bool dark) {
    final key = (color, dark);
    if (_emitterKey != key) {
      _emitterKey = key;
      _auroraTones = null;
      _emitterColor = _computeEmitterColor(color, dark);
    }
    return _emitterColor!;
  }

  Color _computeEmitterColor(Color color, bool dark) {
    if (dark || color.a == 0) return color;
    debugHctComputations++;
    final hct = Hct.fromInt(color.toARGB32());
    if (hct.chroma < 12) return color;
    final vivid = Hct.from(
      hct.hue,
      math.max(hct.chroma * 1.30, 60.0),
      hct.tone < 54.0 ? 54.0 : hct.tone.clamp(54.0, 64.0),
    );
    return Color(vivid.toInt()).withValues(alpha: color.a);
  }

  List<int> _readAuroraTones() {
    final cached = _auroraTones;
    if (cached != null) return cached;
    debugHctComputations++;
    final base = Hct.fromInt(_emitterColor!.toARGB32());
    return _auroraTones = [
      for (final delta in const [0, 32, -32])
        Hct.from(base.hue + delta, base.chroma, base.tone).toInt(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final style = _activeStyle;
    final semantic = widget.includeSemantics && _hasVisibleTarget
        ? widget.style?.semanticStatus
        : null;
    Widget? light;
    var pad = 0.0;
    if (style != null && _needsLight) {
      final colors = AetherTheme.colorsOf(context);
      final reduced = AetherTheme.accessibilityOf(context).reduceTransparency;
      final shader = shaderFor(
        'aether_backlight',
        forceFallback: widget.forceFallback || reduced,
      );
      final effectiveMode = _effectiveMode(style);
      if (widget.child != null) {
        final scale = effectiveMode == AetherBacklightMode.pulse ? 1.40 : 1.10;
        pad = (style.spread * scale + widget.maxInflate).ceilToDouble();
      }
      final color = style.resolveColor(colors);
      final dark = colors.scheme.brightness == Brightness.dark;
      final emitterColor = _resolveEmitterColor(color, dark);
      light = IgnorePointer(
        child: AetherViewportActivity(
          pauseAnimationsWhenHidden: widget.pauseAnimationsWhenHidden,
          onChanged: _onViewportChanged,
          child: CustomPaint(
            size: Size.infinite,
            painter: _BacklightPainter(
              fade: _fade!,
              phase: _phase ??= ValueNotifier<double>(0),
              style: style,
              mode: effectiveMode,
              color: color,
              emitterColor: emitterColor,
              tones: _readAuroraTones,
              dark: dark,
              reduced: reduced,
              shader: shader,
              geometry: _geometry,
              pathGeometry: _pathGeometry,
              surface: widget,
              pad: pad,
            ),
          ),
        ),
      );
    }
    if (widget.child == null) return light ?? const SizedBox.shrink();
    // Keep the child in the same Stack across off/on transitions.
    final body = Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        if (light != null)
          Positioned.fill(
            left: -pad,
            top: -pad,
            right: -pad,
            bottom: -pad,
            child: light,
          ),
        widget.child!,
      ],
    );
    // Keep the child mounted when a status is added or cleared.
    return Semantics(value: semantic == '' ? null : semantic, child: body);
  }
}

// Path.addRRect and addRSuperellipse need not share a seam or winding.
// Locate the upward ray once, then use clockwise arc length everywhere.
class _Ring {
  _Ring(RRect box, bool superellipse)
    : center = box.center,
      metric =
          (superellipse
                  ? (Path()..addRSuperellipse(
                      ui.RSuperellipse.fromRectAndCorners(
                        box.outerRect,
                        topLeft: box.tlRadius,
                        topRight: box.trRadius,
                        bottomLeft: box.blRadius,
                        bottomRight: box.brRadius,
                      ),
                    ))
                  : (Path()..addRRect(box)))
              .computeMetrics()
              .first {
    final tangent = metric.getTangentForOffset(0)!;
    final v = tangent.position - center;
    direction = v.dx * tangent.vector.dy - v.dy * tangent.vector.dx >= 0
        ? 1
        : -1;
    final initial = math.atan2(v.dx, -v.dy);
    var lo = 0.0;
    var hi = metric.length;
    final target = -initial % (2 * math.pi);
    for (var i = 0; i < 18; i++) {
      final mid = (lo + hi) * .5;
      final p = _at(mid) - center;
      if ((math.atan2(p.dx, -p.dy) - initial) % (2 * math.pi) < target) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    start = (lo + hi) * .5;
  }

  final Offset center;
  final ui.PathMetric metric;
  late final double direction;
  late final double start;

  Offset _at(double d) =>
      metric.getTangentForOffset((d * direction) % metric.length)!.position;

  Offset point(double t) => _at(start + t * metric.length);
}

// Each column links matching clock positions on nested contours. The GPU
// interpolates source color along the contour and distance across it.
// Canvas uses the same columns with more radial samples of the same flux.
class _Contour {
  _Contour(this.box, this.superellipse)
    : isPath = false,
      isClosed = true,
      _pathSize = null,
      _pathBuilder = null,
      _pathKey = null,
      _metricLength = 0,
      _basePoints = null,
      _normals = null,
      _maxOut = null,
      _maxIn = null {
    inset = math.min(
      box.shortestSide * .2,
      (box.shortestSide * .075).clamp(2.5, 4.0),
    );
    final emitter = _emitter = ring(-inset);
    count = (emitter.metric.length / 2).ceil().clamp(64, 1024);
    points = List.generate(count, (i) => emitter.point(i / count));
  }

  _Contour._path({
    required this.box,
    required this.isClosed,
    required Size this._pathSize,
    required Path Function(Size) this._pathBuilder,
    required this._pathKey,
    required this._metricLength,
    required this.inset,
    required List<Offset> basePoints,
    required List<Offset> this._normals,
    required Float64List this._maxOut,
    required Float64List this._maxIn,
  }) : isPath = true,
       superellipse = false,
       _emitter = null,
       _basePoints = basePoints,
       count = basePoints.length {
    points = List.generate(count, (i) => sampleAt(-inset, i));
  }

  static _Contour? tryFromPath(
    Size size,
    Path path,
    Path Function(Size) pathBuilder,
    Object? pathKey,
  ) {
    ui.PathMetric? longest;
    for (final metric in path.computeMetrics()) {
      if (metric.length > 0.01 &&
          (longest == null || metric.length > longest.length)) {
        longest = metric;
      }
    }
    if (longest == null) return null;
    var bounds = path.getBounds();
    if (bounds.isEmpty || bounds.shortestSide <= 0.0) {
      bounds = Offset.zero & size;
    }
    if (bounds.isEmpty || bounds.shortestSide <= 0.0) return null;

    final inset = math.min(
      bounds.shortestSide * .2,
      (bounds.shortestSide * .075).clamp(2.5, 4.0),
    );
    final metric = longest;
    final isClosed = metric.isClosed;
    final n = (metric.length / 2).ceil().clamp(64, 1024);
    final raw = List<Offset>.generate(n, (i) {
      final offset = isClosed
          ? metric.length * i / n
          : metric.length * i / (n - 1);
      return metric.getTangentForOffset(offset)?.position ?? Offset.zero;
    });

    final List<Offset> basePoints;
    if (isClosed) {
      // Normalize winding to clockwise in +y-down screen coordinates.
      var area2 = 0.0;
      for (var i = 0; i < n; i++) {
        final a = raw[i];
        final b = raw[(i + 1) % n];
        area2 += a.dx * b.dy - b.dx * a.dy;
      }
      final ordered = area2 < 0 ? raw.reversed.toList() : raw;

      // Rotate so index 0 sits at 12 o'clock on the top side.
      final cx = bounds.center.dx;
      final cy = bounds.center.dy;
      var hasTop = false;
      var startIndex = 0;
      var bestDx = double.infinity;
      var bestDy = double.infinity;
      for (var i = 0; i < n; i++) {
        final p = ordered[i];
        final inTop = p.dy <= cy;
        if (hasTop && !inTop) continue;
        final dx = (p.dx - cx).abs();
        if ((inTop && !hasTop) ||
            dx < bestDx - 1e-4 ||
            ((dx - bestDx).abs() <= 1e-4 && p.dy < bestDy)) {
          hasTop = inTop || hasTop;
          startIndex = i;
          bestDx = dx;
          bestDy = p.dy;
        }
      }
      basePoints = startIndex == 0
          ? ordered
          : List<Offset>.generate(n, (i) => ordered[(startIndex + i) % n]);
    } else {
      basePoints = raw;
    }

    final normals = List<Offset>.filled(n, const Offset(0, -1));
    final rawMaxOut = Float64List(n);
    final rawMaxIn = Float64List(n);
    for (var i = 0; i < n; i++) {
      final Offset t0;
      final Offset t1;
      final double l0;
      final double l1;
      if (!isClosed && i == 0) {
        final d1 = basePoints[1] - basePoints[0];
        l1 = d1.distance;
        l0 = l1;
        t1 = l1 > 1e-6 ? d1 / l1 : const Offset(1, 0);
        t0 = t1;
      } else if (!isClosed && i == n - 1) {
        final d0 = basePoints[n - 1] - basePoints[n - 2];
        l0 = d0.distance;
        l1 = l0;
        t0 = l0 > 1e-6 ? d0 / l0 : const Offset(1, 0);
        t1 = t0;
      } else {
        final prev = basePoints[(i - 1 + n) % n];
        final curr = basePoints[i];
        final next = basePoints[(i + 1) % n];
        final d0 = curr - prev;
        final d1 = next - curr;
        l0 = d0.distance;
        l1 = d1.distance;
        t0 = l0 > 1e-6 ? d0 / l0 : const Offset(1, 0);
        t1 = l1 > 1e-6 ? d1 / l1 : t0;
      }
      // Outward normal for clockwise edge (tx, ty) in +y-down coords is (ty, -tx).
      final n0 = Offset(t0.dy, -t0.dx);
      final n1 = Offset(t1.dy, -t1.dx);
      final avg = n0 + n1;
      final avgLen = avg.distance;
      normals[i] = avgLen > 1e-6 ? avg / avgLen : (l1 > 1e-6 ? n1 : n0);

      final theta = math.atan2(
        t0.dx * t1.dy - t0.dy * t1.dx,
        t0.dx * t1.dx + t0.dy * t1.dy,
      );
      final ds = 0.5 * (l0 + l1);
      final kappa = ds > 1e-4 ? theta / ds : 0.0;
      rawMaxOut[i] = kappa < -1e-5 ? 0.90 / (-kappa) : double.infinity;
      rawMaxIn[i] = kappa > 1e-5 ? 0.90 / kappa : double.infinity;
    }

    // 1-pass 3-point neighbor min prevents adjacent normals from crossing
    // on tight concave fillets (e.g. G3 dock skirts).
    final maxOut = Float64List(n);
    final maxIn = Float64List(n);
    for (var i = 0; i < n; i++) {
      final p = isClosed ? (i - 1 + n) % n : math.max(0, i - 1);
      final q = isClosed ? (i + 1) % n : math.min(n - 1, i + 1);
      maxOut[i] = math.min(rawMaxOut[i], math.min(rawMaxOut[p], rawMaxOut[q]));
      maxIn[i] = math.min(rawMaxIn[i], math.min(rawMaxIn[p], rawMaxIn[q]));
    }

    return _Contour._path(
      box: RRect.fromRectXY(bounds, 0, 0),
      isClosed: isClosed,
      pathSize: size,
      pathBuilder: pathBuilder,
      pathKey: pathKey,
      metricLength: longest.length,
      inset: inset,
      basePoints: basePoints,
      normals: normals,
      maxOut: maxOut,
      maxIn: maxIn,
    );
  }

  final RRect box;
  final bool superellipse;
  final bool isPath;
  final bool isClosed;
  final Size? _pathSize;
  final Path Function(Size)? _pathBuilder;
  final Object? _pathKey;
  final double _metricLength;
  final List<Offset>? _basePoints;
  final List<Offset>? _normals;
  final Float64List? _maxOut;
  final Float64List? _maxIn;

  late final double inset;
  late final _Ring? _emitter;
  late final int count;
  late final List<Offset> points;
  late final orbitField = Float64List(count);
  late final orbitBeam = Float64List(count);
  late final sourceAlpha = Float64List(count);
  _Mesh? _cached;

  bool matchesPath(
    Size size,
    Path Function(Size) pathBuilder,
    Object? pathKey,
  ) {
    if (!isPath || _pathSize != size) return false;
    if (pathKey != null || _pathKey != null) return _pathKey == pathKey;
    return _pathBuilder == pathBuilder;
  }

  double get perimeter => isPath ? _metricLength : _emitter!.metric.length;

  Offset emitterPoint(double t) {
    if (!isPath) return _emitter!.point(t);
    if (!isClosed) {
      final scaled = t.clamp(0.0, 1.0) * (count - 1);
      final i0 = scaled.floor();
      final i1 = math.min(i0 + 1, count - 1);
      return Offset.lerp(points[i0], points[i1], scaled - i0)!;
    }
    final wrapped = (((t % 1.0) + 1.0) % 1.0) * count;
    final i0 = wrapped.floor() % count;
    final i1 = (i0 + 1) % count;
    return Offset.lerp(points[i0], points[i1], wrapped - wrapped.floor())!;
  }

  Offset sampleAt(double d, int i) {
    final clamped = d >= 0
        ? math.min(d, _maxOut![i])
        : math.max(d, -_maxIn![i]);
    return _basePoints![i] + _normals![i] * clamped;
  }

  _Ring ring(double d) {
    final rect = box.outerRect.inflate(d);
    Radius radius(Radius r) =>
        Radius.elliptical(math.max(0.0, r.x + d), math.max(0.0, r.y + d));
    return _Ring(
      RRect.fromRectAndCorners(
        rect,
        topLeft: radius(box.tlRadius),
        topRight: radius(box.trRadius),
        bottomRight: radius(box.brRadius),
        bottomLeft: radius(box.blRadius),
      ).scaleRadii(),
      superellipse,
    );
  }

  _Mesh mesh(double inner, double outer, bool gpu) {
    final old = _cached;
    if (old != null &&
        old.inner == inner &&
        old.outer == outer &&
        old.gpu == gpu) {
      return old;
    }
    return _cached = _Mesh(this, inner, outer, gpu);
  }
}

class _Mesh {
  _Mesh(_Contour shape, this.inner, this.outer, this.gpu) {
    distances = [
      -inner,
      if (!gpu) ...[-inner * .75, -inner * .5, -inner * .25],
      0,
      if (!gpu)
        for (var i = 1; i < 16; i++) outer * i / 16,
      outer,
    ];
    final n = shape.count;
    final closed = shape.isClosed;
    final segments = closed ? n : n - 1;
    final rows = distances.length;
    positions = Float32List(n * rows * 2);
    if (gpu) uv = Float32List(positions.length);
    indices = Uint16List(segments * (rows - 1) * 6);
    var k = 0;
    for (var j = 0; j < rows; j++) {
      final d = distances[j];
      final ring = shape.isPath ? null : shape.ring(d);
      for (var i = 0; i < n; i++) {
        final a = j * n + i;
        final p = ring != null ? ring.point(i / n) : shape.sampleAt(d, i);
        positions[2 * a] = p.dx;
        positions[2 * a + 1] = p.dy;
        if (gpu) {
          uv![2 * a] = (d + inner) * 4;
          uv![2 * a + 1] = (i % 2).toDouble();
        }
        if (j == rows - 1 || (!closed && i == n - 1)) continue;
        final b = j * n + (closed ? (i + 1) % n : i + 1);
        indices[k++] = a;
        indices[k++] = b;
        indices[k++] = a + n;
        indices[k++] = a + n;
        indices[k++] = b;
        indices[k++] = b + n;
      }
    }
  }

  final double inner, outer;
  final bool gpu;
  late final List<double> distances;
  late final Float32List positions;
  late final colors = Int32List(positions.length ~/ 2);
  Float32List? uv;
  late final Uint16List indices;
}

double _smooth(double x) {
  final t = x.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

class _Flux {
  _Flux(
    this.spread,
    this.inner,
    this.inset,
    this.power,
    bool dark, {
    this.pulsePhase = -1.0,
  }) : near = dark ? .62 : .64,
       far = dark ? .30 : .32;

  final double spread, inner, inset, power, near, far, pulsePhase;

  // Keep these normalized Lambert kernels in sync with aether_backlight.frag.
  double at(double d) {
    final r = inset + math.max(0.0, d);
    double lambert(double h) {
      final q = (inset * inset + h * h) / (r * r + h * h);
      return q * q;
    }

    final dotFlux = near * lambert(.48 * spread) + far * lambert(1.18 * spread);
    if (pulsePhase >= 0.0) {
      final p = pulsePhase.clamp(0.0, 1.0);
      final inv = 1.0 - p;
      final u = 1.0 - inv * inv * inv;
      final flash = _smooth(p / .08) * (1.0 - _smooth((p - .08) / .34));
      final baseFlux = (.14 + .58 * flash) * dotFlux;
      final x = math.max(0.0, d);
      final wavePos = u * spread * .86;
      final waveSigma = math.max(1.0, spread * (.11 + .10 * u));
      final z = (x - wavePos) / waveSigma;
      final wave = math.exp(-.5 * z * z);
      final env = _smooth(p / .09) * (1.0 - _smooth((p - .55) / .45));
      final waveFlux = (near + far) * (.78 * (1.0 - .30 * u)) * wave * env;
      final pulseMask =
          _smooth(1 + d / inner) * _smooth((spread - d) / (.22 * spread));
      return (power * pulseMask * (baseFlux + waveFlux)).clamp(0.0, 1.0);
    }
    final mask =
        _smooth(1 + d / inner) * _smooth((spread - d) / (.32 * spread));
    return (power * mask * dotFlux).clamp(0.0, 1.0);
  }

  void bind(ui.FragmentShader shader, RRect box, Color tint, bool contour) {
    shader
      ..setFloat(0, box.width)
      ..setFloat(1, box.height)
      ..setFloat(2, box.tlRadiusX)
      ..setFloat(3, box.trRadiusX)
      ..setFloat(4, box.brRadiusX)
      ..setFloat(5, box.blRadiusX)
      ..setColor(6, tint.withValues(alpha: power))
      ..setFloat(10, near)
      ..setFloat(11, far)
      ..setFloat(12, spread)
      ..setFloat(13, inset)
      ..setFloat(14, inner)
      ..setFloat(15, contour ? 1 : 0)
      ..setFloat(16, pulsePhase);
  }
}

class _BacklightPainter extends CustomPainter {
  _BacklightPainter({
    required this.fade,
    required this.phase,
    required this.style,
    required this.mode,
    required this.color,
    required this.emitterColor,
    required this.tones,
    required this.dark,
    required this.reduced,
    required this.shader,
    required this.geometry,
    required this.pathGeometry,
    required this.surface,
    required this.pad,
  }) : super(
         repaint: Listenable.merge([fade, phase, surface.radiusListenable]),
       );

  final Animation<double> fade;
  final ValueListenable<double> phase;
  final AetherBacklightStyle style;
  final AetherBacklightMode mode;
  final Color color;
  final Color emitterColor;
  final List<int> Function() tones;
  final bool dark, reduced;
  final ui.FragmentShader? shader;
  final _Contour Function(RRect, bool) geometry;
  final _Contour? Function(Size, Path Function(Size), Object?) pathGeometry;
  final AetherBacklight surface;
  final double pad;

  // Match Color.lerp's normalized sRGB interpolation before rounding to bytes.
  static int _lerpChannel(int a, int b, double t) {
    final x = (a & 0xff) / 255;
    final y = (b & 0xff) / 255;
    return ((x * (1 - t) + y * t) * 255).round();
  }

  static const _samples = 16;
  static final _weights = _trailWeights();
  static List<double> _trailWeights() {
    final weights = List.generate(
      _samples,
      (i) => math.exp(-3.5 * i / (_samples - 1)),
    );
    final sum = weights.reduce((a, b) => a + b);
    return [for (final w in weights) w / sum];
  }

  // Integrate finite emitters, then calibrate each beam to the same peak.
  // Overlap cannot overdrive the surface, even with four beams on an icon.
  Float64List _orbit(_Contour shape, double spread) {
    final field = shape.orbitField..fillRange(0, shape.count, 0);
    final beam = shape.orbitBeam;
    final step = style.sweepFraction / (_samples - 1);
    final sigma = math.max(spread * .70, shape.perimeter * step * .83);
    final inv = .5 / (sigma * sigma);
    for (var b = 0; b < style.beamCount; b++) {
      final head = phase.value + b / style.beamCount;
      beam.fillRange(0, beam.length, 0);
      for (var j = 0; j < _samples; j++) {
        final source = shape.emitterPoint(head - step * j);
        for (var i = 0; i < beam.length; i++) {
          final p = shape.points[i];
          final dx = p.dx - source.dx;
          final dy = p.dy - source.dy;
          final d = (dx * dx + dy * dy) * inv;
          if (d < 10) beam[i] += _weights[j] * math.exp(-d);
        }
      }
      final peak = beam.reduce(math.max);
      if (peak > 0) {
        for (var i = 0; i < beam.length; i++) {
          field[i] = math.max(field[i], beam[i] / peak);
        }
      }
    }
    return field;
  }

  // Circular convolution of [0, progress] with a smooth finite kernel.
  // Both endpoints wrap across noon, including near-empty and near-full arcs.
  double _progress(double t, double feather) {
    final value = style.progress ?? 0;
    if (value <= 0) return .025;
    if (value >= 1) return 1;
    double edge(double x) => _smooth(.5 + x / (2 * feather));
    double interval(double x) => edge(x) - edge(x - value);
    return .025 + .975 * (interval(t - 1) + interval(t) + interval(t + 1));
  }

  // Project source radiance onto the columns of the receiving surface.
  // Keep source alpha in _Flux so HCT conversion cannot change it.
  void _fillMeshColors(_Contour shape, _Mesh mesh, _Flux flux, double spread) {
    final t = phase.value;
    final box = shape.box;
    final count = shape.count;
    final colors = mesh.colors;
    final tint = emitterColor.toARGB32() & 0xffffff;
    // Canvas needs full precision until the radial gain has been applied.
    final sourceAlpha = mesh.gpu ? null : shape.sourceAlpha;
    void write(int i, int rgb, double energy) {
      final alpha = energy.clamp(0.0, 1.0);
      if (sourceAlpha == null) {
        colors[i] = rgb | ((alpha * 255).round() << 24);
      } else {
        colors[i] = rgb;
        sourceAlpha[i] = alpha;
      }
    }

    switch (mode) {
      case AetherBacklightMode.orbit:
        final field = _orbit(shape, spread);
        for (var i = 0; i < count; i++) {
          write(i, tint, .07 + .93 * field[i]);
        }
      case AetherBacklightMode.shimmer:
        const slope = .42;
        final extent = box.width + slope * box.height;
        final sigma = math.max(spread * .75, extent * .095);
        final center = (extent + 6 * sigma) * t - 3 * sigma;
        final envelope = _smooth(math.min(t, 1 - t) * 8);
        for (var i = 0; i < count; i++) {
          final p = shape.points[i];
          final x = (p.dx + slope * p.dy - center) / sigma;
          write(i, tint, .10 + .90 * math.exp(-.5 * x * x) * envelope);
        }
      case AetherBacklightMode.pendulum:
        // Travel on the bottom arc, including a portion of the curved ends
        // on pill and circular buttons. Align the ellipse with its tangent.
        final length = shape.perimeter;
        final travel = math.min(
          .19,
          math.max(0.0, (box.width * .42 - shape.inset) / length),
        );
        final u = .5 + travel * math.cos(2 * math.pi * t);
        final center = shape.emitterPoint(u);
        final axis =
            shape.emitterPoint(u + .002) - shape.emitterPoint(u - .002);
        final tangent = axis / math.max(axis.distance, .0001);
        final rx = math.max(box.width * .19, spread);
        final ry = math.max(shape.inset, spread * .72);
        for (var i = 0; i < count; i++) {
          final dx = shape.points[i].dx - center.dx;
          final dy = shape.points[i].dy - center.dy;
          final x = (dx * tangent.dx + dy * tangent.dy) / rx;
          final y = (dy * tangent.dx - dx * tangent.dy) / ry;
          write(i, tint, .07 + .93 * (1 - _smooth(.5 * (x * x + y * y))));
        }
      case AetherBacklightMode.aurora:
        final tones = this.tones();
        for (var i = 0; i < count; i++) {
          final u = ((i / count - t) % 1) * 3;
          final index = u.floor();
          final a = tones[index % 3];
          final b = tones[(index + 1) % 3];
          final f = _smooth(u - index);
          final rgb =
              (_lerpChannel(a >> 16, b >> 16, f) << 16) |
              (_lerpChannel(a >> 8, b >> 8, f) << 8) |
              _lerpChannel(a, b, f);
          write(i, rgb, 1);
        }
      case AetherBacklightMode.progress:
        final feather = (spread * .5 / shape.perimeter).clamp(.01, .10);
        for (var i = 0; i < count; i++) {
          write(i, tint, _progress(i / count, feather));
        }
      default:
        colors.fillRange(0, count, 0xff000000 | tint);
        sourceAlpha?.fillRange(0, count, 1);
    }

    final rows = mesh.distances.length;
    if (sourceAlpha == null) {
      for (var row = 1; row < rows; row++) {
        colors.setRange(row * count, (row + 1) * count, colors);
      }
    } else {
      // Work backwards so the first row can supply unattenuated RGB.
      for (var row = rows - 1; row >= 0; row--) {
        final gain = 255 * flux.at(mesh.distances[row]);
        for (var i = 0; i < count; i++) {
          final alpha = (sourceAlpha[i] * gain).round().clamp(0, 255);
          colors[row * count + i] = (colors[i] & 0xffffff) | (alpha << 24);
        }
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final layoutRect = (Offset.zero & size).deflate(pad);
    final inflate = surface.inflateResolver?.call() ?? 0.0;
    final rect = layoutRect.inflate(inflate);
    if (rect.shortestSide < .01 ||
        rect.isEmpty ||
        color.a == 0 ||
        fade.value <= 0) {
      return;
    }
    final customPath = surface.pathBuilder;
    final RRect box;
    final _Contour shape;
    if (customPath != null) {
      final resolved = pathGeometry(rect.size, customPath, surface.pathKey);
      if (resolved == null) return;
      shape = resolved;
      box = shape.box;
    } else {
      final radius = surface.radiusResolver?.call() ?? surface.borderRadius;
      box = radius.toRRect(Offset.zero & rect.size).scaleRadii();
      shape = geometry(box, surface.superellipse);
    }
    final short = rect.shortestSide;
    final circularIcon =
        customPath == null &&
        short <= 56 &&
        box.longestSide <= short * 1.1 &&
        box.tlRadiusX >= short * .40 &&
        box.trRadiusX >= short * .40 &&
        box.blRadiusX >= short * .40 &&
        box.brRadiusX >= short * .40;
    var spread = math.min(style.spread, short * (circularIcon ? .36 : .65));
    if (spread <= 0) return;
    var power = color.a * style.intensity * fade.value;
    if (circularIcon) {
      power *= .85;
    }
    if (!surface.opaqueSurface) {
      spread *= .78;
      power *= .86;
    }
    if (reduced) {
      spread = math.min(3.0, spread);
      power *= .75;
    }
    final t = phase.value;
    double extent = spread;
    double pulsePhase = -1.0;
    if (mode == AetherBacklightMode.breathe) {
      extent = spread * 1.06;
      final wave = t < .44
          ? .5 - .5 * math.cos(math.pi * t / .44)
          : .5 + .5 * math.cos(math.pi * (t - .44) / .56);
      final breath = math.pow(wave, 1.35).toDouble();
      power *= .10 + .90 * breath;
      spread *= .74 + .32 * breath;
    } else if (mode == AetherBacklightMode.pulse) {
      spread = math.min(spread * 1.35, short * (circularIcon ? .48 : .85));
      extent = spread;
      pulsePhase = t;
    }
    if (power <= 0) return;
    final inner = math.min(
      short * .25,
      surface.opaqueSurface ? 1.25 : math.min(4.0, extent * .55),
    );
    final flux = _Flux(
      spread,
      inner,
      shape.inset,
      power,
      dark,
      pulsePhase: pulsePhase,
    );
    final paint = Paint()
      ..blendMode = dark ? BlendMode.screen : BlendMode.srcOver;
    final program = shader;
    final uniform =
        mode == AetherBacklightMode.solid ||
        mode == AetherBacklightMode.breathe ||
        mode == AetherBacklightMode.pulse;
    final analytic =
        customPath == null &&
        program != null &&
        uniform &&
        !surface.superellipse &&
        box.tlRadiusX == box.tlRadiusY &&
        box.trRadiusX == box.trRadiusY &&
        box.blRadiusX == box.blRadiusY &&
        box.brRadiusX == box.brRadiusY;
    canvas.save();
    canvas.translate(rect.left, rect.top);
    try {
      if (program != null) {
        flux.bind(
          program,
          box,
          analytic ? emitterColor : const Color(0xffffffff),
          !analytic,
        );
        paint.shader = program;
      }
      if (analytic) {
        paint.isAntiAlias = false;
        canvas.drawRect(box.outerRect.inflate(extent), paint);
        return;
      }
      final mesh = shape.mesh(inner, extent, program != null);
      // Reuse the packed buffer. Vertices.raw copies it into the display list.
      _fillMeshColors(shape, mesh, flux, spread);
      final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        mesh.positions,
        colors: mesh.colors,
        indices: mesh.indices,
        textureCoordinates: mesh.uv,
      );
      canvas.drawVertices(vertices, BlendMode.modulate, paint);
      vertices.dispose();
    } finally {
      canvas.restore();
    }
  }

  static bool _pathChanged(
    AetherBacklight oldSurface,
    AetherBacklight surface,
  ) {
    final oldHasPath = oldSurface.pathBuilder != null;
    final newHasPath = surface.pathBuilder != null;
    if (oldHasPath != newHasPath) return true;
    if (!newHasPath) return false;
    if (oldSurface.pathKey != surface.pathKey) return true;
    if (surface.pathKey != null) return false;
    return oldSurface.pathBuilder != surface.pathBuilder;
  }

  @override
  bool shouldRepaint(_BacklightPainter old) =>
      old.style != style ||
      old.mode != mode ||
      old.color != color ||
      old.emitterColor != emitterColor ||
      old.tones != tones ||
      old.dark != dark ||
      old.reduced != reduced ||
      old.shader != shader ||
      old.surface.opaqueSurface != surface.opaqueSurface ||
      old.surface.borderRadius != surface.borderRadius ||
      old.surface.radiusListenable != surface.radiusListenable ||
      old.surface.radiusResolver != surface.radiusResolver ||
      old.surface.inflateResolver != surface.inflateResolver ||
      old.surface.superellipse != surface.superellipse ||
      _pathChanged(old.surface, surface) ||
      old.pad != pad;

  @override
  bool hitTest(Offset position) => false;
}
