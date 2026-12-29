import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../color/palette.dart';
import '../controls/controls.dart' show AetherTone;
import '../motion/viewport_activity.dart';
import '../rendering/runtime_shader.dart';
import '../theme/theme.dart';
import '_internal/backlight_painter.dart';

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
/// when [child] is null. The hidden emitter follows the live surface shape.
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
  BacklightContour? _contour;
  ValueNotifier<double>? _phase;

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

  BacklightContour _geometry(RRect box, bool superellipse) {
    final old = _contour;
    if (old != null && old.box == box && old.superellipse == superellipse) {
      return old;
    }
    return _contour = BacklightContour(box, superellipse);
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
      light = IgnorePointer(
        child: AetherViewportActivity(
          pauseAnimationsWhenHidden: widget.pauseAnimationsWhenHidden,
          onChanged: _onViewportChanged,
          child: CustomPaint(
            size: Size.infinite,
            painter: BacklightPainter(
              fade: _fade!,
              phase: _phase ??= ValueNotifier<double>(0),
              style: style,
              mode: effectiveMode,
              color: style.resolveColor(colors),
              dark: colors.scheme.brightness == Brightness.dark,
              reduced: reduced,
              shader: shader,
              geometry: _geometry,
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
