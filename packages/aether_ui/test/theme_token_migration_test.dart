import 'dart:ui' show PointerDeviceKind;

import 'package:aether_ui/aether_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _themed(
  Widget child, {
  Brightness brightness = Brightness.dark,
  Color seedColor = const Color(0xff2563eb),
  double contrastLevel = 0.0,
}) {
  final data = AetherThemeData(
    brightness: brightness,
    seedColor: seedColor,
    contrastLevel: contrastLevel,
    reduceMotion: true,
  );
  return MaterialApp(
    theme: data.toThemeData(),
    builder: (context, inner) => AetherTheme(data: data, child: inner!),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('Theme token migration behavioral verification', () {
    testWidgets(
      'AetherTabBar pill overflow fade matches pill background across themes',
      (tester) async {
        final configs = [
          (Brightness.dark, const Color(0xff2563eb), 0.0),
          (Brightness.light, const Color(0xff2563eb), 0.0),
          (Brightness.dark, const Color(0xff10b981), 0.0),
          (Brightness.dark, const Color(0xff2563eb), 1.0),
        ];

        for (final (brightness, seed, contrast) in configs) {
          final theme = AetherThemeData(
            brightness: brightness,
            seedColor: seed,
            contrastLevel: contrast,
            reduceMotion: true,
          );
          final expectedBg = brightness == Brightness.dark
              ? theme.colors.surfaceContainerLow
              : theme.colors.surfaceContainerHigh;

          await tester.pumpWidget(
            _themed(
              SizedBox(
                width: 180,
                child: AetherTabBar(
                  selectedIndex: 0,
                  onChanged: (_) {},
                  pillStyle: true,
                  tabs: const [
                    AetherTabButton('Overview'),
                    AetherTabButton('Palette'),
                    AetherTabButton('Typography'),
                    AetherTabButton('Elevation'),
                    AetherTabButton('Controls'),
                  ],
                ),
              ),
              brightness: brightness,
              seedColor: seed,
              contrastLevel: contrast,
            ),
          );
          await tester.pump();
          await tester.pump();

          final gradients = tester
              .widgetList<DecoratedBox>(find.byType(DecoratedBox))
              .map((w) => w.decoration)
              .whereType<BoxDecoration>()
              .map((d) => d.gradient)
              .whereType<LinearGradient>()
              .toList();

          expect(
            gradients,
            isNotEmpty,
            reason: 'Expected overflow fade gradient when tabs exceed 180px',
          );
          for (final g in gradients) {
            final opaqueStop = g.colors.firstWhere((c) => c.a > 0);
            expect(
              opaqueStop,
              equals(expectedBg),
              reason:
                  'Fade edge color must match pill background for $brightness / $seed / contrast=$contrast',
            );
          }
        }
      },
    );

    testWidgets(
      'AetherColorPicker swatch checkmarks maintain >= 4.5:1 WCAG AA contrast',
      (tester) async {
        for (final brightness in Brightness.values) {
          for (final swatch in AetherColorPicker.defaultSwatches) {
            await tester.pumpWidget(
              _themed(
                SizedBox(
                  width: 320,
                  child: SingleChildScrollView(
                    child: AetherColorPicker(
                      value: swatch,
                      onChanged: (_) {},
                      swatches: AetherColorPicker.defaultSwatches,
                    ),
                  ),
                ),
                brightness: brightness,
              ),
            );
            await tester.pump();

            final checkFinder = find.byWidgetPredicate(
              (w) => w is AetherIcon && w.name == AetherIcons.check,
            );
            expect(checkFinder, findsOneWidget);
            final icon = tester.widget<AetherIcon>(checkFinder);
            expect(icon.color, isNotNull);
            final ratio = AetherColorMath.contrastRatio(icon.color!, swatch);
            expect(
              ratio,
              greaterThanOrEqualTo(4.5),
              reason:
                  'Swatch $swatch in $brightness mode had checkmark contrast $ratio < 4.5',
            );
          }
        }
      },
    );

    testWidgets(
      'AetherColorPicker alpha checkerboard adapts to dark and light themes',
      (tester) async {
        Future<List<CustomPainter>> checkerboardPainters(
          Brightness brightness,
        ) async {
          await tester.pumpWidget(
            _themed(
              SizedBox(
                width: 320,
                child: SingleChildScrollView(
                  child: AetherColorPicker(
                    value: const Color(0x802563eb),
                    onChanged: (_) {},
                    alphaEnabled: true,
                  ),
                ),
              ),
              brightness: brightness,
            ),
          );
          await tester.pump();
          return tester
              .widgetList<CustomPaint>(find.byType(CustomPaint))
              .map((w) => w.painter)
              .whereType<CustomPainter>()
              .where((p) => p.runtimeType.toString() == '_Checker')
              .toList();
        }

        final darkCheckers = await checkerboardPainters(Brightness.dark);
        final lightCheckers = await checkerboardPainters(Brightness.light);
        expect(darkCheckers, isNotEmpty);
        expect(lightCheckers, isNotEmpty);
        // Distinct painter parameters between light and dark themes must trigger repaint.
        expect(darkCheckers.first.shouldRepaint(lightCheckers.first), isTrue);
      },
    );

    testWidgets(
      'AetherExpressiveButton preserves semantic tint on hover for non-filled variants',
      (tester) async {
        for (final brightness in Brightness.values) {
          final theme = AetherThemeData(
            brightness: brightness,
            seedColor: const Color(0xff2563eb),
            reduceMotion: true,
          );
          final danger = AetherTone.danger.resolve(theme.colors);
          final expectedByVariant = {
            AetherButtonVariant.tonal: danger.onContainer,
            AetherButtonVariant.outlined: danger.base,
            AetherButtonVariant.text: danger.base,
            AetherButtonVariant.elevated: danger.base,
          };

          for (final entry in expectedByVariant.entries) {
            await tester.pumpWidget(
              _themed(
                AetherExpressiveButton(
                  icon: AetherIcons.delete,
                  tone: AetherTone.danger,
                  variant: entry.key,
                  onPressed: () {},
                ),
                brightness: brightness,
              ),
            );
            await tester.pump();

            final gesture = await tester.createGesture(
              kind: PointerDeviceKind.mouse,
            );
            await gesture.addPointer(location: Offset.zero);
            addTearDown(gesture.removePointer);
            await gesture.moveTo(
              tester.getCenter(find.byType(AetherExpressiveButton)),
            );
            await tester.pump();

            final shape = tester.widget<AetherExpressiveShape>(
              find.byType(AetherExpressiveShape),
            );
            expect(
              shape.overlayColor,
              equals(entry.value),
              reason:
                  '${entry.key} danger button in $brightness mode should keep semantic tint on hover',
            );
            expect(shape.overlayColor, isNot(equals(theme.colors.onSurface)));
            await gesture.removePointer();
          }
        }
      },
    );

    testWidgets(
      'AetherSegmentedControl, AetherExpressiveButton, AetherKbd, and AetherDataTable render cleanly across themes',
      (tester) async {
        final configs = [
          (Brightness.dark, const Color(0xff2563eb), 0.0),
          (Brightness.light, const Color(0xff2563eb), 0.0),
          (Brightness.dark, const Color(0xff9333ea), 1.0),
        ];

        for (final (brightness, seed, contrast) in configs) {
          await tester.pumpWidget(
            _themed(
              SizedBox(
                width: 560,
                height: 460,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AetherSegmentedControl<int>(
                      value: 0,
                      onChanged: (_) {},
                      segments: const [
                        AetherSegment(value: 0, label: 'System'),
                        AetherSegment(value: 1, label: 'Dark'),
                        AetherSegment(value: 2, label: 'High Contrast'),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        AetherExpressiveButton(
                          icon: AetherIcons.playArrow,
                          variant: AetherButtonVariant.filled,
                          onPressed: () {},
                        ),
                        const SizedBox(width: 8),
                        AetherExpressiveButton(
                          icon: AetherIcons.settings,
                          variant: AetherButtonVariant.tonal,
                          onPressed: () {},
                        ),
                        const SizedBox(width: 12),
                        const AetherKbd('Cmd+K'),
                        const SizedBox(width: 8),
                        const AetherKbd('Shift+P', active: true),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: AetherDataTable<int>(
                        model: AetherSortFilterModel<int>(
                          rows: List.generate(12, (i) => i),
                          rowId: (r) => r,
                        ),
                        columns: [
                          AetherDataColumn<int>(
                            id: 'component',
                            label: 'Component',
                            width: 200,
                            cell: (r) => Text('Row $r'),
                          ),
                          AetherDataColumn<int>(
                            id: 'token',
                            label: 'Token',
                            width: 240,
                            cell: (r) => Text('surfaceContainer$r'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              brightness: brightness,
              seedColor: seed,
              contrastLevel: contrast,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
