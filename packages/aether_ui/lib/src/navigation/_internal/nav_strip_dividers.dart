import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../core/motion_effects.dart';

class NavTabDividers extends StatefulWidget {
  const NavTabDividers({
    super.key,
    required this.items,
    required this.pillRect,
    required this.position,
    required this.hover,
  });
  final List<Rect> items;
  final Rect Function(int index) pillRect;
  final AetherSpringController position;
  final AetherHoverIndicatorController hover;

  @override
  State<NavTabDividers> createState() => _TabDividersState();
}

class _TabDividersState extends State<NavTabDividers> {
  late List<AetherTimedScalar> _opacities;
  bool _dark = true;
  bool _reduced = false;

  void _create() {
    _opacities = [
      for (var i = 0; i < math.max(0, widget.items.length - 1); i++)
        AetherTimedScalar(_dark ? 0.65 : 0.75),
    ];
  }

  void _sync([bool snap = false]) {
    final baseAlpha = _dark ? 0.65 : 0.75;
    final last = widget.items.length - 1;
    if (last <= 0 || widget.items.isEmpty) return;
    final v = widget.position.value.clamp(0.0, last.toDouble());
    final lo = v.floor().clamp(0, last);
    final hi = v.ceil().clamp(0, last);
    final activeRect = Rect.lerp(
      widget.pillRect(lo),
      widget.pillRect(hi),
      v - lo,
    )!;
    final hoverRect = widget.hover.opacity > 0.01 ? widget.hover.rect : null;
    for (var i = 0; i < _opacities.length; i++) {
      final divX = (widget.items[i].right + widget.items[i + 1].left) * 0.5;
      final nearActive =
          divX >= activeRect.left - 6 && divX <= activeRect.right + 6;
      final nearHover =
          hoverRect != null &&
          divX >= hoverRect.left - 6 &&
          divX <= hoverRect.right + 6;
      final target = (nearActive || nearHover) ? 0.0 : baseAlpha;
      _opacities[i].reduceMotion = _reduced;
      if (snap) {
        _opacities[i].snapTo(target);
      } else {
        _opacities[i].animateTo(
          target,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _create();
    widget.position.addListener(_sync);
    widget.hover.addListener(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dark = AetherTheme.colorsOf(context).scheme.brightness == Brightness.dark;
    _reduced = AetherTheme.motionOf(context).reduceMotion;
    _sync(true);
  }

  @override
  void didUpdateWidget(NavTabDividers old) {
    super.didUpdateWidget(old);
    if (old.position != widget.position) {
      old.position.removeListener(_sync);
      widget.position.addListener(_sync);
    }
    if (old.hover != widget.hover) {
      old.hover.removeListener(_sync);
      widget.hover.addListener(_sync);
    }
    if (old.items.length != widget.items.length) {
      for (final o in _opacities) {
        o.dispose();
      }
      _create();
      _sync(true);
    } else {
      _sync();
    }
  }

  @override
  void dispose() {
    widget.position.removeListener(_sync);
    widget.hover.removeListener(_sync);
    for (final o in _opacities) {
      o.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final hairline = AetherTheme.layoutOf(context).hairline;
    return CustomPaint(
      painter: _TabDividersPainter(
        items: widget.items,
        opacities: _opacities,
        color: c.outlineVariant,
        hairline: hairline,
      ),
    );
  }
}

class _TabDividersPainter extends CustomPainter {
  _TabDividersPainter({
    required this.items,
    required this.opacities,
    required this.color,
    required this.hairline,
  }) : super(repaint: Listenable.merge(opacities));

  final List<Rect> items;
  final List<AetherTimedScalar> opacities;
  final Color color;
  final double hairline;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < opacities.length && i + 1 < items.length; i++) {
      final a = opacities[i].value.clamp(0.0, 1.0);
      if (a <= 0.004) continue;
      final divX = ((items[i].right + items[i + 1].left) * 0.5).roundToDouble();
      final h = (size.height * 0.44).roundToDouble();
      final y = ((size.height - h) * 0.5).roundToDouble();
      canvas.drawRect(
        Rect.fromLTWH(divX, y, hairline, h),
        Paint()..color = color.withValues(alpha: color.a * a),
      );
    }
  }

  @override
  bool shouldRepaint(_TabDividersPainter old) =>
      old.items != items ||
      old.color != color ||
      old.hairline != hairline ||
      old.opacities != opacities;
}
