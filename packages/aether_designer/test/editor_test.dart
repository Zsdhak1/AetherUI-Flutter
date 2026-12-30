import 'package:aether_designer/aether_designer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Editor document commands and history', () {
    test('supports add, patch, move, duplicate, paste, delete, undo, redo, and restore', () {
      final editor = Editor(Design());
      expect(editor.canUndo, isFalse);
      expect(editor.canRedo, isFalse);

      editor.apply([
        {
          'op': 'add',
          'type': 'button',
          'props': {'name': 'CTA', 'x': 20.0, 'y': 30.0},
        },
      ], label: 'Add CTA');
      expect(editor.page.layers.length, 1);
      final id = editor.page.layers.single.id;
      expect(editor.selected.single.id, id);
      expect(editor.canUndo, isTrue);

      editor.apply([
        {
          'op': 'patch',
          'props': {'text': 'Continue'},
        },
        {'op': 'move', 'dx': 15.0, 'dy': 25.0},
      ], label: 'Update CTA');
      expect(editor.page.layers.single.s('text'), 'Continue');
      expect(editor.page.layers.single.rect.topLeft, const Offset(35, 55));

      final snapshot = editor.current;
      editor.apply([
        {'op': 'duplicate', 'dx': 10.0, 'dy': 10.0},
      ]);
      expect(editor.page.layers.length, 2);
      expect(editor.page.layers.last.rect.topLeft, const Offset(45, 65));

      // Paste from serialized layer JSON.
      editor.apply([
        {
          'op': 'paste',
          'layers': [editor.page.layers.first.toJson()],
          'dx': 5.0,
          'dy': 5.0,
        },
      ]);
      expect(editor.page.layers.length, 3);

      // Delete selected pasted layer.
      editor.apply([
        {'op': 'delete'},
      ]);
      expect(editor.page.layers.length, 2);

      // Undo and redo.
      editor.undo();
      expect(editor.page.layers.length, 3);
      expect(editor.canRedo, isTrue);
      editor.redo();
      expect(editor.page.layers.length, 2);

      // Restore previous frame snapshot.
      editor.restore(snapshot);
      expect(editor.page.layers.length, 1);
    });

    test('merges repeated keyboard nudges into one undo step', () {
      final editor = Editor(Design());
      editor.apply([
        {
          'op': 'add',
          'type': 'panel',
          'props': {'x': 10.0, 'y': 10.0},
        },
      ]);
      final pastBeforeNudge = editor.past.length;
      editor.nudge(const Offset(1, 0), repeat: false);
      editor.nudge(const Offset(1, 0), repeat: true);
      editor.nudge(const Offset(1, 0), repeat: true);

      expect(editor.page.layers.single.rect.left, 13.0);
      expect(editor.past.length, pastBeforeNudge + 1);
    });

    test('handles group, ungroup, flow set/detach, and automatic reflow', () {
      final a = Layer(
        'panel',
        id: 'a',
        props: {'x': 10.0, 'y': 10.0, 'w': 40.0, 'h': 20.0},
      );
      final b = Layer(
        'panel',
        id: 'b',
        props: {'x': 100.0, 'y': 30.0, 'w': 60.0, 'h': 20.0},
      );
      final editor = Editor(
        Design(
          pages: [
            Sheet('P', layers: [a, b]),
          ],
        ),
      );

      editor.select(['a', 'b']);
      editor.apply([
        {'op': 'group'},
      ]);
      final groupId = editor.page.layers.first.group;
      expect(groupId, isNotEmpty);
      expect(editor.page.layers.last.group, groupId);

      // Selecting one member expands to the whole group unless individual: true.
      editor.select(['a']);
      expect(editor.current.selection, {'a', 'b'});
      editor.select(['a'], individual: true);
      expect(editor.current.selection, {'a'});

      // Enable flow layout on the whole group.
      editor.select(['a', 'b']);
      editor.apply([
        {
          'op': 'flow',
          'action': 'set',
          'axis': 'row',
          'gap': 16.0,
          'cross': 'start',
        },
      ]);
      expect(editor.page.flows.containsKey(groupId), isTrue);
      expect(editor.page.layers[0].rect.left, 10.0);
      expect(editor.page.layers[1].rect.left, 66.0);

      // Resizing the first member reflows the second member automatically.
      editor.apply([
        {
          'op': 'patch',
          'ids': ['a'],
          'props': {'w': 80.0},
        },
      ]);
      expect(editor.page.layers[1].rect.left, 106.0);

      // Detach flow and ungroup.
      editor.select(['a', 'b']);
      editor.apply([
        {'op': 'flow', 'action': 'detach'},
        {'op': 'ungroup'},
      ]);
      expect(editor.page.flows, isEmpty);
      expect(editor.page.layers.every((l) => l.group.isEmpty), isTrue);
    });

    test('handles z-order, align, pages, theme, and resizePage', () {
      final a = Layer(
        'panel',
        id: 'a',
        props: {'x': 10.0, 'y': 10.0, 'w': 40.0, 'h': 20.0},
      );
      final b = Layer(
        'panel',
        id: 'b',
        props: {'x': 90.0, 'y': 40.0, 'w': 40.0, 'h': 20.0, 'anchorX': 'end'},
      );
      final c = Layer(
        'panel',
        id: 'c',
        props: {'x': 50.0, 'y': 20.0, 'w': 40.0, 'h': 20.0},
      );
      final editor = Editor(
        Design(
          pages: [
            Sheet('P1', id: 'p1', width: 400, height: 300, layers: [a, b, c]),
          ],
        ),
      );

      // Z-order: bring 'a' to front, send 'c' to back, move 'a' down.
      editor.apply([
        {
          'op': 'order',
          'ids': ['a'],
          'direction': 'front',
        },
      ]);
      expect(editor.page.layers.map((l) => l.id), ['b', 'c', 'a']);

      editor.apply([
        {
          'op': 'order',
          'ids': ['a'],
          'direction': 'below',
          'targetId': 'c',
        },
      ]);
      expect(editor.page.layers.map((l) => l.id), ['b', 'a', 'c']);

      // Align left.
      editor.apply([
        {
          'op': 'align',
          'ids': ['a', 'c'],
          'mode': 'left',
        },
      ]);
      expect(editor.page.layers.firstWhere((l) => l.id == 'c').rect.left, 10.0);

      // Theme & resizePage (b is end-anchored so it shifts by +100).
      editor.apply([
        {'op': 'theme', 'dark': true, 'seed': '#FF5500'},
        {
          'op': 'resizePage',
          'width': 500.0,
          'height': 300.0,
          'background': '#112233',
        },
      ]);
      expect(editor.current.doc.dark, isTrue);
      expect(editor.current.doc.seed, '#FF5500');
      expect(editor.page.background, '#112233');
      expect(
        editor.page.layers.firstWhere((l) => l.id == 'b').rect.left,
        190.0,
      );

      // Page operations: add, rename, duplicate, move, delete.
      editor.apply([
        {'op': 'page', 'action': 'add', 'name': 'Settings'},
      ]);
      expect(editor.current.doc.pages.length, 2);
      expect(editor.page.name, 'Settings');

      editor.apply([
        {'op': 'page', 'action': 'rename', 'name': 'Prefs'},
      ]);
      expect(editor.page.name, 'Prefs');

      editor.apply([
        {'op': 'page', 'action': 'delete'},
      ]);
      expect(editor.current.doc.pages.length, 1);
      expect(editor.page.id, 'p1');
    });
  });

  group('Lock protections and AI review workflows', () {
    test('enforces locked, lockBounds, and lockStyle protections', () {
      final locked = Layer('text', id: 'l1', props: {'locked': true});
      final boundsLocked = Layer('text', id: 'l2', props: {'lockBounds': true});
      final styleLocked = Layer('text', id: 'l3', props: {'lockStyle': true});
      final editor = Editor(
        Design(
          pages: [
            Sheet('P', layers: [locked, boundsLocked, styleLocked]),
          ],
        ),
      );

      expect(
        () => editor.apply([
          {
            'op': 'move',
            'ids': ['l1'],
            'dx': 5.0,
          },
        ]),
        throwsFormatException,
      );
      expect(
        () => editor.apply([
          {
            'op': 'move',
            'ids': ['l2'],
            'dx': 5.0,
          },
        ]),
        throwsFormatException,
      );
      expect(
        () => editor.apply([
          {
            'op': 'patch',
            'ids': ['l3'],
            'props': {'font': 32},
          },
        ]),
        throwsFormatException,
      );
      // Content text edit is still allowed when only lockStyle is set.
      editor.apply([
        {
          'op': 'patch',
          'ids': ['l3'],
          'props': {'text': 'Updated copy'},
        },
      ]);
      expect(editor.page.layers.last.s('text'), 'Updated copy');
    });

    test('stages AI edits in pending review, previews before/after, accepts/rejects, and enforces restrictAI', () {
      final a = Layer('text', id: 'a', props: {'text': 'Original'});
      final b = Layer(
        'text',
        id: 'b',
        props: {'text': 'Other', 'aiLocked': true},
      );
      final editor = Editor(
        Design(
          pages: [
            Sheet('P', layers: [a, b]),
          ],
        ),
      );

      // Stale token is rejected.
      expect(
        () => editor.apply(
          [
            {
              'op': 'patch',
              'ids': ['a'],
              'props': {'text': 'AI'},
            },
          ],
          ai: true,
          expected: 'stale-token',
        ),
        throwsFormatException,
      );

      // AI cannot edit aiLocked layers.
      expect(
        () => editor.apply(
          [
            {
              'op': 'patch',
              'ids': ['b'],
              'props': {'text': 'AI'},
            },
          ],
          ai: true,
          expected: editor.token,
        ),
        throwsFormatException,
      );

      // With reviewAI == true, AI edit creates pending frame.
      editor.apply(
        [
          {
            'op': 'patch',
            'ids': ['a'],
            'props': {'text': 'Proposed'},
          },
        ],
        ai: true,
        expected: editor.token,
        label: 'AI copy',
      );
      expect(editor.pending, isNotNull);
      expect(editor.visible.page.layers.first.s('text'), 'Proposed');

      // Preview before shows current committed frame.
      editor.previewBefore(true);
      expect(editor.visible.page.layers.first.s('text'), 'Original');
      editor.previewBefore(false);

      // Rejecting clears pending without modifying current.
      editor.decide(false);
      expect(editor.pending, isNull);
      expect(editor.page.layers.first.s('text'), 'Original');

      // Accepting commits the AI frame and supports AI undo staging.
      editor.apply(
        [
          {
            'op': 'patch',
            'ids': ['a'],
            'props': {'text': 'Accepted'},
          },
        ],
        ai: true,
        expected: editor.token,
      );
      editor.decide(true);
      expect(editor.page.layers.first.s('text'), 'Accepted');

      editor.undo(ai: true, expected: editor.token);
      expect(editor.pending, isNotNull);
      editor.decide(true);
      expect(editor.page.layers.first.s('text'), 'Original');

      // restrictAI blocks add/theme/page ops.
      editor.restrictAI = true;
      editor.select(['a']);
      expect(
        () => editor.apply(
          [
            {'op': 'add', 'type': 'button'},
          ],
          ai: true,
          expected: editor.token,
        ),
        throwsFormatException,
      );
    });
  });

  group('issues() and exportDart()', () {
    test('reports out-of-bounds, clipped text, and overlapping layers', () {
      final outOfBounds = Layer(
        'button',
        id: 'oob',
        props: {'name': 'OOB', 'x': 350.0, 'y': 10.0, 'w': 100.0, 'h': 40.0},
      );
      final shortText = Layer(
        'text',
        id: 'st',
        props: {
          'name': 'Title',
          'x': 10.0,
          'y': 10.0,
          'w': 100.0,
          'h': 12.0,
          'font': 24,
        },
      );
      final overlap = Layer(
        'button',
        id: 'ov',
        props: {'name': 'Overlap', 'x': 20.0, 'y': 10.0, 'w': 100.0, 'h': 40.0},
      );
      final editor = Editor(
        Design(
          pages: [
            Sheet(
              'P',
              width: 400,
              height: 300,
              layers: [outOfBounds, shortText, overlap],
            ),
          ],
        ),
      );

      final warnings = editor.issues();
      expect(warnings.any((w) => w.contains('OOB')), isTrue);
      expect(warnings.any((w) => w.contains('Title')), isTrue);
      expect(warnings.any((w) => w.contains('Overlap')), isTrue);
    });

    test('exportDart emits self-contained DesignPlayer code referencing active page id', () {
      final editor = Editor(Design(pages: [Sheet('Home', id: 'home_1')]));
      final code = editor.exportDart();
      expect(
        code,
        contains("import 'package:aether_designer/aether_designer.dart';"),
      );
      expect(code, contains("initialPage: 'home_1'"));
      expect(code, contains('Design.parse(jsonDecode'));
    });
  });
}
