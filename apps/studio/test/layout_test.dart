import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Offset, Rect, Size;

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_studio/src/snapping.dart';
import 'package:aether_studio/src/templates.dart';
import 'package:flutter_test/flutter_test.dart';

Layer tile(
  String id,
  double x,
  double y, [
  double w = 100,
  double h = 40,
  String group = '',
]) => Layer(
  'panel',
  id: id,
  group: group,
  props: {'x': x, 'y': y, 'w': w, 'h': h},
);
Editor setup(List<Layer> layers) {
  final e = Editor(
    Design(pages: [Sheet('画布', width: 1000, height: 500, layers: layers)]),
  );
  e.select(layers.map((l) => l.id));
  return e;
}

void cmd(Editor e, String mode, [Json options = const {}]) {
  e.apply([
    {'op': 'align', 'mode': mode, ...options},
  ]);
}

void main() {
  test('Fixed gaps are excluded from selection scaling and size matching', () {
    final e = setup([
      tile('a', 10, 20, 100),
      tile('b', 130, 20, 50),
      tile('c', 440, 20, 350),
    ]);
    e.select(['a', 'b']);
    e.apply([
      {'op': 'flow', 'action': 'set', 'gap': 20},
    ]);
    cmd(e, 'bounds', {'w': 320, 'x': 30});
    expect(bounds(e.selected), const Rect.fromLTWH(30, 20, 320, 40));
    expect(e.selected.map((l) => l.rect.width), [200, 100]);
    expect(e.selected.last.rect.left - e.selected.first.rect.right, 20);
    e.select(['a', 'c']);
    cmd(e, 'sameWidth', {'keyId': 'c'});
    expect(bounds(e.selected.take(2)).width, closeTo(350, .001));
    e.select(['a']);
    final doc = e.current.doc.encode();
    expect(() => cmd(e, 'bounds', {'w': 23}), throwsFormatException);
    expect(e.current.doc.encode(), doc);
  });

  test('Column resizing reserves gaps and preserves the opposite edge', () {
    final e = setup([tile('a', 10, 10, 50, 40), tile('b', 10, 66, 50, 40)]);
    e.apply([
      {'op': 'flow', 'action': 'set', 'axis': 'column', 'gap': 16},
    ]);
    cmd(e, 'bounds', {'y': 42, 'h': 64});
    expect(e.selected.last.rect.bottom, 106);
    expect(e.selected.first.rect.height, 24);
    expect(e.selected.last.rect.top, 82);
  });

  test(
    'Responsive flow matches authored resize and preserves fixed spacing',
    () {
      final a = tile('a', 20, 30, 100, 40);
      a.p['anchorX'] = 'stretch';
      final b = tile('b', 200, 30, 60, 40);
      final e = setup([a, b]);
      e.apply([
        {'op': 'flow', 'action': 'set', 'axis': 'row', 'gap': 12},
      ]);
      final expected = responsiveRects(e.page, const Size(1100, 500));
      expect(expected['a']!.width, 200);
      expect(expected['b']!.left, expected['a']!.right + 12);
      e.apply([
        {'op': 'resizePage', 'width': 1100},
      ]);
      expect({for (final l in e.page.layers) l.id: l.rect}, expected);
    },
  );

  test('Old documents and all new types round trip', () {
    final old = Design.parse(
      jsonDecode(File('examples/Workstation.aether').readAsStringSync()),
    );
    expect(old.pages.first.layers.first.n('opacity'), 1);
    final e = setup([]);
    e.apply([
      for (final k in catalog.keys) {'op': 'add', 'type': k},
    ]);
    final data = e.current.doc.encode();
    expect(Design.parse(jsonDecode(data)).encode(), data);
  });
  test('All edges and centers honor selected key, page and selection', () {
    for (final mode in [
      'left',
      'centerX',
      'right',
      'top',
      'centerY',
      'bottom',
      'center',
    ]) {
      for (final ref in ['selection', 'key', 'page']) {
        final layers = [
          tile('a', 101, 42),
          tile('b', 311, 218, 122, 20),
          tile('c', 599, 350, 61, 35),
        ];
        final e = setup(layers);
        final target = ref == 'page'
            ? Offset.zero & e.page.size
            : ref == 'key'
            ? layers[1].rect
            : bounds(layers);
        cmd(e, mode, {'reference': ref, 'keyId': 'b'});
        for (final n in e.selected) {
          final r = n.rect;
          switch (mode) {
            case 'left':
              expect(r.left, target.left);
            case 'right':
              expect(r.right, target.right);
            case 'centerX':
              expect(r.center.dx, target.center.dx);
            case 'centerY':
              expect(r.center.dy, target.center.dy);
            case 'top':
              expect(r.top, target.top);
            case 'bottom':
              expect(r.bottom, target.bottom);
            case 'center':
              expect(r.center, target.center);
          }
        }
      }
    }
  });
  test('Fixed gap, edge spacing and center spacing with unequal items', () {
    final e = setup([
      tile('a', 50, 0, 20),
      tile('b', 200, 0, 40),
      tile('c', 350, 0, 90),
    ]);
    cmd(e, 'spaceX');
    expect(e.selected[1].rect.left, 190);
    cmd(e, 'centersX');
    expect(e.selected[1].rect.center.dx, (60 + 395) / 2);
    cmd(e, 'gapX', {'gap': 15.5});
    expect(e.selected.map((n) => n.rect.left), [50, 85.5, 141]);
    cmd(e, 'spaceX', {'reference': 'page'});
    expect(e.selected.first.rect.left, 0);
    expect(e.selected.last.rect.right, 1000);
  });
  test(
    'Grid follows click order, keeps groups and z-order, whole command undoes',
    () {
      final e = setup([
        tile('a', 10, 5, 70, 45, 'g'),
        tile('b', 90, 5, 20, 25, 'g'),
        tile('c', 210, 80, 40),
        tile('d', 20, 110),
      ]);
      e.select(['c', 'a', 'd']);
      final prev = e.current.doc.encode();
      cmd(e, 'grid', {'columns': 2, 'gapX': 10, 'gapY': 12});
      expect(e.selected.map((l) => l.id), ['a', 'b', 'c', 'd']);
      expect(e.selected[0].rect.topLeft, const Offset(120, 5));
      expect(e.selected[1].rect.topLeft, const Offset(200, 5));
      expect(e.selected[2].rect.topLeft, const Offset(10, 5));
      expect(e.selected.last.rect.topLeft, const Offset(10, 62));
      e.undo();
      expect(e.current.doc.encode(), prev);
    },
  );
  test('Row column size matching, and rigid multi selection scaling', () {
    final e = setup([
      tile('a', 100, 15, 20, 20),
      tile('b', 10, 85, 40, 30),
      tile('c', 250, 40, 35, 45),
    ]);
    cmd(e, 'sameSize', {'keyId': 'b'});
    expect(e.selected.every((l) => l.rect.size == const Size(40, 30)), true);
    cmd(e, 'row', {'gapX': 10});
    expect(e.selected.map((l) => l.rect.topLeft), [
      const Offset(60, 15),
      const Offset(10, 15),
      const Offset(110, 15),
    ]);
    cmd(e, 'column', {'gapY': 5});
    expect(bounds(e.selected).size, const Size(40, 100));
    cmd(e, 'bounds', {'x': 80, 'y': 90, 'w': 80, 'h': 200});
    expect(bounds(e.selected), const Rect.fromLTWH(80, 90, 80, 200));
    expect(e.selected.last.rect.size, const Size(80, 60));
  });
  test(
    'Restrictions and invalid target sizes never partially move other items',
    () {
      final e = setup([tile('a', 10, 10), tile('b', 200, 30)]);
      e.apply([
        {
          'op': 'patch',
          'ids': ['b'],
          'props': {'lockBounds': true},
        },
      ]);
      final before = e.current.doc.encode();
      expect(() => cmd(e, 'grid', {'columns': 0}), throwsFormatException);
      expect(() => cmd(e, 'row', {'gapX': -10}), throwsFormatException);
      expect(() => cmd(e, 'bounds', {'w': 1}), throwsFormatException);
      expect(
        () => cmd(e, 'left', {'reference': 'page'}),
        throwsFormatException,
      );
      expect(e.current.doc.encode(), before);
    },
  );
  test('Moving disjoint layers one slot does not collapse them', () {
    final e = setup([
      for (final k in ['a', 'b', 'c', 'd', 'e']) tile(k, 20, 10),
    ]);
    e.select(['a', 'c']);
    e.apply([
      {'op': 'order', 'direction': 'up'},
    ]);
    expect(e.page.layers.map((l) => l.id), ['b', 'a', 'd', 'c', 'e']);
    e.apply([
      {'op': 'order', 'direction': 'down'},
    ]);
    expect(e.page.layers.map((l) => l.id), ['a', 'b', 'c', 'd', 'e']);
  });
  test('New smart guides recognize a midpoint or repeat a prior gap', () {
    const size = Size(700, 480);
    const left = Rect.fromLTWH(25, 140, 60, 50);
    const right = Rect.fromLTWH(235, 140, 60, 50);
    final inside = SnapEngine(size, [
      left,
      right,
    ]).place(const Rect.fromLTWH(128, 141, 60, 50), 1);
    expect(inside.rect.left, 130);
    expect(inside.rect.top, 140);
    expect(inside.x.gaps.map((m) => m.value), [45, 45]);
    final after = SnapEngine(size, [
      left,
      const Rect.fromLTWH(130, 140, 60, 50),
    ]).place(const Rect.fromLTWH(237, 140, 60, 50), 1);
    expect(after.rect.left, 235);
    expect(after.x.gaps.length, 2);
    final fixed = SnapEngine(size, [
      left,
      right,
    ]).place(const Rect.fromLTWH(128, 141, 60, 50), 1, freezeX: true);
    expect(fixed.rect.left, 128);
  });
  test('Snap tolerance uses screen pixels; grid works away from objects', () {
    const r = Rect.fromLTWH(3, 31, 78, 40);
    final engine = SnapEngine(const Size(400, 400), []);
    expect(engine.place(r, 1).rect.left, 0);
    expect(engine.place(r, 2).rect.left, 3);
    expect(engine.place(r, 2, grid: true).rect.top, 32);
  });
  test('Blocks can be inserted, ungrouped, saved and restored', () {
    final e = setup([]);
    for (final b in StudioBlock.values) {
      e.apply(placeBlock(b, e.page, false, const Offset(500, 250)));
      expect(layoutUnits(e.selected).length, 1);
      e.apply([
        {'op': 'ungroup'},
      ]);
      expect(e.selected.every((l) => l.group.isEmpty), true);
    }
    expect(
      Design.parse(jsonDecode(e.current.doc.encode()))
          .pages
          .single
          .layers
          .length,
      e.page.layers.length,
    );
  });
  test('AI applies new grid as a reviewed transaction', () {
    final e = setup([tile('a', 0, 0), tile('b', 220, 150)]);
    e.restrictAI = true;
    e.apply(
      [
        {'op': 'align', 'mode': 'grid', 'columns': 1, 'gapY': 20},
      ],
      expected: e.token,
      ai: true,
    );
    expect(e.current.selected.last.rect.top, 150);
    expect(e.pending!.selected.last.rect.top, 60);
    e.decide(true);
    expect(e.selected.last.rect.top, 60);
    e.undo();
    expect(e.selected.last.rect.top, 150);
  });
}
