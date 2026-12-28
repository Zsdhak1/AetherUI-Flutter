import 'dart:ui' as ui;

import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/src/rendering/runtime_shader.dart' show RuntimeShader;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget tree(
  Widget child, {
  bool reduce = false,
  AetherInputModalityController? input,
}) => MaterialApp(
  home: AetherTheme(
    data: AetherThemeData(reduceMotion: reduce),
    inputController: input,
    child: Material(child: Center(child: child)),
  ),
);

void main() {
  test('same-position compatibility click is ignored, real mouse movement restores hover', () {
    final input = AetherInputModalityController();
    addTearDown(input.dispose);
    input
      ..handlePointer(const PointerDownEvent(position: Offset(50, 80)))
      ..handlePointer(
        const PointerUpEvent(
          position: Offset(50, 80),
          timeStamp: Duration(milliseconds: 700),
        ),
      )
      ..handlePointer(
        const PointerDownEvent(
          kind: PointerDeviceKind.mouse,
          position: Offset(51, 80),
          timeStamp: Duration(milliseconds: 750),
        ),
      );
    expect(input.hoverSuppressed, isTrue);
    input.handlePointer(
      const PointerHoverEvent(
        kind: PointerDeviceKind.mouse,
        position: Offset(55, 80),
        timeStamp: Duration(milliseconds: 760),
      ),
    );
    expect(input.hoverSuppressed, isFalse);
  });
  testWidgets(
    'state spring and keyboard focus fade do not rebuild their widgets',
    (tester) async {
      final input = AetherInputModalityController();
      addTearDown(input.dispose);
      final previous = debugOnRebuildDirtyWidget;
      var states = 0, rings = 0;
      debugOnRebuildDirtyWidget = (element, builtOnce) {
        if (element.widget is AetherFocusRing) rings++;
        if (element.widget is AetherStateLayer) states++;
      };
      addTearDown(() => debugOnRebuildDirtyWidget = previous);
      await tester.pumpWidget(
        tree(
          const SizedBox.square(
            dimension: 48,
            child: AetherFocusRing(
              focused: true,
              child: AetherStateLayer(hovered: true),
            ),
          ),
          input: input,
        ),
      );
      input
        ..handlePointer(const PointerDownEvent())
        ..handleKeyboard();
      await tester.pump();
      final builds = (states, rings);
      expect(AetherMotionScheduler.shared.isTicking, isTrue);
      await tester.pumpAndSettle(const Duration(milliseconds: 16));
      expect((states, rings), builds);
      expect(AetherMotionScheduler.shared.isTicking, isFalse);
    },
  );

  testWidgets(
    'all type roles, emphasis, tnum, color roles and selectable text',
    (tester) async {
      for (final role in AetherTypeRole.values) {
        await tester.pumpWidget(
          tree(
            AetherText(
              '007',
              role: role,
              emphasized: true,
              tabularFigures: true,
              colorRole: (c) => c.danger,
            ),
          ),
        );
        final finder = find.text('007');
        final style = tester.widget<Text>(finder).style!;
        expect(style.fontSize, role.size);
        expect(style.fontWeight, role.weight(true));
        expect(
          style.color,
          AetherTheme.colorsOf(tester.element(finder)).danger,
        );
        expect(style.fontFeatures!.single.feature, 'tnum');
      }
      await tester.pumpWidget(
        tree(const AetherText('select', selectable: true, color: Colors.blue)),
      );
      expect(
        tester.widget<SelectableText>(find.byType(SelectableText)).style!.color,
        Colors.blue,
      );
    },
  );

  testWidgets(
    '193 symbol pairs preserve base 150 checksum and use exact subset metadata',
    (tester) async {
      expect(AetherIconName.values.length, 193);
      // Stable checksum over the original 150 reference symbol names and uint32 codepoints.
      var hash = 0x811c9dc5;
      for (final icon in AetherIconName.values.take(150)) {
        for (final n in [...icon.symbol.codeUnits, icon.outline.codePoint]) {
          hash = ((hash ^ n) * 0x01000193) & 0xffffffff;
        }
      }
      expect(hash, 0xe2ee7e88);
      for (final icon in AetherIconName.values) {
        expect(icon.filled.codePoint, icon.outline.codePoint);
        expect(icon.filled.fontFamily, 'AetherRoundedFilled');
        expect(icon.outline.fontFamily, 'AetherRounded');
        expect(icon.outline.fontPackage, 'aether_ui');
        expect(icon.filled.fontPackage, 'aether_ui');
      }
      for (final filled in [false, true]) {
        await tester.pumpWidget(
          tree(
            AetherIcon(
              AetherIconName.home,
              filled: filled,
              size: 26,
              color: Colors.green,
              semanticLabel: 'Go home',
            ),
          ),
        );
        final icon = tester.widget<Icon>(find.byType(Icon));
        expect(
          icon.icon,
          filled ? AetherIcons.home.filled : AetherIcons.home.outline,
        );
        expect(
          (icon.size, icon.color, icon.semanticLabel),
          (26, Colors.green, 'Go home'),
        );
      }
      await tester.pumpWidget(tree(const AetherIcon.glyph(Icons.star)));
      expect(tester.widget<Icon>(find.byType(Icon)).icon, Icons.star);
    },
  );

  testWidgets('modality aspect, scoped density and synthesized mouse gating', (
    tester,
  ) async {
    final input = AetherInputModalityController(autoDensityOnTouch: true);
    addTearDown(input.dispose);
    var colorBuilds = 0, modalBuilds = 0;
    late AetherDensity density;
    late AetherInputModality modality;
    await tester.pumpWidget(
      tree(
        AetherThemeScope(
          child: Column(
            children: [
              Builder(
                builder: (context) {
                  AetherTheme.colorsOf(context);
                  colorBuilds++;
                  return const SizedBox();
                },
              ),
              Builder(
                builder: (context) {
                  modality = AetherTheme.modalityOf(context);
                  modalBuilds++;
                  return const SizedBox();
                },
              ),
              Builder(
                builder: (context) {
                  density = AetherTheme.metricsOf(context).density;
                  return const SizedBox();
                },
              ),
            ],
          ),
        ),
        input: input,
      ),
    );
    expect(input.dragThreshold, 6);
    await tester.tapAt(const Offset(110, 100));
    await tester.pump();
    expect(
      (modality, density, input.dragThreshold),
      (AetherInputModality.touch, AetherDensity.touch, 12),
    );
    input.handlePointer(
      const PointerHoverEvent(kind: PointerDeviceKind.mouse, synthesized: true),
    );
    await tester.pump();
    expect(input.hoverSuppressed, isTrue);
    input.handlePointer(
      const PointerHoverEvent(kind: PointerDeviceKind.stylus),
    );
    await tester.pump();
    expect(
      (modality, density, input.dragThreshold),
      (AetherInputModality.pen, AetherDensity.standard, 6),
    );
    input.handlePointer(const PointerHoverEvent(kind: PointerDeviceKind.mouse));
    await tester.pump();
    expect(modality, AetherInputModality.mouse);
    expect((colorBuilds, modalBuilds), (1, 4));
  });

  testWidgets(
    'native haptic mapping, desktop silence, counter and disable switch',
    (tester) async {
      final calls = <Object?>[], requests = <AetherHapticStyle>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        expect(call.method, 'HapticFeedback.vibrate');
        calls.add(call.arguments);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final h = AetherHaptics(
        platform: TargetPlatform.android,
        onTrigger: requests.add,
      );
      for (final style in AetherHapticStyle.values) {
        await h.trigger(style);
      }
      h.enabled = false;
      await h.trigger(AetherHapticStyle.light);
      final desktop = AetherHaptics(platform: TargetPlatform.windows);
      await desktop.trigger(AetherHapticStyle.error);
      expect(desktop.count, 1);
      expect(h.count, 6);
      expect(requests, AetherHapticStyle.values);
      expect(
        calls,
        [
          'lightImpact',
          'selectionClick',
          'mediumImpact',
          'successNotification',
          'warningNotification',
          'errorNotification',
        ].map((s) => 'HapticFeedbackType.$s'),
      );
    },
  );

  testWidgets(
    'state precedence, spring paint, touch suppression and custom clips',
    (tester) async {
      final input = AetherInputModalityController();
      addTearDown(input.dispose);
      final target = find.byType(AetherStateLayer);
      Future<void> show(AetherStateLayer layer) async {
        await tester.pumpWidget(
          tree(SizedBox.square(dimension: 32, child: layer), input: input),
        );
        await tester.pumpAndSettle();
      }

      Color tint(double a) => Colors.white.withValues(alpha: a);
      const hover = AetherStateLayer(color: Colors.white, hovered: true);
      await show(hover);
      expect(target, paints..rrect(color: tint(.08)));
      input.handlePointer(const PointerDownEvent());
      await tester.pumpAndSettle();
      expect(target, paintsNothing);
      await show(
        const AetherStateLayer(
          color: Colors.white,
          hovered: true,
          suppressHoverOnTouch: false,
          superellipse: true,
        ),
      );
      expect(target, paints..rsuperellipse(color: tint(.08)));
      await show(const AetherStateLayer(color: Colors.white, selected: true));
      expect(target, paints..rrect(color: tint(.08)));
      await show(
        const AetherStateLayer(
          color: Colors.white,
          pressed: true,
          selected: true,
        ),
      );
      expect(target, paints..rrect(color: tint(.12)));
      await show(
        AetherStateLayer(
          color: Colors.white,
          pressed: true,
          dragging: true,
          path: Path()..addOval(const Rect.fromLTWH(2, 2, 28, 28)),
        ),
      );
      expect(target, paints..path(color: tint(.16)));
    },
  );

  testWidgets(
    'focus ring only for keyboard, 120 ms fade, instant reduced motion',
    (tester) async {
      final target = find.byType(AetherFocusRing);
      Widget ring({
        bool reduce = false,
        bool invalid = false,
        bool superellipse = false,
      }) => tree(
        SizedBox.square(
          dimension: 40,
          child: AetherFocusRing(
            focused: true,
            invalid: invalid,
            superellipse: superellipse,
          ),
        ),
        reduce: reduce,
      );
      await tester.pumpWidget(ring());
      expect(target, paintsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(target, paints..rrect(strokeWidth: 2));
      await tester.pump(const Duration(milliseconds: 60));
      final colors = AetherTheme.colorsOf(tester.element(target));
      expect(
        target,
        paints..rrect(
          color: colors.primary,
          rrect: RRect.fromRectAndRadius(
            const Rect.fromLTWH(-3, -3, 46, 46),
            const Radius.circular(11),
          ),
        ),
      );
      await tester.pumpWidget(
        ring(reduce: true, invalid: true, superellipse: true),
      );
      expect(target, paints..rsuperellipse(color: colors.danger));
      await tester.tapAt(const Offset(400, 300), kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(target, paintsNothing);
    },
  );

  testWidgets(
    '48 dp hit region retains 16 dp layout and fires haptics only inside',
    (tester) async {
      var taps = 0;
      final h = AetherHaptics(platform: TargetPlatform.windows);
      await tester.pumpWidget(
        tree(
          AetherTouchHitArea(
            minHitSize: 48,
            onTap: () => taps++,
            showDebugBounds: true,
            haptics: h,
            hapticStyle: AetherHapticStyle.selection,
            child: const SizedBox.square(dimension: 16),
          ),
        ),
      );
      final area = find.byType(AetherTouchHitArea);
      final center = tester.getCenter(area);
      expect(tester.getSize(area), const Size.square(16));
      await tester.tapAt(center + const Offset(23, 21));
      await tester.pump();
      await tester.tapAt(center - const Offset(25, 0));
      await tester.pump();
      expect((taps, h.count), (1, 1));
      expect(tester.getSize(area), const Size.square(16));
    },
  );

  testWidgets(
    'AetherBacklight supports all modes, paints behind child, skips ticker for static/off, and ticks without rebuilding',
    (tester) async {
      final previous = debugOnRebuildDirtyWidget;
      var rebuilds = 0;
      debugOnRebuildDirtyWidget = (element, builtOnce) {
        if (element.widget is AetherBacklight) rebuilds++;
      };
      addTearDown(() => debugOnRebuildDirtyWidget = previous);

      const childKey = ValueKey('backlight-child');
      Widget host(AetherBacklightStyle? style) => tree(
        SizedBox(
          width: 120,
          height: 40,
          child: AetherBacklight(
            style: style,
            borderRadius: BorderRadius.circular(12),
            child: const SizedBox.expand(key: childKey),
          ),
        ),
      );

      // null and off mount no AetherViewportActivity and do not tick.
      await tester.pumpWidget(host(null));
      await tester.pump();
      expect(find.byType(AetherViewportActivity), findsNothing);
      final state = tester.state<AetherBacklightState>(
        find.byType(AetherBacklight),
      );
      expect(state.isTicking, isFalse);

      await tester.pumpWidget(host(const AetherBacklightStyle.off()));
      await tester.pump();
      expect(find.byType(AetherViewportActivity), findsNothing);
      expect(state.isTicking, isFalse);

      // Static modes render behind child without ticking.
      for (final style in const [
        AetherBacklightStyle.solid(tone: AetherTone.success),
        AetherBacklightStyle.progress(progress: 0.65),
      ]) {
        await tester.pumpWidget(host(style));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
        expect(find.byType(AetherViewportActivity), findsOneWidget);
        expect(state.isTicking, isFalse);
        final stack = tester.widget<Stack>(
          find
              .descendant(
                of: find.byType(AetherBacklight),
                matching: find.byType(Stack),
              )
              .first,
        );
        expect(stack.children.length, 2);
        expect(stack.children.first, isA<Positioned>());
        expect(stack.children.last.key, childKey);
      }

      // Animated modes tick and advance phase without rebuilding widget.
      for (final style in const [
        AetherBacklightStyle.orbit(),
        AetherBacklightStyle.orbit(beamCount: 2),
        AetherBacklightStyle.shimmer(),
        AetherBacklightStyle.pendulum(),
        AetherBacklightStyle.aurora(),
        AetherBacklightStyle.breathe(),
        AetherBacklightStyle.pulse(),
      ]) {
        await tester.pumpWidget(host(style));
        await tester.pump();
        await tester.pump();
        expect(state.isTicking, isTrue);
        final beforeRebuilds = rebuilds;
        final beforePhase = state.phase;
        await tester.pump(const Duration(milliseconds: 32));
        await tester.pump(const Duration(milliseconds: 32));
        expect(state.phase, isNot(equals(beforePhase)));
        expect(rebuilds, beforeRebuilds);
      }

      // reduceTransparency fallback renders cleanly across modes.
      for (final style in const [
        AetherBacklightStyle.orbit(),
        AetherBacklightStyle.shimmer(),
        AetherBacklightStyle.pendulum(),
        AetherBacklightStyle.aurora(),
        AetherBacklightStyle.breathe(),
        AetherBacklightStyle.pulse(),
        AetherBacklightStyle.progress(progress: 0.5),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: AetherTheme(
              data: AetherThemeData(reduceTransparency: true),
              child: Material(
                child: Center(
                  child: SizedBox(
                    width: 120,
                    height: 40,
                    child: AetherBacklight(
                      style: style,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 32));
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'AetherBacklight degrades on reduceMotion/lowOverhead, pauses offscreen, fades to off, and exposes semantics',
    (tester) async {
      Widget wrap({
        required AetherBacklightStyle? style,
        bool reduce = false,
        AetherPerformanceProfile performance =
            AetherPerformanceProfile.standard,
      }) => MaterialApp(
        home: AetherTheme(
          data: AetherThemeData(reduceMotion: reduce, performance: performance),
          child: Material(
            child: Center(
              child: SizedBox(
                width: 120,
                height: 40,
                child: AetherBacklight(
                  style: style,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );

      final orbitWithSemantic = const AetherBacklightStyle.orbit(
        semanticStatus: 'Syncing',
      );
      await tester.pumpWidget(wrap(style: orbitWithSemantic, reduce: true));
      await tester.pump();
      await tester.pump();
      var state = tester.state<AetherBacklightState>(
        find.byType(AetherBacklight),
      );
      expect(state.isTicking, isFalse);
      expect(
        tester.getSemantics(find.byType(AetherBacklight)),
        isSemantics(value: 'Syncing'),
      );

      await tester.pumpWidget(
        wrap(
          style: orbitWithSemantic,
          performance: AetherPerformanceProfile.lowOverhead,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(state.isTicking, isFalse);

      // Fading from orbit to off stops ticker and removes semantics & overlay.
      await tester.pumpWidget(wrap(style: orbitWithSemantic));
      await tester.pump();
      await tester.pump();
      expect(state.isTicking, isTrue);

      await tester.pumpWidget(wrap(style: const AetherBacklightStyle.off()));
      await tester.pump();
      expect(tester.getSemantics(find.byType(AetherBacklight)).value, isEmpty);
      await tester.pumpAndSettle();
      expect(state.isTicking, isFalse);
      expect(find.byType(AetherViewportActivity), findsNothing);

      // Offscreen child pauses ticker via AetherViewportActivity.
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        tree(
          SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: [
                const SizedBox(
                  width: 120,
                  height: 40,
                  child: AetherBacklight(
                    style: AetherBacklightStyle.orbit(),
                    child: SizedBox.expand(),
                  ),
                ),
                const SizedBox(height: 2000),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      state = tester.state<AetherBacklightState>(find.byType(AetherBacklight));
      expect(state.isTicking, isTrue);
      scroll.jumpTo(1200);
      await tester.pump();
      await tester.pump();
      expect(state.isTicking, isFalse);
      final paused = state.phase;
      await tester.pump(const Duration(milliseconds: 300));
      expect(state.phase, paused);
      scroll.jumpTo(0);
      await tester.pump();
      await tester.pump();
      expect(state.isTicking, isTrue);
    },
  );

  testWidgets(
    'Backlight shader and Canvas agree on spill, masking and arc direction',
    (tester) async {
      await tester.runAsync(
        () => RuntimeShader.preload('aether_backlight', prefix: ''),
      );
      const solid = AetherBacklightStyle.solid(color: Color(0xff389aff));
      Future<Uint8List> sample(
        AetherBacklightStyle style, {
        bool local = false,
        bool? scope,
        bool opaque = true,
        bool light = false,
        bool superellipse = false,
        bool low = false,
        bool reduced = false,
        bool icon = false,
      }) async {
        final size = icon ? const Size.square(40) : const Size(120, 40);
        Widget child = AetherBacklight(
          style: style,
          forceFallback: local,
          opaqueSurface: opaque,
          superellipse: superellipse,
          borderRadius: icon
              ? BorderRadius.circular(20)
              : const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(12),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(8),
                ),
        );
        if (scope != null) {
          child = AetherShaderScope(forceFallback: scope, child: child);
        }
        await tester.pumpWidget(
          MaterialApp(
            home: AetherTheme(
              data: AetherThemeData(
                brightness: light ? Brightness.light : Brightness.dark,
                reduceTransparency: reduced,
                performance: low
                    ? AetherPerformanceProfile.lowOverhead
                    : AetherPerformanceProfile.standard,
              ),
              child: Center(
                child: SizedBox.fromSize(size: size, child: child),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 32));
        final painter = tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(AetherBacklight),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!;
        final calls = TestRecordingCanvas();
        painter.paint(calls, size);
        final paint =
            calls.invocations
                    .singleWhere(
                      (call) =>
                          call.invocation.memberName == #drawRect ||
                          call.invocation.memberName == #drawVertices,
                    )
                    .invocation
                    .positionalArguments
                    .last
                as Paint;
        expect(paint.shader != null, !(local || (scope ?? low) || reduced));
        expect(paint.blendMode, light ? BlendMode.srcOver : BlendMode.screen);
        return (await tester.runAsync(() async {
          final recorder = ui.PictureRecorder();
          painter.paint(Canvas(recorder)..translate(20, 20), size);
          final picture = recorder.endRecording();
          final image = await picture.toImage(160, 80);
          final pixels = (await image.toByteData())!.buffer.asUint8List();
          image.dispose();
          picture.dispose();
          return pixels;
        }))!;
      }

      int alpha(Uint8List bytes, int x, int y) => bytes[(y * 160 + x) * 4 + 3];
      final gpu = await sample(solid);
      final cpu = await sample(solid, local: true);
      expect(await sample(solid, scope: true), cpu);
      expect(await sample(solid, low: true), cpu);
      expect(await sample(solid, scope: false), gpu);
      for (final frame in [gpu, cpu]) {
        expect(alpha(frame, 80, 40), 0);
        expect(alpha(frame, 80, 5), 0);
        expect(alpha(frame, 80, 19), inInclusiveRange(135, 195));
        expect(alpha(frame, 80, 14), inInclusiveRange(45, 95));
        expect(alpha(frame, 80, 22), 0);
      }
      for (final local in [false, true]) {
        final base = local ? cpu : gpu;
        final icon = await sample(
          solid.copyWith(spread: 40),
          local: local,
          icon: true,
        );
        expect(alpha(icon, 40, 19), closeTo(.85 * alpha(base, 80, 19), 5));
        expect(alpha(icon, 40, 5), 0);
        expect(
          icon,
          await sample(solid.copyWith(spread: 16), local: local, icon: true),
        );
        final outline = await sample(solid, local: local, opaque: false);
        expect(alpha(outline, 80, 22), greaterThan(0));
        expect(alpha(outline, 80, 40), 0);
        expect(alpha(outline, 80, 8), 0);
        final pale = await sample(solid, light: true, local: local);
        expect(alpha(pale, 80, 19), inInclusiveRange(140, 200));
        final partial = await sample(
          solid.copyWith(color: const Color(0x80389aff)),
          local: local,
        );
        expect(alpha(partial, 80, 19), closeTo(alpha(base, 80, 19) * .5, 2));
        for (final superellipse in [false, true]) {
          final first = await sample(
            const AetherBacklightStyle.progress(progress: .25),
            local: local,
            superellipse: superellipse,
          );
          expect(alpha(first, 108, 19), greaterThan(45));
          expect(alpha(first, 52, 19), lessThan(6));
          expect(alpha(first, 80, 60), lessThan(6));
        }
        for (final progress in [0.0, 1.0]) {
          final frame = await sample(
            AetherBacklightStyle.progress(progress: progress),
            local: local,
          );
          for (final x in [50, 80, 110]) {
            expect(
              alpha(frame, x, 19),
              progress == 0 ? lessThan(6) : greaterThan(45),
            );
          }
        }
      }
      final reduced = await sample(solid, reduced: true);
      expect(alpha(reduced, 80, 16), 0);
      for (final mode in AetherBacklightMode.values.where(
        (m) => m.isAnimated,
      )) {
        final style = AetherBacklightStyle(mode: mode, beamCount: 4);
        // Remount to compare the same phase on both paths.
        await tester.pumpWidget(const SizedBox());
        final a = await sample(style);
        await tester.pumpWidget(const SizedBox());
        final b = await sample(style, local: true);
        var total = 0, error = 0;
        for (var i = 3; i < a.length; i += 4) {
          total += a[i];
          error += (a[i] - b[i]).abs();
        }
        expect(total, greaterThan(500), reason: mode.name);
        expect(error / total, lessThan(.15), reason: mode.name);
      }
    },
  );

  testWidgets(
    'Transparent backlight removes spill and stops animation immediately',
    (tester) async {
      for (final force in [false, true]) {
        for (final style in const [
          AetherBacklightStyle.orbit(
            color: Color(0xff4499ff),
            semanticStatus: 'Syncing',
          ),
          AetherBacklightStyle.orbit(
            color: Color(0x00000000),
            semanticStatus: 'Syncing',
          ),
          AetherBacklightStyle.aurora(color: Color(0xff4499ff)),
          AetherBacklightStyle.aurora(color: Color(0x004499ff)),
        ]) {
          final visible = style.color!.a > 0;
          expect(style.isVisible, visible);
          await tester.pumpWidget(
            tree(
              AetherBacklight(
                forceFallback: force,
                style: style,
                child: const SizedBox(width: 80, height: 32),
              ),
            ),
          );
          await tester.pump();
          final state = tester.state<AetherBacklightState>(
            find.byType(AetherBacklight),
          );
          expect(state.isTicking, visible);
          expect(
            tester.getSemantics(find.byType(AetherBacklight)).value,
            visible ? (style.semanticStatus ?? '') : '',
          );
          expect(
            find.byType(AetherViewportActivity),
            visible ? findsOneWidget : findsNothing,
          );
        }
      }
    },
  );

  testWidgets(
    'Backlight breathe and outward-wave pulse animate smoothly via fixed analytic rect',
    (tester) async {
      await tester.runAsync(
        () => RuntimeShader.preload('aether_backlight', prefix: ''),
      );
      const size = Size(120, 40);
      Future<({Uint8List bytes, Rect? rect, bool? aa})> sampleFrame(
        AetherBacklightStyle style,
        int elapsedMs, {
        bool forceFallback = false,
      }) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(
            home: AetherTheme(
              data: AetherThemeData(brightness: Brightness.dark),
              child: Center(
                child: SizedBox.fromSize(
                  size: size,
                  child: AetherBacklight(
                    style: style,
                    forceFallback: forceFallback,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        var total = 0;
        while (total < elapsedMs) {
          final step = (elapsedMs - total).clamp(1, 20);
          await tester.pump(Duration(milliseconds: step));
          total += step;
        }
        final painter = tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(AetherBacklight),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!;
        final calls = TestRecordingCanvas();
        painter.paint(calls, size);
        Rect? drawnRect;
        bool? drawnAa;
        for (final call in calls.invocations) {
          if (call.invocation.memberName == #drawRect) {
            drawnRect = call.invocation.positionalArguments.first as Rect;
            drawnAa =
                (call.invocation.positionalArguments.last as Paint).isAntiAlias;
          }
        }
        final bytes = (await tester.runAsync(() async {
          final recorder = ui.PictureRecorder();
          painter.paint(Canvas(recorder)..translate(20, 20), size);
          final picture = recorder.endRecording();
          final image = await picture.toImage(160, 80);
          final pixels = (await image.toByteData())!.buffer.asUint8List();
          image.dispose();
          picture.dispose();
          return pixels;
        }))!;
        return (bytes: bytes, rect: drawnRect, aa: drawnAa);
      }

      int alphaAt(Uint8List bytes, int x, int y) =>
          bytes[(y * 160 + x) * 4 + 3];

      const breathe = AetherBacklightStyle.breathe(
        color: Color(0xff389aff),
        period: Duration(milliseconds: 1000),
      );
      final breathe0 = await sampleFrame(breathe, 0);
      final breathe250 = await sampleFrame(breathe, 250);
      final breathe440 = await sampleFrame(breathe, 440);
      expect(breathe0.aa, isFalse);
      expect(breathe250.aa, isFalse);
      expect(breathe440.aa, isFalse);
      expect(breathe250.rect, breathe0.rect);
      expect(breathe440.rect, breathe0.rect);
      final breatheTrough = alphaAt(breathe0.bytes, 80, 19);
      final breathePeak = alphaAt(breathe440.bytes, 80, 19);
      expect(breathePeak, greaterThan(120));
      expect(breatheTrough, lessThan(breathePeak * 0.25));

      const pulse = AetherBacklightStyle.pulse(
        color: Color(0xff389aff),
        period: Duration(milliseconds: 1000),
      );
      for (final forceFallback in [false, true]) {
        final rest0 = await sampleFrame(pulse, 0, forceFallback: forceFallback);
        final launch = await sampleFrame(
          pulse,
          80,
          forceFallback: forceFallback,
        );
        final mid = await sampleFrame(pulse, 400, forceFallback: forceFallback);
        final wrap = await sampleFrame(
          pulse,
          960,
          forceFallback: forceFallback,
        );
        if (!forceFallback) {
          expect(rest0.aa, isFalse);
          expect(launch.aa, isFalse);
          expect(mid.aa, isFalse);
          expect(launch.rect, rest0.rect);
          expect(mid.rect, rest0.rect);
          expect(wrap.rect, rest0.rect);
        }
        final restEdge = alphaAt(rest0.bytes, 80, 19);
        final launchEdge = alphaAt(launch.bytes, 80, 19);
        final restOuter = alphaAt(rest0.bytes, 80, 10);
        final midOuter = alphaAt(mid.bytes, 80, 10);
        final wrapEdge = alphaAt(wrap.bytes, 80, 19);
        expect(restEdge, greaterThan(0));
        expect(launchEdge, greaterThan(restEdge * 2.5));
        expect(midOuter, greaterThan(restOuter * 2.5));
        expect((wrapEdge - restEdge).abs(), lessThan(8));
      }
    },
  );
}
