import 'dart:math' as math;

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

typedef Submit = void Function(List<Json>, String);
List<Offset> handles(Rect r) => [
  r.topLeft,
  r.topCenter,
  r.topRight,
  r.centerRight,
  r.bottomRight,
  r.bottomCenter,
  r.bottomLeft,
  r.centerLeft,
];

class Artboard extends StatefulWidget {
  const Artboard({
    super.key,
    required this.editor,
    required this.captureKey,
    required this.submit,
    required this.insert,
    required this.edit,
    required this.menu,
    required this.onZoom,
    required this.grid,
    required this.snap,
    required this.hand,
  });
  final Editor editor;
  final GlobalKey captureKey;
  final Submit submit;
  final void Function(String, Offset) insert;
  final ValueChanged<Layer> edit;
  final ValueChanged<Offset> menu;
  final ValueChanged<double> onZoom;
  final bool grid, snap, hand;
  @override
  State<Artboard> createState() => ArtboardState();
}

class ArtboardState extends State<Artboard> {
  Editor get e => widget.editor;
  Offset pan = Offset.zero, origin = Offset.zero;
  double zoom = 1, fit = 1;
  Size viewport = Size.zero;
  Offset? down, last, marqueeEnd;
  int? pointer;
  bool boxing = false, ctrl = false, panning = false, additive = false;
  int handle = -1;
  Map<String, Rect> changes = {};
  double? vx, hy;
  DateTime? lastClick;
  String? clicked;
  String? activePage;
  void reset() {
    setState(() {
      pan = Offset.zero;
      zoom = 1;
    });
  }

  void scaleBy(double factor, [Offset? position]) {
    final page = e.page.size;
    final old = zoom * fit;
    final next = (old * factor)
        .clamp(math.min(.1, fit), math.max(5.0, fit))
        .toDouble();
    final center = position ?? viewport.center(Offset.zero);
    setState(() {
      final anchor = (center - origin) / old;
      zoom = next / fit;
      pan =
          center -
          anchor * next -
          viewport.center(Offset.zero) +
          page.center(Offset.zero) * next;
    });
  }

  Offset toPage(Offset p) => (p - origin) / (zoom * fit);
  Rect? get selection {
    final visible = e.selected.where((l) => !l.hidden);
    if (visible.isEmpty) return null;
    return visible
        .map((l) => changes[l.id] ?? l.rect)
        .reduce((a, b) => a.expandToInclude(b));
  }

  bool get frozen =>
      e.selected.any((l) => l.locked || l.flag('lockBounds') || l.hidden);
  MouseCursor hover = SystemMouseCursors.basic;
  void hoverAt(PointerHoverEvent event) {
    final point = toPage(event.localPosition);
    MouseCursor next = SystemMouseCursors.basic;
    if (e.page.layers.any(
      (l) => !l.hidden && !l.locked && l.rect.contains(point),
    )) {
      next = SystemMouseCursors.move;
    }
    final box = selection;
    if (box != null && !frozen) {
      final index = handles(box)
          .indexWhere((p) => (p - point).distance * zoom * fit <= 7);
      if (index >= 0) {
        next = const [
          SystemMouseCursors.resizeUpLeftDownRight,
          SystemMouseCursors.resizeUpDown,
          SystemMouseCursors.resizeUpRightDownLeft,
          SystemMouseCursors.resizeLeftRight,
        ][index % 4];
      }
    }
    if (next != hover) setState(() => hover = next);
  }

  void start(PointerDownEvent event) {
    if (pointer != null || e.pending != null || e.busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final loc = event.localPosition;
    final pos = toPage(loc);
    final keys = HardwareKeyboard.instance;
    additive = keys.isShiftPressed;
    ctrl = keys.isControlPressed;
    panning =
        widget.hand ||
        event.buttons == kMiddleMouseButton ||
        keys.isLogicalKeyPressed(LogicalKeyboardKey.space);
    handle = -1;
    boxing = false;
    if (!panning) {
      if (selection != null && !frozen && event.buttons == kPrimaryButton) {
        handle = handles(selection!)
            .indexWhere((q) => (q - pos).distance * fit * zoom <= 7);
      }
      Layer? hit;
      for (final l in e.page.layers.reversed) {
        if (!l.hidden && l.rect.contains(pos)) {
          hit = l;
          break;
        }
      }
      if (handle < 0) {
        if (hit != null) {
          final already = e.current.selection.contains(hit.id);
          if (already && additive) {
            e.select(
              e.current.selection.difference(e.current.expanded([hit.id])),
            );
            return;
          }
          if (!already) {
            e.select({if (additive) ...e.current.selection, hit.id});
          }
          final now = DateTime.now();
          if (clicked == hit.id &&
              lastClick != null &&
              now.difference(lastClick!).inMilliseconds < 340 &&
              event.buttons == kPrimaryButton &&
              !hit.locked) {
            clicked = null;
            widget.edit(hit);
            return;
          }
          clicked = hit.id;
          lastClick = now;
        } else {
          clicked = null;
          if (!additive) e.select({});
          boxing = true;
        }
      }
      if (event.buttons == kSecondaryButton) {
        widget.menu(event.position);
        return;
      }
    }
    pointer = event.pointer;
    down = pos;
    last = loc;
    e.busy = true;
  }

  double adjust(double a, double b, bool horizontal) {
    if (!widget.snap || HardwareKeyboard.instance.isAltPressed) return 0;
    final limit = 5 / (zoom * fit);
    final refs = <double>[
      0,
      horizontal ? e.page.width : e.page.height,
      (horizontal ? e.page.width : e.page.height) / 2,
    ];
    for (final l in e.page.layers) {
      if (!l.hidden && !e.current.selection.contains(l.id)) {
        final r = l.rect;
        refs.addAll(
          horizontal
              ? [r.left, r.center.dx, r.right]
              : [r.top, r.center.dy, r.bottom],
        );
      }
    }
    var distance = limit + .001;
    double? guide;
    for (final source in [a, (a + b) / 2, b]) {
      for (final ref in refs) {
        final delta = ref - source;
        if (delta.abs() < distance.abs()) {
          distance = delta;
          guide = ref;
        }
      }
    }
    if (horizontal) {
      vx = guide;
    } else {
      hy = guide;
    }
    if (guide != null) return distance;
    return widget.grid ? (a / 8).round() * 8 - a : 0;
  }

  void drag(PointerMoveEvent event) {
    if (pointer != event.pointer || down == null) return;
    final loc = event.localPosition;
    if (panning) {
      setState(() {
        pan += loc - last!;
        last = loc;
      });
      return;
    }
    final pos = toPage(loc);
    var delta = pos - down!;
    if (changes.isEmpty && delta.distance * fit * zoom < 2) return;
    clicked = null;
    vx = hy = null;
    if (boxing) {
      setState(() => marqueeEnd = pos);
      return;
    }
    if (frozen || e.selected.isEmpty) return;
    final box = bounds(e.selected);
    var dest = box.shift(delta);
    if (handle < 0) {
      delta += Offset(
        adjust(dest.left, dest.right, true),
        adjust(dest.top, dest.bottom, false),
      );
      dest = box.shift(delta);
    } else {
      final point = handles(box)[handle] + delta;
      final x = point.dx + adjust(point.dx, point.dx, true);
      final y = point.dy + adjust(point.dy, point.dy, false);
      final left = [0, 6, 7].contains(handle),
          right = [2, 3, 4].contains(handle);
      final top = [0, 1, 2].contains(handle),
          bottom = [4, 5, 6].contains(handle);
      if (!left && !right) vx = null;
      if (!top && !bottom) hy = null;
      dest = Rect.fromLTRB(
        left ? math.min(x, box.right - 4) : box.left,
        top ? math.min(y, box.bottom - 4) : box.top,
        right ? math.max(x, box.left + 4) : box.right,
        bottom ? math.max(y, box.top + 4) : box.bottom,
      );
      if (HardwareKeyboard.instance.isShiftPressed &&
          (left || right) &&
          (top || bottom)) {
        final scale = math.max(
          dest.width / box.width,
          dest.height / box.height,
        );
        dest = Rect.fromLTWH(
          left ? box.right - box.width * scale : box.left,
          top ? box.bottom - box.height * scale : box.top,
          box.width * scale,
          box.height * scale,
        );
      }
    }
    setState(() {
      for (final l in e.selected) {
        final r = l.rect;
        final sx = dest.width / box.width, sy = dest.height / box.height;
        changes[l.id] = Rect.fromLTWH(
          dest.left + (r.left - box.left) * sx,
          dest.top + (r.top - box.top) * sy,
          math.max(4, r.width * sx),
          math.max(4, r.height * sy),
        );
      }
    });
  }

  void finish(PointerEvent event) {
    if (pointer != event.pointer) return;
    pointer = null;
    e.busy = false;
    if (event is PointerUpEvent) {
      if (boxing && marqueeEnd != null) {
        final rect = Rect.fromPoints(down!, marqueeEnd!);
        e.select({
          if (additive) ...e.current.selection,
          for (final l in e.page.layers)
            if (!l.hidden && !l.locked && rect.overlaps(l.rect)) l.id,
        });
      } else if (changes.isNotEmpty) {
        if (ctrl && handle == -1) {
          final l = e.selected.first;
          final move = changes[l.id]!.topLeft - l.rect.topLeft;
          widget.submit([
            {'op': 'duplicate'},
            {'op': 'move', 'dx': move.dx - 16, 'dy': move.dy - 16},
          ], '复制并移动');
        } else {
          widget.submit([
            for (final entry in changes.entries)
              {
                'op': 'patch',
                'ids': [entry.key],
                'props': geometry(entry.value),
              },
          ], handle == -1 ? '移动' : '缩放');
        }
      }
    }
    setState(() {
      changes = {};
      down = null;
      marqueeEnd = null;
      vx = hy = null;
    });
  }

  @override
  void dispose() {
    if (pointer != null) widget.editor.busy = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limits) {
      final page = e.page;
      if (activePage != page.id) {
        zoom = 1;
        pan = Offset.zero;
        activePage = page.id;
      }
      viewport = limits.biggest;
      fit = math.max(
        .01,
        math.min(
          (viewport.width - 72) / page.width,
          (viewport.height - 80) / page.height,
        ),
      );
      final s = fit * zoom;
      origin =
          viewport.center(Offset.zero) -
          page.size.center(Offset.zero) * s +
          pan;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onZoom(s);
      });
      final c = AetherTheme.colorsOf(context);
      final sel = selection;
      Rect project(Rect r) =>
          (origin + r.topLeft * s) & Size(r.width * s, r.height * s);
      return DragTarget<String>(
        onWillAcceptWithDetails: (v) =>
            catalog.containsKey(v.data) && e.pending == null,
        onAcceptWithDetails: (v) {
          final pos = toPage(
            (context.findRenderObject()! as RenderBox).globalToLocal(v.offset),
          );
          widget.insert(v.data, pos);
        },
        builder: (_, candidates, _) => MouseRegion(
          onHover: hoverAt,
          cursor: widget.hand ? SystemMouseCursors.grab : hover,
          child: Listener(
            key: const ValueKey('canvas'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: start,
            onPointerMove: drag,
            onPointerUp: finish,
            onPointerCancel: finish,
            onPointerSignal: (event) {
              if (event is PointerScrollEvent) {
                if (HardwareKeyboard.instance.isShiftPressed) {
                  setState(() => pan -= Offset(event.scrollDelta.dy, 0));
                } else {
                  scaleBy(
                    event.scrollDelta.dy > 0 ? .9 : 1 / .9,
                    event.localPosition,
                  );
                }
              }
            },
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: ColoredBox(color: c.surfaceContainerLowest),
                ),
                Positioned(
                  left: origin.dx,
                  top: origin.dy - 24,
                  child: Text(
                    '${page.name}    ${page.width.round()} × ${page.height.round()}',
                    style: TextStyle(fontSize: 11, color: c.onSurfaceVariant),
                  ),
                ),
                Positioned(
                  left: origin.dx,
                  top: origin.dy,
                  width: page.width,
                  height: page.height,
                  child: Transform.scale(
                    alignment: Alignment.topLeft,
                    scale: s,
                    child: RepaintBoundary(
                      key: widget.captureKey,
                      child: DesignSurface(
                        design: e.visible.doc,
                        page: page,
                        overrides: changes,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _Guides(
                        page: origin & Size(page.width * s, page.height * s),
                        scale: s,
                        grid: widget.grid,
                        rects: [
                          for (final l in e.selected)
                            if (!l.hidden) project(changes[l.id] ?? l.rect),
                        ],
                        box: sel == null ? null : project(sel),
                        color: frozen ? c.danger : c.primary,
                        locked: frozen,
                        x: vx == null ? null : origin.dx + vx! * s,
                        y: hy == null ? null : origin.dy + hy! * s,
                        marquee: marqueeEnd == null
                            ? null
                            : project(Rect.fromPoints(down!, marqueeEnd!)),
                        drop: candidates.isNotEmpty,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _Guides extends CustomPainter {
  _Guides({
    required this.page,
    required this.scale,
    required this.grid,
    required this.rects,
    required this.box,
    required this.color,
    required this.locked,
    this.x,
    this.y,
    this.marquee,
    required this.drop,
  });
  final Rect page;
  final double scale;
  final bool grid, locked, drop;
  final List<Rect> rects;
  final Rect? box, marquee;
  final Color color;
  final double? x, y;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..isAntiAlias = false
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = 1.5;
    if (grid) {
      canvas.save();
      canvas.clipRect(page.intersect(Offset.zero & size));
      double step = 8 * scale;
      while (step < 10) {
        step *= 2;
      }
      final dot = Paint()..color = const Color(0x507982a3);
      for (
        var a = page.left < 0 ? page.left % step : page.left;
        a < math.min(size.width, page.right);
        a += step
      ) {
        for (
          var b = page.top < 0 ? page.top % step : page.top;
          b < math.min(size.height, page.bottom);
          b += step
        ) {
          if (a >= 0 && b >= 0) canvas.drawCircle(Offset(a, b), .9, dot);
        }
      }
      canvas.restore();
    }
    if (drop) canvas.drawRect(page, p);
    for (final r in rects) {
      canvas.drawRect(r, p..color = color.withValues(alpha: .62));
    }
    p.color = color;
    if (box case final Rect b) {
      canvas.drawRect(b, p);
      if (!locked) {
        for (final h in handles(b)) {
          final r = Rect.fromCenter(center: h, width: 7, height: 7);
          canvas.drawRect(r, Paint()..color = const Color(0xffffffff));
          canvas.drawRect(r, p);
        }
      }
    }
    if (marquee case final Rect r) {
      canvas.drawRect(r, Paint()..color = color.withValues(alpha: .14));
      canvas.drawRect(r, p);
    }
    p.color = const Color(0xffff4a9b);
    p.strokeWidth = 1;
    if (x != null) canvas.drawLine(Offset(x!, 0), Offset(x!, size.height), p);
    if (y != null) canvas.drawLine(Offset(0, y!), Offset(size.width, y!), p);
  }

  @override
  bool shouldRepaint(_Guides oldDelegate) => true;
}
