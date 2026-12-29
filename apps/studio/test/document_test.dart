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

  test('Persistent automatic flow reflows, serializes, duplicates and protects edits', () {
    final first = Layer('panel', props: {'x': 40, 'y': 50, 'w': 100, 'h': 40});
    final second = Layer('panel', props: {'x': 250, 'y': 90, 'w': 60, 'h': 20});
    final e = Editor(
      Design(
        pages: [
          Sheet('流式布局', layers: [first, second]),
        ],
      ),
    );
    e.select([first.id, second.id]);
    e.apply([
      {
        'op': 'flow',
        'action': 'set',
        'axis': 'row',
        'gap': 10,
        'cross': 'center',
      },
    ]);
    final group = e.selected.first.group;
    expect(e.page.flows[group]!.members, [first.id, second.id]);
    expect(e.page.layers[0].rect, const Rect.fromLTWH(40, 50, 100, 40));
    expect(e.page.layers[1].rect, const Rect.fromLTWH(150, 60, 60, 20));
    e.select([first.id], individual: true);
    e.apply([
      {
        'op': 'patch',
        'props': {'w': 120},
      },
    ]);
    expect(e.page.layers[1].rect.left, 170);
    e.undo();
    expect(e.page.layers[1].rect.left, 150);
    e.redo();
    expect(e.page.layers[1].rect.left, 170);
    final parsed = Design.parse(jsonDecode(e.current.doc.encode()));
    expect(parsed.pages.first.flows[group]!.members, [first.id, second.id]);
    e.restrictAI = true;
    expect(
      () => e.apply(
        [
          {
            'op': 'patch',
            'props': {'w': 140},
          },
        ],
        ai: true,
        expected: e.token,
      ),
      throwsFormatException,
    );
    expect(e.page.layers.first.rect.width, 120);
    e.apply([
      {
        'op': 'patch',
        'ids': [second.id],
        'props': {'lockBounds': true},
      },
    ]);
    expect(
      () => e.apply([
        {
          'op': 'patch',
          'props': {'w': 140},
        },
      ]),
      throwsFormatException,
    );
    expect(e.page.layers.first.rect.width, 120);
    e.apply([
      {
        'op': 'patch',
        'ids': [second.id],
        'props': {'lockBounds': false},
      },
    ]);
    e.select([first.id]);
    e.apply([
      {'op': 'duplicate'},
    ]);
    final duplicateGroup = e.selected.first.group;
    expect(e.page.flows[duplicateGroup]!.members, e.selected.map((l) => l.id));
    expect(e.page.flows[duplicateGroup]!.gap, 10);
    e.apply([
      {'op': 'flow', 'action': 'detach'},
    ]);
    expect(e.page.flows.containsKey(duplicateGroup), isFalse);
    expect(e.page.flows.containsKey(group), isTrue);
    e.apply([
      {'op': 'page', 'action': 'duplicate'},
    ]);
    expect(e.page.flows, hasLength(1));
    final copiedFlow = e.page.flows.values.single;
    expect(
      copiedFlow.members.every((id) => e.page.layers.any((l) => l.id == id)),
      isTrue,
    );
    expect(copiedFlow.members, isNot(contains(first.id)));
    e.current.doc.check();
  });

  test('Relative layer ordering moves complete groups and is undoable', () {
    final e = elements();
    final ids = e.page.layers.map((l) => l.id).toList();
    e.select(ids.take(2));
    e.apply([
      {'op': 'group'},
    ]);
    final group = e.selected.first.group;
    final cmd = {
      'op': 'order',
      'ids': ids.take(2).toList(),
      'direction': 'above',
      'targetId': ids.last,
    };
    e.apply([cmd]);
    expect(e.page.layers.map((l) => l.id), [ids.last, ids.first, ids[1]]);
    expect(e.selected.map((l) => l.group), everyElement(group));
    e.undo();
    expect(e.page.layers.map((l) => l.id), ids);
    e.redo();
    expect(e.page.layers.map((l) => l.id), [ids.last, ids.first, ids[1]]);
    e.apply([
      {
        'op': 'order',
        'ids': [ids.last],
        'direction': 'above',
        'targetId': ids.first,
      },
    ]);
    expect(e.page.layers.map((l) => l.id), ids);
    expect(
      () => e.apply([cmd], ai: true, expected: e.token),
      throwsFormatException,
    );
    expect(
      () => e.apply([
        {
          'op': 'order',
          'ids': [ids.first],
          'direction': 'above',
          'targetId': ids.last,
        },
      ]),
      throwsFormatException,
    );
    e.apply([
      {
        'op': 'patch',
        'ids': [ids.first],
        'props': {'locked': true},
      },
    ]);
    expect(() => e.apply([cmd]), throwsFormatException);
    expect(e.page.layers.map((l) => l.id), ids);
  });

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
  test('Guarded writes reject external edits and deleted files without temp residue', () {
    final dir = Directory.systemTemp.createTempSync('aether-external');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/design.aether');
    final doc = Design(pages: [Sheet('原稿')]);
    atomicWrite(file, utf8.encode(doc.encode()));
    final baseline = DesignFileRevision.read(file);
    expect(baseline.decode().pages.first.name, '原稿');
    expect(baseline.matches(file), isTrue);
    expect(sameDesignPath(file.path, '${dir.path}/./design.aether'), isTrue);
    final originalTime = file.lastModifiedSync();
    doc.pages.first.name = '他稿'; // Same byte length.
    final external = utf8.encode(doc.encode());
    atomicWrite(file, external);
    file.setLastModifiedSync(originalTime);
    expect(baseline.matches(file), isFalse);
    expect(
      () => atomicWrite(file, utf8.encode('local'), expected: baseline),
      throwsA(anything),
    );
    expect(file.readAsBytesSync(), external);
    expect(dir.listSync(), hasLength(1));
    file.deleteSync();
    expect(
      () => atomicWrite(file, utf8.encode('local'), expected: baseline),
      throwsA(anything),
    );
    expect(file.existsSync(), isFalse);
    expect(dir.listSync(), isEmpty);
    atomicWrite(file, external);
    final latest = DesignFileRevision.read(file);
    atomicWrite(file, utf8.encode('local'), expected: latest);
    expect(file.readAsStringSync(), 'local');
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

  test(
    'v1 .aether JSON migrates with default theme axes and empty components',
    () {
      final v1Json = {
        'version': 1,
        'dark': false,
        'seed': '#315EE8',
        'pages': [
          {
            'id': 'p1',
            'name': '首页',
            'width': 1280,
            'height': 720,
            'background': '#FFFFFF',
            'layers': [
              {
                'id': 'l1',
                'type': 'text',
                'props': {
                  'name': '标题',
                  'x': 20,
                  'y': 30,
                  'w': 200,
                  'h': 40,
                  'text': 'Legacy Title',
                  'color': '#17243C',
                },
              },
            ],
          },
        ],
      };
      final doc = Design.parse(v1Json);
      expect(doc.dark, isFalse);
      expect(doc.seed, '#315EE8');
      expect(doc.variant, 'tonalSpot');
      expect(doc.contrastLevel, 0.0);
      expect(doc.density, 'standard');
      expect(doc.surfacePreset, 'none');
      expect(doc.backlightMode, 'off');
      expect(doc.backlightTone, 'primary');
      expect(doc.backlightIntensity, 0.85);
      expect(doc.components, isEmpty);
      expect(doc.pages.single.layers.single.s('text'), 'Legacy Title');

      final v2Json = doc.toJson();
      expect(v2Json['version'], 2);
      final roundTrip = Design.parse(jsonDecode(doc.encode()));
      expect(roundTrip.pages.single.layers.single.s('color'), '#17243C');
    },
  );

  test('ComponentDef creation, cross-page instances, overrides, shared edits, detach, undo and exportDart', () {
    final page1 = Sheet(
      '页面 1',
      id: 'p1',
      layers: [
        Layer(
          'panel',
          id: 'bg',
          props: {
            'name': '底板',
            'x': 40,
            'y': 50,
            'w': 240,
            'h': 100,
            'color': 'token:surfaceContainerHigh',
          },
        ),
        Layer(
          'text',
          id: 'title',
          props: {
            'name': '标题',
            'x': 60,
            'y': 70,
            'w': 200,
            'h': 36,
            'text': '默认标题',
            'color': 'token:onSurface',
          },
        ),
      ],
    );
    final page2 = Sheet('页面 2', id: 'p2');
    final e = Editor(Design(pages: [page1, page2]));
    e.select(['bg', 'title']);
    e.apply([
      {'op': 'component', 'action': 'create', 'name': '指标卡'},
    ]);
    expect(e.current.doc.components, hasLength(1));
    final def = e.current.doc.components.values.single;
    expect(def.name, '指标卡');
    expect(def.layers, hasLength(2));
    expect(e.page.layers, hasLength(1));
    final inst1 = e.page.layers.single;
    expect(inst1.type, 'instance');
    expect(inst1.s('componentId'), def.id);

    // Place a second linked instance on page 2.
    e.switchPage('p2');
    e.apply([
      {
        'op': 'component',
        'action': 'insert',
        'componentId': def.id,
        'x': 100,
        'y': 120,
      },
    ]);
    final inst2 = e.page.layers.single;
    expect(inst2.type, 'instance');
    expect(inst2.s('componentId'), def.id);

    // Override text on inst2 only.
    final textSlot = def.layers.firstWhere((l) => l.type == 'text');
    final panelSlot = def.layers.firstWhere((l) => l.type == 'panel');
    e.apply([
      {
        'op': 'override',
        'action': 'set',
        'slotId': textSlot.id,
        'props': {'text': '第二页自定义标题'},
      },
    ]);

    // Edit shared component definition style on panel slot.
    e.apply([
      {
        'op': 'component',
        'action': 'update',
        'componentId': def.id,
        'slotId': panelSlot.id,
        'props': {'color': 'token:primaryContainer', 'radius': 24},
      },
    ]);

    // Both instances see the updated panel color & radius, while inst2 keeps its text override.
    final resolved1 = resolveInstanceLayers(
      e.current.doc,
      e.current.doc.pages[0].layers.single,
    );
    final resolved2 = resolveInstanceLayers(
      e.current.doc,
      e.current.doc.pages[1].layers.single,
    );
    expect(
      resolved1.firstWhere((l) => l.type == 'panel').s('color'),
      'token:primaryContainer',
    );
    expect(
      resolved2.firstWhere((l) => l.type == 'panel').s('color'),
      'token:primaryContainer',
    );
    expect(resolved1.firstWhere((l) => l.type == 'text').s('text'), '默认标题');
    expect(resolved2.firstWhere((l) => l.type == 'text').s('text'), '第二页自定义标题');

    // Export Dart embeds valid v2 JSON and round-trips cleanly.
    final dartCode = e.exportDart();
    expect(dartCode, contains('"version": 2'));
    expect(dartCode, contains(def.id));
    final roundTrip = Design.parse(jsonDecode(e.current.doc.encode()));
    expect(roundTrip.components[def.id]!.name, '指标卡');

    // Detach inst2 into flat editable layers preserving resolved properties and overrides.
    e.apply([
      {'op': 'detach'},
    ]);
    expect(e.page.layers, hasLength(2));
    expect(e.page.layers.any((l) => l.type == 'instance'), isFalse);
    final detachedPanel = e.page.layers.firstWhere((l) => l.type == 'panel');
    final detachedText = e.page.layers.firstWhere((l) => l.type == 'text');
    expect(detachedPanel.s('color'), 'token:primaryContainer');
    expect(detachedPanel.rect.topLeft, const Offset(100, 120));
    expect(detachedText.s('text'), '第二页自定义标题');
    expect(detachedText.rect.topLeft, const Offset(120, 140));

    // Undo restores inst2 with its override intact.
    e.undo();
    expect(e.page.layers.single.type, 'instance');
    expect(
      resolveInstanceLayers(
        e.current.doc,
        e.page.layers.single,
      ).firstWhere((l) => l.type == 'text').s('text'),
      '第二页自定义标题',
    );
  });
}
