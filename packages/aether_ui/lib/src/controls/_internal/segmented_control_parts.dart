import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../../surface_lab.dart';
import '../../core/motion_effects.dart';
import '../../interaction/magnetic.dart';
import 'control_primitives.dart';

class SegmentedItemRow<T> extends StatelessWidget {
  const SegmentedItemRow({
    super.key,
    required this.segments,
    required this.selected,
    required this.active,
    required this.hoveredSeg,
    required this.pressed,
    required this.enabled,
    required this.dragging,
    required this.reduced,
    required this.size,
    required this.colors,
    required this.mag,
    required this.lift,
    required this.lab,
    required this.amount,
    required this.onCommit,
  });

  final List<AetherSegment<T>> segments;
  final int selected, active, hoveredSeg, pressed;
  final bool enabled, dragging, reduced;
  final AetherControlSize size;
  final AetherColorPalette colors;
  final AetherMagneticController mag;
  final AetherSpringController lift;
  final AetherSurfaceLab? lab;
  final double Function() amount;
  final ValueChanged<int> onCommit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Row(
        children: [
          for (final (i, s) in segments.indexed)
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                selected: i == selected,
                enabled: enabled && s.enabled,
                onTap: enabled && s.enabled ? () => onCommit(i) : null,
                child: Builder(
                  builder: (context) {
                    final isActive = i == active;
                    final isHoveredSeg =
                        enabled && s.enabled && !dragging && hoveredSeg == i;
                    final isPressedUnselected =
                        enabled &&
                        s.enabled &&
                        !dragging &&
                        !isActive &&
                        pressed == i;
                    final fgTarget = !enabled || !s.enabled
                        ? colors.outline
                        : isActive || isHoveredSeg
                        ? colors.onSurface
                        : colors.onSurfaceVariant;
                    final content = AetherAnimatedColor(
                      color: fgTarget,
                      duration: const Duration(milliseconds: 140),
                      reduceMotion: reduced,
                      builder: (_, fg, _) => Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 4,
                        children: [
                          if (s.icon != null)
                            AetherIcon(
                              s.icon,
                              filled: isActive,
                              size: size == AetherControlSize.small ? 14 : 16,
                              color: fg,
                            ),
                          if (s.label.isNotEmpty)
                            Flexible(
                              child: Text(
                                s.label,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: AetherTheme.typographyOf(context)
                                    .style(
                                      isActive
                                          ? AetherTypeRole.labelLarge
                                          : AetherTypeRole.bodyMedium,
                                    )
                                    .copyWith(color: fg),
                              ),
                            ),
                        ],
                      ),
                    );
                    final pressDur = reduced
                        ? Duration.zero
                        : Duration(
                            milliseconds: isPressedUnselected ? 45 : 120,
                          );
                    final animated = AnimatedOpacity(
                      opacity: isPressedUnselected ? .78 : 1.0,
                      duration: pressDur,
                      curve: Curves.easeOutCubic,
                      child: isActive
                          ? content
                          : AnimatedScale(
                              scale: isPressedUnselected ? .95 : 1.0,
                              duration: pressDur,
                              curve: Curves.easeOutCubic,
                              child: content,
                            ),
                    );
                    return MotionTransform(
                      motion: Listenable.merge([mag, lift, lab?.preview]),
                      matrix: (sz) => isActive
                          ? centeredMatrix(
                              sz,
                              1 + .045 * amount(),
                              mag.offset * 1.3,
                            )
                          : Matrix4.identity(),
                      child: animated,
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SegmentedTrackSurface<T> extends StatelessWidget {
  const SegmentedTrackSurface({
    super.key,
    required this.width,
    required this.trackHeight,
    required this.cellWidth,
    required this.line,
    required this.dark,
    required this.enabled,
    required this.high,
    required this.depth,
    required this.tint,
    required this.decorative,
    required this.reduced,
    required this.hasFeel,
    required this.colors,
    required this.shadow,
    required this.raised,
    required this.moving,
    required this.lab,
    required this.focusNode,
    required this.hover,
    required this.position,
    required this.lift,
    required this.mag,
    required this.flexY,
    required this.dragDepth,
    required this.tintOpacity,
    required this.glowOpacity,
    required this.topSpecularOpacity,
    required this.capsuleBorderColor,
    required this.dividerOpacities,
    required this.lastGlowLocal,
    required this.segmentCount,
    required this.amount,
    required this.tug,
    required this.onKeyEvent,
    required this.onHover,
    required this.onExit,
    required this.onPointerDown,
    required this.onPointerUp,
    required this.onPointerCancel,
    required this.onPointerMove,
    required this.onTapUp,
    required this.onTapCancel,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
    required this.itemsRow,
  });

  final double width, trackHeight, cellWidth, line;
  final bool dark, enabled, high, depth, tint, decorative, reduced, hasFeel;
  final AetherColorPalette colors;
  final List<BoxShadow> shadow, raised, moving;
  final AetherSurfaceLab? lab;
  final FocusNode focusNode;
  final AetherHoverIndicatorController hover;
  final AetherSpringController position, lift, flexY, dragDepth;
  final AetherMagneticController mag;
  final AetherTimedScalar tintOpacity, glowOpacity, topSpecularOpacity;
  final AetherTimedColor capsuleBorderColor;
  final List<AetherTimedScalar> dividerOpacities;
  final Offset Function() lastGlowLocal;
  final int segmentCount;
  final double Function() amount;
  final Offset Function() tug;
  final FocusOnKeyEventCallback onKeyEvent;
  final void Function(PointerEvent) onHover;
  final PointerExitEventListener onExit;
  final PointerDownEventListener? onPointerDown;
  final PointerUpEventListener onPointerUp;
  final PointerCancelEventListener onPointerCancel;
  final PointerMoveEventListener onPointerMove;
  final GestureTapUpCallback? onTapUp;
  final GestureTapCancelCallback? onTapCancel;
  final GestureDragUpdateCallback? onDragUpdate;
  final GestureDragEndCallback? onDragEnd;
  final GestureDragCancelCallback? onDragCancel;
  final Widget itemsRow;

  void _paintTrack(BuildContext context, Canvas canvas, Size size) {
    final cw = (size.width - 6) / segmentCount;
    final ch = size.height - 6;
    final divColor = dark ? const Color(0x28FFFFFF) : colors.outlineVariant;
    for (var i = 1; i < segmentCount; i++) {
      final op = i - 1 < dividerOpacities.length
          ? dividerOpacities[i - 1].value
          : 0.0;
      if (op <= .005) continue;
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(3 + cw * i, size.height / 2),
          width: line,
          height: (size.height * .44).roundToDouble(),
        ),
        Paint()..color = divColor.withValues(alpha: divColor.a * op),
      );
    }
    final v = reduced ? 0.0 : math.min(1.0, position.velocity.abs() / 14);
    final rect = Rect.fromCenter(
      center:
          Offset(3 + cw * (position.value + .5), size.height / 2) +
          mag.offset +
          tug(),
      width: (cw + 8 * amount()) * (1 + .1 * v),
      height: (ch + 8 * amount()) * (1 - .06 * v),
    );
    final box = RRect.fromRectAndRadius(rect, const Radius.circular(9));
    final grab = amount().clamp(0.0, 1.0);
    final drag = depth ? dragDepth.value.clamp(0.0, 1.0) : 0.0;
    final path = lab == null ? null : (Path()..addRRect(box));
    final fill = !enabled
        ? colors.surfaceContainerHigh
        : dark
        ? colors.surfaceContainerHighest
        : colors.surfaceContainerLowest;
    if (lab != null) {
      lab!.cast(
        canvas,
        path!,
        fill: fill,
        anchor: context,
        travel: grab,
        motion:
            mag.offset +
            tug() * .6 +
            Offset(position.velocity.clamp(-16.0, 16.0) * .45, 0),
      );
    } else if (depth) {
      final base = box.shift(mag.offset * -.3);
      for (var j = 0; j < shadow.length; j++) {
        final layer = BoxShadow.lerp(
          BoxShadow.lerp(shadow[j], raised[j], grab),
          moving[j],
          drag,
        )!;
        canvas.drawRRect(base.shift(layer.offset), layer.toPaint());
      }
    } else {
      drawControlShadow(canvas, box, shadow);
    }
    canvas.drawRRect(box, Paint()..color = fill);
    lab?.rim(canvas, path!, travel: grab, anchor: context);
    if (tint && !high) {
      final tintAlpha = tintOpacity.value;
      if (dark && tintAlpha > .001) {
        canvas.drawRRect(
          box,
          Paint()..color = Colors.white.withValues(alpha: tintAlpha),
        );
      }
    }
    final glowAlpha = glowOpacity.value;
    if (decorative && glowAlpha > .005) {
      final glowSize = math.min(
        math.max(rect.width * .72, rect.height * 1.4),
        rect.height * 2.2,
      );
      final safeMarginX = math.min(rect.width * .5, glowSize * .34);
      final local = lastGlowLocal();
      final gx =
          rect.left +
          local.dx.clamp(
            safeMarginX,
            math.max(safeMarginX, rect.width - safeMarginX),
          );
      final gy = rect.center.dy + (local.dy - rect.height * .5) * .30;
      drawAetherSpecularGlow(
        canvas,
        rect,
        BorderRadius.circular(9),
        center: Offset(gx, gy),
        radius: glowSize * .5,
        opacity: glowAlpha,
      );
    }
    if (enabled) {
      final specColor = dark
          ? const Color(0x48FFFFFF)
          : const Color(0x66FFFFFF);
      canvas.drawRect(
        Rect.fromLTWH(
          rect.left + 4.5,
          rect.top + 1,
          math.max(0.0, rect.width - 9.0),
          line,
        ),
        Paint()
          ..color = specColor.withValues(
            alpha: specColor.a * topSpecularOpacity.value,
          ),
      );
    }
    if (high) {
      drawControlStroke(canvas, box, capsuleBorderColor.value, line);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(12);
    return AetherFocusRing(
      borderRadius: r,
      child: Focus(
        focusNode: focusNode,
        canRequestFocus: enabled,
        onKeyEvent: onKeyEvent,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
          onEnter: onHover,
          onHover: onHover,
          onExit: onExit,
          child: Listener(
            onPointerDown: onPointerDown,
            onPointerUp: onPointerUp,
            onPointerCancel: onPointerCancel,
            onPointerMove: onPointerMove,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              dragStartBehavior: DragStartBehavior.down,
              onTapUp: onTapUp,
              onTapCancel: onTapCancel,
              onHorizontalDragUpdate: onDragUpdate,
              onHorizontalDragEnd: onDragEnd,
              onHorizontalDragCancel: onDragCancel,
              child: Container(
                height: trackHeight,
                width: width,
                decoration: BoxDecoration(
                  borderRadius: r,
                  color: !enabled
                      ? colors.surfaceContainer
                      : dark
                      ? colors.surfaceContainerLowest
                      : colors.surfaceContainerHigh,
                  border: high
                      ? Border.all(
                          width: line,
                          color: dark
                              ? const Color(0x1CFFFFFF)
                              : colors.outlineVariant,
                          strokeAlign: BorderSide.strokeAlignOutside,
                        )
                      : null,
                ),
                child: Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    if (lab != null && lab!.beveled)
                      CustomPaint(
                        painter: ControlPaint([?lab?.pageLight?.scroll], (
                          canvas,
                          size,
                        ) {
                          lab!.rim(
                            canvas,
                            Path()..addRRect(r.toRRect(Offset.zero & size)),
                            anchor: context,
                            inset: true,
                          );
                        }),
                      ),
                    AetherHoverIndicatorLayer(
                      controller: hover,
                      borderRadius: BorderRadius.circular(9),
                      alpha: dark ? .08 : .065,
                      lightAlpha: .065,
                      darkAlpha: .08,
                      pressLightAlpha: .11,
                      pressDarkAlpha: .13,
                      enterScale: .94,
                      pressScale: .96,
                      velocityStretchX: .06,
                      velocityStretchY: -.04,
                      velocityDivisor: math.max(1.0, 16.0 * cellWidth),
                      scaleEnterDuration: const Duration(milliseconds: 160),
                      scalePressDuration: const Duration(milliseconds: 40),
                      opacityEnterDuration: const Duration(milliseconds: 140),
                      opacityPressDuration: const Duration(milliseconds: 40),
                      colorOverride: dark ? Colors.white : colors.onSurface,
                    ),
                    CustomPaint(
                      painter: ControlPaint([
                        position,
                        lift,
                        mag,
                        hover,
                        tintOpacity,
                        glowOpacity,
                        topSpecularOpacity,
                        capsuleBorderColor,
                        ...dividerOpacities,
                        ?lab?.preview,
                        ?lab?.pageLight?.scroll,
                        if (hasFeel) flexY,
                        if (depth) dragDepth,
                      ], (canvas, size) => _paintTrack(context, canvas, size)),
                    ),
                    itemsRow,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

double segmentedIntrinsicWidth<T>(
  BuildContext context,
  AetherMetrics m,
  AetherControlSize size,
  List<AetherSegment<T>> segments,
) {
  final style = AetherTheme.typographyOf(context)
      .style(AetherTypeRole.labelLarge);
  final padH = size == AetherControlSize.small ? 10.0 : 12.0;
  final iconSize = size == AetherControlSize.small ? 14.0 : 16.0;
  final direction = Directionality.of(context);
  final scaler = MediaQuery.textScalerOf(context);
  double maxCell = size.height(m) - 6;
  for (final s in segments) {
    double textWidth = 0.0;
    if (s.label.isNotEmpty) {
      final painter = TextPainter(
        text: TextSpan(text: s.label, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      textWidth = painter.width.ceilToDouble();
      painter.dispose();
    }
    final iconWidth = s.icon == null
        ? 0.0
        : iconSize + (s.label.isNotEmpty ? 4.0 : 0.0);
    final cellWidth = padH * 2 + iconWidth + textWidth;
    if (cellWidth > maxCell) maxCell = cellWidth;
  }
  return 6.0 + maxCell * segments.length;
}

int? resolveSegmentedKeyIndex<T>(
  LogicalKeyboardKey key,
  int selected,
  List<AetherSegment<T>> segments,
) {
  if (key == LogicalKeyboardKey.home) {
    for (var i = 0; i < segments.length; i++) {
      if (segments[i].enabled) return i;
    }
    return -1;
  }
  if (key == LogicalKeyboardKey.end) {
    for (var i = segments.length - 1; i >= 0; i--) {
      if (segments[i].enabled) return i;
    }
    return -1;
  }
  var dir = controlKeyDirection(key);
  if (key == LogicalKeyboardKey.arrowUp ||
      key == LogicalKeyboardKey.arrowDown) {
    dir = -dir;
  }
  if (dir == 0) return null;
  for (var i = selected + dir; i >= 0 && i < segments.length; i += dir) {
    if (segments[i].enabled) return i;
  }
  return -1;
}
