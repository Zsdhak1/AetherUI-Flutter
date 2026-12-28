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

/// Used by the inspector, drag preview and the command layer. Scaling a selection
/// must not silently collapse a thin divider or flip an object across its pivot.
Map<String, Rect> transformBounds(List<Layer> members, Rect from, Rect to) {
  if (!to.isFinite || to.isEmpty) invalid('尺寸必须大于零');
  final sx = to.width / from.width, sy = to.height / from.height;
  final result = <String, Rect>{};
  for (final member in members) {
    final r = member.rect;
    final width = r.width * sx, height = r.height * sy;
    if (width < 4 - 1e-7 || height < 4 - 1e-7) invalid('组内组件的宽高不能小于 4');
    result[member.id] = Rect.fromLTWH(
      to.left + (r.left - from.left) * sx,
      to.top + (r.top - from.top) * sy,
      math.max(4, width),
      math.max(4, height),
    );
  }
  return result;
}

double _gap(Object? value) {
  final n = number(value);
  if (n < 0 || n > 4096) invalid('间距必须在 0–4096 之间');
  return n;
}

/// Pure geometry. The caller enforces document locks before applying results.
Map<String, Rect> arrange(List<Layer> layers, Size page, Json instruction) {
  if (layers.isEmpty) invalid('请先选择要排列的组件');
  final mode = str(instruction['mode']);
  final reference = str(instruction['reference'] ?? 'selection');
  if (!const {'selection', 'page', 'key'}.contains(reference))
    invalid('无效的对齐参照');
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
    return transformBounds(layers, extent, r);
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
      results.addAll(transformBounds(u.members, r, to));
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
    if (count is! int || count < 1 || count > units.length)
      invalid('列数须为 1 到所选对象数之间的整数');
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
    if (units.length < (fixed || reference == 'page' ? 2 : 3))
      invalid('请增加选中对象，或使用指定间距');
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
