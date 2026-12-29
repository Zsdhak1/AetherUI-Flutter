import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../interaction/cell_hover.dart';
import 'date_time_trigger.dart';

class DateTimeTimeColumn extends StatefulWidget {
  const DateTimeTimeColumn(
    this.title,
    this.count,
    this.index,
    this.pick,
    this.label, {
    super.key,
  });
  final String title;
  final int count, index;
  final ValueChanged<int> pick;
  final String Function(int) label;
  final double stride = 28;
  @override
  State<DateTimeTimeColumn> createState() => _Time();
}

class _Time extends State<DateTimeTimeColumn> {
  late final scroll = ScrollController(
    initialScrollOffset:
        math.max(0, math.min(widget.index - 3, widget.count - 7)) *
        widget.stride,
  );
  late final _pillY = AetherSpringController(
    value: widget.index * widget.stride,
    spec: dateTimeSpringSpec(780, 0.68),
  );
  late final _grab = AetherSpringController(
    spec: dateTimeSpringSpec(950, 0.64),
  );
  late final _hover = AetherHoverIndicatorController(
    hideOnSelected: true,
    geometrySpec: dateTimeSpringSpec(680, 0.72),
    opacitySpec: dateTimeSpringSpec(1400, 0.90),
  );
  Timer? timer;
  int? pointer;
  double y = 0;
  bool _dragging = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    _pillY.reduceMotion = reduce;
    _grab.reduceMotion = reduce;
    _hover.reduceMotion = reduce;
  }

  @override
  void didUpdateWidget(DateTimeTimeColumn old) {
    super.didUpdateWidget(old);
    if (!_dragging) {
      _pillY.updateSpec(dateTimeSpringSpec(780, 0.68));
      _pillY.animateTo(widget.index * widget.stride);
    }
  }

  void _setDragging(bool active) {
    if (_dragging == active) return;
    _dragging = active;
    _hover.setDragging(active);
    _pillY.updateSpec(
      active ? dateTimeSpringSpec(1800, 0.92) : dateTimeSpringSpec(780, 0.68),
    );
    _grab.updateSpec(
      active ? dateTimeSpringSpec(1600, 0.66) : dateTimeSpringSpec(950, 0.64),
    );
    _grab.animateTo(active ? 1.0 : 0.0);
  }

  void scrub(double position) {
    if (!mounted || !scroll.hasClients) return;
    y = position;
    final p = scroll.position;
    final maxDragY = math.max(0.0, (widget.count - 1) * widget.stride);
    _pillY.animateTo((y + p.pixels - widget.stride * 0.5).clamp(0.0, maxDragY));
    final i =
        ((y.clamp(0, p.viewportDimension - .01) + p.pixels) / widget.stride)
            .floor()
            .clamp(0, widget.count - 1);
    if (i != widget.index) widget.pick(i);
    final edge = y < 24 || y > p.viewportDimension - 24;
    if (!edge) {
      timer?.cancel();
      timer = null;
      return;
    }
    timer ??= Timer.periodic(const Duration(milliseconds: 28), (_) {
      if (!mounted || !scroll.hasClients) {
        timer?.cancel();
        timer = null;
        return;
      }
      final pos = scroll.position;
      double delta = 0.0;
      if (y < 24.0) {
        delta = -math.max(2.0, (24.0 - y) * 0.35);
      } else if (y > pos.viewportDimension - 24.0) {
        delta = math.max(2.0, (y - (pos.viewportDimension - 24.0)) * 0.35);
      }
      final next = (pos.pixels + delta).clamp(0.0, pos.maxScrollExtent);
      if (next != pos.pixels) {
        scroll.jumpTo(next);
        scrub(y);
      }
    });
  }

  void stop(int id) {
    if (pointer != id) return;
    pointer = null;
    timer?.cancel();
    timer = null;
    _setDragging(false);
    _pillY.animateTo(widget.index * widget.stride);
  }

  @override
  void dispose() {
    timer?.cancel();
    _pillY.dispose();
    _grab.dispose();
    _hover.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    return Expanded(
      child: Column(
        children: [
          SizedBox(
            height: 28,
            child: Center(
              child: Text(
                widget.title,
                style: Theme.of(context).textTheme.labelSmall,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          Expanded(
            child: RawGestureDetector(
              gestures: {
                EagerGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      EagerGestureRecognizer
                    >(EagerGestureRecognizer.new, (_) {}),
              },
              child: Listener(
                key: ValueKey(widget.title),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) {
                  if (pointer != null) return;
                  pointer = e.pointer;
                  if (scroll.hasClients) scroll.jumpTo(scroll.offset);
                  _setDragging(true);
                  scrub(e.localPosition.dy);
                },
                onPointerMove: (e) {
                  if (e.pointer == pointer) scrub(e.localPosition.dy);
                },
                onPointerUp: (e) => stop(e.pointer),
                onPointerCancel: (e) => stop(e.pointer),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: CellHover(
                    controller: _hover,
                    scroll: scroll,
                    count: widget.count,
                    stride: widget.stride,
                    hideOnSelected: true,
                    selected: (i) => i == widget.index,
                    borderRadius: BorderRadius.circular(shapes.sm),
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        ListenableBuilder(
                          listenable: Listenable.merge([scroll, _pillY, _grab]),
                          builder: (_, _) {
                            final offset = scroll.hasClients
                                ? scroll.offset
                                : 0.0;
                            final top = _pillY.value - offset;
                            return Positioned(
                              left: 3,
                              right: 3,
                              top: top,
                              height: widget.stride,
                              child: IgnorePointer(
                                child: Transform.scale(
                                  scale: 1.0 + _grab.value * 0.10,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: c.primaryContainer,
                                      borderRadius: BorderRadius.circular(
                                        shapes.sm,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        ListView.builder(
                          controller: scroll,
                          physics: const ClampingScrollPhysics(),
                          itemCount: widget.count,
                          itemExtent: widget.stride,
                          itemBuilder: (context, i) => Semantics(
                            selected: i == widget.index,
                            onTap: () => widget.pick(i),
                            child: Center(
                              child: Text(
                                widget.label(i),
                                style: TextStyle(
                                  color: i == widget.index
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
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DateTimeAmPmTrack extends StatefulWidget {
  const DateTimeAmPmTrack({
    super.key,
    required this.selectedIndex,
    required this.onPick,
  });
  final int selectedIndex;
  final ValueChanged<int> onPick;
  @override
  State<DateTimeAmPmTrack> createState() => DateTimeAmPmTrackState();
}

class DateTimeAmPmTrackState extends State<DateTimeAmPmTrack> {
  static const _slotH = 31.0;
  late final _pillY = AetherSpringController(
    value: widget.selectedIndex * _slotH,
    spec: dateTimeSpringSpec(780, 0.68),
  );
  late final _grab = AetherSpringController(
    spec: dateTimeSpringSpec(950, 0.64),
  );
  late final _hover = AetherHoverIndicatorController(
    hideOnSelected: true,
    geometrySpec: dateTimeSpringSpec(680, 0.72),
    opacitySpec: dateTimeSpringSpec(1400, 0.90),
  );
  bool _dragging = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    _pillY.reduceMotion = reduce;
    _grab.reduceMotion = reduce;
    _hover.reduceMotion = reduce;
  }

  @override
  void didUpdateWidget(DateTimeAmPmTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging) {
      _pillY.updateSpec(dateTimeSpringSpec(780, 0.68));
      _pillY.animateTo(widget.selectedIndex * _slotH);
    }
  }

  void _setDragging(bool active) {
    if (_dragging == active) return;
    _dragging = active;
    _hover.setDragging(active);
    _pillY.updateSpec(
      active ? dateTimeSpringSpec(1800, 0.92) : dateTimeSpringSpec(780, 0.68),
    );
    _grab.updateSpec(
      active ? dateTimeSpringSpec(1600, 0.66) : dateTimeSpringSpec(950, 0.64),
    );
    _grab.animateTo(active ? 1.0 : 0.0);
  }

  @override
  void dispose() {
    _pillY.dispose();
    _grab.dispose();
    _hover.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = AetherTheme.of(context);
    final c = theme.colors;
    final shapes = theme.shapes;
    final dark = theme.brightness == Brightness.dark;
    final hairline = AetherTheme.layoutOf(context).hairline;
    final pillRadius = BorderRadius.circular(math.max(3.0, shapes.sm - 2));
    return SizedBox(
      width: 50,
      child: Column(
        children: [
          SizedBox(
            height: 28,
            child: Center(
              child: Text(
                'Period',
                style: Theme.of(context).textTheme.labelSmall,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => _hover.pointerEnter(),
            onHover: (e) {
              final idx = e.localPosition.dy < 34 ? 0 : 1;
              _hover.hover(
                idx,
                Rect.fromLTWH(3, 3 + idx * _slotH, 42, _slotH),
                radius: pillRadius,
                selected: idx == widget.selectedIndex,
              );
            },
            onExit: (_) => _hover.pointerExit(),
            child: RawGestureDetector(
              gestures: {
                EagerGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      EagerGestureRecognizer
                    >(EagerGestureRecognizer.new, (_) {}),
              },
              child: Listener(
                key: const ValueKey('Period'),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) {
                  _setDragging(true);
                  _pillY.animateTo(
                    (e.localPosition.dy - 18.5).clamp(0.0, _slotH),
                  );
                  widget.onPick(e.localPosition.dy < 34 ? 0 : 1);
                },
                onPointerMove: (e) {
                  if (!_dragging) return;
                  _pillY.animateTo(
                    (e.localPosition.dy - 18.5).clamp(0.0, _slotH),
                  );
                  final idx = e.localPosition.dy < 34 ? 0 : 1;
                  if (idx != widget.selectedIndex) widget.onPick(idx);
                },
                onPointerUp: (e) {
                  _setDragging(false);
                  final idx = e.localPosition.dy < 34 ? 0 : 1;
                  _pillY.animateTo(idx * _slotH);
                  widget.onPick(idx);
                },
                onPointerCancel: (_) {
                  _setDragging(false);
                  _pillY.animateTo(widget.selectedIndex * _slotH);
                },
                child: Container(
                  width: 48,
                  height: 68,
                  decoration: BoxDecoration(
                    color: dark
                        ? c.surfaceContainerLowest
                        : c.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(shapes.sm),
                    border: theme.contrastLevel >= 0.8
                        ? Border.all(color: c.outlineVariant, width: hairline)
                        : null,
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: AetherHoverIndicatorLayer(
                          controller: _hover,
                          borderRadius: pillRadius,
                        ),
                      ),
                      ListenableBuilder(
                        listenable: Listenable.merge([_pillY, _grab]),
                        builder: (_, _) => Positioned(
                          left: 3,
                          top: 3 + _pillY.value,
                          width: 42,
                          height: _slotH,
                          child: IgnorePointer(
                            child: Transform.scale(
                              scale: 1.0 + _grab.value * 0.10,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: c.primaryContainer,
                                  borderRadius: pillRadius,
                                  border: Border.all(
                                    color: c.primary,
                                    width: hairline,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      for (var i = 0; i < 2; i++)
                        Positioned(
                          left: 3,
                          top: 3 + i * _slotH,
                          width: 42,
                          height: _slotH,
                          child: Semantics(
                            selected: i == widget.selectedIndex,
                            onTap: () => widget.onPick(i),
                            child: Center(
                              child: Text(
                                i == 0 ? 'AM' : 'PM',
                                style: TextStyle(
                                  color: i == widget.selectedIndex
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
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
