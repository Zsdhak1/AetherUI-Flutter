import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Offset, Rect;

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_studio/src/bridge.dart';
import 'package:aether_studio/src/example.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Editor elements() {
    final e = Editor(Design());
    e.apply([
      for (final x in [10, 120, 400])
        {
          'op': 'add',
          'type': 'text',
          'props': {'x': x, 'y': x, 'w': 100},
        },
    ]);
    e.select(e.page.layers.map((l) => l.id));
    return e;
  }

  test('Delete selected layer, restore selection on undo, redo', () {
    final e = elements();
    final id = e.page.layers[1].id;
    e.select([id]);
    e.apply([
      {'op': 'delete'},
    ]);
    expect(e.page.layers, hasLength(2));
    expect(e.current.selection, isEmpty);
    e.undo();
    expect(e.selected.single.id, id);
    e.redo();
    expect(e.page.layers, hasLength(2));
    expect(e.current.selection, isEmpty);
  });

  test('Deleting by IDs retains other selected layers', () {
    final e = elements();
    final ids = e.current.selection.toList();
    e.apply([
      {
        'op': 'delete',
        'ids': [ids.first],
      },
    ]);
    expect(e.current.selection, unorderedEquals(ids.skip(1)));
    e.apply([
      {'op': 'delete'},
    ]);
    expect(e.page.layers, isEmpty);
    expect(e.current.selection, isEmpty);
  });

  test('AI group delete proposal preserves original until accepted', () {
    final e = elements();
    e.apply([
      {'op': 'group'},
    ]);
    e.apply(
      [
        {'op': 'delete'},
      ],
      ai: true,
      expected: e.token,
    );
    expect(e.current.selected, hasLength(3));
    expect(e.pending!.page.layers, isEmpty);
    expect(e.pending!.selection, isEmpty);
    e.decide(true);
    expect(e.page.layers, isEmpty);
    e.undo();
    expect(e.selected, hasLength(3));
  });

  test(
    'Spacing, grouping, duplicate and group identities survive serialization',
    () {
      final e = elements();
      e.apply([
        {'op': 'align', 'mode': 'spaceX'},
        {'op': 'align', 'mode': 'top'},
        {'op': 'group'},
      ]);
      expect(e.selected.map((l) => l.rect.left), [10, 205, 400]);
      expect(e.selected.map((l) => l.rect.top), [10, 10, 10]);
      e.select([e.page.layers.last.id]);
      expect(e.selected, hasLength(3));
      final original = e.selected.first.group;
      e.apply([
        {'op': 'duplicate'},
      ]);
      expect(e.selected.first.group, isNot(original));
      expect(e.selected.length, 3);
      final clone = Design.parse(jsonDecode(e.current.doc.encode()));
      expect(clone.pages.first.layers.length, 6);
      e.undo();
      expect(e.page.layers.length, 3);
      e.redo();
      expect(e.page.layers.length, 6);
    },
  );
  test('Selection and stale revision isolation, atomic failure', () {
    final e = elements()..restrictAI = true;
    final rev = e.token;
    final ids = e.selected.map((l) => l.id).toList();
    e.select([ids.first]);
    expect(
      () => e.apply(
        [
          {'op': 'move', 'dx': 2},
        ],
        ai: true,
        expected: rev,
      ),
      throwsFormatException,
    );
    final now = e.token;
    expect(
      () => e.apply(
        [
          {'op': 'move', 'dx': 2},
          {
            'op': 'delete',
            'ids': [ids.last],
          },
        ],
        ai: true,
        expected: now,
      ),
      throwsFormatException,
    );
    expect(e.selected.single.rect.left, 10);
    expect(e.pending, isNull);
    expect(
      () => e.apply(
        [
          {'op': 'page', 'action': 'duplicate'},
        ],
        ai: true,
        expected: now,
      ),
      throwsFormatException,
    );
    expect(
      () => e.apply(
        [
          {
            'op': 'patch',
            'props': {'locked': true},
          },
        ],
        ai: true,
        expected: now,
      ),
      throwsFormatException,
    );
  });
  test('AI review reject and protected direct edits', () {
    final e = elements();
    final initial = e.current.doc.encode();
    e.apply(
      [
        {'op': 'move', 'dx': 8},
      ],
      ai: true,
      expected: e.token,
    );
    expect(e.pending, isNotNull);
    e.decide(false);
    expect(e.current.doc.encode(), initial);
    e.apply([
      {
        'op': 'patch',
        'props': {'aiLocked': true},
      },
    ]);
    expect(
      () => e.apply(
        [
          {'op': 'delete'},
        ],
        ai: true,
        expected: e.token,
      ),
      throwsFormatException,
    );
    e.apply([
      {
        'op': 'patch',
        'props': {'aiLocked': false, 'lockStyle': true},
      },
    ]);
    expect(
      () => e.apply(
        [
          {
            'op': 'patch',
            'props': {'font': 22},
          },
        ],
        ai: true,
        expected: e.token,
      ),
      throwsFormatException,
    );
    e.reviewAI = false;
    e.apply(
      [
        {'op': 'move', 'dx': 50},
      ],
      ai: true,
      expected: e.token,
    );
    expect(e.selected.first.rect.left, 60);
    e.undo(ai: true, expected: e.token);
    expect(e.selected.first.rect.left, 10);
    expect(() => e.undo(ai: true, expected: e.token), throwsFormatException);
  });
  test('Reject invalid schemas and invalid numeric inputs', () {
    final e = elements();
    for (final p in <Json>[
      {'x': double.nan},
      {'color': 'x'},
      {'text': 2},
      {'w': 0},
      {'file': 'bogus'},
      {'anchorX': 'foo'},
    ]) {
      expect(
        () => e.apply([
          {'op': 'patch', 'props': p},
        ]),
        throwsFormatException,
      );
    }
    expect(() => Design.parse({'version': 2}), throwsFormatException);
    expect(() => Layer('segments', props: {'index': 3}), throwsFormatException);
  });
  test('Anchor resize and layout diagnosis', () {
    final e = elements();
    e.apply([
      {
        'op': 'patch',
        'props': {'anchorX': 'end', 'anchorY': 'stretch'},
      },
      {'op': 'resizePage', 'width': 1380, 'height': 770},
    ]);
    expect(e.selected.first.rect, Rect.fromLTWH(110, 10, 100, 90));
    e.apply([
      {'op': 'move', 'dx': -160},
    ]);
    expect(e.issues().first, contains('超出'));
  });
  test('Page cloning, reordering, targets and destructive undo', () {
    final e = Editor(example());
    final first = e.page.id;
    final target = e.page.layers.last.s('target');
    e.apply([
      {'op': 'page', 'action': 'duplicate'},
      {'op': 'page', 'action': 'move', 'index': 0},
    ]);
    expect(e.current.doc.pages.first.id, isNot(first));
    e.switchPage(target);
    e.apply([
      {'op': 'page', 'action': 'delete'},
    ]);
    expect(e.page.layers.last.p['target'], '');
    e.undo();
    expect(e.current.doc.pages.first.layers.last.p['target'], target);
  });
  test('Atomic write and reload, no temp files', () {
    final dir = Directory.systemTemp.createTempSync('aether-roundtrip');
    final f = File('${dir.path}/roundtrip.aether');
    atomicWrite(f, utf8.encode(example().encode()));
    final e = Editor(Design.parse(jsonDecode(f.readAsStringSync())));
    e.apply([
      {
        'op': 'add',
        'type': 'text',
        'props': {'text': '草稿保存'},
      },
    ]);
    atomicWrite(f, utf8.encode(e.current.doc.encode()));
    expect(
      Design.parse(jsonDecode(f.readAsStringSync())).pages.first.layers.last
          .s('text'),
      '草稿保存',
    );
    expect(dir.listSync().length, 1);
    f.deleteSync();
    dir.deleteSync();
  });
  test('Out-of-bounds drag may be repaired', () {
    final e = elements();
    e.apply([
      {'op': 'move', 'dx': -500},
    ]);
    e.apply([
      {'op': 'move', 'dx': 500},
    ]);
    expect(e.selected.first.rect.topLeft, const Offset(10, 10));
  });
}
