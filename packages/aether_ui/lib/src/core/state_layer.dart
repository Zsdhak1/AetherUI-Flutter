import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../motion/controller.dart';
import '../theme/theme.dart';

/// An Aether state layer widget.
class AetherStateLayer extends StatefulWidget {
  /// Creates an [AetherStateLayer].
  const AetherStateLayer({
    super.key,
    this.hovered = false,
    this.selected = false,
    this.pressed = false,
    this.dragging = false,
    this.suppressHoverOnTouch = true,
    this.color,
    this.borderRadius = BorderRadius.zero,
    this.superellipse = false,
    this.path,
    this.child,
  });

  /// Whether hovered is enabled.
  final bool hovered, selected, pressed, dragging, suppressHoverOnTouch;

  /// Optional color override.
  final Color? color;

  /// Corner radius geometry.
  final BorderRadius borderRadius;

  /// Whether superellipse is enabled.
  final bool superellipse;

  /// The path configuration.
  final Path? path;

  /// The child widget below this widget in the tree.
  final Widget? child;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      FlagProperty(
        'hovered',
        value: hovered,
        ifTrue: 'hovered',
        defaultValue: false,
      ),
    );
    properties.add(
      FlagProperty(
        'selected',
        value: selected,
        ifTrue: 'selected',
        defaultValue: false,
      ),
    );
    properties.add(
      FlagProperty(
        'pressed',
        value: pressed,
        ifTrue: 'pressed',
        defaultValue: false,
      ),
    );
    properties.add(
      FlagProperty(
        'dragging',
        value: dragging,
        ifTrue: 'dragging',
        defaultValue: false,
      ),
    );
    properties.add(ColorProperty('color', color, defaultValue: null));
  }

  @override
  State<AetherStateLayer> createState() => _StateLayerState();
}

class _StateLayerState extends State<AetherStateLayer> {
  AetherSpringController? _opacity;

  @override
  Widget build(BuildContext context) {
    final hover =
        widget.hovered &&
        (!widget.suppressHoverOnTouch ||
            !AetherTheme.modalityOf(context).hoverSuppressed);
    final target = widget.dragging
        ? .16
        : widget.pressed
        ? .12
        : hover || widget.selected
        ? .08
        : 0.0;
    final opacity = _opacity ??= AetherSpringController(value: target);
    opacity
      ..reduceMotion = AetherTheme.motionOf(context).reduceMotion
      ..animateTo(target);
    return CustomPaint(
      size: Size.infinite,
      foregroundPainter: _LayerPaint(
        opacity,
        widget.color ?? AetherTheme.colorsOf(context).onSurface,
        widget.borderRadius,
        widget.superellipse,
        widget.path,
      ),
      child: widget.child,
    );
  }

  @override
  void dispose() {
    _opacity?.dispose();
    super.dispose();
  }
}

class _LayerPaint extends CustomPainter {
  _LayerPaint(
    this.opacity,
    this.color,
    this.radius,
    this.superellipse,
    this.path,
  ) : super(repaint: opacity);
  final AetherSpringController opacity;
  final Color color;
  final BorderRadius radius;
  final bool superellipse;
  final Path? path;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity.value <= 0) return;
    final paint = Paint()
      ..color = color.withValues(alpha: color.a * opacity.value.clamp(0, .16));
    if (path != null) {
      canvas.drawPath(path!, paint);
    } else if (superellipse) {
      canvas.drawRSuperellipse(
        radius.toRSuperellipse(Offset.zero & size),
        paint,
      );
    } else {
      canvas.drawRRect(radius.toRRect(Offset.zero & size), paint);
    }
  }

  @override
  bool shouldRepaint(_LayerPaint old) =>
      old.color != color ||
      old.radius != radius ||
      old.superellipse != superellipse ||
      old.path != path ||
      old.opacity != opacity;
  @override
  bool? hitTest(Offset position) => false;
}
