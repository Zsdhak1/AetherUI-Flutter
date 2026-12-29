import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../overlay_host.dart';

class PopoverArrowState {
  PopoverArrowState({
    required this.edge,
    required this.arrowOffset,
    required this.anchorNorm,
  });
  AetherPopoverEdge edge;
  double arrowOffset;
  Offset anchorNorm;
  int version = 0;
}

class PopoverArrowScope extends InheritedWidget {
  const PopoverArrowScope({
    super.key,
    required this.state,
    required super.child,
  });
  final PopoverArrowState state;
  static PopoverArrowState? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PopoverArrowScope>()?.state;
  @override
  bool updateShouldNotify(PopoverArrowScope old) => state != old.state;
}

/// Full-size content participates in layout once. Only the underlying surface

Widget placeOverlayPopup(
  BuildContext context,
  Rect anchor,
  Size viewport,
  AetherOverlayController controller,
  Widget child, {
  required double width,
  double height = 320,
  bool preferAbove = false,
  bool side = false,
  bool morphEnabled = true,
  bool adaptiveStart = false,
  double overlap = 0,
  bool mobileSheet = false,
}) {
  final safe = MediaQuery.paddingOf(context);
  final shapes = AetherTheme.shapesOf(context);
  final left = safe.left + 8,
      right = viewport.width - safe.right - 8,
      top = safe.top + 8,
      bottom =
          viewport.height -
          MediaQuery.viewInsetsOf(context).bottom -
          safe.bottom -
          8;
  if (mobileSheet) {
    final maxW = math.max(0.0, right - left);
    final sheetW = math.min(
      maxW,
      math.max(width, math.min(math.max(240.0, viewport.width - 24), 420.0)),
    );
    final x = ((viewport.width - sheetW) * 0.5)
        .clamp(left, math.max(left, right - sheetW))
        .toDouble();
    final keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;
    final bottomEdge = viewport.height - keyboardBottom - 4;
    return Stack(
      children: [
        Positioned(
          left: x,
          width: sheetW,
          bottom: keyboardBottom + 4,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: math.max(
                0.0,
                math.min(height + safe.bottom + 24, bottomEdge - top),
              ),
            ),
            child: AetherMorphingPopup(
              controller: controller,
              origin: Alignment.bottomCenter,
              triggerHeight: anchor.height,
              morphEnabled: morphEnabled,
              startSize: Size(sheetW, 28),
              startRadius: shapes.lg,
              child: child,
            ),
          ),
        ),
      ],
    );
  }
  width = math.min(width, math.max(0, right - left));
  final before = anchor.top - 8 - top, after = bottom - anchor.bottom - 8;
  final above = side
      ? anchor.top + height > bottom && anchor.bottom - height >= top
      : preferAbove
      ? before >= height || before >= after
      : after < height && before > after;
  final flip = side
      ? anchor.right - overlap + width > right
      : anchor.left + width > right;
  final x = side
      ? (flip ? anchor.left - width + overlap : anchor.right - overlap)
      : flip
      ? anchor.right - width
      : anchor.left;
  final y = side
      ? (above ? anchor.bottom : anchor.top)
      : above
      ? anchor.top - 8
      : anchor.bottom + 8;
  final edge = y.clamp(top, math.max(top, bottom)).toDouble();
  final origin = Alignment(
    overlayAnchorOf(controller)!.widget.kind == AetherPopupKind.comboBox
        ? 0
        : flip
        ? 1
        : -1,
    above ? 1 : -1,
  );
  final Size? startSize = adaptiveStart && !anchor.isEmpty
      ? Size(
          math.max(24.0, math.min(width * 0.32, math.min(anchor.width, 68.0))),
          math.max(
            22.0,
            math.min(height * 0.18, math.min(anchor.height, 30.0)),
          ),
        )
      : null;
  final double? startRadius = adaptiveStart && !anchor.isEmpty
      ? math.min(anchor.height * 0.5, shapes.md)
      : null;
  return Stack(
    children: [
      Positioned(
        left: x.clamp(left, math.max(left, right - width)),
        width: width,
        top: above ? null : edge,
        bottom: above ? viewport.height - edge : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: math.max(
              0,
              math.min(height, above ? edge - top : bottom - edge),
            ),
          ),
          child: AetherMorphingPopup(
            controller: controller,
            origin: origin,
            triggerHeight: anchor.height,
            morphEnabled: morphEnabled,
            startSize: startSize,
            startRadius: startRadius,
            child: child,
          ),
        ),
      ),
    ],
  );
}

Widget placeOverlayPopover(
  BuildContext context,
  Rect anchor,
  Size viewport,
  AetherOverlayController controller,
  Widget child, {
  required double width,
  double height = 320,
  AetherPopoverEdge preferredEdge = AetherPopoverEdge.auto,
  bool showArrow = true,
  double offset = 8,
  bool morphEnabled = true,
  int elevation = 2,
}) {
  final safe = MediaQuery.paddingOf(context);
  final shapes = AetherTheme.shapesOf(context);
  final margin = 8.0;
  final left = safe.left + margin,
      right = viewport.width - safe.right - margin,
      top = safe.top + margin,
      bottom =
          viewport.height -
          MediaQuery.viewInsetsOf(context).bottom -
          safe.bottom -
          margin;
  final popW = math.min(width, math.max(0.0, right - left));
  final edgePad = shapes.lg + 8;

  final spaceTop = anchor.top - top;
  final spaceBottom = bottom - anchor.bottom;
  final spaceLeft = anchor.left - left;
  final spaceRight = right - anchor.right;
  final needH = height + offset;
  final needW = popW + offset;

  var resolved = preferredEdge;
  if (resolved == AetherPopoverEdge.bottom) {
    if (spaceBottom < needH && spaceTop > spaceBottom) {
      resolved = AetherPopoverEdge.top;
    }
  } else if (resolved == AetherPopoverEdge.top) {
    if (spaceTop < needH && spaceBottom > spaceTop) {
      resolved = AetherPopoverEdge.bottom;
    }
  } else if (resolved == AetherPopoverEdge.right) {
    if (spaceRight < needW && spaceLeft > spaceRight) {
      resolved = AetherPopoverEdge.left;
    }
  } else if (resolved == AetherPopoverEdge.left) {
    if (spaceLeft < needW && spaceRight > spaceLeft) {
      resolved = AetherPopoverEdge.right;
    }
  } else {
    if (spaceBottom >= needH) {
      resolved = AetherPopoverEdge.bottom;
    } else if (spaceTop >= needH) {
      resolved = AetherPopoverEdge.top;
    } else if (spaceRight >= needW) {
      resolved = AetherPopoverEdge.right;
    } else if (spaceLeft >= needW) {
      resolved = AetherPopoverEdge.left;
    } else {
      final verticalBest = math.max(spaceBottom, spaceTop);
      final horizontalBest = math.max(spaceRight, spaceLeft);
      if (verticalBest >= horizontalBest) {
        resolved = spaceBottom >= spaceTop
            ? AetherPopoverEdge.bottom
            : AetherPopoverEdge.top;
      } else {
        resolved = spaceRight >= spaceLeft
            ? AetherPopoverEdge.right
            : AetherPopoverEdge.left;
      }
    }
  }

  final horizontal =
      resolved == AetherPopoverEdge.left || resolved == AetherPopoverEdge.right;
  final maxX = math.max(left, right - popW);
  final rawX = (anchor.center.dx - popW * 0.5)
      .clamp(left, maxX)
      .roundToDouble();
  final maxArrowX = math.max(0.0, popW * 0.5 - edgePad);
  final initialArrowOffset = horizontal
      ? 0.0
      : (anchor.center.dx - (rawX + popW * 0.5))
            .clamp(-maxArrowX, maxArrowX)
            .toDouble();
  final initialNorm = horizontal
      ? const Offset(0.5, 0.5)
      : Offset(
          popW > 0
              ? ((popW * 0.5 + initialArrowOffset) / popW).clamp(0.0, 1.0)
              : 0.5,
          resolved == AetherPopoverEdge.top ? 1.0 : 0.0,
        );
  final arrowState = PopoverArrowState(
    edge: resolved,
    arrowOffset: initialArrowOffset,
    anchorNorm: initialNorm,
  );
  final origin = switch (resolved) {
    AetherPopoverEdge.left => Alignment.centerRight,
    AetherPopoverEdge.right => Alignment.centerLeft,
    AetherPopoverEdge.top => Alignment(initialNorm.dx * 2 - 1, 1),
    _ => Alignment(initialNorm.dx * 2 - 1, -1),
  };

  return CustomSingleChildLayout(
    delegate: _PopoverPositionDelegate(
      anchor: anchor,
      left: left,
      right: right,
      top: top,
      bottom: bottom,
      popW: popW,
      maxHeight: height,
      edge: resolved,
      offset: offset,
      edgePad: edgePad,
      arrowState: arrowState,
    ),
    child: PopoverArrowScope(
      state: arrowState,
      child: AetherMorphingPopup(
        controller: controller,
        origin: origin,
        triggerHeight: anchor.height,
        morphEnabled: morphEnabled,
        resolvedEdge: resolved,
        anchorNorm: initialNorm,
        showArrow: showArrow,
        arrowOffset: initialArrowOffset,
        elevation: elevation,
        child: child,
      ),
    ),
  );
}

class _PopoverPositionDelegate extends SingleChildLayoutDelegate {
  const _PopoverPositionDelegate({
    required this.anchor,
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    required this.popW,
    required this.maxHeight,
    required this.edge,
    required this.offset,
    required this.edgePad,
    required this.arrowState,
  });

  final Rect anchor;
  final double left, right, top, bottom, popW, maxHeight, offset, edgePad;
  final AetherPopoverEdge edge;
  final PopoverArrowState arrowState;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final availH = switch (edge) {
      AetherPopoverEdge.bottom => math.max(
        0.0,
        bottom - anchor.bottom - offset,
      ),
      AetherPopoverEdge.top => math.max(0.0, anchor.top - offset - top),
      _ => math.max(0.0, bottom - top),
    };
    return BoxConstraints.tightFor(width: popW)
        .copyWith(maxHeight: math.min(maxHeight, availH));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final maxX = math.max(left, right - childSize.width);
    final maxY = math.max(top, bottom - childSize.height);
    final double rawX, rawY;
    switch (edge) {
      case AetherPopoverEdge.top:
        rawX = anchor.center.dx - childSize.width * 0.5;
        rawY = anchor.top - childSize.height - offset;
      case AetherPopoverEdge.right:
        rawX = anchor.right + offset;
        rawY = anchor.center.dy - childSize.height * 0.5;
      case AetherPopoverEdge.left:
        rawX = anchor.left - childSize.width - offset;
        rawY = anchor.center.dy - childSize.height * 0.5;
      case AetherPopoverEdge.bottom:
      case AetherPopoverEdge.auto:
        rawX = anchor.center.dx - childSize.width * 0.5;
        rawY = anchor.bottom + offset;
    }
    final cx = rawX.clamp(left, maxX).roundToDouble();
    final cy = rawY.clamp(top, maxY).roundToDouble();
    if (edge == AetherPopoverEdge.top || edge == AetherPopoverEdge.bottom) {
      final maxOff = math.max(0.0, childSize.width * 0.5 - edgePad);
      final off = (anchor.center.dx - (cx + childSize.width * 0.5))
          .clamp(-maxOff, maxOff)
          .toDouble();
      final normX = childSize.width > 0
          ? ((childSize.width * 0.5 + off) / childSize.width).clamp(0.0, 1.0)
          : 0.5;
      arrowState
        ..edge = edge
        ..arrowOffset = off
        ..anchorNorm = Offset(normX, edge == AetherPopoverEdge.top ? 1.0 : 0.0)
        ..version = arrowState.version + 1;
    } else {
      final maxOff = math.max(0.0, childSize.height * 0.5 - edgePad);
      final off = (anchor.center.dy - (cy + childSize.height * 0.5))
          .clamp(-maxOff, maxOff)
          .toDouble();
      final normY = childSize.height > 0
          ? ((childSize.height * 0.5 + off) / childSize.height).clamp(0.0, 1.0)
          : 0.5;
      arrowState
        ..edge = edge
        ..arrowOffset = off
        ..anchorNorm = Offset(edge == AetherPopoverEdge.left ? 1.0 : 0.0, normY)
        ..version = arrowState.version + 1;
    }
    return Offset(cx, cy);
  }

  @override
  bool shouldRelayout(_PopoverPositionDelegate old) =>
      anchor != old.anchor ||
      left != old.left ||
      right != old.right ||
      top != old.top ||
      bottom != old.bottom ||
      popW != old.popW ||
      maxHeight != old.maxHeight ||
      edge != old.edge ||
      offset != old.offset ||
      edgePad != old.edgePad;
}

class TooltipCaretState {
  AetherTooltipPlacement edge = AetherTooltipPlacement.top;
  double offset = 0;
  int version = 0;
}

class OverlayTooltipPositionDelegate extends SingleChildLayoutDelegate {
  const OverlayTooltipPositionDelegate({
    required this.anchor,
    required this.safe,
    required this.maxWidth,
    required this.placement,
    required this.textDirection,
    this.travel = 0,
    this.caretState,
  });

  final Rect anchor;
  final EdgeInsets safe;
  final double maxWidth;
  final AetherTooltipPlacement placement;
  final TextDirection textDirection;
  final double travel;
  final TooltipCaretState? caretState;

  static const double _gap = 8;
  static const double _margin = 8;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final availW = math.max(
      0.0,
      constraints.maxWidth - safe.left - safe.right - _margin * 2,
    );
    final availH = math.max(
      0.0,
      constraints.maxHeight - safe.top - safe.bottom - _margin * 2,
    );
    return BoxConstraints(
      maxWidth: math.min(maxWidth, availW),
      maxHeight: availH,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = safe.left + _margin;
    final right = size.width - safe.right - _margin;
    final top = safe.top + _margin;
    final bottom = size.height - safe.bottom - _margin;
    final maxLeft = math.max(left, right - childSize.width);
    final maxTop = math.max(top, bottom - childSize.height);

    if (placement == AetherTooltipPlacement.start ||
        placement == AetherTooltipPlacement.end) {
      final preferLeft =
          (placement == AetherTooltipPlacement.start) ==
          (textDirection == TextDirection.ltr);
      final spaceLeft = anchor.left - _gap - left;
      final spaceRight = right - anchor.right - _gap;
      final onLeft = preferLeft
          ? (spaceLeft >= childSize.width || spaceLeft >= spaceRight)
          : (spaceRight < childSize.width && spaceLeft > spaceRight);
      final rawX = onLeft
          ? anchor.left - _gap - childSize.width
          : anchor.right + _gap;
      final rawY = anchor.center.dy - childSize.height / 2;
      final cx = rawX.clamp(left, maxLeft).toDouble();
      final cy = rawY.clamp(top, maxTop).toDouble();
      final maxOff = math.max(0.0, childSize.height * 0.5 - 10.0);
      if (caretState != null) {
        caretState!
          ..edge = onLeft
              ? AetherTooltipPlacement.start
              : AetherTooltipPlacement.end
          ..offset = (anchor.center.dy - (cy + childSize.height * 0.5)).clamp(
            -maxOff,
            maxOff,
          )
          ..version = caretState!.version + 1;
      }
      return Offset(cx + (onLeft ? travel : -travel), cy);
    }

    final before = anchor.top - _gap - top;
    final after = bottom - anchor.bottom - _gap;
    final preferAbove = placement == AetherTooltipPlacement.top;
    final above = preferAbove
        ? (before >= childSize.height || before >= after)
        : (after < childSize.height && before > after);
    final rawX = anchor.center.dx - childSize.width / 2;
    final rawY = above
        ? anchor.top - _gap - childSize.height
        : anchor.bottom + _gap;
    final cx = rawX.clamp(left, maxLeft).toDouble();
    final cy = rawY.clamp(top, maxTop).toDouble();
    final maxOff = math.max(0.0, childSize.width * 0.5 - 10.0);
    if (caretState != null) {
      caretState!
        ..edge = above
            ? AetherTooltipPlacement.top
            : AetherTooltipPlacement.bottom
        ..offset = (anchor.center.dx - (cx + childSize.width * 0.5)).clamp(
          -maxOff,
          maxOff,
        )
        ..version = caretState!.version + 1;
    }
    return Offset(cx, cy + (above ? travel : -travel));
  }

  @override
  bool shouldRelayout(OverlayTooltipPositionDelegate old) =>
      anchor != old.anchor ||
      safe != old.safe ||
      maxWidth != old.maxWidth ||
      placement != old.placement ||
      textDirection != old.textDirection ||
      travel != old.travel;
}
