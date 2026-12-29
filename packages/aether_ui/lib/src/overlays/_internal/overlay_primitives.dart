import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../core/motion_effects.dart';

AetherSpringSpec overlaySpringSpec(double k, double z) =>
    AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: k,
      dampingRatio: z,
    );

/// Exact Qt/QML `StateLayer.qml` opacity timing (60 ms press / 120 ms release,
/// `OutCubic`) without underdamped overshoot.
class OverlayTimedStateLayer extends StatefulWidget {
  const OverlayTimedStateLayer({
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
  State<OverlayTimedStateLayer> createState() => _TimedStateLayerState();
}

class _TimedStateLayerState extends State<OverlayTimedStateLayer> {
  final _opacity = AetherTimedScalar(0.0);
  bool _primed = false;
  bool _hoverSuppressed = false;
  bool _reduceMotion = false;

  void _sync() {
    final target = widget.pressed
        ? 0.12
        : (widget.hovered && !_hoverSuppressed)
        ? 0.08
        : 0.0;
    _opacity.reduceMotion = _reduceMotion;
    if (!_primed) {
      _primed = true;
      _opacity.snapTo(target);
      return;
    }
    _opacity.animateTo(
      target,
      duration: Duration(milliseconds: widget.pressed ? 60 : 120),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hoverSuppressed = AetherTheme.modalityOf(context).hoverSuppressed;
    _reduceMotion = AetherTheme.motionOf(context).reduceMotion;
    _sync();
  }

  @override
  void didUpdateWidget(OverlayTimedStateLayer old) {
    super.didUpdateWidget(old);
    if (old.pressed != widget.pressed || old.hovered != widget.hovered) {
      _sync();
    }
  }

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      foregroundPainter: _TimedStateLayerPainter(
        _opacity,
        widget.color,
        widget.borderRadius,
      ),
      child: widget.child,
    );
  }
}

class _TimedStateLayerPainter extends CustomPainter {
  _TimedStateLayerPainter(this.opacity, this.color, this.radius)
    : super(repaint: opacity);
  final AetherTimedScalar opacity;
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
  bool shouldRepaint(_TimedStateLayerPainter old) =>
      old.opacity != opacity || old.color != color || old.radius != radius;

  @override
  bool? hitTest(Offset position) => false;
}

class OverlayActions extends StatefulWidget {
  const OverlayActions(
    this.handle,
    this.destructive,
    this.loading,
    this.accept,
    this.cancel,
    this.onAccept,
    this.onCancel, {
    super.key,
    this.onBusyChanged,
    this.onWillAccept,
    this.onWillCancel,
  });
  final AetherOverlayController handle;
  final bool destructive, loading;
  final String accept, cancel;
  final FutureOr<void> Function()? onAccept;
  final VoidCallback? onCancel;
  final ValueChanged<bool>? onBusyChanged;
  final VoidCallback? onWillAccept, onWillCancel;
  @override
  State<OverlayActions> createState() => _ActionsState();
}

class _ActionsState extends State<OverlayActions> {
  bool waiting = false;
  Future<void> submit() async {
    if (waiting || widget.loading) return;
    widget.onWillAccept?.call();
    setState(() => waiting = true);
    widget.onBusyChanged?.call(true);
    try {
      await widget.onAccept?.call();
      if (mounted) widget.handle.close();
    } finally {
      if (mounted) {
        setState(() => waiting = false);
        widget.onBusyChanged?.call(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = waiting || widget.loading;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      children: [
        AetherButton(
          label: widget.cancel,
          variant: AetherButtonVariant.text,
          tone: AetherTone.neutral,
          onPressed: busy
              ? null
              : () {
                  widget.onWillCancel?.call();
                  widget.handle.close();
                  widget.onCancel?.call();
                },
        ),
        AetherButton(
          label: widget.accept,
          tone: widget.destructive ? AetherTone.danger : AetherTone.primary,
          loading: busy,
          onPressed: busy ? null : submit,
        ),
      ],
    );
  }
}
