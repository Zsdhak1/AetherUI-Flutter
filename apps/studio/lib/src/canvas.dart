import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'snapping.dart';

typedef Submit = void Function(List<Json>, String);

bool canReorderFlow(Sheet page, FlowLayout flow) {
  final ids = flow.members.toSet();
  final members = page.layers.where((l) => ids.contains(l.id));
  return members.length == flow.members.length &&
      members.every((l) => !l.locked && !l.flag('lockBounds') && !l.hidden);
}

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
    this.referenceId,
    this.pageCameras,
    this.onBounds,
  });
  final Editor editor;
  final GlobalKey captureKey;
  final Submit submit;
  final void Function(String, Offset) insert;
  final ValueChanged<Layer> edit;
  final ValueChanged<Offset> menu;
  final ValueChanged<double> onZoom;
  final bool grid, snap, hand;
  final String? referenceId;
  final Map<String, ({double? scale, Offset pan})>? pageCameras;
  final ValueChanged<Rect?>? onBounds;
  @override
  State<Artboard> createState() => ArtboardState();
}

class ArtboardState extends State<Artboard> {
  Editor get e => widget.editor;
  Offset pan = Offset.zero, origin = Offset.zero;
  double zoom = 1, fit = 1;
  // Null means responsive fit-to-page; a manual zoom is absolute so changing
  // the inspector/window width does not silently change the design magnification.
  double? absoluteScale;
  double? trackpadStartScale;
  Size viewport = Size.zero;
  Offset? down, last, marqueeEnd;
  Offset? contextPoint;
  Offset initialPan = Offset.zero;
  Set<String> initialSelection = {};
  bool pressedSelected = false;
  String? pressId;
  String? flowDragMember;
  FlowLayout? flowDrag;
  List<String>? flowOrder;
  bool flowDragMoved = false, individualPress = false;
  List<GapMark> measurements = [];
  SnapEngine? guides;
  Rect? dragBox;
  bool shiftToggle = false;
  String? deferredDoubleClick;
  Offset? lastClickPosition;
  String? hoverId;
  Rect? dropRect;
  Offset? dropAt;
  void dropUpdate(DragTargetDetails<String> details) {
    final spec = catalog[details.data];
    if (spec == null) return;
    final local = (context.findRenderObject()! as RenderBox).globalToLocal(
      details.offset,
    );
    final raw = toPage(local);
    final size = Size(spec.w, spec.h);
    final snapper = SnapEngine(e.page.size, [
      for (final l in e.page.layers)
        if (!l.hidden) l.rect,
    ]);
    Rect rect = Rect.fromCenter(
      center: raw,
      width: size.width,
      height: size.height,
    );
    if (widget.snap && !HardwareKeyboard.instance.isAltPressed) {
      final result = snapper.place(rect, zoom * fit, grid: widget.grid);
      rect = result.rect;
      vx = result.x.line;
      hy = result.y.line;
      measurements = [...result.x.gaps, ...result.y.gaps];
    } else {
      vx = hy = null;
      measurements = [];
    }
    final x = rect.left.clamp(0.0, math.max(0.0, e.page.width - spec.w));
    final y = rect.top.clamp(0.0, math.max(0.0, e.page.height - spec.h));
    setState(() {
      dropRect = Offset(x.roundToDouble(), y.roundToDouble()) & size;
      dropAt = dropRect!.center;
    });
  }

  void discardDrop() {
    if (!mounted || dropRect == null) return;
    setState(() {
      dropRect = null;
      dropAt = null;
      vx = hy = null;
      measurements = [];
    });
  }

  bool get copying => ctrl && handle < 0 && changes.isNotEmpty;
  bool get dragging => pointer != null;
  void cancelDrag() {
    if (!dragging) return;
    e.busy = false;
    if (panning) pan = initialPan;
    e.select(initialSelection, individual: true);
    clearDrag();
  }

  void clearDrag() {
    widget.onBounds?.call(null);
    setState(() {
      pointer = null;
      down = null;
      marqueeEnd = null;
      vx = hy = null;
      changes = {};
      measurements = [];
      guides = null;
      dragBox = null;
      initialSelection = {};
      pressedSelected = false;
      pressId = null;
      flowDragMember = null;
      flowDrag = null;
      flowOrder = null;
      flowDragMoved = false;
      individualPress = false;
    });
  }

  void zoomToSelection() {
    if (selection == null) {
      reset();
      return;
    }
    final r = selection!;
    final z = math
        .min((viewport.width - 90) / r.width, (viewport.height - 90) / r.height)
        .clamp(.05, 5.0)
        .toDouble();
    setState(() {
      absoluteScale = z;
      zoom = z / fit;
      pan = (e.page.size.center(Offset.zero) - r.center) * z;
    });
  }

  void centerSelection() {
    final r = selection;
    if (r == null) return;
    setState(
      () => pan = (e.page.size.center(Offset.zero) - r.center) * zoom * fit,
    );
  }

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
      absoluteScale = null;
    });
  }

  void scaleBy(double factor, [Offset? position]) =>
      setScale(zoom * fit * factor, position: position);

  void setScale(
    double scale, {
    Offset? position,
    Offset translation = Offset.zero,
  }) {
    if (dragging || !scale.isFinite || scale <= 0) return;
    final page = e.page.size;
    final old = zoom * fit;
    final next = scale.clamp(math.min(.05, fit), math.max(5.0, fit)).toDouble();
    final center = position ?? viewport.center(Offset.zero);
    final viewportCenter = viewport.center(Offset.zero);
    final pageCenter = page.center(Offset.zero);
    final oldOrigin = viewportCenter - pageCenter * old + pan;
    final anchor = (center - oldOrigin) / old;
    setState(() {
      absoluteScale = next;
      zoom = next / fit;
      pan =
          center +
          translation -
          anchor * next -
          viewportCenter +
          pageCenter * next;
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

  bool get frozen {
    final affected = e.current.expanded(e.visible.selection);
    return e.page.layers.any(
      (l) =>
          affected.contains(l.id) &&
          (e.visible.selection.contains(l.id) ||
              e.page.flows.containsKey(l.group)) &&
          (l.locked || l.flag('lockBounds') || l.hidden),
    );
  }

  bool get partialFlow => e.page.flows.values.any(
    (flow) =>
        flow.members.any(e.visible.selection.contains) &&
        !flow.members.every(e.visible.selection.contains),
  );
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
    final hit = e.page.layers.reversed
        .where((l) => !l.hidden && !l.locked && l.rect.contains(point))
        .firstOrNull;
    final id = e.visible.selection.contains(hit?.id) ? null : hit?.id;
    if (next != hover || id != hoverId) {
      setState(() {
        hover = next;
        hoverId = id;
      });
    }
  }

  void start(PointerDownEvent event) {
    if (pointer != null || e.pending != null || e.busy) return;
    hoverId = null;
    contextPoint = null;
    initialPan = pan;
    initialSelection = {...e.current.selection};
    pressedSelected = false;
    individualPress = false;
    flowDragMember = null;
    flowDrag = null;
    flowOrder = null;
    flowDragMoved = false;
    shiftToggle = false;
    deferredDoubleClick = null;
    pressId = null;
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
        if (!l.hidden &&
            !l.locked &&
            l.rect.contains(pos) &&
            (Offset.zero & e.page.size).contains(pos)) {
          hit = l;
          break;
        }
      }
      if (handle < 0) {
        if (hit != null) {
          final already = e.current.selection.contains(hit.id);
          individualPress =
              keys.isAltPressed &&
              !additive &&
              !ctrl &&
              event.buttons == kPrimaryButton &&
              e.page.flows.containsKey(hit.group);
          pressId = hit.id;
          pressedSelected = already;
          shiftToggle =
              already && additive && !ctrl && event.buttons == kPrimaryButton;
          if (individualPress) {
            e.select([hit.id], individual: true);
          } else if (!already) {
            e.select({if (additive) ...e.current.selection, hit.id});
          }
          final now = DateTime.now();
          if (!ctrl &&
              !additive &&
              !individualPress &&
              clicked == hit.id &&
              lastClick != null &&
              lastClickPosition != null &&
              (loc - lastClickPosition!).distance < 5 &&
              now.difference(lastClick!).inMilliseconds < 340 &&
              event.buttons == kPrimaryButton &&
              !hit.locked) {
            deferredDoubleClick = hit.id;
          }
          clicked =
              ctrl ||
                  additive ||
                  individualPress ||
                  event.buttons != kPrimaryButton
              ? null
              : hit.id;
          lastClick = now;
          lastClickPosition = loc;
        } else {
          clicked = null;
          if (!additive) e.select({});
          boxing = true;
        }
      }
      if (event.buttons == kSecondaryButton) {
        contextPoint = pos;
        widget.menu(event.position);
        return;
      }
    }
    if (!boxing && !panning && e.selected.isNotEmpty) {
      dragBox = bounds(e.selected);
      if (handle < 0 &&
          !ctrl &&
          !additive &&
          event.buttons == kPrimaryButton &&
          e.selected.length == 1 &&
          e.selected.single.id == pressId) {
        final layer = e.selected.single;
        final flow = e.page.flows[layer.group];
        if (flow != null && canReorderFlow(e.page, flow)) {
          flowDrag = flow;
          flowDragMember = layer.id;
          flowOrder = flow.members;
        }
      }
      guides = SnapEngine(e.page.size, [
        for (final l in e.page.layers)
          if (!l.hidden &&
              (!e.current.selection.contains(l.id) || ctrl && handle < 0))
            l.rect,
      ]);
    }
    pointer = event.pointer;
    down = pos;
    last = loc;
    e.busy = true;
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
    if (!flowDragMoved && changes.isEmpty && delta.distance * fit * zoom < 2) {
      return;
    }
    clicked = null;
    vx = hy = null;
    if (boxing) {
      setState(() => marqueeEnd = pos);
      return;
    }
    if (flowDrag != null && flowDragMember != null) {
      final flow = flowDrag!;
      final member = flowDragMember!;
      final byId = {for (final l in e.page.layers) l.id: l.rect};
      final row = flow.axis == 'row';
      final movedCenter = byId[member]!.center + delta;
      final position = row ? movedCenter.dx : movedCenter.dy;
      final order = flow.members.where((id) => id != member).toList();
      var index = 0;
      for (final id in order) {
        final center = byId[id]!.center;
        if (position > (row ? center.dx : center.dy)) index++;
      }
      order.insert(index, member);
      final changed = order.indexed.any(
        (item) => item.$2 != flow.members[item.$1],
      );
      final previewFlow = FlowLayout(
        axis: flow.axis,
        gap: flow.gap,
        cross: flow.cross,
        members: order,
      );
      setState(() {
        flowDragMoved = true;
        flowOrder = order;
        changes = changed ? flowRects(e.page, previewFlow) : {};
      });
      widget.onBounds?.call(selection);
      return;
    }
    if (frozen || e.selected.isEmpty || (partialFlow && handle < 0 && !ctrl)) {
      return;
    }
    final box = dragBox!;
    final keyboard = HardwareKeyboard.instance;
    final snapping = widget.snap && !keyboard.isAltPressed;
    final scale = fit * zoom;
    measurements = [];
    Rect dest;
    if (handle < 0) {
      final lock = keyboard.isShiftPressed;
      final freezeX = lock && delta.dy.abs() > delta.dx.abs();
      final freezeY = lock && !freezeX;
      if (freezeX) delta = Offset(0, delta.dy);
      if (freezeY) delta = Offset(delta.dx, 0);
      dest = box.shift(delta);
      if (snapping) {
        final result = guides!.place(
          dest,
          scale,
          grid: widget.grid,
          freezeX: freezeX,
          freezeY: freezeY,
        );
        dest = result.rect;
        vx = result.x.line;
        hy = result.y.line;
        measurements = [...result.x.gaps, ...result.y.gaps];
      }
    } else {
      final point = handles(box)[handle] + delta;
      final dx = snapping
          ? guides!.edge(point.dx, point.dx, true, scale, grid: widget.grid)
          : noHit;
      final dy = snapping
          ? guides!.edge(point.dy, point.dy, false, scale, grid: widget.grid)
          : noHit;
      final x = point.dx + dx.shift, y = point.dy + dy.shift;
      vx = dx.line;
      hy = dy.line;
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
    final minimum = minimumBounds(e.selected, box, e.page.flows);
    final minW = minimum.width, minH = minimum.height;
    if (dest.width < minW || dest.height < minH) {
      final w = math.max(minW, dest.width), h = math.max(minH, dest.height);
      dest = Rect.fromLTWH(
        [0, 6, 7].contains(handle) ? box.right - w : dest.left,
        [0, 1, 2].contains(handle) ? box.bottom - h : dest.top,
        w,
        h,
      );
      vx = hy = null;
    }
    final proposed = transformBounds(
      e.selected,
      box,
      dest,
      flows: e.page.flows,
    );
    if (!(ctrl && handle < 0) && e.page.flows.isNotEmpty) {
      final byId = {for (final l in e.page.layers) l.id: l.rect};
      for (final flow in e.page.flows.values) {
        final count = flow.members
            .where((id) => proposed.containsKey(id) && proposed[id] != byId[id])
            .length;
        if (count == 0) continue;
        final origin = count < flow.members.length
            ? flow.members
                  .map((id) => byId[id]!)
                  .reduce((a, b) => a.expandToInclude(b))
                  .topLeft
            : null;
        proposed.addAll(
          flowRects(e.page, flow, origin: origin, overrides: proposed),
        );
      }
    }
    setState(() => changes = proposed);
    widget.onBounds?.call(selection ?? dest);
  }

  void finish(PointerEvent event) {
    if (pointer != event.pointer) return;
    if (event is! PointerUpEvent) {
      cancelDrag();
      return;
    }
    e.busy = false;
    if (boxing && marqueeEnd != null) {
      final rect = Rect.fromPoints(down!, marqueeEnd!);
      e.select({
        if (additive) ...initialSelection,
        for (final l in e.page.layers)
          if (!l.hidden && !l.locked && rect.overlaps(l.rect)) l.id,
      });
    } else if (flowDragMoved && flowDrag != null) {
      final flow = flowDrag!;
      final order = flowOrder!;
      if (order.indexed.any((item) => item.$2 != flow.members[item.$1])) {
        widget.submit([
          {
            'op': 'flow',
            'action': 'set',
            'ids': flow.members,
            'members': order,
          },
        ], '自动布局排序');
      }
    } else if (changes.isNotEmpty) {
      final moved =
          changes[e.selected.first.id]!.topLeft - e.selected.first.rect.topLeft;
      if (copying) {
        widget.submit([
          {'op': 'duplicate', 'dx': moved.dx, 'dy': moved.dy},
        ], '复制并移动');
      } else {
        final commands = <Json>[
          for (final l in e.selected)
            if (l.rect != changes[l.id])
              {
                'op': 'patch',
                'ids': [l.id],
                'props': geometry(changes[l.id]!),
              },
        ];
        if (commands.isNotEmpty) {
          widget.submit(commands, handle < 0 ? '移动' : '缩放');
        }
      }
    } else if (handle < 0 && pressId != null && !panning) {
      if (deferredDoubleClick == pressId) {
        final target = e.page.layers.firstWhere((l) => l.id == pressId);
        clicked = null;
        clearDrag();
        widget.edit(target);
        return;
      }
      if (ctrl || shiftToggle) {
        e.select(
          pressedSelected
              ? initialSelection.difference(e.current.expanded([pressId!]))
              : {...initialSelection, pressId!},
        );
      } else if (pressedSelected &&
          !additive &&
          !individualPress &&
          !(e.selected.length == 1 &&
              e.page.flows.containsKey(e.selected.single.group))) {
        e.select([pressId!]);
      }
    }
    clearDrag();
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
        final remembered = widget.pageCameras?[page.id];
        zoom = 1;
        absoluteScale = remembered?.scale;
        trackpadStartScale = null;
        pan = remembered?.pan ?? Offset.zero;
        // Pointer/click history is local to one page.
        lastClick = null;
        clicked = null;
        hoverId = null;
        deferredDoubleClick = null;
        lastClickPosition = null;
        dropRect = null;
        dropAt = null;
        contextPoint = null;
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
      if (absoluteScale != null) zoom = absoluteScale! / fit;
      final s = fit * zoom;
      if (e.pending == null) {
        widget.pageCameras?[page.id] = (scale: absoluteScale, pan: pan);
      }
      origin =
          viewport.center(Offset.zero) -
          page.size.center(Offset.zero) * s +
          pan;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onZoom(s);
      });
      final c = AetherTheme.colorsOf(context);
      final sel = selection;
      final ref = e.selected
          .where((l) => !l.hidden && l.id == widget.referenceId)
          .firstOrNull;
      final referenceBox = ref == null
          ? null
          : bounds(
              e.selected.where(
                (l) =>
                    !l.hidden &&
                    (l.id == ref.id || l.group != '' && l.group == ref.group),
              ),
            );
      Rect project(Rect r) =>
          (origin + r.topLeft * s) & Size(r.width * s, r.height * s);
      final hovered = page.layers
          .where((l) => l.id == hoverId && !l.hidden && !l.locked)
          .firstOrNull;
      final rects = layoutUnits(e.selected.where((l) => !l.hidden))
          .map(
            (u) => project(
              u.members
                  .map((l) => changes[l.id] ?? l.rect)
                  .reduce((a, b) => a.expandToInclude(b)),
            ),
          )
          .toList();
      return DragTarget<String>(
        onMove: dropUpdate,
        onLeave: (_) => discardDrop(),
        onWillAcceptWithDetails: (v) =>
            (catalog.containsKey(v.data) || v.data.startsWith('block:')) &&
            e.pending == null,
        onAcceptWithDetails: (v) {
          final pos = toPage(
            (context.findRenderObject()! as RenderBox).globalToLocal(v.offset),
          );
          widget.insert(v.data, dropAt ?? pos);
          discardDrop();
        },
        builder: (_, candidates, _) => MouseRegion(
          onHover: hoverAt,
          onExit: (_) {
            if (hoverId != null && mounted) setState(() => hoverId = null);
          },
          cursor: widget.hand ? SystemMouseCursors.grab : hover,
          child: Listener(
            key: const ValueKey('canvas'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: start,
            onPointerMove: drag,
            onPointerUp: finish,
            onPointerCancel: finish,
            onPointerPanZoomStart: (_) {
              if (!dragging) trackpadStartScale = zoom * fit;
            },
            onPointerPanZoomUpdate: (event) {
              final start = trackpadStartScale;
              if (start == null || dragging) return;
              setScale(
                start * event.scale,
                position: event.localPosition,
                translation: event.panDelta,
              );
            },
            onPointerPanZoomEnd: (_) => trackpadStartScale = null,
            onPointerSignal: (event) {
              if (dragging) return;
              if (event is PointerScrollEvent) {
                final dx = event.scrollDelta.dx, dy = event.scrollDelta.dy;
                if (HardwareKeyboard.instance.isShiftPressed) {
                  setState(() => pan -= Offset(dx + dy, 0));
                } else if (dy == 0) {
                  if (dx != 0) setState(() => pan -= Offset(dx, 0));
                } else {
                  scaleBy(dy > 0 ? .9 : 1 / .9, event.localPosition);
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
                        copyPreview: copying,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _GridPainter(
                          page: origin & Size(page.width * s, page.height * s),
                          scale: s,
                          grid: widget.grid,
                        ),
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
                        rects: rects,
                        hover: !dragging && hovered != null && e.pending == null
                            ? project(hovered.rect)
                            : null,
                        ghost: dropRect == null ? null : project(dropRect!),
                        box: sel == null ? null : project(sel),
                        color: frozen
                            ? c.danger
                            : e.visible.doc.dark
                            ? const Color(0xff86cfff)
                            : const Color(0xff4758db),
                        locked: frozen,
                        x: vx == null ? null : origin.dx + vx! * s,
                        y: hy == null ? null : origin.dy + hy! * s,
                        marquee: marqueeEnd == null
                            ? null
                            : project(Rect.fromPoints(down!, marqueeEnd!)),
                        drop: candidates.isNotEmpty,
                        measure: measurements,
                        dragging: changes.isNotEmpty,
                        copying: copying,
                        flowPosition: flowDragMoved && flowOrder != null
                            ? '排列 ${flowOrder!.indexOf(flowDragMember!) + 1} / ${flowOrder!.length}'
                            : null,
                        refBox: referenceBox == null
                            ? null
                            : project(referenceBox),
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

@visibleForTesting
int debugGridPaintCount = 0;

@visibleForTesting
CustomPainter debugCreateGridPainter({
  required Rect page,
  required double scale,
  required bool grid,
}) => _GridPainter(page: page, scale: scale, grid: grid);

@visibleForTesting
CustomPainter debugCreateGuidesPainter({
  required Rect page,
  required double scale,
  required List<Rect> rects,
  required Rect? box,
  required Color color,
  required bool locked,
  double? x,
  double? y,
  Rect? marquee,
  required bool drop,
  required List<GapMark> measure,
  required bool dragging,
  required bool copying,
  String? flowPosition,
  required Rect? refBox,
  required Rect? hover,
  required Rect? ghost,
}) => _Guides(
  page: page,
  scale: scale,
  rects: rects,
  box: box,
  color: color,
  locked: locked,
  x: x,
  y: y,
  marquee: marquee,
  drop: drop,
  measure: measure,
  dragging: dragging,
  copying: copying,
  flowPosition: flowPosition,
  refBox: refBox,
  hover: hover,
  ghost: ghost,
);

class _GridPainter extends CustomPainter {
  _GridPainter({required this.page, required this.scale, required this.grid});

  final Rect page;
  final double scale;
  final bool grid;

  @override
  void paint(Canvas canvas, Size size) {
    assert(() {
      debugGridPaintCount++;
      return true;
    }());
    if (!grid || scale <= 0) return;
    final clip = page.intersect(Offset.zero & size);
    if (clip.isEmpty) return;
    double step = 8 * scale;
    while (step < 10) {
      step *= 2;
    }
    final startX = page.left < 0 ? page.left % step : page.left;
    final endX = math.min(size.width, page.right);
    final startY = page.top < 0 ? page.top % step : page.top;
    final endY = math.min(size.height, page.bottom);
    var cols = 0;
    for (var a = startX; a < endX; a += step) {
      if (a >= 0) cols++;
    }
    var rows = 0;
    for (var b = startY; b < endY; b += step) {
      if (b >= 0) rows++;
    }
    if (cols == 0 || rows == 0) return;
    final points = Float32List(cols * rows * 2);
    var i = 0;
    for (var a = startX; a < endX; a += step) {
      if (a < 0) continue;
      for (var b = startY; b < endY; b += step) {
        if (b < 0) continue;
        points[i++] = a;
        points[i++] = b;
      }
    }
    final dot = Paint()
      ..color = const Color(0x507982a3)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.clipRect(clip);
    canvas.drawRawPoints(PointMode.points, points, dot);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) {
    if (!grid && !oldDelegate.grid) return false;
    return grid != oldDelegate.grid ||
        page != oldDelegate.page ||
        scale != oldDelegate.scale;
  }
}

class _Guides extends CustomPainter {
  _Guides({
    required this.page,
    required this.scale,
    required this.rects,
    required this.box,
    required this.color,
    required this.locked,
    this.x,
    this.y,
    this.marquee,
    required this.drop,
    required this.measure,
    required this.dragging,
    required this.copying,
    this.flowPosition,
    required this.refBox,
    required this.hover,
    required this.ghost,
  });
  final Rect page;
  final double scale;
  final bool locked, drop;
  final List<Rect> rects;
  final Rect? box, marquee;
  final Color color;
  final List<GapMark> measure;
  final bool dragging, copying;
  final String? flowPosition;
  final Rect? refBox, hover, ghost;
  String display(double n) =>
      n.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
  void chip(
    Canvas canvas,
    Size viewport,
    Offset anchor,
    String text,
    Color fill,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Color(0xffffffff),
          fontSize: 11,
          fontFamily: 'Segoe UI Variable Text',
          fontFamilyFallback: ['Microsoft YaHei UI', 'Roboto'],
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = painter.width + 12, h = painter.height + 6;
    final left = (anchor.dx - w / 2)
        .clamp(2.0, math.max(2.0, viewport.width - w - 2))
        .toDouble();
    final top = (anchor.dy - h / 2)
        .clamp(2.0, math.max(2.0, viewport.height - h - 2))
        .toDouble();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, w, h),
        const Radius.circular(5),
      ),
      Paint()..color = fill,
    );
    painter.paint(canvas, Offset(left + 6, top + 3));
    painter.dispose();
  }

  final double? x, y;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..isAntiAlias = false
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = 1.5;
    if (drop) canvas.drawRect(page, p);
    if (ghost case final Rect r) {
      canvas.drawRect(r, Paint()..color = color.withValues(alpha: .17));
      canvas.drawRect(r, p);
      chip(
        canvas,
        size,
        r.bottomCenter + const Offset(0, 20),
        '${display(r.width / scale)} × ${display(r.height / scale)}',
        const Color(0xff28334d),
      );
    }
    if (hover case final Rect r) {
      canvas.drawRect(r, p..color = color.withValues(alpha: .6));
    }
    for (final r in rects) {
      canvas.drawRect(r, p..color = color.withValues(alpha: .62));
    }
    p.color = color;
    if (refBox != null && !dragging) {
      canvas.drawRect(
        refBox!,
        Paint()
          ..color = const Color(0xffea9743)
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }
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
    if (x != null) {
      canvas.drawLine(
        Offset(x!, math.max(0, page.top)),
        Offset(x!, math.min(size.height, page.bottom)),
        p,
      );
    }
    if (y != null) {
      canvas.drawLine(
        Offset(math.max(0, page.left), y!),
        Offset(math.min(size.width, page.right), y!),
        p,
      );
    }
    for (final m in measure) {
      final a = page.topLeft + m.from * scale, b = page.topLeft + m.to * scale;
      final horizontal = a.dy == b.dy;
      final t = horizontal ? const Offset(0, 4) : const Offset(4, 0);
      canvas.drawLine(a, b, p);
      canvas.drawLine(a - t, a + t, p);
      canvas.drawLine(b - t, b + t, p);
      chip(
        canvas,
        size,
        (a + b) / 2 + (horizontal ? const Offset(0, -14) : const Offset(21, 0)),
        display(m.value),
        const Color(0xffb82270),
      );
    }
    if (dragging && box != null) {
      final b = box!;
      final label =
          flowPosition ??
          '${copying ? "＋  " : ""}X ${display((b.left - page.left) / scale)}   Y ${display((b.top - page.top) / scale)}    ${display(b.width / scale)} × ${display(b.height / scale)}';
      chip(
        canvas,
        size,
        b.bottomCenter + const Offset(0, 22),
        label,
        const Color(0xee26324e),
      );
    }
  }

  @override
  bool shouldRepaint(_Guides oldDelegate) =>
      page != oldDelegate.page ||
      scale != oldDelegate.scale ||
      locked != oldDelegate.locked ||
      drop != oldDelegate.drop ||
      box != oldDelegate.box ||
      marquee != oldDelegate.marquee ||
      color != oldDelegate.color ||
      dragging != oldDelegate.dragging ||
      copying != oldDelegate.copying ||
      flowPosition != oldDelegate.flowPosition ||
      refBox != oldDelegate.refBox ||
      hover != oldDelegate.hover ||
      ghost != oldDelegate.ghost ||
      x != oldDelegate.x ||
      y != oldDelegate.y ||
      !listEquals(rects, oldDelegate.rects) ||
      !listEquals(measure, oldDelegate.measure);
}
