import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../core/motion_effects.dart';

class NavSplitHandle extends StatefulWidget {
  const NavSplitHandle({
    super.key,
    required this.horizontal,
    required this.slotExtent,
    required this.handleSize,
    required this.opacityFactor,
    required this.canDrag,
    required this.showGripPill,
    required this.showHairline,
    required this.tone,
    required this.onDoubleTap,
    required this.onDragUpdate,
  });
  final bool horizontal, canDrag, showGripPill, showHairline;
  final double slotExtent, handleSize, opacityFactor;
  final AetherTone tone;
  final VoidCallback onDoubleTap;
  final GestureDragUpdateCallback? onDragUpdate;

  @override
  State<NavSplitHandle> createState() => _SplitHandleState();
}

class _SplitHandleState extends State<NavSplitHandle> {
  final _railThickness = AetherTimedScalar(1.0);
  final _railOpacity = AetherTimedScalar(0.80);
  final _railColor = AetherTimedColor(Colors.transparent);
  final _haloOpacity = AetherTimedScalar(0.0);
  final _gripLength = AetherTimedScalar(28.0);
  final _gripThickness = AetherTimedScalar(4.0);
  final _gripOpacity = AetherTimedScalar(0.70);
  final _gripColor = AetherTimedColor(Colors.transparent);
  bool _hovered = false;
  bool _pressed = false;
  bool _primed = false;

  void _sync(BuildContext context, {bool snap = false}) {
    final c = AetherTheme.colorsOf(context);
    final hairline = AetherTheme.layoutOf(context).hairline;
    final accent = widget.tone == AetherTone.neutral
        ? c.onSurface
        : widget.tone.resolve(c).base;
    final active = _hovered || _pressed;

    final rThick = active ? 2.0 : hairline;
    final rOp = _pressed ? 0.92 : (_hovered ? 0.50 : 0.80);
    final rCol = active ? accent : c.outlineVariant;
    final hOp = _pressed ? 0.22 : (_hovered ? 0.12 : 0.0);
    final gLen = _pressed ? 52.0 : (_hovered ? 40.0 : 28.0);
    final gThick = _pressed ? 5.0 : 4.0;
    final gOp = _pressed ? 1.0 : (_hovered ? 0.95 : 0.70);
    final gCol = active ? accent : c.outline;

    if (snap || !_primed) {
      _primed = true;
      _railThickness.snapTo(rThick);
      _railOpacity.snapTo(rOp);
      _railColor.snapTo(rCol);
      _haloOpacity.snapTo(hOp);
      _gripLength.snapTo(gLen);
      _gripThickness.snapTo(gThick);
      _gripOpacity.snapTo(gOp);
      _gripColor.snapTo(gCol);
      return;
    }
    _railThickness.animateTo(
      rThick,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
    );
    _railOpacity.animateTo(
      rOp,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
    );
    _railColor.animateTo(
      rCol,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
    );
    _haloOpacity.animateTo(
      hOp,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
    );
    _gripLength.animateTo(
      gLen,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
    );
    _gripThickness.animateTo(
      gThick,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
    );
    _gripOpacity.animateTo(
      gOp,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
    );
    _gripColor.animateTo(
      gCol,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = AetherTheme.motionOf(context).reduceMotion;
    for (final s in [
      _railThickness,
      _railOpacity,
      _haloOpacity,
      _gripLength,
      _gripThickness,
      _gripOpacity,
    ]) {
      s.reduceMotion = reduced;
    }
    _railColor.reduceMotion = reduced;
    _gripColor.reduceMotion = reduced;
    _sync(context, snap: !_primed);
  }

  @override
  void didUpdateWidget(NavSplitHandle old) {
    super.didUpdateWidget(old);
    if (old.tone != widget.tone) _sync(context);
  }

  @override
  void dispose() {
    _railThickness.dispose();
    _railOpacity.dispose();
    _railColor.dispose();
    _haloOpacity.dispose();
    _gripLength.dispose();
    _gripThickness.dispose();
    _gripOpacity.dispose();
    _gripColor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final accent = widget.tone == AetherTone.neutral
        ? c.onSurface
        : widget.tone.resolve(c).base;
    final horizontal = widget.horizontal;
    final merged = Listenable.merge([
      _railThickness,
      _railOpacity,
      _railColor,
      _haloOpacity,
      _gripLength,
      _gripThickness,
      _gripOpacity,
      _gripColor,
    ]);
    return MouseRegion(
      cursor: widget.canDrag
          ? (horizontal
                ? SystemMouseCursors.resizeColumn
                : SystemMouseCursors.resizeRow)
          : MouseCursor.defer,
      onEnter: (_) {
        _hovered = true;
        _sync(context);
      },
      onExit: (_) {
        _hovered = false;
        _sync(context);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onDoubleTap: widget.onDoubleTap,
        onHorizontalDragStart: horizontal && widget.canDrag
            ? (_) {
                _pressed = true;
                _sync(context);
              }
            : null,
        onHorizontalDragEnd: horizontal && widget.canDrag
            ? (_) {
                _pressed = false;
                _sync(context);
              }
            : null,
        onHorizontalDragCancel: horizontal && widget.canDrag
            ? () {
                _pressed = false;
                _sync(context);
              }
            : null,
        onHorizontalDragUpdate: horizontal ? widget.onDragUpdate : null,
        onVerticalDragStart: !horizontal && widget.canDrag
            ? (_) {
                _pressed = true;
                _sync(context);
              }
            : null,
        onVerticalDragEnd: !horizontal && widget.canDrag
            ? (_) {
                _pressed = false;
                _sync(context);
              }
            : null,
        onVerticalDragCancel: !horizontal && widget.canDrag
            ? () {
                _pressed = false;
                _sync(context);
              }
            : null,
        onVerticalDragUpdate: !horizontal ? widget.onDragUpdate : null,
        child: SizedBox(
          width: horizontal ? widget.slotExtent : null,
          height: horizontal ? null : widget.slotExtent,
          child: Opacity(
            opacity: widget.opacityFactor,
            child: LayoutBuilder(
              builder: (_, box) {
                final cross = horizontal ? box.maxHeight : box.maxWidth;
                final showHalo = widget.showGripPill && cross >= 40;
                final showGrip = widget.showGripPill && cross >= 36;
                final haloThick = math.max(8.0, widget.handleSize - 2.0);
                return ListenableBuilder(
                  listenable: merged,
                  builder: (_, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      if (widget.showHairline || _hovered || _pressed)
                        Container(
                          width: horizontal
                              ? _railThickness.value
                              : double.infinity,
                          height: horizontal
                              ? double.infinity
                              : _railThickness.value,
                          decoration: BoxDecoration(
                            color: _railColor.value.withValues(
                              alpha: _railColor.value.a * _railOpacity.value,
                            ),
                            borderRadius: BorderRadius.circular(1),
                          ),
                        ),
                      if (showHalo && _haloOpacity.value > 0.004)
                        Container(
                          width: horizontal ? haloThick : 48,
                          height: horizontal ? 48 : haloThick,
                          decoration: BoxDecoration(
                            color: accent.withValues(
                              alpha: accent.a * _haloOpacity.value,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      if (showGrip)
                        Container(
                          width: horizontal
                              ? _gripThickness.value
                              : _gripLength.value,
                          height: horizontal
                              ? _gripLength.value
                              : _gripThickness.value,
                          decoration: BoxDecoration(
                            color: _gripColor.value.withValues(
                              alpha: _gripColor.value.a * _gripOpacity.value,
                            ),
                            borderRadius: BorderRadius.circular(2.5),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
