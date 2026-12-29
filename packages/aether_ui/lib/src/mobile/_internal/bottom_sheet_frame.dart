import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../../surface_lab.dart';
import '../sheet_controller.dart';
import 'mobile_primitives.dart';
import 'sheet_route.dart';

class MobileBottomSheetFrame extends StatefulWidget {
  const MobileBottomSheetFrame({
    super.key,
    required this.progressListenable,
    required this.progressValue,
    required this.onClose,
    required this.config,
    this.scrimFactor,
  });

  final Listenable progressListenable;
  final double Function() progressValue;
  final void Function([Object? result]) onClose;
  final BottomSheetConfig config;
  final ValueNotifier<double>? scrimFactor;

  @override
  State<MobileBottomSheetFrame> createState() => _MobileBottomSheetFrameState();
}

class _MobileBottomSheetFrameState extends State<MobileBottomSheetFrame> {
  final position = mobileSpring();
  late var detent =
      widget.config.sheetController?.currentDetent ??
      widget.config.initialDetent;
  List<double> stops = [];
  double start = 0, dy = 0, _maxH = 600;
  bool _handlePressed = false, _inLayoutResize = false, _disposed = false;
  Stopwatch? clock;

  void _attachController(AetherSheetController? controller) {
    if (controller == null) return;
    attachSheetController(
      controller,
      onMove: (next, animate) {
        final changed = next != detent;
        detent = next;
        if (stops.isNotEmpty) {
          if (animate) {
            position.animateTo(stops[next.index]);
          } else {
            position.snapTo(stops[next.index]);
          }
        }
        if (changed) widget.config.onDetentChanged?.call(next);
      },
      onClose: () => widget.onClose(),
    );
  }

  @override
  void initState() {
    super.initState();
    position.addListener(_syncScrim);
    widget.scrimFactor?.value = 1.0;
    _attachController(widget.config.sheetController);
  }

  @override
  void didUpdateWidget(MobileBottomSheetFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldCtrl = oldWidget.config.sheetController;
    final newCtrl = widget.config.sheetController;
    if (oldCtrl != newCtrl) {
      if (oldCtrl != null) detachSheetController(oldCtrl);
      _attachController(newCtrl);
    }
  }

  void _syncScrim() {
    final s = widget.scrimFactor;
    if (s == null || stops.isEmpty) return;
    final shift = math.max(0.0, stops.first - position.value);
    final curH = math.max(stops.first, position.value);
    final next = (1.0 - shift / math.max(120.0, curH)).clamp(0.0, 1.0);
    if ((s.value - next).abs() <= 1e-6) return;
    if (_inLayoutResize) {
      final target = next;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _disposed || widget.scrimFactor != s) return;
        s.value = target;
      });
    } else {
      s.value = next;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final ctrl = widget.config.sheetController;
    if (ctrl != null) detachSheetController(ctrl);
    position.removeListener(_syncScrim);
    position.dispose();
    super.dispose();
  }

  void resize(double h) {
    final safeH = math.max(0.0, h);
    _maxH = safeH;
    final ratios = widget.config.detentRatios;
    final List<double> next;
    if (ratios == null) {
      final peek = math.min(safeH, math.max(160.0, safeH * .32));
      final half = math.min(safeH, math.max(peek + 40, safeH * .56));
      final full = math.min(safeH, math.max(half + 40, safeH * .9));
      next = [peek, half, full];
    } else {
      final minStop = math.min(72.0, safeH);
      final peekUpper = math.max(minStop, safeH - 80.0);
      final peek = (safeH * ratios.peek).clamp(minStop, peekUpper).toDouble();
      final halfRaw = (safeH * ratios.half).clamp(minStop, safeH).toDouble();
      final half = math.min(safeH, math.max(peek + 24.0, halfRaw));
      final fullRaw = (safeH * ratios.full).clamp(minStop, safeH).toDouble();
      final full = math.min(safeH, math.max(half + 24.0, fullRaw));
      next = [peek, half, full];
    }
    final changed =
        stops.length != 3 ||
        (stops[0] - next[0]).abs() > 1e-6 ||
        (stops[1] - next[1]).abs() > 1e-6 ||
        (stops[2] - next[2]).abs() > 1e-6;
    if (changed) {
      stops = next;
      _inLayoutResize = true;
      try {
        position.snapTo(stops[detent.index]);
      } finally {
        _inLayoutResize = false;
      }
    }
  }

  void begin() {
    clock = GestureBinding.instance.samplingClock.stopwatch()..start();
    start = position.value;
    dy = 0;
  }

  void drag(double delta) {
    if (clock == null) begin();
    dy += delta;
    final h = start - dy;
    final excess = h - stops.last;
    position.snapTo(
      excess > 0
          ? math.min(
              math.max(stops.last, _maxH - 12),
              stops.last + 28 * (1 - math.exp(-excess / 140)),
            )
          : h < stops.first && !widget.config.dismissible
          ? stops.first - math.min(40, (stops.first - h) * .25)
          : h,
    );
  }

  void nested(double delta) {
    if (delta < 0 && clock == null) return;
    if (clock == null) begin();
    drag(math.max(-dy, delta));
  }

  void release({bool cancel = false}) {
    if (_handlePressed) setState(() => _handlePressed = false);
    if (clock == null) return;
    final ms = clock!.elapsedMilliseconds;
    clock = null;
    final value = position.value;
    final down = stops.first - value;
    final dismiss =
        widget.config.dismissible &&
        (down >= 72 ||
            down >= 28 && ms <= 260 ||
            dy >= 24 && down >= -12 && ms <= 240);
    if (!cancel && dismiss) {
      mobileTick(AetherHapticStyle.light);
      widget.onClose();
      return;
    }
    if (!cancel) {
      final nearest = AetherSheetDetent.values.reduce(
        (a, b) =>
            (value - stops[a.index]).abs() <= (value - stops[b.index]).abs()
            ? a
            : b,
      );
      if (nearest != detent) {
        detent = nearest;
        mobileTick();
        final ctrl = widget.config.sheetController;
        if (ctrl != null) syncSheetControllerDetent(ctrl, detent);
        widget.config.onDetentChanged?.call(detent);
      }
    }
    position.animateTo(stops[detent.index]);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AetherTheme.colorsOf(context), b = widget.config;
    final radius = Radius.circular(AetherTheme.shapesOf(context).lgIncreased);
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    position.reduceMotion = reduce;
    final progress = widget.progressListenable;
    return Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: LayoutBuilder(
        builder: (context, limits) {
          resize(limits.maxHeight);
          if (limits.maxHeight <= 0 || stops.last <= 0) {
            return const SizedBox.shrink();
          }
          Widget content = Column(
            children: [
              ?b.header,
              Expanded(child: b.child),
              ?b.footer,
            ],
          );
          if (b.nestedScroll) {
            content = MobileTopPull(
              pull: nested,
              end: () => release(),
              cancel: () => release(cancel: true),
              child: content,
            );
          }
          final body = GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onVerticalDragDown: (_) => begin(),
            onVerticalDragUpdate: (d) => drag(d.delta.dy),
            onVerticalDragEnd: (_) => release(),
            onVerticalDragCancel: () {
              if (dy != 0) {
                release(cancel: true);
              } else {
                clock = null;
              }
            },
            child: Builder(
              builder: (ctx) {
                final lab = AetherSurfaceLab.maybeOf(ctx);
                final sheetRadius = BorderRadius.vertical(top: radius);
                final inner = SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MouseRegion(
                        cursor: SystemMouseCursors.resizeUpDown,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTapDown: (_) =>
                              setState(() => _handlePressed = true),
                          onTapUp: (_) =>
                              setState(() => _handlePressed = false),
                          onTapCancel: () =>
                              setState(() => _handlePressed = false),
                          child: SizedBox(
                            height: 28,
                            width: double.infinity,
                            child: Center(
                              child: Container(
                                width: 38,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: _handlePressed
                                      ? colors.onSurfaceVariant
                                      : colors.outlineVariant,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(child: content),
                    ],
                  ),
                );
                return AetherSurfaceBox(
                  lab: lab,
                  borderRadius: sheetRadius,
                  fill: colors.surfaceContainerHigh,
                  elevation: 2,
                  height: 1.8,
                  child: ClipRRect(
                    borderRadius: sheetRadius,
                    child: Material(
                      type: MaterialType.transparency,
                      child: LayoutBuilder(
                        builder: (_, box) => box.maxHeight < 72
                            ? OverflowBox(
                                alignment: Alignment.topCenter,
                                minHeight: 72,
                                maxHeight: 72,
                                child: inner,
                              )
                            : inner,
                      ),
                    ),
                  ),
                );
              },
            ),
          );
          return Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListenableBuilder(
                listenable: Listenable.merge([progress, position]),
                child: body,
                builder: (_, child) {
                  final p = widget.progressValue().clamp(0.0, 1.0);
                  final shift = math.max(0.0, stops.first - position.value);
                  return FractionalTranslation(
                    translation: Offset(0, 1 - p),
                    child: Transform.translate(
                      offset: Offset(0, shift),
                      child: SizedBox(
                        height: math.max(stops.first, position.value),
                        child: child,
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
