import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../../surface_lab.dart';
import 'nav_primitives.dart';

class NavStripActiveIndicator extends StatelessWidget {
  const NavStripActiveIndicator({
    super.key,
    required this.position,
    required this.lift,
    required this.magnet,
    required this.items,
    required this.pillFor,
    required this.vertical,
    required this.tabs,
    required this.pillStyle,
    required this.insetIndicator,
    required this.compact,
    required this.enabled,
    required this.dragging,
    required this.grabbedActive,
    required this.showActiveAccent,
    required this.color,
    required this.accent,
    required this.radius,
    required this.lab,
  });

  final AetherSpringController position, lift;
  final AetherMagneticController magnet;
  final List<Rect> items;
  final Rect Function(int index) pillFor;
  final bool vertical,
      tabs,
      pillStyle,
      insetIndicator,
      compact,
      enabled,
      dragging,
      grabbedActive,
      showActiveAccent;
  final Color color, accent;
  final double radius;
  final AetherSurfaceLab? lab;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        position,
        lift,
        magnet,
        ?lab?.pageLight?.scroll,
      ]),
      builder: (_, _) {
        final last = items.length - 1;
        final v = position.value.clamp(0.0, last.toDouble());
        final r = Rect.lerp(
          pillFor(v.floor()),
          pillFor(v.ceil()),
          v - v.floor(),
        )!;
        final slot = items[v.round()];
        final slotSpan = vertical ? slot.height : slot.width;
        final delta = (position.value - v) * slotSpan;
        final reduced = AetherTheme.motionOf(context).reduceMotion;
        final velPx = position.velocity.abs() * slotSpan;

        if (tabs && !pillStyle) {
          final velNorm = reduced ? 0.0 : (velPx / 1800.0).clamp(0.0, 1.0);
          final sx = 1.0 + velNorm * 0.10;
          final sy = 1.0 - velNorm * 0.06;
          final inset = (insetIndicator && r.width > 40) ? 10.0 : 0.0;
          final barW = math.max(12.0, r.width - inset * 2);
          final barH = grabbedActive ? 3.5 : 3.0;
          final cx = r.center.dx + delta;
          return Positioned(
            left: cx - barW / 2,
            top: r.bottom - barH,
            width: barW,
            height: barH,
            child: Transform.scale(
              alignment: Alignment.bottomCenter,
              scaleX: sx,
              scaleY: sy,
              child: DecoratedBox(
                key: const ValueKey('aether.activePill'),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(3),
                  ),
                ),
              ),
            ),
          );
        }

        final grab = lift.value;
        final grow = tabs
            ? (compact ? 4.0 : 10.0)
            : vertical
            ? 8.0
            : r.width * .045;
        final growY = tabs
            ? (compact ? 4.0 : 10.0)
            : vertical
            ? 8.0
            : r.height * .045;
        final baseW = r.width + grab * grow;
        final baseH = r.height + grab * growY;
        final double sx, sy;
        if (vertical) {
          final velNorm = reduced ? 0.0 : (velPx / 1400.0).clamp(0.0, 1.0);
          sx = 1.0 - velNorm * 0.015;
          sy = 1.0 + velNorm * 0.08;
        } else {
          final velNorm = reduced ? 0.0 : (velPx / 1800.0).clamp(0.0, 1.0);
          sx = 1.0 + velNorm * 0.10;
          sy = 1.0 - velNorm * 0.06;
        }
        final w = baseW * sx;
        final h = baseH * sy;
        final centerPos =
            r.center +
            magnet.offset +
            Offset(vertical ? 0 : delta, vertical ? delta : 0);
        final rect = Rect.fromCenter(center: centerPos, width: w, height: h);
        final shadowRect = Rect.fromCenter(
          center:
              r.center +
              magnet.offset * 0.70 +
              Offset(vertical ? 0 : delta, vertical ? delta : 0),
          width: w,
          height: h,
        );
        final pillRadius = BorderRadius.circular(radius);
        final elevation = !enabled
            ? 0
            : vertical
            ? (dragging ? 3 : (grabbedActive || grab > 0.01 ? 2 : 0))
            : tabs
            ? (dragging ? 3 : (grabbedActive ? 2 : 1))
            : 0;
        final showRailAccent = vertical && showActiveAccent && enabled;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (lab == null && elevation > 0)
              Positioned.fromRect(
                rect: shadowRect,
                child: AetherElevationShadow(
                  elevation: elevation,
                  borderRadius: pillRadius,
                ),
              ),
            Positioned.fromRect(
              rect: rect,
              child: Opacity(
                opacity: enabled ? 1.0 : 0.45,
                child: AetherSurfaceBox(
                  key: const ValueKey('aether.activePill'),
                  lab: lab,
                  origin: rect.topLeft,
                  borderRadius: pillRadius,
                  fill: color,
                  height: .65,
                  travel: grab.clamp(0.0, 1.0),
                  motion: magnet.offset,
                  child: showRailAccent
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: 3,
                            height: math.max(10, (h * 0.56).roundToDouble()),
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(1.5),
                            ),
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class NavStripItemCell extends StatelessWidget {
  const NavStripItemCell({
    super.key,
    required this.index,
    required this.enabled,
    required this.current,
    required this.visual,
    required this.hovered,
    required this.pressed,
    required this.canDrag,
    required this.tabs,
    required this.vertical,
    required this.navBar,
    required this.pillStyle,
    required this.dragging,
    required this.tone,
    required this.lift,
    required this.magnet,
    required this.selectedKey,
    required this.rawChild,
    required this.onPointerDown,
    required this.onPointerCancel,
    required this.onPointerUp,
    required this.onTapUp,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
  });

  final int index;
  final bool enabled,
      current,
      visual,
      hovered,
      pressed,
      canDrag,
      tabs,
      vertical,
      navBar,
      pillStyle,
      dragging;
  final AetherTone tone;
  final AetherSpringController lift;
  final AetherMagneticController magnet;
  final GlobalKey selectedKey;
  final Widget rawChild;
  final PointerDownEventListener onPointerDown;
  final PointerCancelEventListener onPointerCancel;
  final PointerUpEventListener onPointerUp;
  final GestureTapUpCallback? onTapUp;
  final GestureDragUpdateCallback onDragUpdate;
  final VoidCallback onDragEnd, onDragCancel;

  @override
  Widget build(BuildContext context) {
    final reduced = AetherTheme.motionOf(context).reduceMotion;
    final Widget content;
    if (tabs) {
      content = NavTabSlotScope(
        selected: visual,
        hovered: hovered,
        pressed: pressed,
        tone: tone,
        enabled: enabled,
        child: rawChild,
      );
    } else {
      final unselectedPressed = enabled && !visual && pressed;
      final pressScaleTarget = unselectedPressed
          ? (vertical ? 0.965 : 0.95)
          : 1.0;
      final pressOpacityTarget = unselectedPressed
          ? (vertical ? 0.82 : 0.78)
          : 1.0;
      final animatedUnselected = AnimatedOpacity(
        opacity: enabled ? pressOpacityTarget : 0.45,
        duration: reduced
            ? Duration.zero
            : Duration(milliseconds: unselectedPressed ? 45 : 120),
        curve: Curves.easeOutCubic,
        child: AnimatedScale(
          scale: pressScaleTarget,
          duration: reduced
              ? Duration.zero
              : Duration(
                  milliseconds: unselectedPressed ? 45 : (vertical ? 140 : 120),
                ),
          curve: Curves.easeOutCubic,
          child: rawChild,
        ),
      );
      if (vertical || navBar) {
        final grabScaleFactor = vertical ? 0.035 : 0.04;
        final parallaxFactor = vertical ? 1.25 : 1.2;
        content = ListenableBuilder(
          listenable: Listenable.merge([lift, magnet]),
          child: animatedUnselected,
          builder: (_, child) {
            final shift = current
                ? magnet.offset * parallaxFactor
                : Offset.zero;
            final s = visual ? 1.0 + lift.value * grabScaleFactor : 1.0;
            return Transform.translate(
              offset: shift,
              child: Transform.scale(scale: s, child: child),
            );
          },
        );
      } else {
        content = animatedUnselected;
      }
    }

    return Semantics(
      selected: visual,
      button: true,
      enabled: enabled,
      child: MouseRegion(
        cursor: !enabled
            ? MouseCursor.defer
            : (dragging
                  ? SystemMouseCursors.grabbing
                  : SystemMouseCursors.click),
        child: Listener(
          key: current ? selectedKey : null,
          onPointerDown: onPointerDown,
          onPointerCancel: onPointerCancel,
          onPointerUp: onPointerUp,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: onTapUp,
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragUpdate: canDrag && !vertical ? onDragUpdate : null,
            onVerticalDragUpdate: canDrag && vertical ? onDragUpdate : null,
            onHorizontalDragEnd: canDrag && !vertical
                ? (_) => onDragEnd()
                : null,
            onVerticalDragEnd: canDrag && vertical ? (_) => onDragEnd() : null,
            onHorizontalDragCancel: canDrag && !vertical ? onDragCancel : null,
            onVerticalDragCancel: canDrag && vertical ? onDragCancel : null,
            child: AetherMagneticRegion(
              controller: current && enabled ? magnet : null,
              enabled: enabled && !(tabs && !pillStyle),
              maxOffsetX: vertical ? 1.8 : 2,
              maxOffsetY: vertical ? 1.2 : 1,
              pressedRetention: .45,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
