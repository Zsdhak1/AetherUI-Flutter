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

  CustomPainter backlightPainter(WidgetTester tester, GlobalKey key) {
    final customPaint = tester.widget<CustomPaint>(
      find.descendant(of: find.byKey(key), matching: find.byType(CustomPaint)),
    );
    return customPaint.painter!;
  }

  testWidgets(
    'AetherBacklight reuses contour and skips repaint for inline pathBuilder closures with stable non-null pathKey',
    (tester) async {
      final key = GlobalKey<AetherBacklightState>();

      Widget scene({required Object? pathKey, required int rebuildToken}) =>
          _host(
            SizedBox(
              width: 220,
              height: 40,
              child: AetherBacklight(
                key: key,
                style: const AetherBacklightStyle.orbit(spread: 14),
                // Allocate a brand-new inline closure on every rebuild.
                pathBuilder: (size) {
                  final _ = rebuildToken;
                  return _dockSkirtPath(size, skirt: 16, radius: 10);
                },
                pathKey: pathKey,
                forceFallback: true,
                child: const SizedBox.expand(),
              ),
            ),
          );

      await tester.pumpWidget(scene(pathKey: 'dock-v1', rebuildToken: 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      expect(key.currentState!.debugContourComputations, 1);

      // Rebuilding with a distinct inline closure and an equal non-null pathKey
      // must neither request a repaint nor recompute the contour (even when
      // subsequent animation frames repaint via the phase listenable).
      final painterBefore = backlightPainter(tester, key);
      await tester.pumpWidget(scene(pathKey: 'dock-v1', rebuildToken: 1));
      final painterAfter = backlightPainter(tester, key);
      expect(painterAfter.shouldRepaint(painterBefore), isFalse);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pump(const Duration(milliseconds: 80));
      expect(key.currentState!.debugContourComputations, 1);

      // Changing pathKey to a different non-null value invalidates cache & repaints.
      final painterBeforeKeyChange = backlightPainter(tester, key);
      await tester.pumpWidget(scene(pathKey: 'dock-v2', rebuildToken: 2));
      final painterAfterKeyChange = backlightPainter(tester, key);
      expect(
        painterAfterKeyChange.shouldRepaint(painterBeforeKeyChange),
        isTrue,
      );
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 2);

      // Transitioning pathKey from non-null to null invalidates cache & repaints.
      final painterBeforeNull = backlightPainter(tester, key);
      await tester.pumpWidget(scene(pathKey: null, rebuildToken: 3));
      final painterAfterNull = backlightPainter(tester, key);
      expect(painterAfterNull.shouldRepaint(painterBeforeNull), isTrue);
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 3);

      // Transitioning pathKey from null back to non-null invalidates cache & repaints.
      final painterBeforeNonNull = backlightPainter(tester, key);
      await tester.pumpWidget(scene(pathKey: 'dock-v3', rebuildToken: 4));
      final painterAfterNonNull = backlightPainter(tester, key);
      expect(painterAfterNonNull.shouldRepaint(painterBeforeNonNull), isTrue);
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 4);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AetherBacklight falls back to pathBuilder identity when pathKey is null',
    (tester) async {
      final key = GlobalKey<AetherBacklightState>();
      Path stableClosure(Size size) =>
          _dockSkirtPath(size, skirt: 16, radius: 10);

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

      await tester.pumpWidget(scene(stableClosure));
      await tester.pump(const Duration(milliseconds: 240));
      expect(key.currentState!.debugContourComputations, 1);

      // Same closure identity with pathKey == null skips repaint & reuses cache.
      final painterBeforeSame = backlightPainter(tester, key);
      await tester.pumpWidget(scene(stableClosure));
      final painterAfterSame = backlightPainter(tester, key);
      expect(painterAfterSame.shouldRepaint(painterBeforeSame), isFalse);
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 1);

      // Distinct inline closure with pathKey == null triggers repaint & recomputes.
      final painterBeforeNew = backlightPainter(tester, key);
      await tester.pumpWidget(
        scene((size) => _dockSkirtPath(size, skirt: 20, radius: 8)),
      );
      final painterAfterNew = backlightPainter(tester, key);
      expect(painterAfterNew.shouldRepaint(painterBeforeNew), isTrue);
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AetherBacklight repaints and recomputes when toggling pathBuilder between null and non-null',
    (tester) async {
      final key = GlobalKey<AetherBacklightState>();

      Widget scene({required bool useCustomPath}) => _host(
        SizedBox(
          width: 220,
          height: 40,
          child: AetherBacklight(
            key: key,
            style: const AetherBacklightStyle.solid(spread: 14),
            pathBuilder: useCustomPath
                ? (size) => _dockSkirtPath(size, skirt: 16, radius: 10)
                : null,
            pathKey: 'stable-key',
            forceFallback: true,
            child: const SizedBox.expand(),
          ),
        ),
      );

      await tester.pumpWidget(scene(useCustomPath: true));
      await tester.pump(const Duration(milliseconds: 240));
      expect(key.currentState!.debugContourComputations, 1);

      // Switching from custom path to RRect mode must repaint and recompute,
      // even when pathKey is unchanged.
      final painterBeforeOff = backlightPainter(tester, key);
      await tester.pumpWidget(scene(useCustomPath: false));
      final painterAfterOff = backlightPainter(tester, key);
      expect(painterAfterOff.shouldRepaint(painterBeforeOff), isTrue);
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 2);

      // Switching back from RRect mode to custom path must repaint and recompute.
      final painterBeforeOn = backlightPainter(tester, key);
      await tester.pumpWidget(scene(useCustomPath: true));
      final painterAfterOn = backlightPainter(tester, key);
      expect(painterAfterOn.shouldRepaint(painterBeforeOn), isTrue);
      await tester.pump();
      expect(key.currentState!.debugContourComputations, 3);
      expect(tester.takeException(), isNull);
    },
  );
}
