import 'dart:convert';
import 'dart:io';

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_studio/main.dart';
import 'package:aether_studio/src/bridge.dart';
import 'package:aether_studio/src/canvas.dart';
import 'package:aether_studio/src/example.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'studio_test.dart' show start, settle, screenshot, capture, fonts;

void main() {
  if (capture) setUpAll(fonts);
  testWidgets('Delete and Ctrl+X use a stable selection and can be undone', (
    t,
  ) async {
    final e = Editor(example());
    final count = e.page.layers.length;
    final id = e.page.layers.last.id;
    e.select([id]);
    await start(t, e);
    await t.sendKeyEvent(LogicalKeyboardKey.delete);
    await settle(t);
    expect(e.page.layers, hasLength(count - 1));
    expect(e.selected, isEmpty);
    expect(find.textContaining('Concurrent modification'), findsNothing);
    await screenshot(t, 'after-delete');
    Future<void> ctrl(LogicalKeyboardKey k) async {
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(k);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(t);
    }

    await ctrl(LogicalKeyboardKey.keyZ);
    expect(e.selected.single.id, id);
    await ctrl(LogicalKeyboardKey.keyX);
    expect(e.page.layers, hasLength(count - 1));
    expect(e.selected, isEmpty);
    await ctrl(LogicalKeyboardKey.keyV);
    expect(e.page.layers, hasLength(count));
    expect(e.selected.single.id, isNot(id));
    expect(e.selected.single.s('text'), '连接设置');
    expect(find.textContaining('Concurrent modification'), findsNothing);
  });

  testWidgets(
    'Library drag, double click, commit, field focus and keyboard protection',
    (t) async {
      final e = Editor(Design());
      await start(t, e);
      final art = t.state<ArtboardState>(find.byType(Artboard));
      final to =
          t.getTopLeft(find.byType(Artboard)) +
          art.origin +
          const Offset(420, 240) * art.fit;
      final source = t.getCenter(find.byKey(const ValueKey('insert-text')));
      final drag = await t.startGesture(source);
      await drag.moveBy(const Offset(32, 0));
      await t.pump();
      await drag.moveTo(to);
      await t.pump();
      await drag.up();
      await settle(t);
      expect(e.selected.single.rect.center.dx, closeTo(420, 2));
      await t.tapAt(to);
      await t.pump(const Duration(milliseconds: 60));
      await t.tapAt(to);
      await settle(t);
      expect(find.text('修改文字'), findsOneWidget);
      await t.enterText(find.byType(EditableText).last, '温度反馈');
      await t.tap(find.text('确定'));
      await settle(t);
      expect(e.selected.single.s('text'), '温度反馈');
      final field = find.descendant(
        of: find.byKey(const ValueKey('prop-text')),
        matching: find.byType(EditableText),
      );
      await t.enterText(field, '测试文本');
      await t.sendKeyEvent(LogicalKeyboardKey.delete);
      await t.pump();
      expect(e.page.layers.length, 1);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await settle(t);
      expect(e.selected.single.s('text'), '测试文本');
    },
  );
  testWidgets(
    'Collaboration starts off, review enabled, menu and selection handoff',
    (t) async {
      final e = Editor(example());
      await start(t, e);
      await t.tap(find.text('AI 协作'));
      await settle(t);
      expect(find.text('启用本机协作'), findsOneWidget);
      expect(e.reviewAI, true);
      await t.tap(find.text('完成'));
      await settle(t);
      await t.tap(find.text('图层'));
      await settle(t);
      expect(find.text('姿态同步'), findsWidgets);
    },
  );
  testWidgets(
    'Recovery reopens serialized draft with no local path assumption',
    (t) async {
      final dir = Directory.systemTemp.createTempSync('studio-recover');
      final draft = File('${dir.path}/draft.aether');
      final doc = Design(pages: [Sheet('自动恢复')]);
      atomicWrite(draft, utf8.encode(doc.encode()));
      final worker = StudioPersistenceWorker();
      await t.pumpWidget(StudioApp(home: dir, persistence: worker));
      await t.runAsync(worker.flush);
      await settle(t);
      expect(
        t.widget<DesignSurface>(find.byType(DesignSurface)).page.name,
        '自动恢复',
      );
      await t.pumpWidget(const SizedBox.shrink());
      File('${dir.path}/draft.lock').deleteSync();
      draft.deleteSync();
      dir.deleteSync();
    },
  );
  test('Group moves as a rigid selection during alignment', () {
    final e = Editor(Design());
    for (final x in [42, 150]) {
      e.apply([
        {
          'op': 'add',
          'type': 'button',
          'props': {'x': x},
        },
      ]);
    }
    e.select(e.page.layers.map((v) => v.id));
    e.apply([
      {'op': 'group'},
      {'op': 'align', 'mode': 'right'},
    ]);
    expect(e.selected.last.rect.right, 1280);
    expect(e.selected.last.rect.left - e.selected.first.rect.left, 108);
  });
}
