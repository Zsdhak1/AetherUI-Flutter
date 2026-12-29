import 'dart:math' as math;
import 'dart:ui';

/// All measurements are in document coordinates. Tolerance is specified in
/// viewport pixels so that zoom never makes the controls sticky.
typedef GapMark = ({Offset from, Offset to, double value});
typedef AxisHit = ({double shift, double? line, List<GapMark> gaps});
const noHit = (shift: 0.0, line: null, gaps: <GapMark>[]);

class SnapResult {
  const SnapResult(this.rect, this.x, this.y);
  final Rect rect;
  final AxisHit x, y;
}

class SnapEngine {
  SnapEngine(this.page, Iterable<Rect> nearby)
    : others = nearby.toList(growable: false);
  final Size page;
  final List<Rect> others;
  AxisHit edge(
    double start,
    double end,
    bool horizontal,
    double scale, {
    bool grid = false,
  }) {
    final threshold = 5 / scale;
    double? guide;
    var best = double.infinity;
    final mid = (start + end) / 2;
    void compare(double value) {
      for (final from in [start, end, mid]) {
        final d = value - from;
        if (d.abs() <= threshold && d.abs() < best.abs()) {
          guide = value;
          best = d;
        }
      }
    }

    final extent = horizontal ? page.width : page.height;
    compare(0);
    compare(extent);
    compare(extent / 2);
    for (final r in others) {
      compare(horizontal ? r.left : r.top);
      compare(horizontal ? r.center.dx : r.center.dy);
      compare(horizontal ? r.right : r.bottom);
    }
    if (guide != null) {
      return (shift: best, line: guide, gaps: const <GapMark>[]);
    }
    if (grid) {
      return (
        shift: (start / 8).round() * 8.0 - start,
        line: null,
        gaps: const <GapMark>[],
      );
    }
    return noHit;
  }

  AxisHit _axis(Rect rect, bool horizontal, double scale, bool grid) {
    double a(Rect r) => horizontal ? r.left : r.top;
    double b(Rect r) => horizontal ? r.right : r.bottom;
    double c(Rect r) => horizontal ? r.top : r.left;
    double d(Rect r) => horizontal ? r.bottom : r.right;
    final aligned = edge(a(rect), b(rect), horizontal, scale, grid: grid);
    double overlap(Rect r) => math.min(d(rect), d(r)) - math.max(c(rect), c(r));
    // Only compare neighbors in the same row or column. Background panels
    // enclosing the drag are not spacers. Never compare every pair on the page.
    Rect? left, right;
    for (final r in others) {
      if (overlap(r) <= 0) continue;
      if (b(r) <= a(rect) && (left == null || b(r) > b(left))) left = r;
      if (a(r) >= b(rect) && (right == null || a(r) < a(right))) right = r;
    }
    if (left == null && right == null) return aligned;
    AxisHit best = aligned;
    double distance = aligned.line == null ? 5 / scale : aligned.shift.abs();
    Offset pt(double u, double v) => horizontal ? Offset(u, v) : Offset(v, u);
    GapMark mark(Rect r, Rect s) {
      final mid = (math.max(c(r), c(s)) + math.min(d(r), d(s))) / 2;
      return (from: pt(b(r), mid), to: pt(a(s), mid), value: a(s) - b(r));
    }

    void consider(double delta, List<GapMark> marks) {
      if (delta.abs() > distance + 1e-7 || marks.any((m) => m.value < .5)) {
        return;
      }
      if (best.gaps.isNotEmpty && delta.abs() >= distance - 1e-7) return;
      distance = delta.abs();
      best = (shift: delta, line: null, gaps: marks);
    }

    if (left != null && right != null) {
      final delta = (a(right) - b(rect) - (a(rect) - b(left))) / 2;
      final moved = rect.shift(pt(delta, 0));
      consider(delta, [mark(left, moved), mark(moved, right)]);
    }
    Rect? prev, next;
    for (final r in others) {
      if (overlap(r) <= 0) continue;
      if (left != null && b(r) <= a(left) && (prev == null || b(r) > b(prev))) {
        prev = r;
      }
      if (right != null &&
          a(r) >= b(right) &&
          (next == null || a(r) < a(next))) {
        next = r;
      }
    }
    if (left != null && prev != null) {
      final delta = a(left) - b(prev) - (a(rect) - b(left));
      final moved = rect.shift(pt(delta, 0));
      if (right == null || b(moved) <= a(right)) {
        consider(delta, [mark(prev, left), mark(left, moved)]);
      }
    }
    if (right != null && next != null) {
      final delta = a(right) - b(rect) - (a(next) - b(right));
      final moved = rect.shift(pt(delta, 0));
      if (left == null || a(moved) >= b(left)) {
        consider(delta, [mark(moved, right), mark(right, next)]);
      }
    }
    return best;
  }

  SnapResult place(
    Rect rect,
    double scale, {
    bool grid = false,
    bool freezeX = false,
    bool freezeY = false,
  }) {
    final dx = freezeX ? noHit : _axis(rect, true, scale, grid);
    final dy = freezeY ? noHit : _axis(rect, false, scale, grid);
    return SnapResult(rect.shift(Offset(dx.shift, dy.shift)), dx, dy);
  }
}
