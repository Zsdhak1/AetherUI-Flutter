import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '_internal/control_primitives.dart';

enum AetherSkeletonShape { rect, circle, text }

class AetherSkeleton extends StatelessWidget {
  const AetherSkeleton({
    super.key,
    this.width = 120,
    this.height = 16,
    this.shape = AetherSkeletonShape.rect,
    this.active = true,
  });
  final double width, height;
  final AetherSkeletonShape shape;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final shapeTokens = AetherTheme.shapesOf(context);
    final dark = c.scheme.brightness == Brightness.dark;
    final reduced = AetherTheme.motionOf(context).reduceMotion;
    final animating = active && !reduced;
    final base = dark ? c.surfaceContainerHigh : c.surfaceContainerHighest;
    final highlight = dark ? c.surfaceContainerHighest : c.surfaceContainerLow;
    return ControlLoop(
      period: 1440,
      running: active,
      builder: (clock) => CustomPaint(
        size: Size(
          shape == AetherSkeletonShape.circle ? height : width,
          height,
        ),
        painter: ControlPaint([clock], (canvas, s) {
          final box = Offset.zero & s;
          final raw = clock.value < 0.5
              ? clock.value * 2.0
              : (1.0 - clock.value) * 2.0;
          final pulse = animating ? Curves.easeInOutSine.transform(raw) : 0.0;
          if (shape == AetherSkeletonShape.circle) {
            final radius = s.shortestSide / 2;
            canvas.drawCircle(box.center, radius, Paint()..color = base);
            if (pulse > 0.005) {
              canvas.drawCircle(
                box.center,
                radius,
                Paint()
                  ..color = highlight.withValues(alpha: highlight.a * pulse),
              );
            }
          } else {
            final r = shape == AetherSkeletonShape.text
                ? math.min(shapeTokens.sm, s.height / 2)
                : shapeTokens.sm;
            final rrect = RRect.fromRectAndRadius(box, Radius.circular(r));
            canvas.drawRRect(rrect, Paint()..color = base);
            if (pulse > 0.005) {
              canvas.drawRRect(
                rrect,
                Paint()
                  ..color = highlight.withValues(alpha: highlight.a * pulse),
              );
            }
          }
        }),
      ),
    );
  }
}
