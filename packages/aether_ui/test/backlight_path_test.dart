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
}
