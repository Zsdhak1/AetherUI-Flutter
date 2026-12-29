import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_studio/main.dart';
import 'package:aether_studio/src/bridge.dart';
import 'package:aether_studio/src/canvas.dart';
import 'package:aether_studio/src/clipboard.dart';
import 'package:aether_studio/src/example.dart';
import 'package:aether_studio/src/export.dart';
import 'package:aether_ui/aether_ui.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'studio_test.dart'
    show start, settle, screenshot, capture, fonts, mockStudioClipboard;

class _StudioFilePicker extends FileSelectorPlatform {
  String? opening, saving, directory;
  @override
  Future<String?> getDirectoryPath({
    String? initialDirectory,
    String? confirmButtonText,
  }) async => directory;
  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => opening == null ? null : XFile(opening!);

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async => saving == null ? null : FileSaveLocation(saving!);
}

void main() {
  if (capture) setUpAll(fonts);
  test(
    'Versioned clipboard validates fragments and detaches incomplete groups',
    () {
      final a = Layer('panel');
      final b = Layer('button');
      final e = Editor(
        Design(
          pages: [
            Sheet('来源', layers: [a, b]),
          ],
        ),
      );
      e.select([a.id, b.id]);
      e.apply([
        {'op': 'flow', 'action': 'set', 'axis': 'column', 'gap': 9},
      ]);
      final fragment = StudioFragment.fromSelection(
        e.page,
        e.current.selection,
      );
      final serial = fragment.encode();
      final decoded = StudioFragment.decode(serial);
      expect(decoded.layers.map((l) => l.id), [a.id, b.id]);
      expect(decoded.flows.values.single.members, [a.id, b.id]);
      final partial = StudioFragment.fromSelection(e.page, {a.id});
      expect(partial.layers.single.group, isEmpty);
      expect(partial.flows, isEmpty);
      expect(() => StudioFragment.decode('plain text'), throwsA(anything));
      expect(
        () => StudioFragment.decode('AETHER-STUDIO-LAYERS/2\n{}'),
        throwsA(anything),
      );
      final payload = asMap(
        jsonDecode(serial.substring(studioClipboardPrefix.length)),
      );
      final layers = asList(payload['layers']);
      final duplicate = {
        ...payload,
        'layers': [layers.first, layers.first],
      };
      expect(
        () => StudioFragment.decode(
          studioClipboardPrefix + jsonEncode(duplicate),
        ),
        throwsA(anything),
      );
      final flows = asMap(payload['flows']);
      final flow = asMap(flows.values.single);
      final wrong = {
        ...payload,
        'flows': {
          flows.keys.single: {
            ...flow,
            'members': [a.id, 'unknown_id'],
          },
        },
      };
      expect(
        () => StudioFragment.decode(studioClipboardPrefix + jsonEncode(wrong)),
        throwsA(anything),
      );
    },
  );

  testWidgets(
    'System clipboard crosses editor instances, guards malformed and stale paste',
    (t) async {
      String? osClipboard;
      Completer<Object?>? deferred;
      bool unavailable = false;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        switch (call.method) {
          case 'Clipboard.setData':
            if (unavailable) throw PlatformException(code: 'unavailable');
            osClipboard = (call.arguments as Map)['text'] as String?;
            return null;
          case 'Clipboard.getData':
            if (unavailable) throw PlatformException(code: 'unavailable');
            if (deferred != null) return deferred.future;
            return osClipboard == null ? null : {'text': osClipboard};
          case 'Clipboard.hasStrings':
            return {'value': osClipboard?.isNotEmpty ?? false};
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final foreign = Sheet('跳转目标');
      final a = Layer(
        'button',
        props: {'x': 100, 'y': 100, 'target': foreign.id, 'text': '跳转'},
      );
      final b = Layer(
        'image',
        props: {
          'x': 400,
          'y': 100,
          'asset': 'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAD0lEQVR4nGNgYPgPRmAKABf2A/1+6zfzAAAAAElFTkSuQmCC',
        },
      );
      final source = Editor(
        Design(
          pages: [
            Sheet('来源', layers: [a, b]),
            foreign,
          ],
        ),
      );
      source.select([a.id, b.id]);
      source.apply([
        {'op': 'flow', 'action': 'set', 'axis': 'row', 'gap': 12},
      ]);
      await start(t, source);
      Future<void> ctrl(LogicalKeyboardKey key) async {
        await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await t.sendKeyEvent(key);
        await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await settle(t);
      }

      await ctrl(LogicalKeyboardKey.keyC);
      final copied = osClipboard!;
      expect(copied.startsWith(studioClipboardPrefix), isTrue);
      await t.pumpWidget(const SizedBox.shrink());
      final existing = Layer('panel', props: {'locked': true});
      final target = Editor(
        Design(
          pages: [
            Sheet('目的地', layers: [existing]),
            Sheet('另一页'),
          ],
        ),
      );
      target.select([existing.id]);
      await start(t, target);
      // The command palette must allow paste even in a fresh instance.
      await ctrl(LogicalKeyboardKey.keyK);
      await t.enterText(find.byType(EditableText).last, '粘贴');
      await settle(t);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(t);
      expect(target.page.layers, hasLength(3));
      expect(target.selected.map((l) => l.type), ['button', 'image']);
      expect(target.selected.first.id, isNot(a.id));
      expect(target.selected.first.s('target'), '');
      expect(target.selected.last.s('asset'), b.s('asset'));
      expect(
        target.page.flows.values.single.members,
        target.selected.map((l) => l.id),
      );
      expect(target.page.flows.values.single.gap, 12);
      expect(target.page.layers.first.locked, isTrue);
      target.undo();
      await settle(t);
      expect(target.page.layers, hasLength(1));
      // A non-Studio clipboard must not resurrect an old local copy.
      osClipboard = 'ordinary text';
      await ctrl(LogicalKeyboardKey.keyV);
      expect(target.page.layers, hasLength(1));
      osClipboard = 'AETHER-STUDIO-LAYERS/1\n{"layers":[],"flows":{}}';
      await ctrl(LogicalKeyboardKey.keyV);
      expect(target.page.layers, hasLength(1));
      // A delayed system read must not mutate a different page.
      osClipboard = copied;
      deferred = Completer<Object?>();
      await ctrl(LogicalKeyboardKey.keyV);
      expect(target.page.layers, hasLength(1));
      final firstPage = target.page.id;
      target.switchPage(target.current.doc.pages.last.id);
      deferred.complete({'text': copied});
      deferred = null;
      await settle(t);
      expect(target.page.layers, isEmpty);
      expect(target.current.doc.pages.first.layers, hasLength(1));
      target.switchPage(firstPage);
      await settle(t);
      // A protected cut must not replace the clipboard.
      target.select([existing.id]);
      await settle(t);
      await ctrl(LogicalKeyboardKey.keyX);
      expect(target.page.layers, hasLength(1));
      expect(osClipboard, copied);
      // On a platform without clipboard support, manual copy/paste still works locally.
      unavailable = true;
      await ctrl(LogicalKeyboardKey.keyC);
      await ctrl(LogicalKeyboardKey.keyV);
      expect(target.page.layers, hasLength(2));
      expect(target.selected.single.locked, isTrue);
      expect(target.selected.single.id, isNot(existing.id));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Flow child resize previews sibling movement and clipboard preserves order',
    (t) async {
      mockStudioClipboard();
      final a = Layer('panel', props: {'x': 100, 'y': 100, 'w': 100, 'h': 40});
      final b = Layer('panel', props: {'x': 300, 'y': 100, 'w': 60, 'h': 40});
      final e = Editor(
        Design(
          pages: [
            Sheet('布局', layers: [a, b]),
          ],
        ),
      );
      e.select([a.id, b.id]);
      e.apply([
        {'op': 'flow', 'action': 'set', 'axis': 'row', 'gap': 16},
      ]);
      final group = e.page.layers.first.group;
      e.select([a.id], individual: true);
      await start(t, e);
      final canvas = find.byType(Artboard);
      final art = t.state<ArtboardState>(canvas);
      final scale = art.zoom * art.fit;
      final handle =
          t.getTopLeft(canvas) +
          art.origin +
          e.selected.single.rect.centerRight * scale;
      await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      final drag = await t.startGesture(handle, kind: PointerDeviceKind.mouse);
      await drag.moveBy(Offset(30 * scale, 0));
      await settle(t);
      expect(art.changes[b.id]!.left, closeTo(246, .001));
      expect(e.page.layers.last.rect.left, 216);
      await drag.up();
      await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await settle(t);
      expect(e.page.layers.last.rect.left, closeTo(246, .001));
      e.select([a.id]);
      await settle(t);
      Future<void> ctrl(LogicalKeyboardKey k) async {
        await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await t.sendKeyEvent(k);
        await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await settle(t);
      }

      await ctrl(LogicalKeyboardKey.keyC);
      await ctrl(LogicalKeyboardKey.keyV);
      expect(e.page.flows, hasLength(2));
      final pasted = e.selected.first.group;
      expect(pasted, isNot(group));
      expect(e.page.flows[pasted]!.members, e.selected.map((l) => l.id));
      expect(e.page.flows[pasted]!.gap, 16);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Flow child drag, keyboard and inspector reorder without paint-order changes',
    (t) async {
      final a = Layer(
        'panel',
        props: {'name': 'A', 'x': 100, 'y': 100, 'w': 80, 'h': 40},
      );
      final b = Layer(
        'panel',
        props: {'name': 'B', 'x': 260, 'y': 100, 'w': 120, 'h': 50},
      );
      final c = Layer(
        'panel',
        props: {'name': 'C', 'x': 440, 'y': 100, 'w': 60, 'h': 60},
      );
      final ids = [a.id, b.id, c.id];
      final e = Editor(
        Design(
          pages: [
            Sheet('布局排序', layers: [a, b, c]),
          ],
        ),
      );
      e.select(ids);
      e.apply([
        {'op': 'flow', 'action': 'set', 'axis': 'row', 'gap': 16},
      ]);
      final group = e.page.layers.first.group;
      await start(t, e, size: const Size(1440, 1100));
      final canvas = find.byType(Artboard);
      final art = t.state<ArtboardState>(canvas);
      Offset point(String id) =>
          t.getTopLeft(canvas) +
          art.origin +
          e.page.layers.firstWhere((l) => l.id == id).rect.center *
              art.fit *
              art.zoom;
      final history = e.past.length;
      await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await t.tapAt(point(a.id));
      await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await settle(t);
      expect(e.current.selection, {a.id});
      expect(e.past.length, history);
      // Dragging a child previews siblings before a single undoable commit.
      final drag = await t.startGesture(
        point(a.id),
        kind: PointerDeviceKind.mouse,
      );
      await drag.moveBy(Offset(250 * art.fit * art.zoom, 0));
      await settle(t);
      expect(art.changes[a.id]!.left, 312);
      expect(art.changes[b.id]!.left, 100);
      expect(e.page.flows[group]!.members, ids);
      await drag.up();
      await settle(t);
      expect(e.page.flows[group]!.members, [b.id, c.id, a.id]);
      expect(e.current.selection, {a.id});
      expect(e.page.layers.map((l) => l.id), ids);
      expect(e.past.length, history + 1);
      e.undo();
      await settle(t);
      expect(e.page.flows[group]!.members, ids);
      // Esc cancels live reorder and preserves selection and document.
      final cancel = await t.startGesture(
        point(a.id),
        kind: PointerDeviceKind.mouse,
      );
      await cancel.moveBy(Offset(250 * art.fit * art.zoom, 0));
      await settle(t);
      expect(art.changes, isNotEmpty);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await cancel.up();
      await settle(t);
      expect(e.page.flows[group]!.members, ids);
      expect(e.past.length, history);
      expect(e.current.selection, {a.id});
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await settle(t);
      expect(e.page.flows[group]!.members, [b.id, a.id, c.id]);
      await t.tap(find.text('成员后移'));
      await settle(t);
      expect(e.page.flows[group]!.members, [b.id, c.id, a.id]);
      expect(e.page.layers.map((l) => l.id), ids);
      // A vertical flow uses its own axis, not horizontal nudging.
      e.apply([
        {'op': 'flow', 'action': 'set', 'ids': ids, 'axis': 'column'},
      ]);
      await settle(t);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await settle(t);
      expect(e.page.flows[group]!.members, [b.id, a.id, c.id]);
      final verticalHistory = e.past.length;
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await settle(t);
      expect(e.past.length, verticalHistory);
      final verticalDrag = await t.startGesture(
        point(a.id),
        kind: PointerDeviceKind.mouse,
      );
      await verticalDrag.moveBy(Offset(0, -120 * art.fit * art.zoom));
      await settle(t);
      await verticalDrag.up();
      await settle(t);
      expect(e.page.flows[group]!.members, [a.id, b.id, c.id]);
      // Indirect protection blocks the entire reorder, even for unprotected a.
      e.apply([
        {
          'op': 'patch',
          'ids': [b.id],
          'props': {'lockBounds': true},
        },
      ]);
      await settle(t);
      final protectedHistory = e.past.length;
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      final blocked = await t.startGesture(
        point(a.id),
        kind: PointerDeviceKind.mouse,
      );
      await blocked.moveBy(Offset(0, 200 * art.fit * art.zoom));
      await settle(t);
      expect(art.changes, isEmpty);
      await blocked.up();
      await settle(t);
      expect(e.page.flows[group]!.members, ids);
      expect(e.past.length, protectedHistory);
      expect(e.current.selection, {a.id});
      expect(e.page.layers.map((l) => l.id), ids);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Automatic layout inspector creates and updates persistent flow',
    (t) async {
      final e = Editor(
        Design(
          pages: [
            Sheet(
              '布局测试',
              layers: [
                Layer('panel', props: {'x': 10, 'y': 50, 'w': 80, 'h': 40}),
                Layer('panel', props: {'x': 190, 'y': 100, 'w': 60, 'h': 20}),
              ],
            ),
          ],
        ),
      );
      e.select(e.page.layers.map((l) => l.id));
      await start(t, e, size: const Size(1440, 1600));
      await t.tap(find.text('横向流式'));
      await settle(t);
      expect(e.page.flows, hasLength(1));
      expect(e.page.layers.last.rect.left, 106);
      final gap = find.descendant(
        of: find.byKey(const ValueKey('flow-gap')),
        matching: find.byType(EditableText),
      );
      await t.enterText(gap, '24');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await settle(t);
      expect(e.page.flows.values.single.gap, 24);
      await screenshot(t, 'flow');
      expect(e.page.layers.last.rect.left, 114);
      await t.tap(
        find.descendant(
          of: find.byKey(const ValueKey('flow-axis')),
          matching: find.text('纵向'),
        ),
      );
      await settle(t);
      expect(e.page.flows.values.single.axis, 'column');
      expect(e.page.layers.last.rect.top, 114);
      final order = e.page.flows.values.single.members.toList();
      await t.tap(find.text('后移'));
      await settle(t);
      expect(e.page.flows.values.single.members, order.reversed);
      expect(e.page.layers.last.rect.top, 50);
      e.undo();
      await settle(t);
      expect(e.page.flows.values.single.members, order);

      await t.tap(find.text('解除自动布局'));
      await settle(t);
      expect(e.page.flows, isEmpty);
      e.undo();
      await settle(t);
      expect(e.page.flows.values.single.axis, 'column');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Canvas zoom presets, absolute scale and trackpad gestures', (
    t,
  ) async {
    final e = Editor(
      Design(
        pages: [
          Sheet('缩放测试', layers: [Layer('text')]),
        ],
      ),
    );
    await start(t, e);
    final canvas = find.byType(Artboard);
    final art = t.state<ArtboardState>(canvas);
    final originalFit = art.fit;
    expect(art.zoom, 1);
    await t.tap(find.byKey(const ValueKey('zoom-menu')));
    await settle(t);
    await t.tap(find.text('100%').last);
    await settle(t);
    expect(art.zoom * art.fit, closeTo(1, 0.000001));
    t.view.physicalSize = const Size(1100, 720);
    await settle(t);
    expect(art.fit, isNot(originalFit));
    expect(art.zoom * art.fit, closeTo(1, 0.000001));
    final anchor = t.getCenter(canvas);
    final local = anchor - t.getTopLeft(canvas);
    final point = art.toPage(local);
    final gesture = await t.startGesture(
      anchor,
      kind: PointerDeviceKind.trackpad,
    );
    await gesture.panZoomUpdate(anchor, scale: 1.5, pan: const Offset(15, 10));
    await settle(t);
    await gesture.panZoomEnd();
    await settle(t);
    expect(art.zoom * art.fit, closeTo(1.5, 0.000001));
    expect(
      art.toPage(local + const Offset(15, 10)).dx,
      closeTo(point.dx, 0.001),
    );
    expect(
      art.toPage(local + const Offset(15, 10)).dy,
      closeTo(point.dy, 0.001),
    );
    e.select([e.page.layers.single.id]);
    await settle(t);
    art.centerSelection();
    await settle(t);
    final centered = art.toPage(art.viewport.center(Offset.zero));
    expect(centered.dx, closeTo(e.selected.single.rect.center.dx, 0.001));
    expect(centered.dy, closeTo(e.selected.single.rect.center.dy, 0.001));
    expect(art.zoom * art.fit, closeTo(1.5, 0.000001));
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.digit0);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(t);
    expect(art.zoom, 1);
    expect(art.absoluteScale, isNull);
    expect(art.pan, Offset.zero);
    expect(e.past, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Mixed inspector applies only to intended batch and supports undo',
    (t) async {
      final e = Editor(
        Design(
          pages: [
            Sheet(
              '混合属性',
              layers: [
                Layer(
                  'text',
                  props: {'bold': true, 'align': 'left', 'font': 22},
                ),
                Layer(
                  'text',
                  props: {
                    'bold': false,
                    'align': 'right',
                    'font': 28,
                    'x': 200,
                  },
                ),
                Layer(
                  'text',
                  props: {'bold': false, 'align': 'left', 'font': 32, 'x': 400},
                ),
              ],
            ),
          ],
        ),
      );
      final ids = e.page.layers.map((l) => l.id).toList();
      e.select(ids.take(2));
      await start(t, e, size: const Size(1440, 2000));
      final bold = find.byKey(const ValueKey('batch-加粗'));
      expect(t.widget<AetherCheckBox>(bold).value, isNull);
      await t.ensureVisible(bold);
      await t.tap(bold);
      await settle(t);
      expect(e.selected.every((l) => l.flag('bold')), isTrue);
      expect(e.page.layers.last.flag('bold'), isFalse);
      e.undo();
      await settle(t);
      expect(t.widget<AetherCheckBox>(bold).value, isNull);
      final align = find.byKey(const ValueKey('option-文字对齐'));
      final dropdown = t.widget<AetherComboBox<String>>(align);
      expect(dropdown.value, isNull);
      expect(dropdown.placeholder, '多种值');
      await t.ensureVisible(align);
      await t.tap(align);
      await settle(t);
      await t.tap(find.text('居右').last);
      await settle(t);
      expect(e.selected.every((l) => l.s('align') == 'right'), isTrue);
      e.undo();
      await settle(t);
      final stale = t.widget<AetherComboBox<String>>(align).onChanged!;
      e.select([ids.last]);
      await settle(t);
      stale('center');
      await settle(t);
      expect(e.page.layers.map((l) => l.s('align')), ['left', 'right', 'left']);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Command palette inserts, navigates pages and respects review', (
    t,
  ) async {
    final e = Editor(Design());
    e.apply([
      {'op': 'page', 'action': 'add', 'name': '第二页'},
    ]);
    final second = e.page.id;
    final first = e.current.doc.pages.first.id;
    e.switchPage(first);
    await start(t, e);
    Future<void> open() async {
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyK);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(t);
    }

    Future<void> command(String text) async {
      await open();
      if (text == 'insert button') await screenshot(t, 'commands');
      final search = find.byType(EditableText).last;
      await t.enterText(search, text);
      await settle(t);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(t);
    }

    await command('insert button');
    expect(e.page.layers, hasLength(1));
    expect(e.selected.single.type, 'button');
    await command('撤销');
    expect(e.page.layers, isEmpty);
    await command('切换页面');
    expect(e.page.id, second);
    await command('insert text');
    expect(e.selected.single.type, 'text');
    e.apply(
      [
        {
          'op': 'patch',
          'props': {'text': 'AI review'},
        },
      ],
      ai: true,
      expected: e.token,
    );
    await settle(t);
    await open();
    expect(find.text('搜索命令、组件或页面'), findsNothing);
    expect(e.pending, isNotNull);
    e.decide(false);
    await settle(t);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Page navigation remembers view and selection, drag reorder is undoable',
    (t) async {
      final a = Layer('panel', props: {'x': 100, 'y': 100});
      final b = Layer('text');
      final pages = [
        Sheet('页面甲', layers: [a]),
        Sheet('页面乙', layers: [b]),
        Sheet('页面丙'),
      ];
      final ids = pages.map((p) => p.id).toList();
      final e = Editor(Design(pages: pages));
      e.select([a.id]);
      await start(t, e);
      final art = t.state<ArtboardState>(find.byType(Artboard));
      art.setScale(1.5);
      art.centerSelection();
      await settle(t);
      final firstPan = art.pan;
      Future<void> ctrl(LogicalKeyboardKey key) async {
        await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await t.sendKeyEvent(key);
        await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await settle(t);
      }

      await ctrl(LogicalKeyboardKey.pageDown);
      expect(e.page.id, ids[1]);
      expect(e.current.selection, isEmpty);
      expect(art.absoluteScale, isNull);
      e.select([b.id]);
      art.setScale(.75);
      await settle(t);
      await t.tap(find.text('页面甲'));
      await settle(t);
      expect(e.current.selection, {a.id});
      expect(art.absoluteScale, 1.5);
      expect(art.pan, firstPan);
      await t.tap(find.text('页面甲'));
      await settle(t);
      expect(e.current.selection, {a.id});
      await ctrl(LogicalKeyboardKey.pageDown);
      expect(e.current.selection, {b.id});
      expect(art.absoluteScale, .75);
      expect(e.past, isEmpty);
      // Drag an inactive page without navigating away from the working page.
      final handle = find.byKey(ValueKey('page-drag-${ids[2]}'));
      final first = find.byKey(ValueKey('page-tab-${ids[0]}'));
      final origin = t.getCenter(handle);
      final end = t.getRect(first).centerLeft - const Offset(10, 0);
      final drag = await t.startGesture(origin);
      for (var step = 1; step <= 12; step++) {
        await drag.moveTo(Offset.lerp(origin, end, step / 12)!);
        await t.pump(const Duration(milliseconds: 25));
      }
      await t.pump(const Duration(milliseconds: 300));
      await drag.up();
      await settle(t);
      expect(e.current.doc.pages.map((p) => p.id), [ids[2], ids[0], ids[1]]);
      expect(e.page.id, ids[1]);
      expect(e.current.selection, {b.id});
      e.undo();
      await settle(t);
      expect(e.current.doc.pages.map((p) => p.id), ids);
      expect(e.current.selection, {b.id});
      e.apply(
        [
          {
            'op': 'patch',
            'props': {'text': 'review'},
          },
        ],
        ai: true,
        expected: e.token,
      );
      await settle(t);
      await ctrl(LogicalKeyboardKey.pageUp);
      expect(e.current.pageId, ids[1]);
      expect(find.byKey(ValueKey('page-drag-${ids[0]}')), findsNothing);
      e.decide(false);
      await settle(t);
      await t.tap(
        find.byWidgetPredicate(
          (w) => w is AetherIconButton && w.semanticLabel == '新增页面',
        ),
      );
      await settle(t);
      expect(e.page.id, isNot(ids[1]));
      expect(e.current.selection, isEmpty);
      await ctrl(LogicalKeyboardKey.pageUp);
      expect(e.page.id, ids[1]);
      expect(e.current.selection, {b.id});
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Keyboard page navigation reveals offscreen tabs and preview preserves camera',
    (t) async {
      final pages = List.generate(12, (i) => Sheet('测试页 $i'));
      final e = Editor(Design(pages: pages));
      await start(t, e, size: const Size(1000, 720));
      for (var i = 1; i < pages.length; i++) {
        await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await t.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await settle(t);
      }
      expect(e.page.id, pages.last.id);
      expect(
        find.byKey(ValueKey('page-tab-${pages.last.id}')).hitTestable(),
        findsOneWidget,
      );
      final canvas = find.byType(Artboard);
      t.state<ArtboardState>(canvas).setScale(2);
      await settle(t);
      await t.sendKeyEvent(LogicalKeyboardKey.f5);
      await settle(t);
      expect(canvas, findsNothing);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(t);
      expect(t.state<ArtboardState>(canvas).absoluteScale, 2);
      expect(
        find.byKey(ValueKey('page-tab-${pages.last.id}')).hitTestable(),
        findsOneWidget,
      );
      expect(e.past, isEmpty);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Layer hierarchy, collapse, range selection and search', (
    t,
  ) async {
    final e = Editor(Design());
    for (final name in ['下层', '组件甲', '组件乙', '上层']) {
      e.apply([
        {
          'op': 'add',
          'type': 'panel',
          'props': {'name': name},
        },
      ]);
    }
    final ids = e.page.layers.map((l) => l.id).toList();
    e.select([ids[1], ids[2]]);
    e.apply([
      {'op': 'group'},
    ]);
    final group = e.page.layers[1].group;
    e.select([]);
    await start(t, e);
    await t.tap(find.text('图层'));
    await settle(t);
    Finder row(String id) => find.byKey(ValueKey('layer-$id'));
    final header = find.byKey(ValueKey('layer-group-$group'));
    final toggle = find.byKey(ValueKey('collapse-$group'));
    final history = e.past.length;
    expect(header, findsOneWidget);
    expect(row(ids[1]), findsOneWidget);
    expect(row(ids[2]), findsOneWidget);
    await t.tap(find.descendant(of: header, matching: find.text('组合')));
    await settle(t);
    expect(e.current.selection, {ids[1], ids[2]});
    await t.tap(toggle);
    await settle(t);
    expect(row(ids[1]), findsNothing);
    expect(row(ids[2]), findsNothing);
    expect(e.current.selection, {ids[1], ids[2]});
    await t.tap(find.descendant(of: row(ids[3]), matching: find.text('上层')));
    await settle(t);
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await t.tap(find.descendant(of: row(ids[0]), matching: find.text('下层')));
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await settle(t);
    expect(e.current.selection, ids.toSet());
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.tap(find.descendant(of: header, matching: find.text('组合')));
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(t);
    expect(e.current.selection, {ids[0], ids[3]});
    final search = find.byType(EditableText).first;
    await t.enterText(search, '组件甲');
    await settle(t);
    expect(row(ids[1]), findsOneWidget);
    expect(header, findsNothing);
    await t.tap(find.descendant(of: row(ids[1]), matching: find.text('组件甲')));
    await settle(t);
    expect(e.current.selection, {ids[1]});
    await t.enterText(search, '');
    await settle(t);
    expect(header, findsOneWidget);
    expect(row(ids[1]), findsNothing);
    await t.tap(toggle);
    await settle(t);
    expect(row(ids[1]), findsOneWidget);
    expect(e.past.length, history);
    // Do not reorder the render stack simply to display a group.
    expect(e.page.layers.map((l) => l.id), ids);
    // Drag a collapsed group as a unit, then verify undo and lock semantics.
    await t.tap(toggle);
    await settle(t);
    final handle = find.byKey(ValueKey('reorder-group-$group'));
    final origin = t.getCenter(handle);
    final destination = t.getTopLeft(row(ids[3])) + const Offset(12, -8);
    final drag = await t.startGesture(origin);
    for (var step = 1; step <= 12; step++) {
      await drag.moveTo(Offset.lerp(origin, destination, step / 12)!);
      await t.pump(const Duration(milliseconds: 25));
    }
    await t.pump(const Duration(milliseconds: 300));
    await drag.up();
    await settle(t);
    expect(e.page.layers.map((l) => l.id), [ids[0], ids[3], ids[1], ids[2]]);
    e.undo();
    await settle(t);
    expect(e.page.layers.map((l) => l.id), ids);
    e.apply([
      {
        'op': 'patch',
        'ids': [ids[2]],
        'props': {'locked': true},
      },
    ]);
    await settle(t);
    expect(handle, findsNothing);
    e.undo();
    e.select([ids[1], ids[2]]);
    e.apply([
      {'op': 'ungroup'},
    ]);
    e.select([ids[0], ids[2]]);
    e.apply([
      {'op': 'group'},
    ]);
    final separatedGroup = e.page.layers[0].group;
    await settle(t);
    expect(find.byKey(ValueKey('layer-group-$separatedGroup')), findsNothing);
    for (final id in ids) {
      expect(row(id), findsOneWidget);
    }
    expect(e.page.layers.map((l) => l.id), ids);
    expect(t.takeException(), isNull);
  });

  testWidgets('Layer search, drag reorder and undo in the real sidebar', (
    t,
  ) async {
    final e = Editor(Design());
    e.apply([
      {
        'op': 'add',
        'type': 'text',
        'props': {'name': '底部', 'text': 'Unique needle'},
      },
      {
        'op': 'add',
        'type': 'panel',
        'props': {'name': '中部'},
      },
      {
        'op': 'add',
        'type': 'button',
        'props': {'name': '顶部'},
      },
    ]);
    final ids = e.page.layers.map((l) => l.id).toList();
    await start(t, e);
    await t.tap(find.text('图层'));
    await settle(t);
    final first = find.byKey(ValueKey('reorder-${ids.first}'));
    final last = find.byKey(ValueKey('layer-${ids.last}'));
    final destination = t.getTopLeft(last) + const Offset(12, -8);
    final origin = t.getCenter(first);
    final drag = await t.startGesture(origin);
    for (var step = 1; step <= 12; step++) {
      await drag.moveTo(Offset.lerp(origin, destination, step / 12)!);
      await t.pump(const Duration(milliseconds: 25));
    }
    await t.pump(const Duration(milliseconds: 300));
    await drag.up();
    await settle(t);
    expect(e.page.layers.map((l) => l.id), [ids[1], ids[2], ids[0]]);
    e.undo();
    await settle(t);
    expect(e.page.layers.map((l) => l.id), ids);
    final field = find.byType(EditableText).first;
    await t.enterText(field, 'needle');
    await settle(t);
    expect(find.byKey(ValueKey('layer-${ids.first}')), findsOneWidget);
    expect(find.byKey(ValueKey('layer-${ids.last}')), findsNothing);
    expect(first, findsNothing);
    await t.enterText(field, 'no match');
    await settle(t);
    expect(find.text('没有匹配的图层'), findsOneWidget);
    await t.enterText(field, '');
    await settle(t);
    final row = find.byKey(ValueKey('layer-${ids.first}'));
    final name = find.descendant(of: row, matching: find.text('底部'));
    await t.tap(name);
    await t.pump(const Duration(milliseconds: 70));
    await t.tap(name);
    await settle(t);
    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.text('图层名称')),
      findsOneWidget,
    );
    await t.enterText(
      find.descendant(of: dialog, matching: find.byType(EditableText)),
      '重命名',
    );
    await t.tap(find.text('确定'));
    await settle(t);
    expect(e.page.layers.first.name, '重命名');
    e.undo();
    await settle(t);
    expect(e.page.layers.first.name, '底部');
    e.apply([
      {
        'op': 'patch',
        'ids': [ids.first],
        'props': {'locked': true},
      },
    ]);
    await settle(t);
    expect(first, findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Delete and Ctrl+X use a stable selection and can be undone', (
    t,
  ) async {
    mockStudioClipboard();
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
    'PNG export renders full authored pages with scale and embedded images',
    (t) async {
      final dir = Directory.systemTemp.createTempSync('studio-png-export');
      final home = Directory('${dir.path}/home');
      final single = File('${dir.path}/single.png');
      final picker = _StudioFilePicker()
        ..saving = single.path
        ..directory = dir.path;
      final previousPicker = FileSelectorPlatform.instance;
      FileSelectorPlatform.instance = picker;
      addTearDown(() {
        FileSelectorPlatform.instance = previousPicker;
        dir.deleteSync(recursive: true);
      });
      const blue =
          'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAD0lEQVR4nGNgYPgPRmAKABf2A/1+6zfzAAAAAElFTkSuQmCC';
      final pages = [
        Sheet(
          '测试/甲',
          width: 320,
          height: 240,
          background: '#00FF00',
          layers: [
            Layer(
              'panel',
              props: {
                'x': 255,
                'y': 140,
                'w': 50,
                'h': 50,
                'color': '#FF0000',
                'radius': 0,
              },
            ),
            Layer(
              'image',
              props: {
                'x': 280,
                'y': 200,
                'w': 40,
                'h': 40,
                'asset': blue,
                'fit': 'fill',
              },
            ),
          ],
        ),
        Sheet('测试/甲', width: 200, height: 160, background: '#FFFF00'),
      ];
      final e = Editor(Design(pages: pages));
      e.select([pages.first.layers.first.id]);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1200, 800);
      addTearDown(t.view.reset);
      await t.pumpWidget(StudioApp(initial: e, home: home));
      await settle(t);
      final art = t.state<ArtboardState>(find.byType(Artboard));
      art.setScale(4, translation: const Offset(2500, 2000));
      await settle(t);
      final pan = art.pan;
      final token = e.token;
      Future<void> export(String label) async {
        await t.tap(
          find.byWidgetPredicate(
            (w) => w is AetherIconButton && w.semanticLabel == '导出',
          ),
        );
        await settle(t);
        await t.tap(find.text(label));
        await settle(t);
      }

      Future<void> waitFor(bool Function() ready) async {
        for (var i = 0; i < 100 && !ready(); i++) {
          await t.pump(const Duration(milliseconds: 20));
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
        }
        expect(ready(), isTrue);
        await settle(t);
      }

      Future<void> pixels(
        File file,
        int width,
        int height,
        Map<Offset, List<int>> colors,
      ) async {
        await t.runAsync(() async {
          final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
          try {
            final frame = await codec.getNextFrame();
            final image = frame.image;
            try {
              expect(image.width, width);
              expect(image.height, height);
              final data = (await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              ))!.buffer.asUint8List();
              for (final entry in colors.entries) {
                final i =
                    (entry.key.dy.toInt() * width + entry.key.dx.toInt()) * 4;
                expect(data.sublist(i, i + 4), entry.value);
              }
            } finally {
              image.dispose();
            }
          } finally {
            codec.dispose();
          }
        });
      }

      await export('当前页面 · PNG 2×');
      await waitFor(single.existsSync);
      await pixels(single, 640, 480, {
        const Offset(20, 20): [0, 255, 0, 255],
        const Offset(600, 440): [0, 0, 255, 255],
      });
      expect(e.token, token);
      expect(art.pan, pan);
      List<Directory> out() => dir
          .listSync()
          .whereType<Directory>()
          .where((d) => d.path.contains('AetherStudio-PNG-'))
          .toList();
      await export('全部页面 · PNG 1×');
      await waitFor(
        () =>
            out().isNotEmpty &&
            out().single.listSync().whereType<File>().length == 2,
      );
      final files = out().single.listSync().whereType<File>().toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      expect(files[0].path, endsWith('001-测试_甲.png'));
      expect(files[1].path, endsWith('002-测试_甲.png'));
      await pixels(files[0], 320, 240, {
        const Offset(300, 220): [0, 0, 255, 255],
      });
      await pixels(files[1], 200, 160, {
        const Offset(190, 150): [255, 255, 0, 255],
      });
      expect(e.page.id, pages.first.id);
      expect(e.current.selection, {pages.first.layers.first.id});
      expect(e.token, token);
      expect(e.past, isEmpty);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Failed batch PNG leaves no partial output or editor changes', (
    t,
  ) async {
    final dir = Directory.systemTemp.createTempSync('studio-png-fail');
    final home = Directory('${dir.path}/home');
    final marker = File('${dir.path}/keep.txt')..writeAsStringSync('keep');
    final picker = _StudioFilePicker()..directory = dir.path;
    final previousPicker = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = picker;
    addTearDown(() {
      FileSelectorPlatform.instance = previousPicker;
      dir.deleteSync(recursive: true);
    });
    final e = Editor(
      Design(
        pages: [
          Sheet('第一页', width: 160, height: 120),
          Sheet(
            '坏图片',
            width: 160,
            height: 120,
            layers: [
              Layer('image', props: {'asset': 'AA=='}),
            ],
          ),
        ],
      ),
    );
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1200, 800);
    addTearDown(t.view.reset);
    await t.pumpWidget(StudioApp(initial: e, home: home));
    await settle(t);
    final token = e.token;
    await t.tap(
      find.byWidgetPredicate(
        (w) => w is AetherIconButton && w.semanticLabel == '导出',
      ),
    );
    await settle(t);
    await t.tap(find.text('全部页面 · PNG 1×'));
    await settle(t);
    for (var i = 0; i < 100 && e.busy; i++) {
      await t.pump(const Duration(milliseconds: 20));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await settle(t);
    expect(e.busy, isFalse);
    expect(find.textContaining('无法解码'), findsWidgets);
    expect(
      dir.listSync().whereType<Directory>().where(
        (d) => d.path.contains('AetherStudio-PNG-'),
      ),
      isEmpty,
    );
    expect(marker.readAsStringSync(), 'keep');
    expect(e.token, token);
    expect(e.page.name, '第一页');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });

  test('PNG size cap and filenames are deterministic and safe', () {
    final page = Sheet('A/B\\C:*?<>|', width: 4096, height: 4096);
    expect(pngSize(page, 1), const Size(4096, 4096));
    expect(() => pngSize(page, 2), throwsA(anything));
    expect(exportPageName(page, 0), '001-A_B_C______.png');
  });

  testWidgets(
    'Save guards external edits and dirty replacement creates recoverable snapshot',
    (t) async {
      final dir = Directory.systemTemp.createTempSync('studio-safe-files');
      final original = File('${dir.path}/original.aether');
      final fork = File('${dir.path}/fork.aether');
      final home = Directory('${dir.path}/home');
      final originalDoc = Design(pages: [Sheet('打开的原稿')]);
      atomicWrite(original, utf8.encode(originalDoc.encode()));
      final picker = _StudioFilePicker()..opening = original.path;
      final previousPicker = FileSelectorPlatform.instance;
      FileSelectorPlatform.instance = picker;
      addTearDown(() {
        FileSelectorPlatform.instance = previousPicker;
        dir.deleteSync(recursive: true);
      });
      final e = Editor(Design());
      final worker = StudioPersistenceWorker();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        StudioApp(initial: e, home: home, persistence: worker),
      );
      await settle(t);
      Future<void> flush() async {
        await settle(t);
        await t.runAsync(worker.flush);
        await settle(t);
      }

      Future<void> ctrl(LogicalKeyboardKey key) async {
        await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await t.sendKeyEvent(key);
        await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await flush();
      }

      await ctrl(LogicalKeyboardKey.keyO);
      expect(e.page.name, '打开的原稿');
      e.apply([
        {
          'op': 'add',
          'type': 'text',
          'props': {'text': '本地修改'},
        },
      ]);
      await flush();
      final external = Design(pages: [Sheet('外部版本')]).encode();
      atomicWrite(original, utf8.encode(external));
      await ctrl(LogicalKeyboardKey.keyS);
      expect(find.text('检测到外部文件变更'), findsOneWidget);
      await t.tap(find.text('取消'));
      await flush();
      expect(original.readAsStringSync(), external);
      expect(e.selected.single.s('text'), '本地修改');
      // A same-path selection must not bypass the external edit guard.
      await ctrl(LogicalKeyboardKey.keyS);
      picker.saving = original.path;
      await t.tap(find.text('另存为'));
      await flush();
      expect(original.readAsStringSync(), external);
      expect(e.selected.single.s('text'), '本地修改');
      // Save to a different file rather than overwrite the external content.
      await ctrl(LogicalKeyboardKey.keyS);
      picker.saving = fork.path;
      await t.tap(find.text('另存为'));
      await flush();
      expect(original.readAsStringSync(), external);
      expect(
        DesignFileRevision.read(fork)
            .decode()
            .pages
            .first
            .layers
            .single
            .s('text'),
        '本地修改',
      );
      // Now change the unsaved draft and switch to a new document.
      e.apply([
        {
          'op': 'patch',
          'props': {'text': '还未保存'},
        },
      ]);
      await flush();
      await ctrl(LogicalKeyboardKey.keyN);
      expect(find.text('备份并继续'), findsOneWidget);
      await t.tap(find.text('备份并继续'));
      await flush();
      expect(e.page.layers, isEmpty);
      final snapshots = Directory('${home.path}/snapshots')
          .listSync()
          .whereType<File>()
          .toList();
      expect(snapshots, hasLength(1));
      expect(
        DesignFileRevision.read(snapshots.single)
            .decode()
            .pages
            .first
            .layers
            .single
            .s('text'),
        '还未保存',
      );
      await t.tap(
        find.byWidgetPredicate(
          (w) => w is AetherIconButton && w.semanticLabel == '版本历史',
        ),
      );
      await flush();
      await t.tap(find.text('恢复').first);
      await flush();
      expect(e.page.layers.single.s('text'), '还未保存');
      e.undo();
      await flush();
      expect(e.page.layers, isEmpty);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      await t.runAsync(worker.close);
    },
  );

  testWidgets('Failed recovery snapshot keeps current unsaved design', (
    t,
  ) async {
    final dir = Directory.systemTemp.createTempSync('studio-snapshot-failure');
    addTearDown(() => dir.deleteSync(recursive: true));
    // A file in the way of the snapshot directory makes creation fail
    // without depending on platform chmod behavior.
    File('${dir.path}/snapshots').writeAsStringSync('not a directory');
    final e = Editor(Design());
    final worker = StudioPersistenceWorker();
    await t.pumpWidget(StudioApp(initial: e, home: dir, persistence: worker));
    await settle(t);
    e.apply([
      {
        'op': 'add',
        'type': 'text',
        'props': {'text': '保留我'},
      },
    ]);
    await settle(t);
    await t.runAsync(worker.flush);
    final doc = e.current.doc;
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyN);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(t);
    await t.tap(find.text('备份并继续'));
    await settle(t);
    await t.runAsync(worker.flush);
    await settle(t);
    expect(identical(e.current.doc, doc), isTrue);
    expect(e.page.layers.single.s('text'), '保留我');
    expect(find.textContaining('当前设计未替换'), findsWidgets);
    expect(
      DesignFileRevision.read(File('${dir.path}/draft.aether'))
          .decode()
          .pages
          .first
          .layers
          .single
          .s('text'),
      '保留我',
    );
    expect(e.busy, isFalse);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await t.runAsync(worker.close);
  });

  testWidgets(
    'Unavailable draft lock never permits overwriting shared recovery file',
    (t) async {
      final dir = Directory.systemTemp.createTempSync('studio-lock-failure');
      addTearDown(() => dir.deleteSync(recursive: true));
      final draft = File('${dir.path}/draft.aether');
      final shared = Design(pages: [Sheet('共享草稿')]).encode();
      atomicWrite(draft, utf8.encode(shared));
      Directory('${dir.path}/draft.lock').createSync();
      final worker = StudioPersistenceWorker();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);
      await t.pumpWidget(StudioApp(home: dir, persistence: worker));
      await t.runAsync(worker.flush);
      await settle(t);
      // Add a component through the real command palette.
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyK);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(t);
      await t.enterText(find.byType(EditableText).last, 'insert button');
      await settle(t);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(t);
      await t.runAsync(worker.flush);
      await settle(t);
      expect(draft.readAsStringSync(), shared);
      final isolated = Directory('${dir.path}/snapshots')
          .listSync()
          .whereType<File>()
          .toList();
      expect(isolated, hasLength(1));
      expect(
        DesignFileRevision.read(isolated.single).decode().pages.first.name,
        isNot('共享草稿'),
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      await t.runAsync(worker.close);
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

  testWidgets(
    'PNG capture preloads ComponentDef slot images and renders SurfaceLab and Backlight cleanly',
    (t) async {
      const tinyPng =
          'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAD0lEQVR4nGNgYPgPRmAKABf2A/1+6zfzAAAAAElFTkSuQmCC';
      final imgSlot = Layer(
        'image',
        id: 'slot_img',
        props: {'x': 12, 'y': 12, 'w': 64, 'h': 64, 'asset': tinyPng},
      );
      final btnSlot = Layer(
        'button',
        id: 'slot_btn',
        props: {'x': 88, 'y': 20, 'w': 120, 'h': 48, 'text': '导出测试'},
      );
      final def = ComponentDef(
        '图片卡片',
        id: 'img_card',
        width: 220,
        height: 88,
        layers: [imgSlot, btnSlot],
      );
      final doc = Design(
        dark: true,
        seed: '#315EE8',
        variant: 'expressive',
        contrastLevel: 0.25,
        density: 'compact',
        surfacePreset: 'standard',
        backlightMode: 'orbit',
        backlightTone: 'primary',
        backlightIntensity: 0.75,
        components: {'img_card': def},
        pages: [
          Sheet(
            '导出页',
            width: 320,
            height: 200,
            background: 'token:surface',
            layers: [
              Layer(
                'instance',
                props: {
                  'x': 20,
                  'y': 20,
                  'w': 220,
                  'h': 88,
                  'componentId': 'img_card',
                },
              ),
            ],
          ),
        ],
      );
      final e = Editor(doc);
      await start(t, e);
      final ctx = t.element(find.byType(Artboard));
      Uint8List? bytes;
      Object? error;
      unawaited(
        captureDesignPage(
          ctx,
          e.current.doc,
          e.page,
          1,
        ).then((v) => bytes = v, onError: (Object err) => error = err),
      );
      for (var i = 0; i < 100 && bytes == null && error == null; i++) {
        await t.pump(const Duration(milliseconds: 20));
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
      }
      expect(error, isNull);
      expect(bytes, isNotNull);
      expect(bytes!.length, greaterThan(100));
      expect(t.takeException(), isNull);
    },
  );
}
