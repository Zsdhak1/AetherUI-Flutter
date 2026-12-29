import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';

AetherSpringController mobileSpring([double value = 0]) =>
    AetherSpringController(value: value, spec: AetherSpringSpec.sheetSmooth);
void mobileTick([AetherHapticStyle style = AetherHapticStyle.selection]) =>
    unawaited(AetherHaptics.shared.trigger(style));

/// Deliver only the unconsumed part of a downward scroll. Ignore ballistic
/// overscroll and horizontal descendants, which must keep their own arena.
class MobileTopPull extends StatelessWidget {
  const MobileTopPull({
    super.key,
    required this.child,
    required this.pull,
    required this.end,
    required this.cancel,
  });
  final Widget child;
  final ValueChanged<double> pull;
  final VoidCallback end, cancel;
  @override
  Widget build(BuildContext context) => Listener(
    onPointerUp: (_) => end(),
    onPointerCancel: (_) => cancel(),
    child: NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.depth != 0 || n.metrics.axisDirection != AxisDirection.down) {
          return false;
        }
        if (n is OverscrollNotification &&
            n.dragDetails != null &&
            n.overscroll < 0) {
          pull(-n.overscroll);
        }
        if (n is ScrollUpdateNotification && n.dragDetails != null) {
          final delta = n.scrollDelta ?? 0;
          final extent = n.metrics.pixels - n.metrics.minScrollExtent;
          if (extent < 0 && delta < 0) pull(math.min(-extent, -delta));
          if (delta > 0) pull(-delta);
        }
        return false;
      },
      child: child,
    ),
  );
}

AetherSpringSpec mobileSpec(double k, double z) =>
    AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: k,
      dampingRatio: z,
    );

class MobileTimedStateLayer extends StatefulWidget {
  const MobileTimedStateLayer({
    super.key,
    this.hovered = false,
    this.pressed = false,
    required this.color,
    this.borderRadius = BorderRadius.zero,
    this.child,
  });
  final bool hovered, pressed;
  final Color color;
  final BorderRadius borderRadius;
  final Widget? child;
  @override
  State<MobileTimedStateLayer> createState() => _MobileTimedStateLayerState();
}

class _MobileTimedStateLayerState extends State<MobileTimedStateLayer>
    with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
  );
  bool _primed = false;
  bool _reduce = false;
  bool _hoverSuppressed = false;

  void _sync() {
    final target = widget.pressed
        ? 0.12
        : (widget.hovered && !_hoverSuppressed)
        ? 0.08
        : 0.0;
    if (!_primed || _reduce) {
      _primed = true;
      _ctrl.value = target;
      return;
    }
    unawaited(
      _ctrl.animateTo(
        target,
        duration: Duration(milliseconds: widget.pressed ? 60 : 120),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = AetherTheme.motionOf(context).reduceMotion;
    _hoverSuppressed = AetherTheme.modalityOf(context).hoverSuppressed;
    _sync();
  }

  @override
  void didUpdateWidget(MobileTimedStateLayer old) {
    super.didUpdateWidget(old);
    if (old.hovered != widget.hovered || old.pressed != widget.pressed) {
      _sync();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _MobileTimedLayerPainter(
      _ctrl,
      widget.color,
      widget.borderRadius,
    ),
    child: widget.child,
  );
}

class _MobileTimedLayerPainter extends CustomPainter {
  _MobileTimedLayerPainter(this.opacity, this.color, this.radius)
    : super(repaint: opacity);
  final Animation<double> opacity;
  final Color color;
  final BorderRadius radius;
  @override
  void paint(Canvas canvas, Size size) {
    final a = opacity.value.clamp(0.0, 0.16);
    if (a <= 0.0005 || color.a <= 0) return;
    canvas.drawRRect(
      radius.toRRect(Offset.zero & size),
      Paint()..color = color.withValues(alpha: color.a * a),
    );
  }

  @override
  bool shouldRepaint(_MobileTimedLayerPainter old) =>
      old.color != color || old.radius != radius || old.opacity != opacity;
  @override
  bool? hitTest(Offset position) => false;
}
