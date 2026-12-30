import 'dart:convert';
import 'dart:ui';

import 'package:aether_designer/aether_designer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('catalog and helpers', () {
    test('every catalog entry constructs a valid Layer with defaults', () {
      for (final type in catalog.keys) {
        final layer = Layer(type);
        expect(layer.type, type);
        expect(layer.id, isNotEmpty);
        expect(layer.rect.width, catalog[type]!.w);
        expect(layer.rect.height, catalog[type]!.h);
        expect(layer.hidden, isFalse);
        expect(layer.locked, isFalse);
      }
    });

    test('color helpers validate #RRGGBB and parse opaque ARGB colors', () {
      expect(isColor('#2563eb'), isTrue);
      expect(isColor('#ABCDEF'), isTrue);
      expect(isColor('2563eb'), isFalse);
      expect(isColor('#12345'), isFalse);
      expect(isColor('#GGGGGG'), isFalse);
      expect(colorOf('#2563eb'), const Color(0xff2563eb));
    });

    test('choices returns expected options by key and type', () {
      expect(choices('align', 'text'), ['left', 'center', 'right']);
      expect(choices('axis', 'divider'), ['horizontal', 'vertical']);
      expect(choices('fit', 'image'), ['contain', 'cover', 'fill']);
      expect(choices('anchorX', 'button'), anchors);
      expect(choices('icon', 'button'), contains(''));
      expect(choices('icon', 'icon'), isNot(contains('')));
      expect(choices('variant', 'card'), contains('filled'));
      expect(choices('variant', 'iconButton'), isNotEmpty);
      expect(choices('unknown', 'text'), isEmpty);
    });
  });

  group('Layer validation and serialization', () {
    test('round-trips Layer through toJson and Layer.parse', () {
      final original = Layer(
        'button',
        id: 'btn_1',
        group: 'grp_1',
        props: {
          'name': 'Submit',
          'x': 24.0,
          'y': 48.0,
          'w': 180.0,
          'h': 44.0,
          'text': 'Save',
          'tone': 'success',
          'pill': false,
        },
      );
      final parsed = Layer.parse(original.toJson());
      expect(parsed.id, 'btn_1');
      expect(parsed.group, 'grp_1');
      expect(parsed.name, 'Submit');
      expect(parsed.rect, const Rect.fromLTWH(24, 48, 180, 44));
      expect(parsed.s('text'), 'Save');
      expect(parsed.s('tone'), 'success');
      expect(parsed.flag('pill'), isFalse);
    });

    test('clone(fresh: true) assigns a new id while preserving props', () {
      final layer = Layer('text', id: 'orig_id', props: {'text': 'Hello'});
      final same = layer.clone();
      final fresh = layer.clone(fresh: true);
      expect(same.id, 'orig_id');
      expect(fresh.id, isNot('orig_id'));
      expect(fresh.s('text'), 'Hello');
    });

    test('rejects invalid types, unknown props, out-of-range numbers, and bad segments', () {
      expect(() => Layer('nonexistent'), throwsFormatException);
      expect(
        () => Layer('text', props: {'unknownProp': 1}),
        throwsFormatException,
      );
      expect(() => Layer('text', props: {'w': 2}), throwsFormatException);
      expect(
        () => Layer('text', props: {'opacity': 1.5}),
        throwsFormatException,
      );
      expect(
        () => Layer('panel', props: {'color': 'red'}),
        throwsFormatException,
      );
      expect(
        () => Layer('image', props: {'asset': 'not valid base64!@#'}),
        throwsFormatException,
      );
      expect(
        () => Layer('segments', props: {'text': 'OnlyOne', 'index': 0}),
        throwsFormatException,
      );
      expect(
        () => Layer('segments', props: {'text': 'A|B', 'index': 2}),
        throwsFormatException,
      );
      expect(
        () => Layer('combo', props: {'text': 'A| |B', 'index': 0}),
        throwsFormatException,
      );
    });

    test('accepts valid base64 asset payload and rejects invalid ids', () {
      final valid = Layer('image', props: {'asset': 'AQID'});
      expect(valid.s('asset'), 'AQID');
      expect(
        () => Layer.parse({
          'id': 'bad id with spaces',
          'type': 'text',
          'props': <String, Object?>{},
        }),
        throwsFormatException,
      );
    });
  });

  group('anchored geometry', () {
    test('computes start, center, end, and stretch anchors accurately', () {
      const delta = Size(100, 60);
      final start = Layer(
        'panel',
        props: {'x': 10.0, 'y': 20.0, 'w': 50.0, 'h': 40.0},
      );
      expect(anchored(start, delta), const Rect.fromLTWH(10, 20, 50, 40));

      final center = Layer(
        'panel',
        props: {
          'x': 10.0,
          'y': 20.0,
          'w': 50.0,
          'h': 40.0,
          'anchorX': 'center',
          'anchorY': 'center',
        },
      );
      expect(anchored(center, delta), const Rect.fromLTWH(60, 50, 50, 40));

      final end = Layer(
        'panel',
        props: {
          'x': 10.0,
          'y': 20.0,
          'w': 50.0,
          'h': 40.0,
          'anchorX': 'end',
          'anchorY': 'end',
        },
      );
      expect(anchored(end, delta), const Rect.fromLTWH(110, 80, 50, 40));

      final stretch = Layer(
        'panel',
        props: {
          'x': 10.0,
          'y': 20.0,
          'w': 50.0,
          'h': 40.0,
          'anchorX': 'stretch',
          'anchorY': 'stretch',
        },
      );
      expect(anchored(stretch, delta), const Rect.fromLTWH(10, 20, 150, 100));
      // Clamps stretched size to minimum 4dp when shrinking past zero.
      expect(
        anchored(stretch, const Size(-200, -200)),
        const Rect.fromLTWH(10, 20, 4, 4),
      );
    });
  });

  group('FlowLayout, Sheet, and Design', () {
    test('FlowLayout validates configuration and remaps member IDs', () {
      final flow = FlowLayout(
        axis: 'row',
        gap: 12,
        cross: 'center',
        members: const ['a', 'b'],
      );
      final reparsed = FlowLayout.parse(flow.toJson());
      expect(reparsed.axis, 'row');
      expect(reparsed.gap, 12);
      expect(reparsed.cross, 'center');
      expect(reparsed.members, ['a', 'b']);

      final remapped = flow.remap({'a': 'a2', 'b': 'b2'});
      expect(remapped.members, ['a2', 'b2']);
      expect(() => flow.remap({'a': 'a2'}), throwsFormatException);

      expect(
        () => FlowLayout(
          axis: 'diagonal',
          gap: 8,
          cross: 'start',
          members: const ['a', 'b'],
        ),
        throwsFormatException,
      );
      expect(
        () => FlowLayout(
          axis: 'row',
          gap: -1,
          cross: 'start',
          members: const ['a', 'b'],
        ),
        throwsFormatException,
      );
      expect(
        () => FlowLayout(
          axis: 'row',
          gap: 8,
          cross: 'start',
          members: const ['a'],
        ),
        throwsFormatException,
      );
      expect(
        () => FlowLayout(
          axis: 'row',
          gap: 8,
          cross: 'start',
          members: const ['a', 'a'],
        ),
        throwsFormatException,
      );
    });

    test('Sheet.clone(fresh: true) remaps layer IDs, groups, flows, and self targets', () {
      final a = Layer('button', id: 'l1', group: 'g1', props: {'target': 'p1'});
      final b = Layer('button', id: 'l2', group: 'g1');
      final sheet = Sheet(
        'Home',
        id: 'p1',
        layers: [a, b],
        flows: {
          'g1': FlowLayout(
            axis: 'row',
            gap: 16,
            cross: 'start',
            members: const ['l1', 'l2'],
          ),
        },
      );

      final copy = sheet.clone(fresh: true);
      expect(copy.id, isNot('p1'));
      expect(copy.layers[0].id, isNot('l1'));
      expect(copy.layers[1].id, isNot('l2'));
      expect(copy.layers[0].group, isNot('g1'));
      expect(copy.layers[0].group, copy.layers[1].group);
      expect(copy.layers[0].s('target'), copy.id);
      expect(copy.flows.keys.single, copy.layers[0].group);
      expect(copy.flows.values.single.members, [
        copy.layers[0].id,
        copy.layers[1].id,
      ]);
    });

    test(
      'Design encode/parse round-trips and enforces document invariants',
      () {
        final p1 = Sheet(
          'Main',
          id: 'page_1',
          layers: [
            Layer('button', id: 'b1', props: {'target': 'page_2'}),
          ],
        );
        final p2 = Sheet('Detail', id: 'page_2');
        final doc = Design(dark: true, seed: '#10B981', pages: [p1, p2]);

        final encoded = doc.encode();
        final decoded = Design.parse(jsonDecode(encoded));
        expect(decoded.dark, isTrue);
        expect(decoded.seed, '#10B981');
        expect(decoded.pages.length, 2);
        expect(decoded.pages.first.layers.single.s('target'), 'page_2');

        // Duplicate layer ID fails check.
        final dup = Design(
          pages: [
            Sheet(
              'Dup',
              layers: [
                Layer('text', id: 'same'),
                Layer('text', id: 'same'),
              ],
            ),
          ],
        );
        expect(dup.check, throwsFormatException);

        // Missing navigation target fails check.
        final badTarget = Design(
          pages: [
            Sheet(
              'Bad',
              layers: [
                Layer('button', props: {'target': 'missing_page'}),
              ],
            ),
          ],
        );
        expect(badTarget.check, throwsFormatException);

        // Page out-of-range size fails check.
        final tinyPage = Design(
          pages: [Sheet('Tiny', width: 100, height: 100)],
        );
        expect(tinyPage.check, throwsFormatException);

        // Flow/group mismatch fails check.
        final badFlow = Design(
          pages: [
            Sheet(
              'Mismatch',
              layers: [
                Layer('text', id: 't1', group: 'g1'),
                Layer('text', id: 't2'),
              ],
              flows: {
                'g1': FlowLayout(
                  axis: 'row',
                  gap: 8,
                  cross: 'start',
                  members: const ['t1', 't2'],
                ),
              },
            ),
          ],
        );
        expect(badFlow.check, throwsFormatException);
      },
    );
  });
}
