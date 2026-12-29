import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '_internal/split_handle.dart';

class AetherSplitPane {
  const AetherSplitPane({
    required this.child,
    this.ratio = 1,
    this.minExtent = 0,
    this.maxExtent = double.infinity,
    this.visible = true,
  }) : assert(ratio > 0),
       assert(minExtent >= 0 && maxExtent >= minExtent);
  final Widget child;
  final double ratio, minExtent, maxExtent;
  final bool visible;
}

class AetherSplitView extends StatefulWidget {
  const AetherSplitView({
    super.key,
    required this.panes,
    this.axis = Axis.horizontal,
    this.handleSize = 12.0,
    this.touchHandleSize = 24.0,
    this.showGripPill = true,
    this.showHairline = true,
    this.tone = AetherTone.primary,
    this.onHandleDoubleTap,
  }) : assert(panes.length > 0),
       assert(handleSize > 0 && touchHandleSize > 0);
  final List<AetherSplitPane> panes;
  final Axis axis;
  final double handleSize, touchHandleSize;
  final bool showGripPill, showHairline;
  final AetherTone tone;
  final VoidCallback? onHandleDoubleTap;
  @override
  State<AetherSplitView> createState() => _SplitState();
}

class _SplitState extends State<AetherSplitView> {
  List<double>? ratios;
  late List<AetherSpringController> _visibility;

  List<AetherSpringController> _createVisibility() => [
    for (final p in widget.panes)
      AetherSpringController(
        value: p.visible ? 1.0 : 0.0,
        spec: AetherMotionTokens.sheetSmooth,
      ),
  ];

  @override
  void initState() {
    super.initState();
    _visibility = _createVisibility();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = AetherTheme.motionOf(context).reduceMotion;
    for (final c in _visibility) {
      c.reduceMotion = reduced;
    }
  }

  @override
  void didUpdateWidget(AetherSplitView old) {
    super.didUpdateWidget(old);
    if (widget.axis != old.axis || widget.panes.length != old.panes.length) {
      for (final c in _visibility) {
        c.dispose();
      }
      _visibility = _createVisibility();
      final reduced = AetherTheme.motionOf(context).reduceMotion;
      for (final c in _visibility) {
        c.reduceMotion = reduced;
      }
      ratios = null;
    } else {
      for (var i = 0; i < widget.panes.length; i++) {
        if (widget.panes[i].visible != old.panes[i].visible) {
          _visibility[i].animateTo(widget.panes[i].visible ? 1.0 : 0.0);
        }
      }
    }
  }

  @override
  void dispose() {
    for (final c in _visibility) {
      c.dispose();
    }
    super.dispose();
  }

  // Redistribute residual space among panes that have not reached a limit.
  Map<int, double> _solveSubset(
    List<int> indices,
    double space,
    List<double> weights,
  ) {
    if (indices.isEmpty) return const {};
    final panes = widget.panes;
    final out = <int, double>{for (final i in indices) i: panes[i].minExtent};
    final minimum = indices.fold(0.0, (s, i) => s + panes[i].minExtent);
    if (minimum >= space) {
      return {
        for (final i in indices)
          i: minimum == 0 ? 0.0 : panes[i].minExtent * space / minimum,
      };
    }
    final total = indices.fold(0.0, (s, i) => s + weights[i]);
    for (final i in indices) {
      final share = total == 0 ? 1 / indices.length : weights[i] / total;
      out[i] = (space * share).clamp(panes[i].minExtent, panes[i].maxExtent);
    }
    for (var pass = 0; pass < indices.length; pass++) {
      final used = indices.fold(0.0, (s, i) => s + out[i]!);
      final left = space - used;
      if (left.abs() < .0001) break;
      final free = [
        for (final i in indices)
          if (left > 0
              ? out[i]! < panes[i].maxExtent
              : out[i]! > panes[i].minExtent)
            i,
      ];
      if (free.isEmpty) break;
      final sum = free.fold(0.0, (s, i) => s + weights[i]);
      for (final i in free) {
        final share = sum == 0 ? 1 / free.length : weights[i] / sum;
        out[i] = (out[i]! + left * share).clamp(
          panes[i].minExtent,
          panes[i].maxExtent,
        );
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = widget.axis == Axis.horizontal;
    final panes = widget.panes;
    final touch = AetherTheme.metricsOf(context).density == AetherDensity.touch;
    return LayoutBuilder(
      builder: (_, box) {
        final extent = horizontal ? box.maxWidth : box.maxHeight;
        final handle = math.min(
          touch
              ? math.max(widget.handleSize, widget.touchHandleSize)
              : widget.handleSize,
          extent / panes.length,
        );
        return ListenableBuilder(
          listenable: Listenable.merge(_visibility),
          builder: (_, _) {
            final weights = ratios ?? [for (final p in panes) p.ratio];
            final p = [for (final v in _visibility) v.value.clamp(0.0, 1.0)];
            final active = [
              for (var i = 0; i < panes.length; i++)
                if (p[i] > 0.001 || panes[i].visible) i,
            ];
            if (active.isEmpty) return const SizedBox.shrink();

            final divFactor = List<double>.filled(
              math.max(0, panes.length - 1),
              0.0,
            );
            double totalHandle = 0.0;
            for (var i = 0; i < panes.length - 1; i++) {
              double maxRight = 0.0;
              for (var k = i + 1; k < panes.length; k++) {
                if (p[k] > maxRight) maxRight = p[k];
              }
              divFactor[i] = math.min(p[i], maxRight);
              totalHandle += handle * divFactor[i];
            }
            final usableSpan = math.max(0.0, extent - totalHandle);
            final fullHandleSpan = math.max(
              0.0,
              extent - handle * math.max(0, active.length - 1),
            );
            final targets = _solveSubset(active, fullHandleSpan, weights);
            final steady = [
              for (final i in active)
                if (p[i] >= 0.999) i,
            ];
            final animating = [
              for (final i in active)
                if (p[i] < 0.999) i,
            ];
            final actual = List<double>.filled(panes.length, 0.0);
            double animatedSum = 0.0;
            for (final i in animating) {
              actual[i] = (targets[i] ?? 0.0) * p[i];
              animatedSum += actual[i];
            }
            if (steady.isNotEmpty) {
              final steadySpan = math.max(0.0, usableSpan - animatedSum);
              final steadyWidths = _solveSubset(steady, steadySpan, weights);
              for (final i in steady) {
                actual[i] = steadyWidths[i] ?? 0.0;
              }
            } else if (animatedSum > usableSpan && animatedSum > 0) {
              final scale = usableSpan / animatedSum;
              for (final i in animating) {
                actual[i] *= scale;
              }
            }

            void resize(int leftIdx, int rightIdx, DragUpdateDetails d) {
              if (p[leftIdx] < 0.999 || p[rightIdx] < 0.999) return;
              final a = panes[leftIdx], b = panes[rightIdx];
              final min = math.max(
                a.minExtent - actual[leftIdx],
                actual[rightIdx] - b.maxExtent,
              );
              final max = math.min(
                a.maxExtent - actual[leftIdx],
                actual[rightIdx] - b.minExtent,
              );
              if (min > max || usableSpan <= 0) return;
              final delta = (horizontal ? d.delta.dx : d.delta.dy).clamp(
                min,
                max,
              );
              final next = List<double>.from(weights);
              final baseSum = active.fold(0.0, (s, i) => s + weights[i]);
              final nextTotal = usableSpan > 0 && baseSum > 0
                  ? usableSpan
                  : 1.0;
              for (final i in active) {
                next[i] = actual[i];
              }
              next[leftIdx] = actual[leftIdx] + delta;
              next[rightIdx] = actual[rightIdx] - delta;
              final activeWeightSum = active.fold(
                0.0,
                (s, i) => s + weights[i],
              );
              final scale = activeWeightSum > 0
                  ? activeWeightSum / nextTotal
                  : 1.0;
              for (var i = 0; i < panes.length; i++) {
                if (!active.contains(i)) {
                  next[i] = weights[i] / scale;
                }
              }
              setState(() => ratios = next);
            }

            final children = <Widget>[];
            for (var i = 0; i < panes.length; i++) {
              if (p[i] > 0.001 || panes[i].visible) {
                if (p[i] < 0.999) {
                  final targetExtent = targets[i] ?? 0.0;
                  final align = horizontal
                      ? (i == 0 ? Alignment.centerRight : Alignment.centerLeft)
                      : (i == 0 ? Alignment.bottomCenter : Alignment.topCenter);
                  final inner = IgnorePointer(
                    ignoring: !panes[i].visible,
                    child: ExcludeFocus(
                      excluding: !panes[i].visible,
                      child: panes[i].child,
                    ),
                  );
                  children.add(
                    SizedBox(
                      width: horizontal ? actual[i] : null,
                      height: horizontal ? null : actual[i],
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: align,
                          minWidth: horizontal ? targetExtent : null,
                          maxWidth: horizontal ? targetExtent : null,
                          minHeight: horizontal ? null : targetExtent,
                          maxHeight: horizontal ? null : targetExtent,
                          child: inner,
                        ),
                      ),
                    ),
                  );
                } else {
                  children.add(
                    SizedBox(
                      width: horizontal ? actual[i] : null,
                      height: horizontal ? null : actual[i],
                      child: ClipRect(child: panes[i].child),
                    ),
                  );
                }
              }
              if (i < panes.length - 1 && divFactor[i] > 0.001) {
                var leftIdx = -1;
                for (var k = i; k >= 0; k--) {
                  if (p[k] > 0.001) {
                    leftIdx = k;
                    break;
                  }
                }
                var rightIdx = -1;
                for (var k = i + 1; k < panes.length; k++) {
                  if (p[k] > 0.001) {
                    rightIdx = k;
                    break;
                  }
                }
                final slotExtent = handle * divFactor[i];
                final canDrag =
                    leftIdx >= 0 &&
                    rightIdx >= 0 &&
                    p[leftIdx] >= 0.999 &&
                    p[rightIdx] >= 0.999;
                children.add(
                  NavSplitHandle(
                    horizontal: horizontal,
                    slotExtent: slotExtent,
                    handleSize: widget.handleSize,
                    opacityFactor: divFactor[i],
                    canDrag: canDrag,
                    showGripPill: widget.showGripPill,
                    showHairline: widget.showHairline,
                    tone: widget.tone,
                    onDoubleTap: () {
                      if (widget.onHandleDoubleTap != null) {
                        widget.onHandleDoubleTap!();
                      } else {
                        setState(() => ratios = null);
                      }
                    },
                    onDragUpdate: canDrag
                        ? (d) => resize(leftIdx, rightIdx, d)
                        : null,
                  ),
                );
              }
            }

            return Flex(
              direction: widget.axis,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            );
          },
        );
      },
    );
  }
}
