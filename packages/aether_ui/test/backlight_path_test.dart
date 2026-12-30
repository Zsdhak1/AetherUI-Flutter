import 'package:aether_ui/aether_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Path _dockSkirtPath(Size size, {double skirt = 18.0, double radius = 12.0}) {
  final w = size.width;
  final h = size.height;
  final s = skirt.clamp(0.0, w * 0.25);
  final r = radius.clamp(0.0, mathMin(h * 0.6, s));
  return Path()
    ..moveTo(0, h)
    ..cubicTo(s * 0.6, h, s * 0.6, h - r, s, r)
    ..quadraticBezierTo(s, 0, s + r, 0)
    ..lineTo(w - s - r, 0)
    ..quadraticBezierTo(w - s, 0, w - s, r)
    ..cubicTo(w - s * 0.6, h - r, w - s * 0.6, h, w, h)
    ..close();
}

double mathMin(double a, double b) => a < b ? a : b;

Widget _host(Widget child, {Brightness brightness = Brightness.dark}) {
  final data = AetherThemeData(brightness: brightness);
  return MaterialApp(
    theme: data.toThemeData(),
    builder: (context, inner) => AetherTheme(
      data: data,
      child: AetherOverlayHost(child: inner!),
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets(
    'AetherBacklight renders concave dock skirt Path across all modes on fallback and shader paths',
    (tester) async {
      Path pathBuilder(Size size) => _dockSkirtPath(size);
      for (final forceFallback in const [true, false]) {
        for (final mode in AetherBacklightMode.values) {
          if (mode == AetherBacklightMode.off) continue;
          final style = AetherBacklightStyle(
            mode: mode,
            spread: 16,
            intensity: 0.9,
            progress: mode == AetherBacklightMode.progress ? 0.65 : null,
          );
          await tester.pumpWidget(
            _host(
              SizedBox(
                width: 240,
                height: 44,
                child: AetherBacklight(
                  style: style,
                  pathBuilder: pathBuilder,
                  pathKey: 'dock-default',
                  forceFallback: forceFallback,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 120));
          await tester.pump(const Duration(milliseconds: 240));
          expect(
            tester.takeException(),
            isNull,
            reason: 'mode=$mode forceFallback=$forceFallback threw',
          );
        }
      }
    },
  );

  testWidgets(
    'AetherBacklight clamps normals safely when spread exceeds tight concave fillet radius',
    (tester) async {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 220,
            height: 36,
            child: AetherBacklight(
              style: const AetherBacklightStyle.solid(spread: 32),
              pathBuilder: (size) => _dockSkirtPath(size, skirt: 12, radius: 4),
              pathKey: 'tight-fillet',
              forceFallback: true,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 240));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AetherBacklight caches custom Path contour and invalidates on pathKey change',
    (tester) async {
      Path buildDock(Size size) => _dockSkirtPath(size, skirt: 16, radius: 10);
      final key = GlobalKey<AetherBacklightState>();

      Widget scene(Object pathKey) => _host(
        SizedBox(
          width: 220,
          height: 40,
          child: AetherBacklight(
            key: key,
            style: const AetherBacklightStyle.orbit(spread: 14),
            pathBuilder: buildDock,
            pathKey: pathKey,
            forceFallback: true,
            child: const SizedBox.expand(),
          ),
        ),
      );

      await tester.pumpWidget(scene('v1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 120));
      expect(key.currentState!.debugContourComputations, 1);

      // Rebuilding with the same pathKey reuses the cached contour.
      await tester.pumpWidget(scene('v1'));
      await tester.pump(const Duration(milliseconds: 80));
      expect(key.currentState!.debugContourComputations, 1);

      // Changing pathKey invalidates and recomputes the contour once.
      await tester.pumpWidget(scene('v2'));
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AetherBacklight safely skips painting on empty or degenerate Path',
    (tester) async {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 160,
            height: 40,
            child: AetherBacklight(
              style: const AetherBacklightStyle.solid(spread: 14),
              pathBuilder: (_) => Path(),
              pathKey: 'empty',
              forceFallback: true,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 160,
            height: 40,
            child: AetherBacklight(
              style: const AetherBacklightStyle.solid(spread: 14),
              pathBuilder: (_) => Path()..moveTo(10, 10),
              pathKey: 'degenerate',
              forceFallback: true,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AetherBacklight reuses cached contour across parent rebuilds with inline pathBuilder and constant pathKey',
    (tester) async {
      final key = GlobalKey<AetherBacklightState>();

      Widget scene({
        required Object pathKey,
        double width = 220,
        double height = 40,
      }) => _host(
        SizedBox(
          width: width,
          height: height,
          child: AetherBacklight(
            key: key,
            style: const AetherBacklightStyle.solid(spread: 14),
            // Inline closure recreated on every parent rebuild.
            pathBuilder: (size) => _dockSkirtPath(size, skirt: 16, radius: 10),
            pathKey: pathKey,
            forceFallback: true,
            child: const SizedBox.expand(),
          ),
        ),
      );

      await tester.pumpWidget(scene(pathKey: 'dock-v1'));
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 1);

      // Rebuilding with a new inline closure instance and unchanged pathKey
      // reuses the cached contour without recomputation.
      await tester.pumpWidget(scene(pathKey: 'dock-v1'));
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 1);

      // Changing pathKey invalidates and recomputes the contour once.
      await tester.pumpWidget(scene(pathKey: 'dock-v2'));
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 2);

      // Changing widget size with the same pathKey recomputes once.
      await tester.pumpWidget(scene(pathKey: 'dock-v2', width: 260));
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 3);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '_BacklightPainter.shouldRepaint honors non-null pathKey, pathBuilder nullability transitions, and null-pathKey closure identity',
    (tester) async {
      CustomPainter readPainter() {
        final paint = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byType(AetherBacklight),
            matching: find.byType(CustomPaint),
          ),
        );
        return paint.painter!;
      }

      Widget scene({Path Function(Size)? pathBuilder, Object? pathKey}) =>
          _host(
            SizedBox(
              width: 220,
              height: 40,
              child: AetherBacklight(
                style: const AetherBacklightStyle.solid(spread: 14),
                pathBuilder: pathBuilder,
                pathKey: pathKey,
                forceFallback: true,
                child: const SizedBox.expand(),
              ),
            ),
          );

      // 1. Inline closure with constant non-null pathKey -> shouldRepaint false.
      await tester.pumpWidget(
        scene(pathBuilder: (size) => _dockSkirtPath(size), pathKey: 'k1'),
      );
      await tester.pump();
      final p1 = readPainter();

      await tester.pumpWidget(
        scene(pathBuilder: (size) => _dockSkirtPath(size), pathKey: 'k1'),
      );
      await tester.pump();
      final p2 = readPainter();
      expect(p2.shouldRepaint(p1), isFalse);

      // 2. Changing pathKey -> shouldRepaint true.
      await tester.pumpWidget(
        scene(pathBuilder: (size) => _dockSkirtPath(size), pathKey: 'k2'),
      );
      await tester.pump();
      final p3 = readPainter();
      expect(p3.shouldRepaint(p2), isTrue);

      // 3. Toggling pathBuilder non-null -> null -> shouldRepaint true.
      await tester.pumpWidget(scene(pathBuilder: null, pathKey: 'k2'));
      await tester.pump();
      final p4 = readPainter();
      expect(p4.shouldRepaint(p3), isTrue);

      // 4. Toggling pathBuilder null -> non-null -> shouldRepaint true.
      await tester.pumpWidget(
        scene(pathBuilder: (size) => _dockSkirtPath(size), pathKey: 'k2'),
      );
      await tester.pump();
      final p5 = readPainter();
      expect(p5.shouldRepaint(p4), isTrue);

      // 5. With pathKey == null, identical closure -> false; new closure -> true.
      Path hoisted(Size size) => _dockSkirtPath(size);
      await tester.pumpWidget(scene(pathBuilder: hoisted, pathKey: null));
      await tester.pump();
      final p6 = readPainter();

      await tester.pumpWidget(scene(pathBuilder: hoisted, pathKey: null));
      await tester.pump();
      final p7 = readPainter();
      expect(p7.shouldRepaint(p6), isFalse);

      await tester.pumpWidget(
        scene(pathBuilder: (size) => _dockSkirtPath(size), pathKey: null),
      );
      await tester.pump();
      final p8 = readPainter();
      expect(p8.shouldRepaint(p7), isTrue);
    },
  );

  testWidgets(
    'AetherBacklight with pathKey: null falls back to pathBuilder closure identity',
    (tester) async {
      final key = GlobalKey<AetherBacklightState>();
      Path firstBuilder(Size size) => _dockSkirtPath(size, skirt: 14);
      Path secondBuilder(Size size) => _dockSkirtPath(size, skirt: 20);

      Widget scene(Path Function(Size) builder) => _host(
        SizedBox(
          width: 220,
          height: 40,
          child: AetherBacklight(
            key: key,
            style: const AetherBacklightStyle.solid(spread: 14),
            pathBuilder: builder,
            forceFallback: true,
            child: const SizedBox.expand(),
          ),
        ),
      );

      await tester.pumpWidget(scene(firstBuilder));
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 1);

      // Same closure reference with pathKey: null hits the cache.
      await tester.pumpWidget(scene(firstBuilder));
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 1);

      // Swapping closure reference with pathKey: null invalidates and recomputes.
      await tester.pumpWidget(scene(secondBuilder));
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AetherBacklight renders open Path without closing bridge segment across all modes',
    (tester) async {
      Path openArcPath(Size size) => Path()
        ..moveTo(8, size.height - 6)
        ..quadraticBezierTo(
          size.width * 0.5,
          4,
          size.width - 8,
          size.height - 6,
        );

      final key = GlobalKey<AetherBacklightState>();
      for (final forceFallback in const [true, false]) {
        for (final mode in AetherBacklightMode.values) {
          if (mode == AetherBacklightMode.off) continue;
          final style = AetherBacklightStyle(
            mode: mode,
            spread: 14,
            intensity: 0.9,
            progress: mode == AetherBacklightMode.progress ? 0.65 : null,
          );
          await tester.pumpWidget(
            _host(
              SizedBox(
                width: 220,
                height: 44,
                child: AetherBacklight(
                  key: key,
                  style: style,
                  pathBuilder: openArcPath,
                  pathKey: 'open-arc',
                  forceFallback: forceFallback,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 120));
          await tester.pump(const Duration(milliseconds: 240));
          expect(
            tester.takeException(),
            isNull,
            reason: 'open path mode=$mode forceFallback=$forceFallback threw',
          );
        }
      }

      // Verify open contour metadata and mesh topology have no closing bridge.
      final state = key.currentState!;
      expect(state.debugContourIsClosed, isFalse);
      final n = state.debugContourPointCount!;
      final indices = state.debugMeshIndices!;
      expect(n, greaterThanOrEqualTo(64));
      expect(indices.length % ((n - 1) * 6), 0);

      for (var t = 0; t < indices.length; t += 3) {
        final cols = {indices[t] % n, indices[t + 1] % n, indices[t + 2] % n};
        expect(
          cols.contains(n - 1) && cols.contains(0),
          isFalse,
          reason:
              'Found phantom closing triangle connecting column ${n - 1} to 0',
        );
      }
    },
  );
}
