import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../interaction/cell_hover.dart';
import 'date_time_trigger.dart';

class DateTimeCalendarGrid extends StatefulWidget {
  const DateTimeCalendarGrid({
    super.key,
    required this.months,
    required this.start,
    required this.count,
    required this.selected,
    required this.onPick,
  });
  final bool months;
  final int start, count, selected;
  final ValueChanged<int> onPick;
  @override
  State<DateTimeCalendarGrid> createState() => _Grid();
}

class _Grid extends State<DateTimeCalendarGrid> {
  int get columns => widget.months ? 3 : 7;
  double get width => widget.months ? 80 : 34;
  double get height => widget.months ? 50 : 34;
  int get index => widget.start + widget.selected - 1;
  late final x = AetherSpringController(
    value: index % columns * width,
    spec: dateTimeSpringSpec(780, 0.66),
  );
  late final y = AetherSpringController(
    value: index ~/ columns * height,
    spec: dateTimeSpringSpec(780, 0.66),
  );
  late final grab = AetherSpringController(spec: dateTimeSpringSpec(950, 0.64));
  late final _hover = AetherHoverIndicatorController(
    hideOnSelected: true,
    geometrySpec: dateTimeSpringSpec(680, 0.72),
    opacitySpec: dateTimeSpringSpec(1400, 0.90),
  );
  bool _dragging = false;
  int? _pointer;
  int _lastPicked = -1;

  bool _isValidCell(int i) =>
      i >= widget.start && i < widget.start + widget.count;

  int _cellAt(Offset p) {
    final col = (p.dx / width).floor().clamp(0, columns - 1);
    final maxRows = widget.months ? 4 : 6;
    final row = (p.dy / height).floor().clamp(0, maxRows - 1);
    return row * columns + col;
  }

  void _setDragging(bool active) {
    if (_dragging == active) return;
    _dragging = active;
    _hover.setDragging(active);
    final moveSpec = active
        ? dateTimeSpringSpec(1800, 0.92)
        : dateTimeSpringSpec(780, 0.66);
    x.updateSpec(moveSpec);
    y.updateSpec(moveSpec);
    grab.updateSpec(
      active ? dateTimeSpringSpec(1600, 0.66) : dateTimeSpringSpec(950, 0.64),
    );
    grab.animateTo(active ? 1.0 : 0.0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    for (final s in [x, y, grab]) {
      s.reduceMotion = reduce;
    }
    _hover.reduceMotion = reduce;
  }

  @override
  void didUpdateWidget(DateTimeCalendarGrid old) {
    super.didUpdateWidget(old);
    if (!_dragging) {
      x.updateSpec(dateTimeSpringSpec(780, 0.66));
      y.updateSpec(dateTimeSpringSpec(780, 0.66));
      x.animateTo(index % columns * width);
      y.animateTo(index ~/ columns * height);
    }
  }

  @override
  void dispose() {
    x.dispose();
    y.dispose();
    grab.dispose();
    _hover.dispose();
    super.dispose();
  }

  void _updateDrag(Offset p, {required bool isDown}) {
    final maxW = width * (columns - 1);
    final maxH = height * ((widget.months ? 4 : 6) - 1);
    final i = _cellAt(p);
    if (isDown && !_isValidCell(i)) return;
    if (isDown) _setDragging(true);
    if (!_dragging) return;
    x.animateTo((p.dx - width * 0.5).clamp(0.0, maxW));
    y.animateTo((p.dy - height * 0.5).clamp(0.0, maxH));
    if (_isValidCell(i)) {
      final n = i - widget.start + 1;
      if (n != _lastPicked) {
        _lastPicked = n;
        if (!widget.months) widget.onPick(n);
      }
    }
  }

  void _endDrag(Offset? p) {
    final wasDragging = _dragging;
    int? commitN;
    if (wasDragging && p != null) {
      final i = _cellAt(p);
      if (_isValidCell(i)) commitN = i - widget.start + 1;
    }
    final fallbackN = _lastPicked > 0 ? _lastPicked : null;
    _lastPicked = -1;
    _pointer = null;
    _setDragging(false);
    if (wasDragging) {
      final pick = commitN ?? fallbackN;
      if (pick != null) {
        x.animateTo((widget.start + pick - 1) % columns * width);
        y.animateTo((widget.start + pick - 1) ~/ columns * height);
        widget.onPick(pick);
      } else {
        x.animateTo(index % columns * width);
        y.animateTo(index ~/ columns * height);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    return SizedBox(
      key: ValueKey(widget.months ? 'monthGrid' : 'dayGrid'),
      width: width * columns,
      height: height * (widget.months ? 4 : 6),
      child: CellHover(
        controller: _hover,
        columns: columns,
        count: widget.start + widget.count,
        enabled: _isValidCell,
        selected: (i) => i == index,
        hideOnSelected: true,
        stride: height,
        borderRadius: BorderRadius.circular(shapes.sm),
        child: RawGestureDetector(
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  EagerGestureRecognizer.new,
                  (_) {},
                ),
          },
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (e) {
              if (_pointer != null) return;
              final i = _cellAt(e.localPosition);
              if (!_isValidCell(i)) return;
              _pointer = e.pointer;
              _updateDrag(e.localPosition, isDown: true);
            },
            onPointerMove: (e) {
              if (e.pointer == _pointer) {
                _updateDrag(e.localPosition, isDown: false);
              }
            },
            onPointerUp: (e) {
              if (e.pointer == _pointer) _endDrag(e.localPosition);
            },
            onPointerCancel: (e) {
              if (e.pointer == _pointer) _endDrag(null);
            },
            child: Stack(
              children: [
                ListenableBuilder(
                  listenable: Listenable.merge([x, y, grab]),
                  builder: (_, _) {
                    final velX = reduce
                        ? 0.0
                        : math.min(0.08, x.velocity.abs() / 4500.0);
                    final velY = reduce
                        ? 0.0
                        : math.min(0.08, y.velocity.abs() / 4500.0);
                    final grabScale = 1.0 + grab.value * 0.14;
                    return Positioned(
                      left: x.value + 3,
                      top: y.value + 3,
                      width: width - 6,
                      height: height - 6,
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.diagonal3Values(
                          grabScale + velX - velY * 0.5,
                          grabScale + velY - velX * 0.5,
                          1.0,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: c.primaryContainer,
                            borderRadius: BorderRadius.circular(
                              widget.months ? shapes.sm : 24,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: c.primary.withValues(
                                  alpha: .2 * grab.value.clamp(0, 1),
                                ),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                for (var i = widget.start; i < widget.start + widget.count; i++)
                  Positioned(
                    left: i % columns * width,
                    top: i ~/ columns * height,
                    width: width,
                    height: height,
                    child: Semantics(
                      selected: i == index,
                      button: true,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onPick(i - widget.start + 1),
                          child: Center(
                            child: Text(
                              widget.months
                                  ? const [
                                      'Jan',
                                      'Feb',
                                      'Mar',
                                      'Apr',
                                      'May',
                                      'Jun',
                                      'Jul',
                                      'Aug',
                                      'Sep',
                                      'Oct',
                                      'Nov',
                                      'Dec',
                                    ][i]
                                  : '${i - widget.start + 1}',
                              style: TextStyle(
                                color: i == index
                                    ? c.onPrimaryContainer
                                    : c.onSurface,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
