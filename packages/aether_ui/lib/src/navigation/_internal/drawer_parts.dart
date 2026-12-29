import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../../surface_lab.dart';
import '../../core/motion_effects.dart';

class DrawerOverlayPanel extends StatelessWidget {
  const DrawerOverlayPanel({
    super.key,
    required this.edge,
    required this.isHorizontalEdge,
    required this.sign,
    required this.floating,
    required this.reduced,
    required this.resizing,
    required this.canSwipeClose,
    required this.width,
    required this.height,
    required this.inset,
    required this.span,
    required this.radius,
    required this.accent,
    required this.line,
    required this.dark,
    required this.colors,
    required this.control,
    required this.header,
    required this.drawer,
    this.footer,
    this.resizeHandle,
  });

  final AetherDrawerEdge edge;
  final bool isHorizontalEdge, floating, reduced, resizing, canSwipeClose;
  final double sign, width, height, inset, span, line;
  final BorderRadius radius;
  final Color accent;
  final bool dark;
  final AetherColorPalette colors;
  final AetherOverlayController control;
  final Widget header;
  final Widget drawer;
  final Widget? footer;
  final Widget? resizeHandle;

  @override
  Widget build(BuildContext context) {
    final p = control.progress;
    void onDragUpdate(DragUpdateDetails d) {
      final delta = isHorizontalEdge ? d.delta.dy : d.delta.dx;
      p.snapTo((p.value + sign * delta / math.max(1, span)).clamp(0, 1));
    }

    void onDragEnd(DragEndDetails d) {
      final vel = isHorizontalEdge
          ? d.velocity.pixelsPerSecond.dy
          : d.velocity.pixelsPerSecond.dx;
      if (p.value < .65 || sign * vel < -800) {
        control.close();
      } else {
        p.animateTo(1);
      }
    }

    final alignment = switch (edge) {
      AetherDrawerEdge.left => Alignment.centerLeft,
      AetherDrawerEdge.right => Alignment.centerRight,
      AetherDrawerEdge.top => Alignment.topCenter,
      AetherDrawerEdge.bottom => Alignment.bottomCenter,
    };
    final shadowOffset = floating
        ? const Offset(0, -1)
        : switch (edge) {
            AetherDrawerEdge.right => const Offset(-6, 0),
            AetherDrawerEdge.left => const Offset(6, 0),
            AetherDrawerEdge.bottom => const Offset(0, -6),
            AetherDrawerEdge.top => const Offset(0, 6),
          };
    final lab = AetherSurfaceLab.maybeOf(context);
    final borderColor = resizing
        ? accent
        : (AetherTheme.of(context).contrastLevel >= 0.8
              ? colors.outlineVariant
              : null);
    final innerContent = SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Expanded(
            child: ListenableBuilder(
              listenable: p,
              child: drawer,
              builder: (_, child) => Opacity(
                opacity: reduced
                    ? 1.0
                    : ((p.value - 0.15) / 0.85).clamp(0.0, 1.0),
                child: child,
              ),
            ),
          ),
          if (footer != null)
            DecoratedBox(
              decoration: BoxDecoration(
                color: dark
                    ? Colors.white.withValues(alpha: 0.03)
                    : colors.surfaceContainerLow,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(
                    math.max(0.0, radius.bottomLeft.x - 1),
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AetherDivider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: footer!,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    final panelStack = Stack(
      fit: StackFit.expand,
      children: [
        if (lab == null)
          AetherElevationShadow(
            elevation: 2,
            borderRadius: radius,
            offset: shadowOffset,
          ),
        AetherSurfaceBox(
          lab: lab,
          borderRadius: radius,
          fill: colors.surfaceContainerLow,
          borderColor: borderColor,
          borderWidth: borderColor == null ? 0 : line,
          elevation: lab == null ? 0 : 2,
          height: 1.8,
          child: ClipRRect(borderRadius: radius, child: innerContent),
        ),
        ?resizeHandle,
      ],
    );
    return Align(
      alignment: alignment,
      child: Padding(
        padding: EdgeInsets.all(inset),
        child: ListenableBuilder(
          listenable: p,
          builder: (_, child) => Transform.translate(
            offset: isHorizontalEdge
                ? Offset(0, sign * (height + inset) * (p.value - 1))
                : Offset(sign * (width + inset) * (p.value - 1), 0),
            child: child,
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragUpdate: canSwipeClose && !isHorizontalEdge
                ? onDragUpdate
                : null,
            onHorizontalDragCancel: canSwipeClose && !isHorizontalEdge
                ? () => p.animateTo(1)
                : null,
            onHorizontalDragEnd: canSwipeClose && !isHorizontalEdge
                ? onDragEnd
                : null,
            onVerticalDragUpdate: canSwipeClose && isHorizontalEdge
                ? onDragUpdate
                : null,
            onVerticalDragCancel: canSwipeClose && isHorizontalEdge
                ? () => p.animateTo(1)
                : null,
            onVerticalDragEnd: canSwipeClose && isHorizontalEdge
                ? onDragEnd
                : null,
            child: SizedBox(width: width, height: height, child: panelStack),
          ),
        ),
      ),
    );
  }
}

class DrawerResizeHandle extends StatelessWidget {
  const DrawerResizeHandle({
    super.key,
    required this.edge,
    required this.isHorizontalEdge,
    required this.resizing,
    required this.resizeHover,
    required this.accent,
    required this.outlineVariant,
    required this.pillExtent,
    required this.pillOpacity,
    required this.onHoverChanged,
    required this.onResizeStart,
    required this.onResizeDelta,
    required this.onResizeEnd,
  });

  final AetherDrawerEdge edge;
  final bool isHorizontalEdge, resizing, resizeHover;
  final Color accent, outlineVariant;
  final AetherTimedScalar pillExtent, pillOpacity;
  final ValueChanged<bool> onHoverChanged;
  final VoidCallback onResizeStart, onResizeEnd;
  final ValueChanged<double> onResizeDelta;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: isHorizontalEdge ? 0 : (edge == AetherDrawerEdge.left ? null : 0),
      right: isHorizontalEdge ? 0 : (edge == AetherDrawerEdge.right ? null : 0),
      top: !isHorizontalEdge ? 0 : (edge == AetherDrawerEdge.top ? null : 0),
      bottom: !isHorizontalEdge
          ? 0
          : (edge == AetherDrawerEdge.bottom ? null : 0),
      width: isHorizontalEdge ? null : 10,
      height: isHorizontalEdge ? 10 : null,
      child: MouseRegion(
        cursor: isHorizontalEdge
            ? SystemMouseCursors.resizeRow
            : SystemMouseCursors.resizeColumn,
        onEnter: (_) => onHoverChanged(true),
        onExit: (_) => onHoverChanged(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragStart: !isHorizontalEdge
              ? (_) => onResizeStart()
              : null,
          onHorizontalDragUpdate: !isHorizontalEdge
              ? (d) => onResizeDelta(
                  edge == AetherDrawerEdge.right ? -d.delta.dx : d.delta.dx,
                )
              : null,
          onHorizontalDragEnd: !isHorizontalEdge ? (_) => onResizeEnd() : null,
          onHorizontalDragCancel: !isHorizontalEdge ? onResizeEnd : null,
          onVerticalDragStart: isHorizontalEdge ? (_) => onResizeStart() : null,
          onVerticalDragUpdate: isHorizontalEdge
              ? (d) => onResizeDelta(
                  edge == AetherDrawerEdge.bottom ? -d.delta.dy : d.delta.dy,
                )
              : null,
          onVerticalDragEnd: isHorizontalEdge ? (_) => onResizeEnd() : null,
          onVerticalDragCancel: isHorizontalEdge ? onResizeEnd : null,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (resizing)
                Align(
                  alignment: switch (edge) {
                    AetherDrawerEdge.left => Alignment.centerRight,
                    AetherDrawerEdge.right => Alignment.centerLeft,
                    AetherDrawerEdge.top => Alignment.bottomCenter,
                    AetherDrawerEdge.bottom => Alignment.topCenter,
                  },
                  child: Container(
                    width: isHorizontalEdge ? double.infinity : 2,
                    height: isHorizontalEdge ? 2 : double.infinity,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ),
              ListenableBuilder(
                listenable: Listenable.merge([pillExtent, pillOpacity]),
                builder: (_, _) => Container(
                  width: isHorizontalEdge ? pillExtent.value : 4,
                  height: isHorizontalEdge ? 4 : pillExtent.value,
                  decoration: BoxDecoration(
                    color: (resizing || resizeHover ? accent : outlineVariant)
                        .withValues(alpha: pillOpacity.value),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DrawerEdgeSwipeZone extends StatelessWidget {
  const DrawerEdgeSwipeZone({
    super.key,
    required this.edge,
    required this.isHorizontalEdge,
    required this.sign,
    required this.extent,
    required this.handle,
  });

  final AetherDrawerEdge edge;
  final bool isHorizontalEdge;
  final double sign, extent;
  final AetherOverlayController handle;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: isHorizontalEdge ? 0 : (edge == AetherDrawerEdge.right ? null : 0),
      right: isHorizontalEdge ? 0 : (edge == AetherDrawerEdge.right ? 0 : null),
      top: !isHorizontalEdge ? 0 : (edge == AetherDrawerEdge.bottom ? null : 0),
      bottom: !isHorizontalEdge
          ? 0
          : (edge == AetherDrawerEdge.bottom ? 0 : null),
      width: isHorizontalEdge ? null : 16,
      height: isHorizontalEdge ? 16 : null,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragUpdate: !isHorizontalEdge
            ? (d) {
                final delta = sign * d.delta.dx;
                if (!handle.isOpen && delta <= 0) return;
                handle.open();
                final width = math.min(
                  extent,
                  MediaQuery.sizeOf(context).width,
                );
                final p = handle.progress;
                p.snapTo((p.value + delta / width).clamp(0, 1));
              }
            : null,
        onHorizontalDragEnd: !isHorizontalEdge
            ? (d) {
                if (!handle.isOpen) return;
                if (handle.progress.value >= .35 ||
                    sign * d.velocity.pixelsPerSecond.dx > 800) {
                  handle.progress.animateTo(1);
                } else {
                  handle.close();
                }
              }
            : null,
        onHorizontalDragCancel: !isHorizontalEdge ? handle.close : null,
        onVerticalDragUpdate: isHorizontalEdge
            ? (d) {
                final delta = sign * d.delta.dy;
                if (!handle.isOpen && delta <= 0) return;
                handle.open();
                final height = math.min(
                  extent,
                  MediaQuery.sizeOf(context).height,
                );
                final p = handle.progress;
                p.snapTo((p.value + delta / height).clamp(0, 1));
              }
            : null,
        onVerticalDragEnd: isHorizontalEdge
            ? (d) {
                if (!handle.isOpen) return;
                if (handle.progress.value >= .35 ||
                    sign * d.velocity.pixelsPerSecond.dy > 800) {
                  handle.progress.animateTo(1);
                } else {
                  handle.close();
                }
              }
            : null,
        onVerticalDragCancel: isHorizontalEdge ? handle.close : null,
      ),
    );
  }
}
