import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_studio/main.dart';
import 'package:aether_studio/src/canvas.dart';
import 'package:aether_studio/src/example.dart';
import 'package:aether_studio/src/templates.dart';
import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/surface_lab.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const capture = bool.fromEnvironment('CAPTURE');
Future<void> fonts() async {
  for (final (family, file) in [
    ('Segoe UI Variable Text', 'msyh.ttc'),
    ('Roboto', 'msyh.ttc'),
    ('Noto Sans CJK SC', 'msyh.ttc'),
    ('sans-serif', 'msyh.ttc'),
    ('Microsoft YaHei UI', 'msyh.ttc'),
    ('Ahem', 'msyh.ttc'),
    ('monospace', 'consola.ttf'),
  ]) {
    final data = File('C:/Windows/Fonts/$file').readAsBytesSync();
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(data)))).load();
  }
  for (final s in ['', 'Filled']) {
    final name =
        'MaterialSymbolsRounded${s.isEmpty ? "" : "-Filled"}-Subset.ttf';
    await (FontLoader('packages/aether_ui/AetherRounded$s')
          ..addFont(rootBundle.load('packages/aether_ui/assets/fonts/$name')))
        .load();
  }
}

Future<void> screenshot(WidgetTester t, String name) async {
  if (!capture) return;
  final boundary = t.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('root')),
  );
  await t.runAsync(() async {
    final im = await boundary.toImage();
    final bytes = await im.toByteData(format: ui.ImageByteFormat.png);
    File('../../docs/studio-$name.png')
        .writeAsBytesSync(bytes!.buffer.asUint8List());
    im.dispose();
  });
}

Future<void> settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
  await t.pump(const Duration(milliseconds: 500));
}

/// Flutter's default test channel acknowledges Clipboard.setData but does
/// not retain its content. Install an OS-like clipboard for copy/paste tests.
void mockStudioClipboard() {
  String? value;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    switch (call.method) {
      case 'Clipboard.setData':
        value = (call.arguments as Map)['text'] as String?;
        return null;
      case 'Clipboard.getData':
        return value == null ? null : {'text': value};
      case 'Clipboard.hasStrings':
        return {'value': value?.isNotEmpty ?? false};
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
}

Future<void> start(
  WidgetTester t,
  Editor editor, {
  Size size = const Size(1440, 900),
}) async {
  final home = Directory.systemTemp.createTempSync('studio_test');
  addTearDown(() {
    final f = File('${home.path}/draft.aether');
    if (f.existsSync()) f.deleteSync();
    if (home.listSync().isEmpty) home.deleteSync();
  });
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('root'),
      child: StudioApp(initial: editor, home: home),
    ),
  );
  await settle(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (capture) setUpAll(fonts);
  testWidgets(
    'Studio actual editor and AI review accept, undo and interactive preview',
    (t) async {
      final editor = Editor(example());
      await start(t, editor);
      await screenshot(t, 'home');
      await t.tap(find.text('AI 协作'));
      await settle(t);
      await screenshot(t, 'collaboration');
      await t.tap(find.text('完成'));
      await settle(t);
      final button = editor.page.layers.last;
      editor.select([button.id]);
      await settle(t);
      await screenshot(t, 'editor');
      editor.apply(
        [
          {
            'op': 'patch',
            'props': {'text': '配置设备', 'variant': 'tonal'},
          },
        ],
        expected: editor.token,
        ai: true,
        label: '更新按钮',
      );
      await settle(t);
      await screenshot(t, 'review');
      expect(editor.current.selected.single.s('text'), '连接设置');
      await t.tap(find.text('查看原稿'));
      await settle(t);
      expect(editor.before, isTrue);
      await t.tap(find.text('接受'));
      await settle(t);
      expect(editor.current.selected.single.s('text'), '配置设备');
      editor.undo();
      await settle(t);
      await t.sendKeyEvent(LogicalKeyboardKey.f5);
      await settle(t);
      expect(find.byType(DesignPlayer), findsOneWidget);
      await screenshot(t, 'play');
      await t.tap(find.text('连接设置').last);
      await settle(t);
      expect(find.text('返回设备概览'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(t);
      expect(find.byType(Artboard), findsOneWidget);
    },
  );
  testWidgets('Insert, drag, resize, undo, keyboard, selection box and copy', (
    t,
  ) async {
    final editor = Editor(Design());
    await start(t, editor, size: const Size(1280, 720));
    await t.tap(find.byKey(const ValueKey('insert-text')));
    await settle(t);
    expect(editor.selected.single.type, 'text');
    final art = t.state<ArtboardState>(find.byType(Artboard));
    Offset global(Offset point) =>
        t.getTopLeft(find.byType(Artboard)) +
        art.origin +
        point * (art.zoom * art.fit);
    Rect box() => editor.selected.single.rect;
    final before = box();
    await t.dragFrom(global(before.center), const Offset(82, 59));
    await settle(t);
    expect(box().left, greaterThan(before.left + 60));
    final moved = box();
    await t.dragFrom(global(moved.bottomRight), const Offset(32, 32));
    await settle(t);
    expect(box().width, greaterThan(moved.width + 20));
    editor.undo();
    await settle(t);
    expect(box(), moved);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyD);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(t);
    expect(editor.page.layers.length, 2);
    await t.dragFrom(
      global(moved.topLeft - const Offset(24, 24)),
      const Offset(200, 130),
    );
    await settle(t);
    expect(editor.selected.length, 2);
    await screenshot(t, 'multi');
    for (final w in [1024.0, 800.0, 600.0]) {
      t.view.physicalSize = Size(w, 620);
      await settle(t);
    }
  });
  testWidgets(
    'All component types render in editable and interactive canvases',
    (t) async {
      final e = Editor(Design());
      for (final key in catalog.keys) {
        e.apply([
          {'op': 'add', 'type': key},
        ]);
      }
      await start(t, e);
      await t.sendKeyEvent(LogicalKeyboardKey.f5);
      await settle(t);
      expect(find.byType(Component), findsNWidgets(catalog.length));
    },
  );
  test('Imported and exported layouts round trip', () {
    final e = Editor(example());
    expect(
      Design.parse(jsonDecode(e.current.doc.encode())).encode(),
      e.current.doc.encode(),
    );
    if (capture) {
      Directory('build').createSync(recursive: true);
      File('build/studio_export.dart').writeAsStringSync(e.exportDart());
      File('build/Workstation.aether')
          .writeAsStringSync(e.current.doc.encode());
    }
  });

  testWidgets(
    'All 7 theme axes and semantic tokens update DesignSurface live and persist',
    (t) async {
      final doc = telemetryExample();
      final e = Editor(doc);
      await start(t, e);

      // Verify telemetryExample uses semantic tokens and resolves live on DesignSurface.
      expect(e.page.background, 'token:surface');
      expect(e.page.layers.any((l) => l.p['color'] == 'token:primary'), isTrue);

      AetherTheme surfaceTheme() => t.widget<AetherTheme>(
        find.descendant(
          of: find.byType(DesignSurface),
          matching: find.byType(AetherTheme),
        ),
      );
      AetherSurfaceLab surfaceLab() => t.widget<AetherSurfaceLab>(
        find.descendant(
          of: find.byType(DesignSurface),
          matching: find.byType(AetherSurfaceLab),
        ),
      );

      final darkSurfaceColor = surfaceTheme().data.colors.surface;
      expect(surfaceLab().enabled, isFalse);

      // Change all 7 AetherUI theme and optical axes.
      e.apply([
        {
          'op': 'theme',
          'dark': false,
          'seed': '#7055D9',
          'variant': 'fidelity',
          'contrastLevel': 0.5,
          'density': 'touch',
          'surfacePreset': 'expressive',
          'backlightMode': 'solid',
          'backlightTone': 'success',
          'backlightIntensity': 0.7,
        },
      ]);
      await settle(t);

      final updatedTheme = surfaceTheme().data;
      expect(updatedTheme.colors.surface, isNot(darkSurfaceColor));
      expect(updatedTheme.variant, DynamicSchemeVariant.fidelity);
      expect(updatedTheme.contrastLevel, 0.5);
      expect(updatedTheme.metrics.density, AetherDensity.touch);
      expect(surfaceLab().enabled, isTrue);

      // Persist through JSON save and reload.
      final reloaded = Design.parse(jsonDecode(e.current.doc.encode()));
      expect(reloaded.dark, isFalse);
      expect(reloaded.seed, '#7055D9');
      expect(reloaded.variant, 'fidelity');
      expect(reloaded.contrastLevel, 0.5);
      expect(reloaded.density, 'touch');
      expect(reloaded.surfacePreset, 'expressive');
      expect(reloaded.backlightMode, 'solid');
      expect(reloaded.backlightTone, 'success');
      expect(reloaded.backlightIntensity, 0.7);
      expect(t.takeException(), isNull);
    },
  );
}
