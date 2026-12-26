import 'dart:io';
import 'dart:ui' as ui;

import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/surface_lab.dart';
import 'package:aether_window/aether_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallery/main.dart';
import 'package:material_ui/material_ui.dart';

import 'gallery_test.dart' show capture, loadGalleryFonts;

Finder key(String id) => find.byKey(ValueKey(id));
Future<void> start(
  WidgetTester t, {
  bool compare = false,
  bool depth = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(1280, 720);
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  addTearDown(() {
    t.view.reset();
    debugDefaultTargetPlatformOverride = null;
  });
  if (capture) await t.runAsync(loadGalleryFonts);
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('window'),
      child: Gallery(
        window: AetherWindowController(),
        compareLift: compare,
        studyDepth: depth,
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<Uint8List> pixels(WidgetTester t, String id, {String? file}) async {
  final boundary = t.renderObject<RenderRepaintBoundary>(key(id));
  return (await t.runAsync(() async {
    final image = await boundary.toImage();
    try {
      if (file != null) {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('../../docs/gallery_material_$file.png')
            .writeAsBytes(png!.buffer.asUint8List());
      }
      final data = await image.toByteData();
      // Skip the different headings. Everything else uses identical fixtures.
      return data!.buffer.asUint8List(4 * image.width * 60);
    } finally {
      image.dispose();
    }
  }))!;
}

void main() {
  test(
    'Detents have a separate release threshold and never replay skipped stops',
    () {
      final latch = AetherDetent();
      expect(latch.capture(.80, .68), isNull);
      expect(latch.capture(.85, .68), 1);
      expect(latch.capture(.77, .68), 1);
      expect(latch.capture(.72, .68), isNull);
      expect(latch.capture(1.99, .68), 2);
      expect(latch.capture(.05, .68), 0);
      expect(latch.capture(0, 0), isNull);
      latch.reset();
      expect(latch.capture(.22, .68), isNull);
    },
  );

  testWidgets('Depth captures each segment before release, then lets it go', (
    t,
  ) async {
    await start(t, depth: true);
    final track = key('track-1');
    final center = t.getCenter(track);
    final cell = (t.getSize(track).width - 6) / 3;
    final mouse = await t.startGesture(
      center,
      kind: ui.PointerDeviceKind.mouse,
    );
    Offset handle() {
      final canvas = TestRecordingCanvas();
      for (final painter
          in find
              .descendant(of: track, matching: find.byType(CustomPaint))
              .evaluate()) {
        (painter.widget as CustomPaint).painter?.paint(canvas, painter.size!);
      }
      final rect = canvas.invocations
          .where((c) => c.invocation.memberName == #drawRRect)
          .map((c) => c.invocation.positionalArguments.first as RRect)
          .singleWhere((r) => r.width > cell * .95 && r.width < cell * 1.35);
      return rect.center - t.getSize(track).center(Offset.zero);
    }

    Future<double> move(double x) async {
      await mouse.moveTo(center + Offset(cell * x, 0));
      await t.pumpAndSettle();
      return handle().dx / cell + 1;
    }

    // Vertical-only mouse travel must work without winning a horizontal drag.
    await mouse.moveTo(center + const Offset(0, -28));
    await t.pump(const Duration(milliseconds: 42));
    expect(handle().dy, lessThan(-10));
    await mouse.moveTo(center + const Offset(10, 0));
    await t.pump(const Duration(milliseconds: 40));
    expect(handle().dx, greaterThan(5));
    await t.pumpAndSettle();
    expect(handle().dx, closeTo(0, .1));
    // Pull beyond the end while still holding. Don't pin the handle.
    await mouse.moveTo(center + Offset(cell + 18, 0));
    await t.pump(const Duration(milliseconds: 60));
    expect(handle().dx, greaterThan(cell + 8));
    await mouse.moveTo(center + Offset(cell + 22, -32));
    await t.pump(const Duration(milliseconds: 50));
    if (capture) await pixels(t, 'window', file: 'elastic');
    expect(await move(.86), closeTo(2, .001));
    expect(await move(.76), closeTo(2, .001));
    expect(await move(.68), lessThan(1.9));
    expect(await move(.12), closeTo(1, .001));
    expect(await move(-.88), closeTo(0, .001));
    expect(t.widget<AetherSegmentedControl<int>>(track).value, 1);
    await mouse.up();
    await t.pump();
    await t.pumpAndSettle();
    expect(t.widget<AetherSegmentedControl<int>>(track).value, 0);
    final pull = await t.startGesture(
      center - Offset(cell, 0),
      kind: ui.PointerDeviceKind.mouse,
    );
    await pull.moveBy(const Offset(0, -30));
    await t.pumpAndSettle();
    expect(handle().dy, lessThan(-10));
    await pull.up();
    await t.pump(const Duration(milliseconds: 125));
    expect(handle().dy, greaterThan(1));
    await t.pumpAndSettle();
    expect(handle().dy, closeTo(0, .01));
  });

  testWidgets(
    'Linked lift seats at quarter stops without losing fine adjustment',
    (t) async {
      await start(t, depth: true);
      final slider = key('lift-preview');
      final r = t.getRect(slider);
      Offset point(double v) =>
          Offset(r.left + 9 + (r.width - 18) * v, r.center.dy);
      final mouse = await t.startGesture(
        point(0),
        kind: ui.PointerDeviceKind.mouse,
      );
      for (final (input, expected) in [
        (.22, 25),
        (.31, 25),
        (.33, 33),
        (.47, 50),
        (.72, 75),
        (.985, 100),
        (.02, 0),
      ]) {
        await mouse.moveTo(point(input));
        await t.pumpAndSettle();
        expect(
          t.widget<AetherSlider>(slider).value,
          expected,
          reason: 'drag at $input',
        );
      }
      await mouse.up();
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pumpAndSettle();
      expect(t.widget<AetherSlider>(slider).value, 1);
      await t.tap(key('feel'));
      await t.pumpAndSettle();
      await t.tapAt(point(.47));
      await t.pumpAndSettle();
      expect(t.widget<AetherSlider>(slider).value, 47);
    },
  );

  testWidgets(
    'Auto light tracks visible position on scroll and still offers fixed directions',
    (t) async {
      await start(t, depth: true);
      const size = Size(600, 400);
      expect(AetherPageLight.project(const Offset(300, 200), size).dx, 0);
      final left = AetherPageLight.project(const Offset(299, 200), size);
      final right = AetherPageLight.project(const Offset(301, 200), size);
      expect(left.dx, lessThan(0));
      expect(right.dx, closeTo(-left.dx, .0001));
      expect(right.dx, lessThan(.01));
      AetherPageLight? light() => t
          .widgetList<AetherSurfaceLab>(find.byType(AetherSurfaceLab))
          .last
          .pageLight;
      Offset at(int i) => light()!.at(
        t.element(key('track-$i')),
        t.getSize(key('track-$i')).center(Offset.zero),
      );
      expect(at(0).dx, lessThan(0));
      expect(at(1).dx, greaterThan(0));
      await t.tap(find.text('Full lift'));
      await t.pumpAndSettle();
      final auto = await pixels(t, 'sample-1');
      for (final name in ['Left', 'Right', 'Top', 'Auto']) {
        await t.tap(
          find.descendant(
            of: key('light-direction'),
            matching: find.text(name),
          ),
        );
        await t.pumpAndSettle();
        expect(light() != null, name == 'Auto');
        expect(listEquals(auto, await pixels(t, 'sample-1')), name == 'Auto');
      }
      t.view.physicalSize = const Size(1280, 520);
      await t.pumpAndSettle();
      final before = at(1);
      final beforeScroll = await pixels(t, 'sample-1');
      final scroll = Scrollable.of(t.element(key('track-1'))).position;
      scroll.jumpTo(scroll.pixels + 40);
      await t.pumpAndSettle();
      expect(at(1).dy, lessThan(before.dy));
      expect(listEquals(beforeScroll, await pixels(t, 'sample-1')), isFalse);
      await t.tap(
        find.descendant(of: key('sample-1'), matching: find.byType(AetherMenu)),
      );
      await t.pumpAndSettle();
      expect(find.text('Rename'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Depth pointer pulls inside the face, releases at its edge, and respects reduced motion',
    (t) async {
      final magnet = AetherMagneticController();
      addTearDown(magnet.dispose);
      final feel = AetherDepth(
        thickness: 1.5,
        gap: 0,
        rise: 24,
        pull: .65,
        detent: 1,
        rebound: .72,
      );
      const bounds = Size(100, 40);
      magnet.configure(
        reduceMotion: false,
        hoverSuppressed: false,
        depth: feel,
      );
      magnet.track(const Offset(0, 20), bounds);
      expect(magnet.target, Offset.zero);
      magnet.track(const Offset(75, 20), bounds);
      expect(magnet.target.dx, greaterThan(0));
      await t.pumpAndSettle();
      expect(magnet.offset.dx, greaterThan(0));
      magnet.track(const Offset(25, 20), bounds);
      expect(magnet.target.dx, lessThan(0));
      expect(magnet.offset.dx, greaterThan(0));
      magnet.configure(reduceMotion: true, hoverSuppressed: false, depth: feel);
      expect(magnet.offset, Offset.zero);
      expect(feel.engage(.25), lessThan(.25));
      expect(feel.engage(.75), greaterThan(.75));
      for (int i = 1; i <= 200; i++) {
        expect(feel.engage(i / 100), greaterThan(feel.engage((i - 1) / 100)));
      }
    },
  );

  testWidgets(
    'Depth separates side wall and clearance, preserves the 1 dp reference',
    (t) async {
      await start(t, depth: true);
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      AetherSurfaceLab right() =>
          t.widgetList<AetherSurfaceLab>(find.byType(AetherSurfaceLab)).last;
      final a = t
          .widgetList<AetherSurfaceLab>(find.byType(AetherSurfaceLab))
          .first;
      expect(a.depth, isNull);
      expect(a.restDistance, 1);
      expect(a.lighting, right().lighting);
      expect(right().depth!.clearance(0), 0);
      expect(right().depth!.clearance(1), 24);
      final original = await pixels(t, 'sample-0');
      final solid = await pixels(t, 'sample-1');
      if (capture) await pixels(t, 'window', file: 'depth');
      await tap(key('dial-thickness'));
      expect(right().depth!.thickness, 2);
      expect(right().depth!.clearance(0), 0);
      expect(listEquals(solid, await pixels(t, 'sample-1')), isFalse);
      await tap(key('dial-gap'));
      expect(right().depth!.clearance(0), 3);
      expect(right().depth!.thickness, 2);
      await tap(key('dial-rise'));
      expect(right().depth!.clearance(1), 18);
      await tap(key('feel'));
      expect(right().feel, isNull);
      expect(right().depth!.gap, 3);
      for (final d in ['pull', 'detent', 'rebound']) {
        expect(t.widget<AetherSlider>(key('dial-$d')).onChanged, isNull);
      }
      await tap(key('feel'));
      for (final d in ['pull', 'detent', 'rebound']) {
        await tap(key('dial-$d'));
      }
      expect(right().feel!.detent, .5);
      expect(listEquals(original, await pixels(t, 'sample-0')), isTrue);
      await tap(key('reset-light'));
      expect(listEquals(solid, await pixels(t, 'sample-1')), isTrue);
      await tap(find.text('Full lift'));
      if (capture) await pixels(t, 'window', file: 'depth_raised');
      expect(find.text('Gap    24.00 dp'), findsOneWidget);
      await tap(find.text('Rest'));
      final center = t.getCenter(key('track-1'));
      final mouse = await t.createGesture(kind: ui.PointerDeviceKind.mouse);
      await mouse.addPointer(location: center);
      await mouse.down(center);
      await t.pump(const Duration(milliseconds: 48));
      await mouse.moveBy(const Offset(78, 0));
      await t.pump(const Duration(milliseconds: 32));
      await mouse.moveBy(const Offset(0, -30));
      await t.pump(const Duration(milliseconds: 120));
      final recorder = TestRecordingCanvas();
      for (final painter
          in find
              .descendant(
                of: key('track-1'),
                matching: find.byType(CustomPaint),
              )
              .evaluate()) {
        (painter.widget as CustomPaint).painter?.paint(recorder, painter.size!);
      }
      final rects = recorder.invocations
          .where((c) => c.invocation.memberName == #drawRRect)
          .map((c) => c.invocation.positionalArguments.first as RRect);
      expect(
        rects.any((r) => r.width > 90 && r.height > 33 && r.center.dy < 16),
        isTrue,
      );
      await mouse.moveBy(const Offset(-154, 30));
      await t.pump(const Duration(milliseconds: 32));
      await mouse.up();
      await mouse.removePointer();
      await t.pumpAndSettle();
      for (final i in [0, 1]) {
        expect(t.widget<AetherSegmentedControl<int>>(key('track-$i')).value, 0);
      }
      await tap(find.byTooltip('Dark mode'));
      if (capture) await pixels(t, 'window', file: 'depth_dark');
      for (final width in [1440, 1100, 930, 800, 600, 390, 320]) {
        t.view.physicalSize = Size(width.toDouble(), 800);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$width dp');
      }
    },
  );
  testWidgets(
    'A/B preserves the M3 peak, compares rest offsets and isolates settings',
    (t) async {
      await start(t, compare: true);
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      Finder mode(String name) =>
          find.descendant(of: key('material-mode'), matching: find.text(name));
      final labs = t
          .widgetList<AetherSurfaceLab>(find.byType(AetherSurfaceLab))
          .toList();
      expect(labs.length, 2);
      expect(labs.first.lighting, (
        direction: 0.0,
        intensity: .6,
        edge: .32,
        recess: 5.0,
        opacity: .36,
        distance: 6.0,
        blur: 3.5,
        lift: 3.0,
        parallax: 1.0,
      ));
      expect(labs.first.restDistance, isNull);
      expect(labs.last.lighting, labs.first.lighting);
      expect(labs.last.restDistance, 2);
      expect(find.text('A  6.0 dp     B  2.0 dp'), findsOneWidget);
      if (capture) await pixels(t, 'window', file: 'ab');
      final original = await pixels(t, 'sample-0');
      expect(listEquals(original, await pixels(t, 'sample-1')), isFalse);
      await tap(find.text('Half'));
      expect(find.text('A  15.0 dp     B  13.0 dp'), findsOneWidget);
      await tap(find.text('Full lift'));
      expect(find.text('A  24.0 dp     B  24.0 dp'), findsOneWidget);
      if (capture) await pixels(t, 'window', file: 'ab_raised');
      final a = await pixels(t, 'sample-0'), b = await pixels(t, 'sample-1');
      final size = t.getSize(key('sample-0'));
      final y =
          (t.getCenter(key('track-0')).dy -
                  t.getTopLeft(key('sample-0')).dy -
                  60)
              .round();
      final stride = size.width.toInt() * 4;
      // Only the linked controls are lifted. Check the full segment and shadow.
      final first = (y - 20) * stride, last = (y + 44) * stride;
      expect(
        listEquals(a.sublist(first, last), b.sublist(first, last)),
        isTrue,
      );
      await tap(find.text('Rest'));
      expect(listEquals(original, await pixels(t, 'sample-0')), isTrue);
      await tap(key('b-rest'));
      expect(find.text('A  6.0 dp     B  3.0 dp'), findsOneWidget);
      await tap(find.text('Right'));
      await tap(mode('M3'));
      expect(
        t
            .widget<AetherSurfaceLab>(find.byType(AetherSurfaceLab))
            .lighting
            .distance,
        2,
      );
      await tap(mode('A/B'));
      expect(
        t
            .widgetList<AetherSurfaceLab>(find.byType(AetherSurfaceLab))
            .last
            .restDistance,
        3,
      );
      await tap(key('reset-light'));
      expect(listEquals(original, await pixels(t, 'sample-0')), isTrue);
      for (final width in [1440, 1170, 1100, 1000, 930, 720, 600, 390, 320]) {
        t.view.physicalSize = Size(width.toDouble(), 800);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$width dp');
      }
    },
  );
  testWidgets(
    'Finishes isolate paint, share content and expose live light settings',
    (t) async {
      await start(t);
      String? copied;
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      expect(find.byType(AetherSurfaceLab), findsNWidgets(4));
      expect(key('name-3').hitTestable(), findsOneWidget);
      expect(key('dial-parallax').hitTestable(), findsOneWidget);
      if (capture) await pixels(t, 'window', file: 'desktop');
      final flat = await pixels(t, 'sample-0');
      final shadow = await pixels(t, 'sample-1');
      final relief = await pixels(t, 'sample-2');
      final resting = await pixels(t, 'sample-3');
      expect(listEquals(flat, shadow), isFalse);
      expect(listEquals(shadow, relief), isFalse);
      expect(listEquals(relief, resting), isTrue);
      final touch = await t.startGesture(t.getCenter(key('track-3')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 160));
      expect(listEquals(resting, await pixels(t, 'sample-3')), isFalse);
      await touch.moveBy(const Offset(48, 0));
      await t.pump(const Duration(milliseconds: 16));
      await touch.moveBy(const Offset(42, 0));
      await t.pump(const Duration(milliseconds: 55));
      if (capture) await pixels(t, 'window', file: 'drag');
      await touch.up();
      await t.pumpAndSettle();
      for (int i = 0; i < 4; i++) {
        expect(t.widget<AetherSegmentedControl<int>>(key('track-$i')).value, 2);
      }
      await t.tap(key('sync-3'));
      await t.pumpAndSettle();
      await t.tap(key('new-0'));
      await t.pumpAndSettle();
      for (int i = 0; i < 4; i++) {
        expect(t.widget<AetherSwitch>(key('sync-$i')).value, isFalse);
        expect(
          t.widget<AetherTextField>(key('name-$i')).controller!.text,
          'Project 1',
        );
      }
      final before = await pixels(t, 'sample-0');
      final before3 = await pixels(t, 'sample-3');
      await t.tap(find.text('Right'));
      await t.pumpAndSettle();
      expect(listEquals(before, await pixels(t, 'sample-0')), isTrue);
      expect(listEquals(before3, await pixels(t, 'sample-3')), isFalse);
      for (final id in [
        'distance',
        'blur',
        'edge',
        'opacity',
        'recess',
        'lift',
        'parallax',
        'intensity',
      ]) {
        final knob = key('dial-$id');
        await t.ensureVisible(knob);
        await t.pumpAndSettle();
        final value = t.widget<AetherSlider>(knob).value;
        await t.tap(knob);
        await t.pumpAndSettle();
        expect(t.widget<AetherSlider>(knob).value, isNot(value), reason: id);
      }
      await t.tap(key('copy-material'));
      await t.pump();
      expect(copied, contains('View: All'));
      expect(copied, contains('Light: Right'));
      expect(copied, contains('Lift gain: 150%'));
      await t.pump(const Duration(seconds: 3));
      await t.tap(key('reset-light'));
      await t.pumpAndSettle();
      expect(listEquals(before3, await pixels(t, 'sample-3')), isTrue);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Single view, menu, input, compact and desktop layout', (
    t,
  ) async {
    await start(t);
    final selector = key('material-mode');
    for (final mode in [0, 2, 3, 1]) {
      await t.tap(find.descendant(of: selector, matching: find.text('M$mode')));
      await t.pumpAndSettle();
      expect(
        t.widget<AetherSurfaceLab>(find.byType(AetherSurfaceLab)).finish,
        AetherFinish.values[mode],
      );
    }
    await t.tap(find.byType(AetherExpressiveButton));
    await t.pumpAndSettle();
    expect(
      t
          .widget<AetherExpressiveButton>(find.byType(AetherExpressiveButton))
          .checked,
      isTrue,
    );
    final menuButton = find.descendant(
      of: find.byType(AetherMenu),
      matching: find.byType(AetherIconButton),
    );
    await t.tap(menuButton);
    await t.pumpAndSettle();
    expect(find.text('Rename'), findsOneWidget);
    expect(
      AetherSurfaceLab.maybeOf(t.element(find.text('Rename')))!.finish,
      AetherFinish.shadow,
    );
    await t.tap(find.text('Rename'));
    await t.pumpAndSettle();
    await t.enterText(key('name-1'), 'Orbit');
    await t.tap(find.descendant(of: selector, matching: find.text('All')));
    await t.pumpAndSettle();
    expect(t.widget<AetherTextField>(key('name-0')).controller!.text, 'Orbit');
    for (final width in [
      1440,
      1164,
      1100,
      1024,
      980,
      900,
      840,
      720,
      600,
      390,
      320,
    ]) {
      t.view.physicalSize = Size(width.toDouble(), 820);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: '$width dp');
    }
  });
}
