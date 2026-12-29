import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '_internal/overlay_primitives.dart';
import '_internal/popup_positioning.dart';
import 'overlay_host.dart';

enum AetherPopoverEdge { auto, top, bottom, left, right }

enum AetherPopupKind {
  menu,
  expandingMenu,
  comboBox,
  commandPalette,
  popover;

  (AetherSpringSpec, AetherSpringSpec) springs(bool open) => switch ((
    this,
    open,
  )) {
    (menu, true) => (overlaySpringSpec(640, .77), overlaySpringSpec(320, .71)),
    (expandingMenu, true) => (
      overlaySpringSpec(960, .86),
      overlaySpringSpec(340, .76),
    ),
    (expandingMenu, false) => (
      overlaySpringSpec(820, .94),
      overlaySpringSpec(1300, .95),
    ),
    (commandPalette, true) => (
      overlaySpringSpec(640, .74),
      overlaySpringSpec(360, .68),
    ),
    (commandPalette, false) => (
      overlaySpringSpec(760, .94),
      overlaySpringSpec(1200, .94),
    ),
    (menu, false) => (
      overlaySpringSpec(760, .94),
      overlaySpringSpec(1250, .94),
    ),
    (comboBox, true) => (
      overlaySpringSpec(680, .72),
      overlaySpringSpec(340, .64),
    ),
    (comboBox, false) => (
      overlaySpringSpec(780, .92),
      overlaySpringSpec(1200, .94),
    ),
    (popover, true) => (
      overlaySpringSpec(640, .74),
      overlaySpringSpec(320, .68),
    ),
    (popover, false) => (
      overlaySpringSpec(760, .92),
      overlaySpringSpec(1220, .94),
    ),
  };
}

class AetherMorphingPopup extends StatelessWidget {
  const AetherMorphingPopup({
    super.key,
    required this.controller,
    required this.origin,
    required this.child,
    this.triggerHeight = 34,
    this.morphEnabled = true,
    this.startSize,
    this.startRadius,
    this.anchorNorm,
    this.resolvedEdge,
    this.showArrow = false,
    this.arrowOffset = 0,
    this.elevation = 2,
  });
  final AetherOverlayController controller;
  final Alignment origin;
  final Widget child;
  final double triggerHeight;
  final bool morphEnabled, showArrow;
  final Size? startSize;
  final double? startRadius;
  final Offset? anchorNorm;
  final AetherPopoverEdge? resolvedEdge;
  final double arrowOffset;
  final int elevation;
  double get widthProgress =>
      morphEnabled ? overlayAnchorOf(controller)!.width.value : 1.0;
  double get heightProgress =>
      morphEnabled ? overlayAnchorOf(controller)!.height.value : 1.0;
  @override
  Widget build(BuildContext context) {
    final entry = overlayAnchorOf(controller)!;
    final kind = entry.widget.kind!;
    final arrowState = PopoverArrowScope.maybeOf(context);
    final lab = AetherSurfaceLab.maybeOf(context);
    final colors = AetherTheme.colorsOf(context),
        shapes = AetherTheme.shapesOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([entry.width, entry.height]),
      child: RepaintBoundary(child: child),
      builder: (_, body) {
        final w = widthProgress,
            h = heightProgress,
            wClamped = w.clamp(0.0, 1.0),
            hClamped = h.clamp(0.0, 1.0),
            menu = kind == AetherPopupKind.menu,
            combo = kind == AetherPopupKind.comboBox,
            palette = kind == AetherPopupKind.commandPalette,
            popover = kind == AetherPopupKind.popover;
        final edge = arrowState?.edge ?? resolvedEdge;
        final norm = arrowState?.anchorNorm ?? anchorNorm;
        final radius = palette
            ? BorderRadius.circular(shapes.lg)
            : BorderRadius.circular(
                math.max(
                  4.0,
                  (startRadius ?? shapes.sm) +
                      (shapes.md - (startRadius ?? shapes.sm)) *
                          math.min(wClamped, hClamped),
                ),
              );
        final clip = _Reveal(
          kind,
          w,
          h,
          origin,
          radius,
          triggerHeight,
          startSize: startSize,
          anchorNorm: norm,
          resolvedEdge: edge,
          arrowState: arrowState,
        );
        final surfaceOpacity = morphEnabled
            ? (math.max(w, h) / .24).clamp(0.0, 1.0)
            : 1.0;
        final contentOpacity = morphEnabled
            ? ((w * .55 + h * .45 - .10) / (combo || palette ? .40 : .42))
                  .clamp(0.0, 1.0)
            : 1.0;
        final arrowOpacity = morphEnabled
            ? ((math.min(wClamped, hClamped) - .30) / .40).clamp(0.0, 1.0)
            : 1.0;
        final contentScale = morphEnabled
            ? 1 -
                  (menu
                          ? .06
                          : palette
                          ? .04
                          : .05) *
                      (1 - h.clamp(0.0, 1.02))
            : 1.0;
        final Offset drift = !morphEnabled || palette
            ? Offset.zero
            : popover && edge != null
            ? switch (edge) {
                AetherPopoverEdge.right => Offset(-(1 - wClamped) * 6.0, 0),
                AetherPopoverEdge.left => Offset((1 - wClamped) * 6.0, 0),
                AetherPopoverEdge.bottom => Offset(0, -(1 - hClamped) * 6.0),
                AetherPopoverEdge.top => Offset(0, (1 - hClamped) * 6.0),
                AetherPopoverEdge.auto => Offset.zero,
              }
            : Offset(0, origin.y * (menu ? 8 : 6) * (1 - hClamped));
        final Alignment scaleOrigin = popover && edge != null && norm != null
            ? Alignment(
                edge == AetherPopoverEdge.left
                    ? 1
                    : edge == AetherPopoverEdge.right
                    ? -1
                    : norm.dx * 2 - 1,
                edge == AetherPopoverEdge.top
                    ? 1
                    : edge == AetherPopoverEdge.bottom
                    ? -1
                    : norm.dy * 2 - 1,
              )
            : origin;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: LayoutBuilder(
                  builder: (_, constraints) {
                    final rect = clip.bounds(constraints.biggest);
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        if (showArrow && edge != null)
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _PopoverArrowPainter(
                                rect: rect,
                                edge: edge,
                                arrowOffset: arrowOffset,
                                arrowState: arrowState,
                                fill: colors.surfaceContainerHigh,
                                borderColor: colors.outlineVariant,
                                opacity: surfaceOpacity * arrowOpacity,
                              ),
                            ),
                          ),
                        Positioned.fromRect(
                          rect: rect,
                          child: Opacity(
                            opacity: surfaceOpacity,
                            child: AetherSurfaceBox(
                              lab: lab,
                              origin: rect.topLeft,
                              borderRadius: radius,
                              fill: colors.surfaceContainerHigh,
                              borderColor: colors.outlineVariant,
                              borderWidth: 1,
                              elevation: elevation,
                              height: 1.6,
                              travel: h - 1,
                            ),
                          ),
                        ),
                        if (showArrow && edge != null)
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _PopoverSeamPainter(
                                rect: rect,
                                edge: edge,
                                arrowOffset: arrowOffset,
                                arrowState: arrowState,
                                fill: colors.surfaceContainerHigh,
                                opacity: surfaceOpacity * arrowOpacity,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
            ClipRRect(
              clipper: clip,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                child: Opacity(
                  opacity: contentOpacity,
                  child: Transform.translate(
                    offset: drift,
                    child: Transform.scale(
                      alignment: scaleOrigin,
                      scale: contentScale,
                      child: body,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PopoverArrowPainter extends CustomPainter {
  const _PopoverArrowPainter({
    required this.rect,
    required this.edge,
    required this.arrowOffset,
    required this.fill,
    required this.borderColor,
    required this.opacity,
    this.arrowState,
  });

  final Rect rect;
  final AetherPopoverEdge edge;
  final double arrowOffset, opacity;
  final Color fill, borderColor;
  final PopoverArrowState? arrowState;

  @override
  void paint(Canvas canvas, Size size) {
    final effEdge = arrowState?.edge ?? edge;
    final effOff = arrowState?.arrowOffset ?? arrowOffset;
    if (opacity <= 0.002 ||
        effEdge == AetherPopoverEdge.auto ||
        rect.width < 24 ||
        rect.height < 24) {
      return;
    }
    final (double x, double y) = switch (effEdge) {
      AetherPopoverEdge.right => (
        rect.left - 4.0,
        (rect.top + rect.height * 0.5 + effOff - 5.0).roundToDouble(),
      ),
      AetherPopoverEdge.left => (
        rect.right - 6.0,
        (rect.top + rect.height * 0.5 + effOff - 5.0).roundToDouble(),
      ),
      AetherPopoverEdge.bottom => (
        (rect.left + rect.width * 0.5 + effOff - 5.0).roundToDouble(),
        rect.top - 4.0,
      ),
      AetherPopoverEdge.top => (
        (rect.left + rect.width * 0.5 + effOff - 5.0).roundToDouble(),
        rect.bottom - 6.0,
      ),
      AetherPopoverEdge.auto => (0.0, 0.0),
    };
    canvas.save();
    canvas.translate(x + 5.0, y + 5.0);
    canvas.rotate(math.pi / 4);
    final rrect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-5, -5, 10, 10),
      const Radius.circular(2),
    );
    canvas.drawRRect(
      rrect,
      Paint()..color = fill.withValues(alpha: fill.a * opacity),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = borderColor.withValues(alpha: borderColor.a * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PopoverArrowPainter old) =>
      rect != old.rect ||
      edge != old.edge ||
      arrowOffset != old.arrowOffset ||
      fill != old.fill ||
      borderColor != old.borderColor ||
      opacity != old.opacity ||
      arrowState?.version != old.arrowState?.version;
}

class _PopoverSeamPainter extends CustomPainter {
  const _PopoverSeamPainter({
    required this.rect,
    required this.edge,
    required this.arrowOffset,
    required this.fill,
    required this.opacity,
    this.arrowState,
  });

  final Rect rect;
  final AetherPopoverEdge edge;
  final double arrowOffset, opacity;
  final Color fill;
  final PopoverArrowState? arrowState;

  @override
  void paint(Canvas canvas, Size size) {
    final effEdge = arrowState?.edge ?? edge;
    final effOff = arrowState?.arrowOffset ?? arrowOffset;
    if (opacity <= 0.002 ||
        effEdge == AetherPopoverEdge.auto ||
        rect.width < 24 ||
        rect.height < 24) {
      return;
    }
    final horizontal =
        effEdge == AetherPopoverEdge.left || effEdge == AetherPopoverEdge.right;
    final double sx, sy, sw, sh;
    if (horizontal) {
      final ay = (rect.top + rect.height * 0.5 + effOff - 5.0).roundToDouble();
      sx = effEdge == AetherPopoverEdge.right ? rect.left : rect.right - 2.5;
      sy = ay - 1.0;
      sw = 2.5;
      sh = 12.0;
    } else {
      final ax = (rect.left + rect.width * 0.5 + effOff - 5.0).roundToDouble();
      sx = ax - 1.0;
      sy = effEdge == AetherPopoverEdge.bottom ? rect.top : rect.bottom - 2.5;
      sw = 12.0;
      sh = 2.5;
    }
    canvas.drawRect(
      Rect.fromLTWH(sx, sy, sw, sh),
      Paint()..color = fill.withValues(alpha: fill.a * opacity),
    );
  }

  @override
  bool shouldRepaint(_PopoverSeamPainter old) =>
      rect != old.rect ||
      edge != old.edge ||
      arrowOffset != old.arrowOffset ||
      fill != old.fill ||
      opacity != old.opacity ||
      arrowState?.version != old.arrowState?.version;
}

class _Reveal extends CustomClipper<RRect> {
  _Reveal(
    this.kind,
    this.w,
    this.h,
    this.origin,
    this.radius,
    this.trigger, {
    this.startSize,
    this.anchorNorm,
    this.resolvedEdge,
    this.arrowState,
  }) : _arrowVersion = arrowState?.version ?? 0;
  final AetherPopupKind kind;
  final double w, h, trigger;
  final Alignment origin;
  final BorderRadius radius;
  final Size? startSize;
  final Offset? anchorNorm;
  final AetherPopoverEdge? resolvedEdge;
  final PopoverArrowState? arrowState;
  final int _arrowVersion;
  Rect bounds(Size size) {
    final Size start = startSize != null
        ? Size(
            math.min(size.width, startSize!.width),
            math.min(size.height, startSize!.height),
          )
        : switch (kind) {
            AetherPopupKind.commandPalette => Size(
              math.max(180, size.width * .84),
              (size.height * .36).clamp(52, 96),
            ),
            AetherPopupKind.menu || AetherPopupKind.expandingMenu => Size(
              (size.width * .24).clamp(24, 56),
              (size.height * .16).clamp(22, 28),
            ),
            AetherPopupKind.comboBox => Size(
              math.max(48, size.width * .72),
              math.max(24, math.min(trigger, size.height * .24)),
            ),
            AetherPopupKind.popover => Size(
              (size.width * .28).clamp(24, 56),
              (size.height * .22).clamp(22, 32),
            ),
          };
    final mw = math.max(16.0, start.width + (size.width - start.width) * w);
    final mh = math.max(16.0, start.height + (size.height - start.height) * h);
    final edge = arrowState?.edge ?? resolvedEdge;
    final norm = arrowState?.anchorNorm ?? anchorNorm;
    if (kind == AetherPopupKind.popover &&
        edge != null &&
        edge != AetherPopoverEdge.auto &&
        norm != null) {
      final mx = switch (edge) {
        AetherPopoverEdge.right => 0.0,
        AetherPopoverEdge.left => size.width - mw,
        _ => (size.width - mw) * norm.dx,
      };
      final my = switch (edge) {
        AetherPopoverEdge.bottom => 0.0,
        AetherPopoverEdge.top => size.height - mh,
        _ => (size.height - mh) * norm.dy,
      };
      return Rect.fromLTWH(mx, my, mw, mh);
    }
    return origin.inscribe(Size(mw, mh), Offset.zero & size);
  }

  @override
  RRect getClip(Size size) => radius.toRRect(bounds(size));
  @override
  bool shouldReclip(_Reveal old) =>
      w != old.w ||
      h != old.h ||
      origin != old.origin ||
      radius != old.radius ||
      kind != old.kind ||
      trigger != old.trigger ||
      startSize != old.startSize ||
      anchorNorm != old.anchorNorm ||
      resolvedEdge != old.resolvedEdge ||
      _arrowVersion != old._arrowVersion ||
      (arrowState?.version ?? 0) != _arrowVersion;
}
