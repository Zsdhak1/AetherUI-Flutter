import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:aether_designer/aether_designer.dart';
import 'package:aether_studio/src/canvas.dart';
import 'package:aether_studio/src/example.dart';
import 'package:aether_studio/src/snapping.dart';
import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _ArtboardHarness extends StatefulWidget {
  const _ArtboardHarness({
    super.key,
    required this.editor,
    required this.artboardKey,
    this.initialGrid = true,
  });

  final Editor editor;
  final GlobalKey<ArtboardState> artboardKey;
  final bool initialGrid;

  @override
  State<_ArtboardHarness> createState() => _ArtboardHarnessState();
}

class _ArtboardHarnessState extends State<_ArtboardHarness> {
  final GlobalKey _captureKey = GlobalKey();
  late bool grid = widget.initialGrid;
  Size size = const Size(1280, 800);
  int unrelatedCounter = 0;

  void setGrid(bool value) => setState(() => grid = value);
  void setViewportSize(Size value) => setState(() => size = value);
  void triggerUnrelatedRebuild() => setState(() => unrelatedCounter++);

  @override
  Widget build(BuildContext context) {
    final theme = AetherThemeData();
    return MaterialApp(
      theme: theme.toThemeData(),
      builder: (context, child) => AetherTheme(
        data: theme,
        child: AetherOverlayHost(child: child!),
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: Column(
              children: [
                Text('tick:$unrelatedCounter'),
                Expanded(
                  child: ListenableBuilder(
                    listenable: widget.editor,
                    builder: (context, _) => Artboard(
                      key: widget.artboardKey,
                      editor: widget.editor,
                      captureKey: _captureKey,
                      submit: (_, _) {},
                      insert: (_, _) {},
                      edit: (_) {},
                      menu: (_) {},
                      onZoom: (_) {},
                      grid: grid,
                      snap: true,
                      hand: false,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _paintBaselineGrid(Canvas canvas, Size size, Rect page, double scale) {
  canvas.save();
  canvas.clipRect(page.intersect(Offset.zero & size));
  double step = 8 * scale;
  while (step < 10) {
    step *= 2;
  }
  final dot = Paint()..color = const Color(0x507982a3);
  for (
    var a = page.left < 0 ? page.left % step : page.left;
    a < math.min(size.width, page.right);
    a += step
  ) {
    for (
      var b = page.top < 0 ? page.top % step : page.top;
      b < math.min(size.height, page.bottom);
      b += step
    ) {
      if (a >= 0 && b >= 0) canvas.drawCircle(Offset(a, b), .9, dot);
    }
  }
  canvas.restore();
}

Future<Uint8List> _renderToRgba(
  Size size,
  void Function(Canvas canvas, Size size) painter,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Offset.zero & size);
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xffffffff));
  painter(canvas, size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.round(), size.height.round());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  return bytes!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'grid painter does not repaint on hover, drag, marquee, drop, or unrelated rebuilds',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1400, 900);
      addTearDown(t.view.reset);

      debugGridPaintCount = 0;
      final editor = Editor(example());
      final artboardKey = GlobalKey<ArtboardState>();
      final harnessKey = GlobalKey<_ArtboardHarnessState>();

      await t.pumpWidget(
        _ArtboardHarness(
          key: harnessKey,
          editor: editor,
          artboardKey: artboardKey,
          initialGrid: true,
        ),
      );
      await t.pump();

      expect(debugGridPaintCount, 1);

      // Verify grid CustomPaint is isolated inside its own RepaintBoundary.
      final gridPaintFinder = find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter != null &&
            w.painter.runtimeType.toString() == '_GridPainter',
      );
      expect(gridPaintFinder, findsOneWidget);
      final gridBoundary = find.ancestor(
        of: gridPaintFinder,
        matching: find.byType(RepaintBoundary),
      );
      expect(gridBoundary, findsWidgets);
      final directParent = find
          .ancestor(of: gridPaintFinder, matching: find.byType(RepaintBoundary))
          .first;
      expect(
        find.descendant(
          of: directParent,
          matching: find.byWidgetPredicate(
            (w) =>
                w is CustomPaint &&
                w.painter != null &&
                w.painter.runtimeType.toString() == '_Guides',
          ),
        ),
        findsNothing,
      );

      final state = artboardKey.currentState!;
      final canvasRect = t.getRect(find.byKey(const ValueKey('canvas')));
      final layer = editor.page.layers.reversed.firstWhere(
        (l) => !l.hidden && !l.locked,
      );
      final layerCenterLocal =
          state.origin + layer.rect.center * state.fit * state.zoom;
      final layerCenterGlobal = canvasRect.topLeft + layerCenterLocal;

      // 1. Pointer hover over layer and away from layer.
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: canvasRect.topLeft + const Offset(4, 4));
      await t.pump();
      await mouse.moveTo(layerCenterGlobal);
      await t.pump();
      expect(state.hoverId, layer.id);
      await mouse.moveTo(canvasRect.topLeft + const Offset(4, 4));
      await t.pump();
      expect(debugGridPaintCount, 1);

      // 2. Dragging a layer across the canvas.
      final dragGesture = await t.startGesture(layerCenterGlobal);
      await t.pump();
      await dragGesture.moveBy(const Offset(24, 16));
      await t.pump();
      await dragGesture.moveBy(const Offset(18, -10));
      await t.pump();
      await dragGesture.up();
      await t.pump();
      expect(debugGridPaintCount, 1);

      // 3. Marquee selection drag on empty canvas area.
      final marqueeStart = canvasRect.topLeft + const Offset(8, 8);
      final marqueeGesture = await t.startGesture(marqueeStart);
      await t.pump();
      await marqueeGesture.moveBy(const Offset(80, 60));
      await t.pump();
      await marqueeGesture.up();
      await t.pump();
      expect(debugGridPaintCount, 1);

      // 4. Drop target preview updates.
      final catalogKey = catalog.keys.first;
      state.dropUpdate(
        DragTargetDetails<String>(
          data: catalogKey,
          offset: layerCenterGlobal + const Offset(20, 20),
        ),
      );
      await t.pump();
      expect(state.dropRect, isNotNull);
      state.dropUpdate(
        DragTargetDetails<String>(
          data: catalogKey,
          offset: layerCenterGlobal + const Offset(40, 35),
        ),
      );
      await t.pump();
      state.discardDrop();
      await t.pump();
      expect(debugGridPaintCount, 1);

      // 5. Unrelated parent shell rebuild.
      harnessKey.currentState!.triggerUnrelatedRebuild();
      await t.pump();
      expect(debugGridPaintCount, 1);
    },
  );

  testWidgets(
    'grid painter repaints when pan, zoom, viewport size, or grid flag changes',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1400, 900);
      addTearDown(t.view.reset);

      debugGridPaintCount = 0;
      final editor = Editor(example());
      final artboardKey = GlobalKey<ArtboardState>();
      final harnessKey = GlobalKey<_ArtboardHarnessState>();

      await t.pumpWidget(
        _ArtboardHarness(
          key: harnessKey,
          editor: editor,
          artboardKey: artboardKey,
          initialGrid: true,
        ),
      );
      await t.pump();
      expect(debugGridPaintCount, 1);

      final state = artboardKey.currentState!;
      final canvasCenter = t.getCenter(find.byKey(const ValueKey('canvas')));

      // Pan change (horizontal scroll) triggers repaint.
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: canvasCenter);
      await t.pump();
      await t.sendEventToBinding(
        PointerScrollEvent(
          position: canvasCenter,
          scrollDelta: const Offset(32, 0),
        ),
      );
      await t.pump();
      expect(debugGridPaintCount, 2);

      // Zoom change triggers repaint.
      state.scaleBy(1.25, const Offset(400, 300));
      await t.pump();
      expect(debugGridPaintCount, 3);

      // Viewport resize triggers repaint.
      harnessKey.currentState!.setViewportSize(const Size(1024, 680));
      await t.pump();
      expect(debugGridPaintCount, 4);

      // Toggling grid off triggers a repaint to clear the grid layer.
      harnessKey.currentState!.setGrid(false);
      await t.pump();
      expect(debugGridPaintCount, 5);

      // Panning while grid is off should NOT repaint the grid layer.
      await t.sendEventToBinding(
        PointerScrollEvent(
          position: canvasCenter,
          scrollDelta: const Offset(20, 0),
        ),
      );
      await t.pump();
      expect(debugGridPaintCount, 5);

      // Toggling grid back on triggers a repaint.
      harnessKey.currentState!.setGrid(true);
      await t.pump();
      expect(debugGridPaintCount, 6);
    },
  );

  test('_GridPainter.shouldRepaint compares page, scale, and grid', () {
    const page = Rect.fromLTWH(20, 30, 800, 600);
    final base = debugCreateGridPainter(page: page, scale: 1.25, grid: true);

    expect(
      base.shouldRepaint(
        debugCreateGridPainter(page: page, scale: 1.25, grid: true),
      ),
      isFalse,
    );
    expect(
      base.shouldRepaint(
        debugCreateGridPainter(
          page: const Rect.fromLTWH(21, 30, 800, 600),
          scale: 1.25,
          grid: true,
        ),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        debugCreateGridPainter(page: page, scale: 1.5, grid: true),
      ),
      isTrue,
    );
    expect(
      base.shouldRepaint(
        debugCreateGridPainter(page: page, scale: 1.25, grid: false),
      ),
      isTrue,
    );

    // When both old and new have grid == false, geometry changes do not repaint.
    final off = debugCreateGridPainter(page: page, scale: 1.0, grid: false);
    expect(
      off.shouldRepaint(
        debugCreateGridPainter(
          page: const Rect.fromLTWH(100, 200, 400, 300),
          scale: 2.0,
          grid: false,
        ),
      ),
      isFalse,
    );
  });

  test('_Guides.shouldRepaint compares all dynamic overlay fields and lists', () {
    const basePage = Rect.fromLTWH(10, 20, 800, 600);
    const baseRects = [Rect.fromLTWH(10, 10, 50, 40)];
    const baseBox = Rect.fromLTWH(10, 10, 50, 40);
    const baseMarquee = Rect.fromLTWH(0, 0, 100, 100);
    const baseColor = Color(0xff4758db);
    const baseMeasure = <GapMark>[
      (from: Offset(10, 20), to: Offset(50, 20), value: 40),
    ];
    const baseRefBox = Rect.fromLTWH(60, 10, 50, 40);
    const baseHover = Rect.fromLTWH(120, 10, 50, 40);
    const baseGhost = Rect.fromLTWH(180, 10, 50, 40);

    CustomPainter make({
      Rect page = basePage,
      double scale = 1.0,
      List<Rect>? rects,
      Rect? box = baseBox,
      Color color = baseColor,
      bool locked = false,
      double? x = 42.0,
      double? y = 84.0,
      Rect? marquee = baseMarquee,
      bool drop = false,
      List<GapMark>? measure,
      bool dragging = false,
      bool copying = false,
      String? flowPosition = '排列 1 / 3',
      Rect? refBox = baseRefBox,
      Rect? hover = baseHover,
      Rect? ghost = baseGhost,
    }) => debugCreateGuidesPainter(
      page: page,
      scale: scale,
      rects: rects ?? List<Rect>.of(baseRects),
      box: box,
      color: color,
      locked: locked,
      x: x,
      y: y,
      marquee: marquee,
      drop: drop,
      measure: measure ?? List<GapMark>.of(baseMeasure),
      dragging: dragging,
      copying: copying,
      flowPosition: flowPosition,
      refBox: refBox,
      hover: hover,
      ghost: ghost,
    );

    final baseline = make();

    // Distinct list instances with identical elements must NOT trigger repaint.
    expect(baseline.shouldRepaint(make()), isFalse);

    // Every single field change must trigger repaint.
    expect(
      baseline.shouldRepaint(make(page: const Rect.fromLTWH(11, 20, 800, 600))),
      isTrue,
    );
    expect(baseline.shouldRepaint(make(scale: 1.25)), isTrue);
    expect(baseline.shouldRepaint(make(locked: true)), isTrue);
    expect(baseline.shouldRepaint(make(drop: true)), isTrue);
    expect(baseline.shouldRepaint(make(box: null)), isTrue);
    expect(baseline.shouldRepaint(make(marquee: null)), isTrue);
    expect(
      baseline.shouldRepaint(make(color: const Color(0xff86cfff))),
      isTrue,
    );
    expect(baseline.shouldRepaint(make(dragging: true)), isTrue);
    expect(baseline.shouldRepaint(make(copying: true)), isTrue);
    expect(baseline.shouldRepaint(make(flowPosition: '排列 2 / 3')), isTrue);
    expect(baseline.shouldRepaint(make(refBox: null)), isTrue);
    expect(baseline.shouldRepaint(make(hover: null)), isTrue);
    expect(baseline.shouldRepaint(make(ghost: null)), isTrue);
    expect(baseline.shouldRepaint(make(x: 43.0)), isTrue);
    expect(baseline.shouldRepaint(make(y: null)), isTrue);
    expect(
      baseline.shouldRepaint(
        make(rects: const [Rect.fromLTWH(12, 10, 50, 40)]),
      ),
      isTrue,
    );
    expect(
      baseline.shouldRepaint(
        make(
          measure: const [
            (from: Offset(10, 20), to: Offset(52, 20), value: 42),
          ],
        ),
      ),
      isTrue,
    );
  });

  testWidgets(
    'drawRawPoints grid matches baseline drawCircle output at 1.0x and 1.25x zoom',
    (t) async {
      await t.runAsync(() async {
        const size = Size(240, 180);
        for (final (scale, page) in [
          (1.0, const Rect.fromLTWH(12, 18, 210, 150)),
          (1.25, const Rect.fromLTWH(-17, -13, 270, 210)),
        ]) {
          final painter = debugCreateGridPainter(
            page: page,
            scale: scale,
            grid: true,
          );
          final actual = await _renderToRgba(size, painter.paint);
          final expected = await _renderToRgba(
            size,
            (canvas, s) => _paintBaselineGrid(canvas, s, page, scale),
          );

          expect(actual.length, expected.length);

          var maxChannelDiff = 0;
          var differingPixels = 0;
          var actualNonWhite = 0;
          var expectedNonWhite = 0;
          for (var i = 0; i < actual.length; i += 4) {
            final aNonWhite =
                actual[i] != 255 ||
                actual[i + 1] != 255 ||
                actual[i + 2] != 255;
            final eNonWhite =
                expected[i] != 255 ||
                expected[i + 1] != 255 ||
                expected[i + 2] != 255;
            if (aNonWhite) actualNonWhite++;
            if (eNonWhite) expectedNonWhite++;

            var pixelDiff = 0;
            for (var c = 0; c < 4; c++) {
              final d = (actual[i + c] - expected[i + c]).abs();
              if (d > pixelDiff) pixelDiff = d;
              if (d > maxChannelDiff) maxChannelDiff = d;
            }
            if (pixelDiff > 0) differingPixels++;
          }

          // Confirm dots were actually rendered and clipped identically.
          expect(actualNonWhite, greaterThan(0));
          expect(expectedNonWhite, greaterThan(0));
          // Allow minimal anti-aliasing rasterization delta (<= 4/255 per channel)
          // between Skia drawCircle(r=0.9) and drawRawPoints(strokeWidth=1.8, round).
          expect(
            maxChannelDiff,
            lessThanOrEqualTo(4),
            reason:
                'scale=$scale maxChannelDiff=$maxChannelDiff differingPixels=$differingPixels',
          );
          expect(
            (actualNonWhite - expectedNonWhite).abs(),
            lessThanOrEqualTo((expectedNonWhite * 0.02).ceil()),
            reason:
                'scale=$scale actualNonWhite=$actualNonWhite expectedNonWhite=$expectedNonWhite',
          );
        }
      });
    },
  );
}
