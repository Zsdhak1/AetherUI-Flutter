import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../rendering/runtime_shader.dart';
import '../theme/theme.dart';

/// An Aether elevation shadow widget.
class AetherElevationShadow extends StatefulWidget {
  /// Creates an [AetherElevationShadow].
  const AetherElevationShadow({
    super.key,
    this.elevation = 1,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
    this.shadowColor,
    this.blur,
    this.spread = 0,
    this.offset,
    this.forceFallback = false,
    this.child,
  }) : assert(blur == null || blur >= 0);

  /// The elevation configuration.
  final int elevation;

  /// Corner radius geometry.
  final BorderRadius borderRadius;

  /// The shadow color configuration.
  final Color? shadowColor;

  /// The blur configuration.
  final double? blur;

  /// The spread configuration.
  final double spread;

  /// Override the key shadow's offset. Ambient stays at (0, 1).
  final Offset? offset;

  /// Whether force fallback is enabled.
  final bool forceFallback;

  /// The child widget below this widget in the tree.
  final Widget? child;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IntProperty('elevation', elevation, defaultValue: 1));
    properties.add(
      DiagnosticsProperty<BorderRadius>('borderRadius', borderRadius),
    );
    properties.add(
      ColorProperty('shadowColor', shadowColor, defaultValue: null),
    );
    properties.add(DoubleProperty('blur', blur, defaultValue: null));
    properties.add(DoubleProperty('spread', spread, defaultValue: 0));
    properties.add(
      FlagProperty(
        'forceFallback',
        value: forceFallback,
        ifTrue: 'canvas fallback',
        defaultValue: false,
      ),
    );
  }

  @override
  State<AetherElevationShadow> createState() => _ElevationState();
}

class _ElevationState extends State<AetherElevationShadow> with RuntimeShader {
  @override
  Widget build(BuildContext context) {
    final layers = AetherTheme.elevationOf(context).shadows(
      widget.elevation.clamp(0, 4),
      color: widget.shadowColor ?? AetherTheme.colorsOf(context).shadow,
      keyBlur: widget.blur,
    );
    CustomPainter? painter;
    if (layers.isNotEmpty) {
      final key = layers.first.copyWith(
        offset: widget.offset,
        spreadRadius: widget.spread,
      );
      final shader = shaderFor(
        'aether_elevation_shadow',
        forceFallback: widget.forceFallback,
      );
      painter = shader == null
          ? AetherShadowFallbackPainter(key, layers.last, widget.borderRadius)
          : AetherShadowShaderPainter(
              shader,
              key,
              layers.last,
              widget.borderRadius,
            );
    }
    return CustomPaint(
      size: Size.infinite,
      painter: painter,
      child: widget.child,
    );
  }
}

/// Custom painter rendering shadow fallback painter.
class AetherShadowFallbackPainter extends CustomPainter {
  /// Creates an [AetherShadowFallbackPainter].
  const AetherShadowFallbackPainter(
    this.keyShadow,
    this.ambientShadow,
    this.radius,
  );

  /// The key shadow configuration.
  final BoxShadow keyShadow, ambientShadow;

  /// The radius configuration.
  final BorderRadius radius;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final box = radius.toRRect(Offset.zero & size);
    void layer(BoxShadow shadow) {
      final rect = box.inflate(shadow.spreadRadius).shift(shadow.offset);
      if (rect.isEmpty) return;
      final paint = Paint()
        ..color = shadow.color
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          math.max(.35, shadow.blurRadius * .5),
        );
      canvas.drawRRect(rect, paint);
    }

    layer(ambientShadow);
    layer(keyShadow);
  }

  @override
  bool shouldRepaint(AetherShadowFallbackPainter old) =>
      old.keyShadow != keyShadow ||
      old.ambientShadow != ambientShadow ||
      old.radius != radius;
  @override
  bool? hitTest(Offset position) => false;
}

/// Configuration and model for shadow shader painter.
class AetherShadowShaderPainter extends AetherShadowFallbackPainter {
  /// Creates an [AetherShadowShaderPainter].
  const AetherShadowShaderPainter(
    this.shader,
    super.keyShadow,
    super.ambientShadow,
    super.radius,
  );

  /// The shader configuration.
  final FragmentShader shader;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final offset = keyShadow.offset;
    final pad =
        (math.max(keyShadow.blurRadius, ambientShadow.blurRadius) * 2.2 +
                offset.dx.abs() +
                offset.dy.abs() +
                math.max(0, keyShadow.spreadRadius) +
                4)
            .ceilToDouble();
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, offset.dx)
      ..setFloat(3, offset.dy)
      ..setFloat(4, radius.topRight.x)
      ..setFloat(5, radius.bottomRight.x)
      ..setFloat(6, radius.topLeft.x)
      ..setFloat(7, radius.bottomLeft.x)
      ..setColor(8, keyShadow.color)
      ..setColor(12, ambientShadow.color)
      ..setFloat(16, keyShadow.blurRadius)
      ..setFloat(17, keyShadow.spreadRadius)
      ..setFloat(18, ambientShadow.blurRadius)
      ..setFloat(19, ambientShadow.offset.dy)
      ..setFloat(20, pad);
    canvas.drawRect(
      (Offset.zero & size).inflate(pad),
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(AetherShadowFallbackPainter old) =>
      old is! AetherShadowShaderPainter ||
      old.shader != shader ||
      super.shouldRepaint(old);
}
