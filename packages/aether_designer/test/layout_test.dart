import 'dart:ui';

import 'package:aether_designer/aether_designer.dart';
import 'package:flutter_test/flutter_test.dart';

Layer _box(
  String id,
  double x,
  double y,
  double w,
  double h, {
  String group = '',
  String anchorX = 'start',
  String anchorY = 'start',
}) => Layer(
  'panel',
  id: id,
  group: group,
  props: {
    'x': x,
    'y': y,
    'w': w,
    'h': h,
    'anchorX': anchorX,
    'anchorY': anchorY,
  },
);

void main() {
  group('layoutUnits', () {
    test(
      'groups layers sharing a group id and keeps ungrouped layers separate',
      () {
        final a = _box('a', 0, 0, 40, 20, group: 'g1');
        final b = _box('b', 60, 0, 40, 20, group: 'g1');
        final c = _box('c', 0, 50, 30, 30);

        final units = layoutUnits([a, b, c]);
        expect(units.length, 2);
        expect(units.first.members.map((l) => l.id), ['a', 'b']);
        expect(units.first.rect, const Rect.fromLTWH(0, 0, 100, 20));
        expect(units.first.contains('b'), isTrue);
        expect(units.last.members.map((l) => l.id), ['c']);
      },
    );
  });

  group('flowRects and responsiveRects', () {
    test('lays out row and column flows with start, center, and end cross alignment', () {
      final a = _box('a', 100, 50, 40, 20, group: 'g1');
      final b = _box('b', 10, 10, 60, 40, group: 'g1');
      final page = Sheet('P', layers: [a, b]);

      final rowCenter = flowRects(
        page,
        FlowLayout(
          axis: 'row',
          gap: 10,
          cross: 'center',
          members: const ['a', 'b'],
        ),
        origin: const Offset(20, 30),
      );
      expect(rowCenter['a'], const Rect.fromLTWH(20, 40, 40, 20));
      expect(rowCenter['b'], const Rect.fromLTWH(70, 30, 60, 40));

      final colEnd = flowRects(
        page,
        FlowLayout(
          axis: 'column',
          gap: 8,
          cross: 'end',
          members: const ['a', 'b'],
        ),
        origin: const Offset(10, 10),
      );
      expect(colEnd['a'], const Rect.fromLTWH(30, 10, 40, 20));
      expect(colEnd['b'], const Rect.fromLTWH(10, 38, 60, 40));
    });

    test(
      'responsiveRects preserves fixed gap when stretching a flow member',
      () {
        final a = _box('a', 20, 20, 100, 40, group: 'g1', anchorX: 'stretch');
        final b = _box('b', 136, 20, 60, 40, group: 'g1');
        final page = Sheet(
          'P',
          width: 400,
          height: 300,
          layers: [a, b],
          flows: {
            'g1': FlowLayout(
              axis: 'row',
              gap: 16,
              cross: 'start',
              members: const ['a', 'b'],
            ),
          },
        );

        final resized = responsiveRects(page, const Size(500, 300));
        expect(resized['a'], const Rect.fromLTWH(20, 20, 200, 40));
        expect(resized['b'], const Rect.fromLTWH(236, 20, 60, 40));
      },
    );
  });

  group('minimumBounds and transformBounds', () {
    test('translates without scaling when from.size == to.size', () {
      final a = _box('a', 10, 20, 40, 30);
      final moved = transformBounds(
        [a],
        const Rect.fromLTWH(10, 20, 40, 30),
        const Rect.fromLTWH(50, 70, 40, 30),
      );
      expect(moved['a'], const Rect.fromLTWH(50, 70, 40, 30));
    });

    test('scales auto-layout group in content space while preserving gap', () {
      final a = _box('a', 0, 0, 40, 20, group: 'g1');
      final b = _box('b', 50, 0, 40, 20, group: 'g1');
      final flows = {
        'g1': FlowLayout(
          axis: 'row',
          gap: 10,
          cross: 'start',
          members: const ['a', 'b'],
        ),
      };
      const from = Rect.fromLTWH(0, 0, 90, 20);
      final minSize = minimumBounds([a, b], from, flows);
      // 2 items * 4dp min + 10dp gap = 18dp min width.
      expect(minSize.width, closeTo(18, 0.001));
      expect(minSize.height, closeTo(4, 0.001));

      // Resize total width from 90 (80 content + 10 gap) to 170 (160 content + 10 gap) -> 2x content width.
      final scaled = transformBounds(
        [a, b],
        from,
        const Rect.fromLTWH(0, 0, 170, 20),
        flows: flows,
      );
      expect(scaled['a']!.width, closeTo(80, 0.001));
      expect(scaled['b']!.width, closeTo(80, 0.001));

      // Shrinking below minimum width throws FormatException.
      expect(
        () => transformBounds(
          [a, b],
          from,
          const Rect.fromLTWH(0, 0, 12, 20),
          flows: flows,
        ),
        throwsFormatException,
      );
    });
  });

  group('arrange', () {
    const pageSize = Size(800, 600);

    test('aligns left, right, centerX, top, bottom, centerY, and center', () {
      final a = _box('a', 10, 20, 40, 20);
      final b = _box('b', 100, 80, 60, 40);

      final left = arrange([a, b], pageSize, {'mode': 'left'});
      expect(left['a']!.left, 10);
      expect(left['b']!.left, 10);

      final right = arrange([a, b], pageSize, {'mode': 'right'});
      expect(right['a']!.right, 160);
      expect(right['b']!.right, 160);

      final pageCenter = arrange(
        [a],
        pageSize,
        {'mode': 'center', 'reference': 'page'},
      );
      expect(pageCenter['a']!.center, const Offset(400, 300));

      final keyTop = arrange(
        [a, b],
        pageSize,
        {'mode': 'top', 'reference': 'key', 'keyId': 'b'},
      );
      expect(keyTop['a']!.top, 80);
      expect(keyTop['b']!.top, 80);
    });

    test('matches sameWidth, sameHeight, and sameSize to key object', () {
      final a = _box('a', 0, 0, 100, 50);
      final b = _box('b', 200, 0, 40, 20);

      final sameW = arrange([a, b], pageSize, {'mode': 'sameWidth'});
      expect(sameW['b']!.width, 100);
      expect(sameW['b']!.height, 20);

      final sameH = arrange([a, b], pageSize, {'mode': 'sameHeight'});
      expect(sameH['b']!.width, 40);
      expect(sameH['b']!.height, 50);

      final sameS = arrange([a, b], pageSize, {'mode': 'sameSize'});
      expect(sameS['b']!.size, const Size(100, 50));
    });

    test('arranges row, column, and grid layouts', () {
      final a = _box('a', 10, 10, 40, 20);
      final b = _box('b', 80, 10, 50, 30);
      final c = _box('c', 150, 10, 30, 20);

      final row = arrange([a, b, c], pageSize, {'mode': 'row', 'gapX': 10});
      expect(row['a']!.left, 10);
      expect(row['b']!.left, 60);
      expect(row['c']!.left, 120);

      final col = arrange([a, b], pageSize, {'mode': 'column', 'gapY': 12});
      expect(col['a']!.top, 10);
      expect(col['b']!.top, 42);

      final grid = arrange(
        [a, b, c],
        pageSize,
        {'mode': 'grid', 'columns': 2, 'gapX': 10, 'gapY': 20},
      );
      expect(grid['a']!.topLeft, const Offset(10, 10));
      expect(grid['b']!.topLeft, const Offset(60, 10));
      expect(grid['c']!.topLeft, const Offset(10, 60));
    });

    test(
      'distributes spaceX, gapX, and centersX and rejects invalid inputs',
      () {
        final a = _box('a', 0, 0, 20, 20);
        final b = _box('b', 30, 0, 20, 20);
        final c = _box('c', 100, 0, 20, 20);

        final spaced = arrange([a, b, c], pageSize, {'mode': 'spaceX'});
        expect(spaced['a']!.left, 0);
        expect(spaced['b']!.left, 50);
        expect(spaced['c']!.left, 100);

        final fixedGap = arrange([a, b], pageSize, {'mode': 'gapX', 'gap': 25});
        expect(fixedGap['a']!.left, 0);
        expect(fixedGap['b']!.left, 45);

        final centers = arrange([a, b, c], pageSize, {'mode': 'centersX'});
        expect(centers['b']!.center.dx, closeTo(60, 0.001));

        expect(
          () => arrange([], pageSize, {'mode': 'left'}),
          throwsFormatException,
        );
        expect(
          () => arrange([a, b], pageSize, {'mode': 'unknownMode'}),
          throwsFormatException,
        );
        expect(
          () => arrange(
            [a, b, c],
            pageSize,
            {'mode': 'spaceX', 'reference': 'key'},
          ),
          throwsFormatException,
        );
      },
    );
  });
}
