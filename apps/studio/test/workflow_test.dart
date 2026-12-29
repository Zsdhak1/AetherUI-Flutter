import 'dart:io';

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_studio/src/canvas.dart';
import 'package:aether_studio/src/templates.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'studio_test.dart'
    show capture, fonts, screenshot, settle, start, mockStudioClipboard;

Future<void> ctrl(
  WidgetTester t,
  LogicalKeyboardKey k, {
  bool shift = false,
}) async {
  await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (shift) await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await t.sendKeyEvent(k);
  if (shift) await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await settle(t);
}

Offset canvasPoint(WidgetTester t, Offset page) {
  final finder = find.byType(Artboard);
  final a = t.state<ArtboardState>(finder);
  return t.getTopLeft(finder) + a.origin + page * (a.fit * a.zoom);
}

Editor squares() {
  final page = Sheet(
    '等距演示',
    width: 800,
    height: 450,
    layers: [
      for (final x in [100, 320, 570])
        Layer(
          'panel',
          props: {
            'x': x,
            'y': 180,
            'w': 100,
            'h': 90,
            'color': '#5266E1',
            'name': '方块 $x',
          },
        ),
    ],
  );
  return Editor(Design(pages: [page]));
}

void main() {
  if (capture) setUpAll(fonts);
  testWidgets('Held arrow uses one undo step and stops at a selection change', (
    t,
  ) async {
    final e = squares();
    await start(t, e);
    final id = e.page.layers.first.id;
    e.select([id]);
    await settle(t);
    await t.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    for (var i = 0; i < 4; i++) {
      await t.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
    }
    await t.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await settle(t);
    expect(e.selected.single.rect.left, 105);
    expect(e.past.length, 1);
    e.undo();
    expect(e.selected.single.rect.left, 100);
    e.redo();
    e.select([e.page.layers.last.id]);
    e.nudge(const Offset(1, 0), repeat: true);
    e.undo();
    expect(e.page.layers.last.rect.left, 570);
    expect(e.page.layers.first.rect.left, 105);
  });
  testWidgets('Flow command, reviewed layout and precise property diff', (
    t,
  ) async {
    final e = Editor(telemetryExample());
    await start(t, e);
    final selected = e.page.layers.where((l) => l.name.startsWith('误差')).first;
    e.select([selected.id], individual: true);
    e.apply(
      [
        {
          'op': 'patch',
          'props': {'text': '误差   +0.6°', 'font': 22},
        },
      ],
      label: '微调误差读数',
      ai: true,
      expected: e.token,
    );
    await settle(t);
    await t.tap(find.text('变更清单'));
    await settle(t);
    expect(find.textContaining('20 → 22'), findsWidgets);
    await screenshot(t, 'changes');
    await t.tap(find.text('完成'));
    await settle(t);
    await t.tap(find.text('放弃'));
    await settle(t);
    final items = e.page.layers
        .where((l) => l.name == '品牌底色' || l.name == '品牌图标')
        .map((l) => l.id)
        .toList();
    e.select(items);
    await settle(t);
    await ctrl(t, LogicalKeyboardKey.keyK);
    await t.enterText(find.byType(EditableText).last, '横向自动布局');
    await settle(t);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    expect(e.page.flows.length, 1);
    e.undo();
    await settle(t);
  });

  testWidgets(
    'Editable flow sample: drag group edge to resize with exact gaps',
    (t) async {
      final doc = telemetryExample();
      final page = doc.pages.first;
      final buttons = ['回传监测', '链路诊断', '设备设置'];
      final controls = [
        for (final (i, title) in buttons.indexed)
          Layer(
            'button',
            props: {
              'name': title,
              'text': title,
              'x': 438 + 140 * i,
              'y': 35,
              'w': 124,
              'h': 48,
              'pill': false,
              'variant': i == 0 ? 'filled' : 'tonal',
            },
          ),
      ];
      page.layers.removeWhere((l) => l.type == 'segments');
      page.layers.addAll(controls);
      final e = Editor(doc);
      e.select(controls.map((l) => l.id));
      e.apply([
        {'op': 'flow', 'action': 'set', 'axis': 'row', 'gap': 16},
      ]);
      await start(t, e);
      await t.tap(find.text('图层'));
      await settle(t);
      await screenshot(t, 'flow-editor');
      final r = bounds(e.selected);
      final cursor = canvasPoint(t, r.centerRight);
      await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await t.dragFrom(
        cursor,
        canvasPoint(t, r.centerRight + const Offset(45, 0)) - cursor,
      );
      await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await settle(t);
      expect(bounds(e.selected).width, closeTo(r.width + 45, .01));
      expect(
        e.selected[1].rect.left - e.selected[0].rect.right,
        closeTo(16, .001),
      );
      expect(
        e.selected[2].rect.left - e.selected[1].rect.right,
        closeTo(16, .001),
      );
      e.undo();
      expect(bounds(e.selected), r);
      if (capture) {
        File('build/Flow.aether').writeAsStringSync(e.current.doc.encode());
        File('build/flow_export.dart').writeAsStringSync(e.exportDart());
      }
    },
  );
  testWidgets(
    'Combination palette and WOD layout with key, spacing and preview',
    (t) async {
      final e = Editor(telemetryExample());
      await start(t, e);
      await t.tap(find.text('组合块'));
      await settle(t);
      await screenshot(t, 'blocks');
      final meters = e.page.layers
          .where((l) => l.type == 'ring')
          .map((l) => l.id)
          .toList();
      e.select(meters.take(3));
      await settle(t);
      expect(find.text('快速排列'), findsOneWidget);
      await screenshot(t, 'arrange');
      await t.tap(find.text('基准').first);
      await settle(t);
      expect(find.text('基准对象'), findsOneWidget);
      await screenshot(t, 'key');
      await t.tap(find.text('选区').first);
      await settle(t);
      await t.tap(find.text('排网格'));
      await settle(t);
      expect(layoutUnits(e.selected).last.rect.left, 48);
      e.undo();
      await settle(t);
      await t.sendKeyEvent(LogicalKeyboardKey.f5);
      await settle(t);
      await screenshot(t, 'telemetry');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(t);
      await t.tap(find.byKey(const ValueKey('block:meter')));
      await settle(t);
      expect(e.selected.length, 1);
      expect(e.selected.single.type, 'instance');
      expect(
        e.current.doc.components[e.selected.single.s('componentId')]!.layers,
        hasLength(4),
      );
      expect(layoutUnits(e.selected).length, 1);
      if (capture) {
        File('build/Telemetry.aether')
            .writeAsStringSync(telemetryExample().encode());
      }
    },
  );
  testWidgets(
    'Drag shows live equal spacing, escape cancels and a release commits once',
    (t) async {
      final e = squares();
      await start(t, e);
      final first = canvasPoint(t, const Offset(620, 225));
      final g = await t.startGesture(first, kind: PointerDeviceKind.mouse);
      await g.moveTo(canvasPoint(t, const Offset(591, 226)));
      await settle(t);
      final a = t.state<ArtboardState>(find.byType(Artboard));
      expect(a.measurements, hasLength(2));
      expect(a.measurements.first.value, 120);
      await screenshot(t, 'measurement');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await g.up();
      await settle(t);
      expect(e.busy, false);
      expect(e.page.layers.last.rect.left, 570);
      expect(e.past, isEmpty);
      await t.dragFrom(first, canvasPoint(t, const Offset(591, 226)) - first);
      await settle(t);
      expect(e.past, hasLength(1));
      expect(e.selected.single.rect.left, 540);
    },
  );
  testWidgets(
    'Ctrl drag keeps original and Ctrl+D repeats vector; paste, in-place and Tab',
    (t) async {
      mockStudioClipboard();
      final e = squares();
      await start(t, e);
      final from = canvasPoint(t, const Offset(150, 225));
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      final gesture = await t.startGesture(from, kind: PointerDeviceKind.mouse);
      await gesture.moveTo(canvasPoint(t, const Offset(150, 355)));
      await settle(t);
      expect(find.byType(Component), findsNWidgets(4));
      await gesture.up();
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(t);
      expect(e.page.layers.length, 4);
      expect(e.selected.single.rect.top, closeTo(310, .001));
      await ctrl(t, LogicalKeyboardKey.keyD);
      expect(e.selected.single.rect.top, closeTo(440, .001));
      e.select([e.page.layers.first.id]);
      await settle(t);
      await ctrl(t, LogicalKeyboardKey.keyC);
      await ctrl(t, LogicalKeyboardKey.keyV);
      expect(e.selected.single.rect.left, 116);
      await ctrl(t, LogicalKeyboardKey.keyV);
      expect(e.selected.single.rect.left, 132);
      await ctrl(t, LogicalKeyboardKey.keyV, shift: true);
      expect(e.selected.single.rect.left, 100);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await settle(t);
      expect(e.selected.single.id, e.page.layers.first.id);
    },
  );
  testWidgets(
    'All inspector types fit compact desktop and support small bounds',
    (t) async {
      final e = Editor(Design());
      await start(t, e, size: const Size(960, 590));
      for (final key in catalog.keys) {
        e.apply([
          {
            'op': 'add',
            'type': key,
            'props': {'w': 24, 'h': 22},
          },
        ]);
        await settle(t);
        expect(t.takeException(), isNull, reason: key);
      }
      e.select(e.page.layers.map((l) => l.id));
      await settle(t);
      expect(t.takeException(), isNull);
      final finder = find.byType(Artboard);
      final key = t.widget<Artboard>(finder).captureKey;
      await t.runAsync(() async {
        final b =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage();
        expect(img.width, 1280);
        expect(img.height, 720);
        img.dispose();
      });
    },
  );
}
