import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../input/haptics.dart';
import '../input/modality.dart';
import '../theme/theme.dart';

const double _kMinAccessibleHitSize = 24.0;

/// No layout padding. Ancestors must still admit hits in the expanded region.
class AetherTouchHitArea extends StatefulWidget {
  const AetherTouchHitArea({
    super.key,
    required this.child,
    this.minHitSize,
    this.onTap,
    this.onLongPress,
    this.onHover,
    this.onPressedChanged,
    this.hapticStyle,
    this.haptics,
    this.showDebugBounds = false,
    this.semanticLabel,
    this.semanticHint,
    this.semanticButton,
    this.semanticEnabled,
    this.excludeSemantics = false,
  });
  final Widget child;
  final double? minHitSize;
  final VoidCallback? onTap, onLongPress;
  final ValueChanged<bool>? onHover, onPressedChanged;
  final AetherHapticStyle? hapticStyle;
  final AetherHaptics? haptics;
  final bool showDebugBounds;
  final String? semanticLabel, semanticHint;
  final bool? semanticButton, semanticEnabled;
  final bool excludeSemantics;

  @override
  State<AetherTouchHitArea> createState() => _HitState();
}

class _HitState extends State<AetherTouchHitArea> {
  bool _hovered = false;
  bool _pressed = false;
  void _setHover(bool value) {
    if (value == _hovered) return;
    _hovered = value;
    widget.onHover?.call(value);
  }

  void _setPressed(bool value) {
    if (value == _pressed) return;
    _pressed = value;
    widget.onPressedChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final suppressed = AetherTheme.modalityOf(context).hoverSuppressed;
    final input = AetherTheme.inputOf(context);
    final style = widget.hapticStyle;
    final hasCallbacks = widget.onTap != null || widget.onLongPress != null;
    final enabled = hasCallbacks && (widget.semanticEnabled ?? true);
    final hasSemantics =
        widget.semanticLabel != null ||
        widget.semanticHint != null ||
        widget.semanticButton != null ||
        widget.semanticEnabled != null ||
        widget.excludeSemantics;
    if ((suppressed || !enabled) && _hovered) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _setHover(false);
      });
    }
    if (!enabled && _pressed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _setPressed(false);
      });
    }
    Widget content = MouseRegion(
      cursor: enabled && !suppressed
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      opaque: enabled,
      onEnter: enabled ? (_) => _setHover(!input.hoverSuppressed) : null,
      onHover: enabled
          ? (e) {
              input.handlePointer(e);
              _setHover(!input.hoverSuppressed);
            }
          : null,
      onExit: (_) => _setHover(false),
      child: Listener(
        onPointerDown: enabled
            ? (_) {
                _setPressed(true);
                if (style != null) {
                  unawaited(
                    (widget.haptics ?? AetherHaptics.shared).trigger(style),
                  );
                }
              }
            : null,
        onPointerUp: enabled ? (_) => _setPressed(false) : null,
        onPointerCancel: enabled ? (_) => _setPressed(false) : null,
        child: GestureDetector(
          excludeFromSemantics: hasSemantics && hasCallbacks,
          behavior: enabled
              ? HitTestBehavior.opaque
              : HitTestBehavior.deferToChild,
          onTap: enabled ? widget.onTap : null,
          onLongPress: enabled ? widget.onLongPress : null,
          child: widget.child,
        ),
      ),
    );
    if (hasSemantics) {
      final semEnabled = widget.semanticEnabled ?? (hasCallbacks ? true : null);
      content = Semantics(
        label: widget.semanticLabel,
        hint: widget.semanticHint,
        button: widget.semanticButton ?? (hasCallbacks ? true : null),
        enabled: semEnabled,
        onTap: enabled ? widget.onTap : null,
        onLongPress: enabled ? widget.onLongPress : null,
        excludeSemantics: widget.excludeSemantics,
        child: content,
      );
    }
    return _Bounds(
      minimum: math.max(
        _kMinAccessibleHitSize,
        widget.minHitSize ?? AetherTheme.metricsOf(context).touchTargetMin,
      ),
      debugColor: widget.showDebugBounds
          ? AetherTheme.colorsOf(context).primary
          : null,
      child: content,
    );
  }
}

class _Bounds extends SingleChildRenderObjectWidget {
  const _Bounds({
    required this.minimum,
    required this.debugColor,
    required super.child,
  });
  final double minimum;
  final Color? debugColor;
  @override
  _HitBox createRenderObject(BuildContext context) =>
      _HitBox(minimum, debugColor);
  @override
  void updateRenderObject(BuildContext context, _HitBox renderObject) {
    if (renderObject.minimum != minimum ||
        renderObject.debugColor != debugColor) {
      renderObject
        ..minimum = minimum
        ..debugColor = debugColor
        ..markNeedsPaint()
        ..markNeedsSemanticsUpdate();
    }
  }
}

class _HitBox extends RenderProxyBox {
  _HitBox(this.minimum, this.debugColor);
  double minimum;
  Color? debugColor;
  Rect get bounds => Rect.fromCenter(
    center: size.center(Offset.zero),
    width: math.max(minimum, size.width),
    height: math.max(minimum, size.height),
  );
  @override
  Rect get semanticBounds => bounds;
  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
  }

  @override
  Rect get paintBounds => debugColor == null ? super.paintBounds : bounds;
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (size.contains(position)) {
      return super.hitTest(result, position: position);
    }
    if (!bounds.contains(position) || size.isEmpty) return false;
    final clamped = Offset(
      position.dx.clamp(0.01, math.max(0.01, size.width - 0.01)),
      position.dy.clamp(0.01, math.max(0.01, size.height - 0.01)),
    );
    return result.addWithPaintOffset(
      offset: position - clamped,
      position: position,
      hitTest: (result, local) => hitTestChildren(result, position: local),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (debugColor case final color?) {
      final rect = RRect.fromRectAndRadius(
        bounds.shift(offset),
        const Radius.circular(8),
      );
      context.canvas
        ..drawRRect(rect, Paint()..color = color.withValues(alpha: .12))
        ..drawRRect(
          rect.deflate(.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = color.withValues(alpha: .72),
        );
    }
  }
}
