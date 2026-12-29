import 'dart:math' as math;
import 'dart:ui';

import 'model.dart';

/// Object order follows selection order. Groups retain their internal offsets.
class LayoutUnit {
  LayoutUnit(this.members) : rect = bounds(members);
  final List<Layer> members;
  final Rect rect;
  bool contains(String id) => members.any((l) => l.id == id);
}

List<LayoutUnit> layoutUnits(Iterable<Layer> layers) {
  final groups = <String, List<Layer>>{};
  for (final l in layers) {
    final key = l.group.isEmpty ? 'layer:${l.id}' : 'group:${l.group}';
    (groups[key] ??= []).add(l);
  }
  return groups.values.map(LayoutUnit.new).toList();
}

/// Scale whole auto-layout groups in content space. The authored gap must
/// occupy the same number of dp both before and after a resize.
Size minimumBounds(
  List<Layer> members,
  Rect box,
  Map<String, FlowLayout> flows,
) {
  double x = 0, y = 0;
  for (final unit in layoutUnits(members)) {
    final flow = flows[unit.members.first.group];
    final complete = flow != null && flow.members.length == unit.members.length;
    final gutter = complete ? flow.gap * (flow.members.length - 1) : 0.0;
    final gx = flow?.axis == 'row' ? gutter : 0.0;
    final gy = flow?.axis == 'column' ? gutter : 0.0;
    for (final layer in unit.members) {
      final minW = gx + (unit.rect.width - gx) * 4 / layer.rect.width;
      final minH = gy + (unit.rect.height - gy) * 4 / layer.rect.height;
      x = math.max(x, minW / unit.rect.width);
      y = math.max(y, minH / unit.rect.height);
    }
  }
  return Size(x * box.width, y * box.height);
}

Map<String, Rect> transformBounds(
  List<Layer> members,
  Rect from,
  Rect to, {
  Map<String, FlowLayout> flows = const {},
}) {
  if (!to.isFinite || to.isEmpty) invalid('尺寸必须大于零');
  if (from.size == to.size) {
    final delta = to.topLeft - from.topLeft;
    return {for (final l in members) l.id: l.rect.shift(delta)};
  }
  final sx = to.width / from.width, sy = to.height / from.height;
  final result = <String, Rect>{};
  for (final unit in layoutUnits(members)) {
    final flow = flows[unit.members.first.group];
    final complete = flow != null && flow.members.length == unit.members.length;
    final gutter = complete ? flow.gap * (flow.members.length - 1) : 0.0;
    final gx = flow?.axis == 'row' ? gutter : 0.0;
    final gy = flow?.axis == 'column' ? gutter : 0.0;
    final w = unit.rect.width, h = unit.rect.height;
    if (w <= gx || h <= gy) invalid('自动布局范围不足，请调整间距');
    final innerX = (w * sx - gx) / (w - gx);
    final innerY = (h * sy - gy) / (h - gy);
    for (final member in unit.members) {
      final r = member.rect;
      final width = r.width * innerX, height = r.height * innerY;
      if (width < 4 - 1e-7 || height < 4 - 1e-7) invalid('固定间距下组件宽高不能小于 4');
      result[member.id] = Rect.fromLTWH(
        to.left + (r.left - from.left) * sx,
        to.top + (r.top - from.top) * sy,
        math.max(4, width),
        math.max(4, height),
      );
    }
  }
  return result;
}

/// Compute the persistent row/column from the current group's top-left.
/// Child sizes are preserved; changing one dimension reflows following members.
Map<String, Rect> flowRects(
  Sheet page,
  FlowLayout flow, {
  Offset? origin,
  Map<String, Rect> overrides = const {},
}) {
  final byId = {for (final l in page.layers) l.id: l.rect};
  final ordered = [
    for (final id in flow.members)
      (id, overrides[id] ?? byId[id] ?? invalid('自动布局成员不存在')),
  ];
  final extent = ordered
      .map((item) => item.$2)
      .reduce((a, b) => a.expandToInclude(b));
  final topLeft = origin ?? extent.topLeft;
  final row = flow.axis == 'row';
  final crossExtent = ordered
      .map((item) => row ? item.$2.height : item.$2.width)
      .reduce(math.max);
  var cursor = row ? topLeft.dx : topLeft.dy;
  final result = <String, Rect>{};
  for (final (id, r) in ordered) {
    final free = crossExtent - (row ? r.height : r.width);
    final offset = switch (flow.cross) {
      'center' => free / 2,
      'end' => free,
      _ => 0.0,
    };
    final x = row ? cursor : topLeft.dx + offset;
    final y = row ? topLeft.dy + offset : cursor;
    result[id] = Rect.fromLTWH(x, y, r.width, r.height);
    cursor += (row ? r.width : r.height) + flow.gap;
  }
  return result;
}

/// Responsive preview/export uses the same anchored child sizes and fixed-gap
/// flow geometry as resizing the authored page in the editor.
Map<String, Rect> responsiveRects(Sheet page, Size size) {
  final delta = Size(size.width - page.width, size.height - page.height);
  final authored = {for (final l in page.layers) l.id: l.rect};
  final result = {for (final l in page.layers) l.id: anchored(l, delta)};
  for (final flow in page.flows.values) {
    final count = flow.members.where((id) => result[id] != authored[id]).length;
    if (count == 0) continue;
    final origin = count < flow.members.length
        ? flow.members
              .map((id) => authored[id]!)
              .reduce((a, b) => a.expandToInclude(b))
              .topLeft
        : null;
    result.addAll(flowRects(page, flow, origin: origin, overrides: result));
  }
  return result;
}

double _gap(Object? value) {
  final n = number(value);
  if (n < 0 || n > 4096) invalid('间距必须在 0–4096 之间');
  return n;
}

/// Pure geometry. The caller enforces document locks before applying results.
Map<String, Rect> arrange(
  List<Layer> layers,
  Size page,
  Json instruction, {
  Map<String, FlowLayout> flows = const {},
}) {
  if (layers.isEmpty) invalid('请先选择要排列的组件');
  final mode = str(instruction['mode']);
  final reference = str(instruction['reference'] ?? 'selection');
  if (!const {'selection', 'page', 'key'}.contains(reference)) {
    invalid('无效的对齐参照');
  }
  final units = layoutUnits(layers);
  final keyId = str(instruction['keyId'] ?? layers.first.id);
  final key =
      units.where((u) => u.contains(keyId)).firstOrNull ?? invalid('基准必须在选区内');
  final extent = bounds(layers);
  final box = reference == 'page' || units.length == 1
      ? Offset.zero & page
      : reference == 'key'
      ? key.rect
      : extent;
  final results = <String, Rect>{};
  void move(LayoutUnit u, Offset delta) {
    for (final l in u.members) {
      results[l.id] = l.rect.shift(delta);
    }
  }

  if (mode == 'bounds') {
    final r = Rect.fromLTWH(
      number(instruction['x'] ?? extent.left),
      number(instruction['y'] ?? extent.top),
      number(instruction['w'] ?? extent.width),
      number(instruction['h'] ?? extent.height),
    );
    return transformBounds(layers, extent, r, flows: flows);
  }
  if ({'sameWidth', 'sameHeight', 'sameSize'}.contains(mode)) {
    if (units.length < 2) invalid('请至少选择两个对象');
    for (final u in units) {
      if (u == key) continue;
      final r = u.rect;
      final to = Rect.fromLTWH(
        r.left,
        r.top,
        mode == 'sameHeight' ? r.width : key.rect.width,
        mode == 'sameWidth' ? r.height : key.rect.height,
      );
      results.addAll(transformBounds(u.members, r, to, flows: flows));
    }
    return results;
  }
  if (mode == 'grid' || mode == 'row' || mode == 'column') {
    if (units.length < 2) invalid('请至少选择两个对象');
    final count = mode == 'row'
        ? units.length
        : mode == 'column'
        ? 1
        : instruction['columns'] ?? 2;
    if (count is! int || count < 1 || count > units.length) {
      invalid('列数须为 1 到所选对象数之间的整数');
    }
    final gx = _gap(instruction['gapX'] ?? 16),
        gy = _gap(instruction['gapY'] ?? 16);
    final sortBy = mode == 'row'
        ? 'x'
        : mode == 'column'
        ? 'y'
        : 'order';
    // Grid uses click order to allow arbitrary arrangements without changing z-order.
    final sorted = [...units];
    if (sortBy != 'order') _sortByAxis(sorted, sortBy == 'x');
    final widths = List<double>.filled(count, 0),
        heights = List<double>.filled((units.length / count).ceil(), 0);
    for (final (i, u) in sorted.indexed) {
      widths[i % count] = math.max(widths[i % count], u.rect.width);
      heights[i ~/ count] = math.max(heights[i ~/ count], u.rect.height);
    }
    final origin = reference == 'page' ? Offset.zero : extent.topLeft;
    var y = origin.dy, x = origin.dx;
    for (final (i, u) in sorted.indexed) {
      if (i > 0 && i % count == 0) {
        y += heights[i ~/ count - 1] + gy;
        x = origin.dx;
      }
      move(u, Offset(x, y) - u.rect.topLeft);
      x += widths[i % count] + gx;
    }
    return results;
  }
  if ({
    'spaceX',
    'spaceY',
    'gapX',
    'gapY',
    'centersX',
    'centersY',
  }.contains(mode)) {
    final fixed = mode.startsWith('gap');
    if (units.length < (fixed || reference == 'page' ? 2 : 3)) {
      invalid('请增加选中对象，或使用指定间距');
    }
    if (reference == 'key') invalid('分布时请选择选区或画布作为参照');
    final horizontal = mode.endsWith('X');
    final centers = mode.startsWith('centers');
    double start(Rect r) => horizontal ? r.left : r.top;
    double length(Rect r) => horizontal ? r.width : r.height;
    final sorted = [...units];
    _sortByAxis(sorted, horizontal, centers: centers);
    final double span = sorted.fold(0.0, (sum, u) => sum + length(u.rect));
    final double gap = fixed
        ? _gap(instruction['gap'])
        : centers
        ? (length(box) -
                  (length(sorted.first.rect) + length(sorted.last.rect)) / 2) /
              (sorted.length - 1)
        : (length(box) - span) / (sorted.length - 1);
    if (!centers && gap < 0) invalid('当前范围不足，请指定间距或扩大选区');
    double pos = start(box) + (centers ? length(sorted.first.rect) / 2 : 0);
    if (centers && reference == 'selection') {
      pos = start(sorted.first.rect) + length(sorted.first.rect) / 2;
    }
    final step = centers && reference == 'selection'
        ? (start(sorted.last.rect) + length(sorted.last.rect) / 2 - pos) /
              (sorted.length - 1)
        : gap;
    for (final u in sorted) {
      final delta = pos - start(u.rect) - (centers ? length(u.rect) / 2 : 0);
      move(u, horizontal ? Offset(delta, 0) : Offset(0, delta));
      pos += step + (centers ? 0 : length(u.rect));
    }
    return results;
  }
  for (final u in units) {
    final r = u.rect;
    move(u, switch (mode) {
      'left' => Offset(box.left - r.left, 0),
      'centerX' => Offset(box.center.dx - r.center.dx, 0),
      'right' => Offset(box.right - r.right, 0),
      'top' => Offset(0, box.top - r.top),
      'centerY' => Offset(0, box.center.dy - r.center.dy),
      'bottom' => Offset(0, box.bottom - r.bottom),
      'center' => box.center - r.center,
      _ => invalid('未知对齐方式'),
    });
  }
  return results;
}

void _sortByAxis(
  List<LayoutUnit> items,
  bool horizontal, {
  bool centers = false,
}) {
  final order = {for (final (i, u) in items.indexed) u: i};
  double coord(Rect r) => horizontal
      ? (centers ? r.center.dx : r.left)
      : (centers ? r.center.dy : r.top);
  items.sort((a, b) {
    final cmp = coord(a.rect).compareTo(coord(b.rect));
    return cmp == 0 ? order[a]!.compareTo(order[b]!) : cmp;
  });
}

/// Resolves an `instance` layer's [ComponentDef] slots with merged overrides
/// and local rects fitted to the instance bounds.
List<Layer> resolveInstanceLayers(Design design, Layer instance) {
  if (instance.type != 'instance') return const [];
  final compId = instance.s('componentId');
  if (compId.isEmpty) return const [];
  final def = design.components[compId];
  if (def == null) return const [];
  final overrides = asMap(instance.p['overrides']);
  final size = instance.rect.size;
  final delta = Size(size.width - def.width, size.height - def.height);
  final responsive = def.flows.isNotEmpty && size != def.size
      ? responsiveRects(
          Sheet(
            def.name,
            id: def.id,
            width: def.width,
            height: def.height,
            layers: def.layers,
            flows: def.flows,
          ),
          size,
        )
      : const <String, Rect>{};
  final result = <Layer>[];
  for (final slot in def.layers) {
    final copy = slot.clone();
    final patch = overrides[slot.id];
    if (patch is Json && patch.isNotEmpty) {
      copy.p.addAll(patch);
    }
    final rect = responsive[slot.id] ?? anchored(copy, delta);
    copy.p.addAll(geometry(rect));
    result.add(copy);
  }
  return result;
}
