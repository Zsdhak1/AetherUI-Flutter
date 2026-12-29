import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/motion_effects.dart';

class ToastMotionSync {
  double swipeX = 0.0;
  double hoverY = 0.0;
  double swipeFade = 1.0;
  double swipeRotationDeg = 0.0;
  final notifier = ValueNotifier<int>(0);
  void emit() => notifier.value++;
  void dispose() => notifier.dispose();
}

class ToastOverlayPainter extends CustomPainter {
  ToastOverlayPainter({
    required Listenable listenable,
    required this.borderRadius,
    required this.accentColor,
    required this.lineWidth,
    required this.pointerPos,
    required this.sheenOpacity,
    required this.borderOpacity,
    required this.showCountdown,
    required this.countdownFraction,
    required this.countdownOpacity,
    required this.decorative,
  }) : super(repaint: listenable);

  final BorderRadius borderRadius;
  final Color accentColor;
  final double lineWidth;
  final Offset Function() pointerPos;
  final AetherTimedScalar sheenOpacity, borderOpacity, countdownOpacity;
  final bool showCountdown, decorative;
  final ValueNotifier<double> countdownFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Cursor-following specular sheen (exact Qt specular_glow.png profile).
    final sheen = sheenOpacity.value;
    if (decorative && sheen > 0.002) {
      drawAetherSpecularGlow(
        canvas,
        rect,
        borderRadius,
        center: pointerPos(),
        radius: math.max(110.0, size.width * 0.325),
        opacity: sheen,
      );
    }
    // Countdown bar at bottom edge.
    if (showCountdown) {
      final frac = countdownFraction.value.clamp(0.0, 1.0);
      final barW = math.max(0.0, (size.width - 16.0) * frac);
      if (barW > 0.5) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(8.0, size.height - 5.0, barW, 2.5),
            const Radius.circular(1.25),
          ),
          Paint()
            ..color = accentColor.withValues(
              alpha: accentColor.a * countdownOpacity.value,
            ),
        );
      }
    }
    // Subtle hover-brightened border overlay.
    final bAlpha = borderOpacity.value;
    if (bAlpha > 0.002) {
      final rrect = borderRadius.toRRect(rect).deflate(lineWidth / 2);
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = lineWidth
          ..color = accentColor.withValues(alpha: accentColor.a * bAlpha),
      );
    }
  }

  @override
  bool shouldRepaint(ToastOverlayPainter old) => true;
}

class ToastBannerTransform extends StatelessWidget {
  const ToastBannerTransform({
    super.key,
    required this.listenable,
    required this.managedByQueue,
    required this.reduced,
    required this.effectiveOpen,
    required this.enterDirection,
    required this.openSpringValue,
    required this.hoverYValue,
    required this.swipeX,
    required this.swipeFade,
    required this.swipeRotationDeg,
    required this.child,
  });

  final Listenable listenable;
  final bool managedByQueue, reduced, effectiveOpen;
  final int enterDirection;
  final double Function() openSpringValue,
      hoverYValue,
      swipeX,
      swipeFade,
      swipeRotationDeg;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: listenable,
      child: child,
      builder: (_, child) {
        final openVal = managedByQueue
            ? 1.0
            : (reduced ? (effectiveOpen ? 1.0 : 0.0) : openSpringValue());
        final openClamped = openVal.clamp(0.0, 1.0);
        if (!managedByQueue && !effectiveOpen && openClamped <= 0.005) {
          return const SizedBox.shrink();
        }
        final baseOpacity = managedByQueue
            ? 1.0
            : (effectiveOpen
                  ? math.min(1.0, openClamped * 1.25)
                  : math.pow(openClamped, 1.6).toDouble());
        final opacity = (baseOpacity * swipeFade()).clamp(0.0, 1.0);
        final enterY = managedByQueue
            ? 0.0
            : (1.0 - openVal) * (enterDirection * 14.0);
        final scale = managedByQueue ? 1.0 : (0.94 + 0.06 * openVal);
        final angleRad = swipeRotationDeg() * math.pi / 180.0;
        return IgnorePointer(
          ignoring: !effectiveOpen,
          child: Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(swipeX(), enterY + hoverYValue()),
              child: Transform.rotate(
                angle: angleRad,
                child: Transform.scale(scale: scale, child: child),
              ),
            ),
          ),
        );
      },
    );
  }
}
