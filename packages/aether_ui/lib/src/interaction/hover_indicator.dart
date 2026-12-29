import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../color/palette.dart';
import '../core/motion_effects.dart';
import '../motion/controller.dart';
import '../motion/spring_spec.dart';
import '../theme/theme.dart';
import '../tokens/motion.dart';

/// Configuration and model for hover tone.
@immutable
class AetherHoverTone {
  const AetherHoverTone._(this.color, {this.danger = false});

  /// The standard configuration.
  static const standard = AetherHoverTone._(null);

  /// The destructive configuration.
  static const destructive = AetherHoverTone._(null, danger: true);

  /// Creates a custom [AetherHoverTone].
  const AetherHoverTone.custom(Color this.color) : danger = false;

  /// Optional color override.
  final Color? color;

  /// Whether danger is enabled.
  final bool danger;

  /// Performs resolve.
  Color resolve(AetherColorPalette palette) =>
      color ?? (danger ? palette.danger : palette.onSurface);
}

/// Pointer updates are valid only between [pointerEnter] and [pointerExit].
/// Rectangles are local to the layer. Indices are never used to derive a rect.
class AetherHoverIndicatorController extends ChangeNotifier {
  /// Creates an [AetherHoverIndicatorController].
  AetherHoverIndicatorController({
    AetherMotionScheduler? scheduler,
    AetherSpringSpec? geometrySpec,
    AetherSpringSpec? opacitySpec,
    this.leaveDelay = Duration.zero,
    this.hideOnSelected = false,
  }) : _geometry = List.generate(
         4,
         (_) => AetherSpringController(
           scheduler: scheduler,
           spec: geometrySpec ?? AetherMotionTokens.hoverGeometry,
         ),
       ),
       _opacity = AetherSpringController(
         scheduler: scheduler,
         spec: opacitySpec ?? AetherMotionTokens.hoverOpacity.enter,
       ) {
    for (final spring in [..._geometry, _opacity]) {
      spring.addListener(_changed);
    }
  }

  /// The leave delay configuration.
  final Duration leaveDelay;

  /// Whether hide on selected is enabled.
  final bool hideOnSelected;
  final List<AetherSpringController> _geometry;
  final AetherSpringController _opacity;
  Timer? _leave;
  int _index = -1;
  Rect? _lastRect;
  BorderRadius? _radius;
  AetherHoverTone _tone = AetherHoverTone.standard;
  bool _inside = false,
      _primed = false,
      _keyboard = false,
      _dragging = false,
      _suppressed = false,
      _mutating = false,
      _disposed = false,
      _notifyQueued = false;

  /// The hovered index value.
  int get hoveredIndex => _index;

  /// The last valid rect value.
  Rect? get lastValidRect => _lastRect;

  /// The last valid radius value.
  BorderRadius? get lastValidRadius => _radius;

  /// The last valid tone value.
  AetherHoverTone get lastValidTone => _tone;

  /// Whether pointer inside is active.
  bool get pointerInside => _inside;

  /// Whether primed is active.
  bool get primed => _primed;

  /// Whether keyboard highlight active is active.
  bool get keyboardHighlightActive => _keyboard;

  /// Whether dragging is active.
  bool get dragging => _dragging;

  /// Whether hover suppressed is active.
  bool get hoverSuppressed => _suppressed;

  /// The opacity value.
  double get opacity => _opacity.value.clamp(0, 1);

  /// The velocity x value.
  double get velocityX => _geometry[0].velocity;

  /// The velocity y value.
  double get velocityY => _geometry[1].velocity;

  /// Whether pressed is active.
  bool get pressed => _pressed;
  bool _pressed = false;

  /// Performs set pressed.
  void setPressed(bool value) {
    if (_pressed == value) return;
    _pressed = value;
    notifyListeners();
  }

  /// The rect value.
  Rect? get rect => _lastRect == null
      ? null
      : Rect.fromLTWH(
          _geometry[0].value,
          _geometry[1].value,
          math.max(0, _geometry[2].value),
          math.max(0, _geometry[3].value),
        );

  void _changed() {
    if (!_mutating) notifyListeners();
  }

  set reduceMotion(bool value) {
    if (_reduced == value) return;
    _reduced = value;
    _mutating = true;
    for (final s in _geometry) {
      s.reduceMotion = value;
    }
    _opacity.reduceMotion = value;
    _mutating = false;
    notifyListeners();
  }

  bool _reduced = false;

  /// Sets the hover suppressed value.
  set hoverSuppressed(bool value) {
    if (value == _suppressed) return;
    _suppressed = value;
    if (value) {
      _inside = false;
      if (!_keyboard) {
        _fade();
        return;
      }
    }
    notifyListeners();
  }

  /// Performs pointer enter.
  void pointerEnter() {
    if (_suppressed || _inside) return;
    _inside = true;
    notifyListeners();
  }

  /// Performs pointer exit.
  void pointerExit() {
    if (!_inside) return;
    _inside = false;
    if (!_keyboard) {
      _scheduleLeave();
    } else {
      notifyListeners();
    }
  }

  /// Performs hover.
  void hover(
    int index,
    Rect rect, {
    BorderRadius? radius,
    AetherHoverTone tone = AetherHoverTone.standard,
    bool selected = false,
  }) {
    if (!_inside || _suppressed || _dragging) return;
    if (index < 0 || !rect.isFinite || rect.isEmpty) {
      emptySpace();
      return;
    }
    if (selected && hideOnSelected) {
      _fade();
      return;
    }
    _show(index, rect, radius, tone, keyboard: false);
  }

  /// Performs empty space.
  void emptySpace() {
    if (_inside && !_suppressed && !_keyboard && !_dragging) _scheduleLeave();
  }

  void _scheduleLeave() {
    if (leaveDelay == Duration.zero || !_primed) {
      _fade();
      return;
    }
    _leave ??= Timer(leaveDelay, _fade);
    notifyListeners();
  }

  /// Performs set dragging.
  void setDragging(bool value) {
    if (value == _dragging) return;
    _dragging = value;
    if (value) {
      _fade();
    } else {
      notifyListeners();
    }
  }

  /// Performs set keyboard highlight.
  void setKeyboardHighlight(
    int index,
    Rect rect, {
    BorderRadius? radius,
    AetherHoverTone tone = AetherHoverTone.standard,
  }) {
    if (_dragging) return;
    if (index < 0 || !rect.isFinite || rect.isEmpty) {
      clearKeyboardHighlight();
      return;
    }
    _show(index, rect, radius, tone, keyboard: true);
  }

  /// Performs clear keyboard highlight.
  void clearKeyboardHighlight() {
    if (_keyboard) _fade();
  }

  void _cancelLeave() {
    _leave?.cancel();
    _leave = null;
  }

  void _show(
    int index,
    Rect next,
    BorderRadius? radius,
    AetherHoverTone tone, {
    required bool keyboard,
  }) {
    _cancelLeave();
    if (_primed &&
        _index == index &&
        _lastRect == next &&
        _keyboard == keyboard &&
        _radius == radius &&
        _tone == tone) {
      return;
    }
    _mutating = true;
    _keyboard = keyboard;
    _index = index;
    _lastRect = next;
    _radius = radius;
    _tone = tone;
    final values = [next.left, next.top, next.width, next.height];
    for (var i = 0; i < 4; i++) {
      final s = _geometry[i];
      if (_primed) {
        s.animateTo(values[i]);
      } else {
        s.snapTo(values[i]);
      }
    }
    _primed = true;
    _opacity.animateTo(1);
    _mutating = false;
    notifyListeners();
  }

  void _fade() {
    _cancelLeave();
    _mutating = true;
    _index = -1;
    _primed = false;
    _keyboard = false;
    // Freeze the displayed geometry even if the last glide is unfinished.
    // Keep the semantic destination, corner radii and tone intact.
    for (final s in _geometry) {
      if (s.isAnimating) s.snapTo(s.value);
    }
    _opacity.animateTo(0);
    _mutating = false;
    notifyListeners();
  }

  void _scheduleDeferredNotify() {
    if (_disposed || _notifyQueued) return;
    _notifyQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notifyQueued = false;
      if (!_disposed) notifyListeners();
    });
  }

  void _syncFromTheme({
    required bool hoverSuppressed,
    required bool reduceMotion,
  }) {
    var changed = false;
    _mutating = true;
    if (_reduced != reduceMotion) {
      _reduced = reduceMotion;
      for (final s in _geometry) {
        s.reduceMotion = reduceMotion;
      }
      _opacity.reduceMotion = reduceMotion;
      changed = true;
    }
    if (_suppressed != hoverSuppressed) {
      _suppressed = hoverSuppressed;
      changed = true;
      if (hoverSuppressed) {
        _inside = false;
        if (!_keyboard) {
          _cancelLeave();
          _index = -1;
          _primed = false;
          _keyboard = false;
          for (final s in _geometry) {
            if (s.isAnimating) s.snapTo(s.value);
          }
          _opacity.animateTo(0);
        }
      }
    }
    _mutating = false;
    if (changed) _scheduleDeferredNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelLeave();
    for (final s in _geometry) {
      s.dispose();
    }
    _opacity.dispose();
    super.dispose();
  }
}

/// An Aether hover indicator layer widget.
class AetherHoverIndicatorLayer extends StatefulWidget {
  /// Creates an [AetherHoverIndicatorLayer].
  const AetherHoverIndicatorLayer({
    super.key,
    required this.controller,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    this.alpha = .08,
    this.lightAlpha,
    this.darkAlpha,
    this.pressLightAlpha,
    this.pressDarkAlpha,
    this.dangerAlpha,
    this.enterScale = 1.0,
    this.pressScale = 1.0,
    this.velocityStretchX = 0.0,
    this.velocityStretchY = 0.0,
    this.velocityDivisor = 220.0,
    this.scaleEnterDuration = const Duration(milliseconds: 160),
    this.scalePressDuration = const Duration(milliseconds: 40),
    this.opacityEnterDuration,
    this.opacityPressDuration,
    this.colorOverride,
  }) : assert(alpha >= 0 && alpha <= 1);

  /// Optional controller managing this widget.
  final AetherHoverIndicatorController controller;

  /// Corner radius geometry.
  final BorderRadius borderRadius;

  /// The alpha configuration.
  final double alpha;

  /// The light alpha configuration.
  final double? lightAlpha,
      /// The dark alpha configuration.
      darkAlpha,
      /// The press light alpha configuration.
      pressLightAlpha,
      /// The press dark alpha configuration.
      pressDarkAlpha,
      /// The danger alpha configuration.
      dangerAlpha;

  /// The enter scale configuration.
  final double enterScale, pressScale, velocityStretchX, velocityStretchY;

  /// The velocity divisor configuration.
  final double velocityDivisor;

  /// The scale enter duration configuration.
  final Duration scaleEnterDuration, scalePressDuration;

  /// The opacity enter duration configuration.
  final Duration? opacityEnterDuration, opacityPressDuration;

  /// The color override configuration.
  final Color? colorOverride;

  @override
  State<AetherHoverIndicatorLayer> createState() =>
      _AetherHoverIndicatorLayerState();
}

class _AetherHoverIndicatorLayerState extends State<AetherHoverIndicatorLayer> {
  final _scale = AetherTimedScalar(1.0);
  final _pressFade = AetherTimedScalar(0.0);
  bool _primed = false;

  void _sync() {
    final c = widget.controller;
    final active = c.primed;
    final pressed = active && c.pressed;
    final targetScale = active
        ? (pressed ? widget.pressScale : 1.0)
        : widget.enterScale;
    final targetPress = pressed ? 1.0 : 0.0;
    if (!_primed) {
      _primed = true;
      _scale.snapTo(targetScale);
      _pressFade.snapTo(targetPress);
      return;
    }
    _scale.animateTo(
      targetScale,
      duration: pressed ? widget.scalePressDuration : widget.scaleEnterDuration,
    );
    _pressFade.animateTo(
      targetPress,
      duration: pressed
          ? (widget.opacityPressDuration ?? widget.scalePressDuration)
          : (widget.opacityEnterDuration ?? const Duration(milliseconds: 140)),
    );
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
  }

  @override
  void didUpdateWidget(AetherHoverIndicatorLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_sync);
      widget.controller.addListener(_sync);
      _primed = false;
    }
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    _scale.reduceMotion = reduce;
    _pressFade.reduceMotion = reduce;
    _sync();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    _scale.dispose();
    _pressFade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    c._syncFromTheme(
      hoverSuppressed: AetherTheme.modalityOf(context).hoverSuppressed,
      reduceMotion: reduce,
    );
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _IndicatorPaint(
            c,
            _scale,
            _pressFade,
            AetherTheme.colorsOf(context),
            widget.borderRadius,
            widget.alpha,
            lightAlpha: widget.lightAlpha,
            darkAlpha: widget.darkAlpha,
            pressLightAlpha: widget.pressLightAlpha,
            pressDarkAlpha: widget.pressDarkAlpha,
            dangerAlpha: widget.dangerAlpha,
            velocityStretchX: widget.velocityStretchX,
            velocityStretchY: widget.velocityStretchY,
            velocityDivisor: widget.velocityDivisor,
            colorOverride: widget.colorOverride,
            reduceMotion: reduce,
          ),
        ),
      ),
    );
  }
}

class _IndicatorPaint extends CustomPainter {
  _IndicatorPaint(
    this.controller,
    this.scale,
    this.pressFade,
    this.colors,
    this.radius,
    this.alpha, {
    this.lightAlpha,
    this.darkAlpha,
    this.pressLightAlpha,
    this.pressDarkAlpha,
    this.dangerAlpha,
    this.velocityStretchX = 0,
    this.velocityStretchY = 0,
    this.velocityDivisor = 220,
    this.colorOverride,
    this.reduceMotion = false,
  }) : super(repaint: Listenable.merge([controller, scale, pressFade]));
  final AetherHoverIndicatorController controller;
  final AetherTimedScalar scale, pressFade;
  final AetherColorPalette colors;
  final BorderRadius radius;
  final double alpha, velocityStretchX, velocityStretchY, velocityDivisor;
  final double? lightAlpha,
      darkAlpha,
      pressLightAlpha,
      pressDarkAlpha,
      dangerAlpha;
  final Color? colorOverride;
  final bool reduceMotion;
  @override
  void paint(Canvas canvas, Size size) {
    final opacity = controller.opacity;
    if (opacity <= .0001) return;
    final rect = controller.rect;
    if (rect == null || rect.isEmpty) return;
    final dark = colors.scheme.brightness == Brightness.dark;
    final tone = controller.lastValidTone;
    final color = colorOverride ?? tone.resolve(colors);
    final baseAlpha = tone.danger && dangerAlpha != null
        ? dangerAlpha!
        : dark
        ? (darkAlpha ?? alpha)
        : (lightAlpha ?? alpha);
    final pressAlpha = dark
        ? (pressDarkAlpha ?? baseAlpha)
        : (pressLightAlpha ?? baseAlpha);
    final effectiveAlpha =
        baseAlpha + (pressAlpha - baseAlpha) * pressFade.value.clamp(0.0, 1.0);
    final vx = reduceMotion || velocityDivisor <= 0
        ? 0.0
        : (controller.velocityX.abs() / velocityDivisor).clamp(0.0, 1.0);
    final vy = reduceMotion || velocityDivisor <= 0
        ? 0.0
        : (controller.velocityY.abs() / velocityDivisor).clamp(0.0, 1.0);
    final velNorm = math.max(vx, vy);
    final s = scale.value;
    final sx = s * (1.0 + velNorm * velocityStretchX);
    final sy = s * (1.0 + velNorm * velocityStretchY);
    final drawRect = (sx == 1.0 && sy == 1.0)
        ? rect
        : Rect.fromCenter(
            center: rect.center,
            width: rect.width * sx,
            height: rect.height * sy,
          );
    canvas.drawRRect(
      (controller.lastValidRadius ?? radius).toRRect(drawRect),
      Paint()
        ..color = color.withValues(alpha: color.a * effectiveAlpha * opacity),
    );
  }

  @override
  bool shouldRepaint(_IndicatorPaint old) =>
      controller != old.controller ||
      colors != old.colors ||
      radius != old.radius ||
      alpha != old.alpha ||
      lightAlpha != old.lightAlpha ||
      darkAlpha != old.darkAlpha ||
      pressLightAlpha != old.pressLightAlpha ||
      pressDarkAlpha != old.pressDarkAlpha ||
      dangerAlpha != old.dangerAlpha ||
      velocityStretchX != old.velocityStretchX ||
      velocityStretchY != old.velocityStretchY ||
      velocityDivisor != old.velocityDivisor ||
      colorOverride != old.colorOverride ||
      reduceMotion != old.reduceMotion;
}
