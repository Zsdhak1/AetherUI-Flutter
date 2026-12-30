import 'dart:io';
import 'dart:ui' as ui;

import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/src/core/text_style_resolution.dart';
import 'package:aether_ui/surface_lab.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _testFontFamily = 'Noto Sans CJK SC';

/// Loads a real proportional regular + bold font pair from the host OS when
/// available so widget tests verify genuine bold glyph advance-width growth
/// instead of Flutter's fixed-width Ahem test font.
Future<bool> _loadProportionalBoldFont() async {
  final candidates = <(String, String)>[
    (
      '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
      '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
    ),
    (r'C:\Windows\Fonts\segoeui.ttf', r'C:\Windows\Fonts\segoeuib.ttf'),
    (r'C:\Windows\Fonts\arial.ttf', r'C:\Windows\Fonts\arialbd.ttf'),
  ];
  for (final (regularPath, boldPath) in candidates) {
    final regular = File(regularPath);
    final bold = File(boldPath);
    if (regular.existsSync() && bold.existsSync()) {
      final loader = FontLoader(_testFontFamily)
        ..addFont(
          Future<ByteData>.value(
            ByteData.sublistView(regular.readAsBytesSync()),
          ),
        )
        ..addFont(
          Future<ByteData>.value(ByteData.sublistView(bold.readAsBytesSync())),
        );
      await loader.load();
      return true;
    }
  }
  return false;
}

AetherThemeData _themeWithFont(
  bool hasProportionalFont, {
  double contrastLevel = 0.0,
  bool reduceTransparency = false,
}) => AetherThemeData(
  contrastLevel: contrastLevel,
  reduceMotion: true,
  reduceTransparency: reduceTransparency,
  typography: hasProportionalFont
      ? const AetherTypography(TargetPlatform.linux)
      : null,
);

Widget _mount({
  required Widget child,
  required AetherThemeData theme,
  bool boldText = false,
  bool highContrast = false,
  TextScaler textScaler = TextScaler.noScaling,
}) => MaterialApp(
  theme: theme.toThemeData(),
  builder: (context, home) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      boldText: boldText,
      highContrast: highContrast,
      textScaler: textScaler,
    ),
    child: AetherTheme(
      data: theme,
      child: AetherOverlayHost(child: home!),
    ),
  ),
  home: Scaffold(body: Center(child: child)),
);

class _RecordingCanvas implements Canvas {
  final List<RRect> rrects = [];
  final List<double> paragraphWidths = [];

  @override
  void drawRRect(RRect rrect, Paint paint) => rrects.add(rrect);

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) =>
      paragraphWidths.add(paragraph.maxIntrinsicWidth);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  var hasProportionalFont = false;

  setUpAll(() async {
    hasProportionalFont = await _loadProportionalBoldFont();
  });

  group('resolveAetherBoldTextStyle', () {
    testWidgets(
      'merges FontWeight.bold only when MediaQuery.boldText is true',
      (tester) async {
        const base = TextStyle(fontSize: 14, fontWeight: FontWeight.w400);
        late TextStyle resolved;

        // Without MediaQuery ancestor.
        await tester.pumpWidget(
          Builder(
            builder: (context) {
              resolved = resolveAetherBoldTextStyle(context, base);
              return const SizedBox.shrink();
            },
          ),
        );
        expect(resolved.fontWeight, FontWeight.w400);

        // With boldText: false.
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(boldText: false),
            child: Builder(
              builder: (context) {
                resolved = resolveAetherBoldTextStyle(context, base);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(resolved.fontWeight, FontWeight.w400);

        // With boldText: true.
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(boldText: true),
            child: Builder(
              builder: (context) {
                resolved = resolveAetherBoldTextStyle(context, base);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(resolved.fontWeight, FontWeight.bold);
        expect(resolved.fontSize, 14);
      },
    );
  });

  group('OS Bold Text measurement across TextPainter sites', () {
    testWidgets(
      'AetherSegmentedControl expands intrinsic width under boldText without clipping',
      (tester) async {
        final theme = _themeWithFont(hasProportionalFont);
        Widget buildControl() => AetherSegmentedControl<String>(
          expand: false,
          value: 'accessibility',
          onChanged: (_) {},
          segments: const [
            AetherSegment(value: 'canvas', label: 'Canvas'),
            AetherSegment(value: 'accessibility', label: 'Accessibility'),
            AetherSegment(value: 'inspector', label: 'Inspector'),
          ],
        );

        await tester.pumpWidget(
          _mount(child: buildControl(), theme: theme, boldText: false),
        );
        await tester.pump();
        final normalWidth = tester
            .getSize(find.byType(AetherSegmentedControl<String>))
            .width;

        await tester.pumpWidget(
          _mount(child: buildControl(), theme: theme, boldText: true),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final boldWidth = tester
            .getSize(find.byType(AetherSegmentedControl<String>))
            .width;

        if (hasProportionalFont) {
          expect(boldWidth, greaterThan(normalWidth));
        } else {
          expect(boldWidth, greaterThanOrEqualTo(normalWidth));
        }
      },
    );

    testWidgets(
      'AetherComboBox multi-select chips widen under boldText without clipping',
      (tester) async {
        final theme = _themeWithFont(hasProportionalFont);
        Widget buildCombo() => SizedBox(
          width: 340,
          child: AetherComboBox<String>(
            items: const ['Architecture', 'Accessibility'],
            selectedValues: const ['Architecture', 'Accessibility'],
            onSelectionChanged: (_) {},
          ),
        );

        await tester.pumpWidget(
          _mount(child: buildCombo(), theme: theme, boldText: false),
        );
        await tester.pump();
        final normalChipWidth = tester
            .getSize(find.byType(AetherTag).first)
            .width;

        await tester.pumpWidget(
          _mount(child: buildCombo(), theme: theme, boldText: true),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final boldChipWidth = tester
            .getSize(find.byType(AetherTag).first)
            .width;

        if (hasProportionalFont) {
          expect(boldChipWidth, greaterThan(normalChipWidth));
        } else {
          expect(boldChipWidth, greaterThanOrEqualTo(normalChipWidth));
        }
      },
    );

    testWidgets(
      'AetherToolBar navigation item measurement widens under boldText without clipping',
      (tester) async {
        final theme = _themeWithFont(hasProportionalFont);
        Widget buildToolbar() => SizedBox(
          width: 600,
          child: const AetherToolBar(
            actions: [
              AetherMenuItem('Deliverables'),
              AetherMenuItem('Accessibility'),
            ],
          ),
        );

        await tester.pumpWidget(
          _mount(child: buildToolbar(), theme: theme, boldText: false),
        );
        await tester.pump();
        final normalItemWidth = tester
            .getSize(
              find
                  .ancestor(
                    of: find.text('Accessibility'),
                    matching: find.byType(SizedBox),
                  )
                  .first,
            )
            .width;

        await tester.pumpWidget(
          _mount(child: buildToolbar(), theme: theme, boldText: true),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final boldItemWidth = tester
            .getSize(
              find
                  .ancestor(
                    of: find.text('Accessibility'),
                    matching: find.byType(SizedBox),
                  )
                  .first,
            )
            .width;

        if (hasProportionalFont) {
          expect(boldItemWidth, greaterThan(normalItemWidth));
        } else {
          expect(boldItemWidth, greaterThanOrEqualTo(normalItemWidth));
        }
      },
    );

    testWidgets(
      'multiline AetherTextField recomputes height when boldText wraps text',
      (tester) async {
        final theme = _themeWithFont(hasProportionalFont);
        // Pick a width where regular text fits on 1 line and bold text wraps
        // onto 2 lines when a proportional font is loaded.
        const sample = 'MMMM MMMM MMMM';
        final controller = AetherTextFieldController(text: sample);
        addTearDown(controller.dispose);

        double fieldWidth = 180;
        if (hasProportionalFont) {
          final baseStyle = theme.typography.style(AetherTypeRole.bodyMedium);
          final regularPainter = TextPainter(
            text: TextSpan(text: sample, style: baseStyle),
            textDirection: TextDirection.ltr,
          )..layout();
          final boldPainter = TextPainter(
            text: TextSpan(
              text: sample,
              style: baseStyle.copyWith(fontWeight: FontWeight.bold),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          final midTextWidth = (regularPainter.width + boldPainter.width) / 2;
          fieldWidth = midTextWidth + 2 * theme.metrics.formPaddingH;
          regularPainter.dispose();
          boldPainter.dispose();
        }

        Widget buildField() => SizedBox(
          width: fieldWidth,
          child: AetherTextField(
            controller: controller,
            minLines: 1,
            maxLines: 4,
          ),
        );

        await tester.pumpWidget(
          _mount(child: buildField(), theme: theme, boldText: false),
        );
        await tester.pump(const Duration(milliseconds: 200));
        final normalHeight = tester
            .getSize(find.byType(AetherTextField))
            .height;

        await tester.pumpWidget(
          _mount(child: buildField(), theme: theme, boldText: true),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);
        final boldHeight = tester.getSize(find.byType(AetherTextField)).height;

        if (hasProportionalFont) {
          expect(boldHeight, greaterThan(normalHeight));
        } else {
          expect(boldHeight, greaterThanOrEqualTo(normalHeight));
        }
      },
    );

    testWidgets(
      'AetherSlider value bubble respects boldText and scales with textScaler',
      (tester) async {
        final theme = _themeWithFont(hasProportionalFont);
        Widget buildSlider() => SizedBox(
          width: 240,
          child: AetherSlider(
            value: 0.85,
            min: 0,
            max: 100,
            suffix: '%',
            alwaysShowBubble: true,
            onChanged: (_) {},
          ),
        );

        Future<(RRect bubbleRect, double paragraphWidth)> captureBubble({
          required bool boldText,
          required TextScaler textScaler,
        }) async {
          await tester.pumpWidget(
            _mount(
              child: buildSlider(),
              theme: theme,
              boldText: boldText,
              textScaler: textScaler,
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));
          final paintWidget = tester.widget<CustomPaint>(
            find.descendant(
              of: find.byType(AetherSlider),
              matching: find.byType(CustomPaint),
            ),
          );
          final canvas = _RecordingCanvas();
          paintWidget.painter!.paint(canvas, const Size(240, 36));
          expect(canvas.paragraphWidths, hasLength(1));
          // The last drawn RRect is the value bubble rect.
          return (canvas.rrects.last, canvas.paragraphWidths.single);
        }

        final (baseRect, baseTextW) = await captureBubble(
          boldText: false,
          textScaler: TextScaler.noScaling,
        );
        final (boldRect, boldTextW) = await captureBubble(
          boldText: true,
          textScaler: TextScaler.noScaling,
        );
        final (scaledRect, scaledTextW) = await captureBubble(
          boldText: true,
          textScaler: const TextScaler.linear(1.8),
        );

        if (hasProportionalFont) {
          expect(boldTextW, greaterThan(baseTextW));
          expect(boldRect.width, greaterThanOrEqualTo(baseRect.width));
        } else {
          expect(boldTextW, greaterThanOrEqualTo(baseTextW));
        }
        expect(scaledTextW, greaterThan(boldTextW));
        expect(scaledRect.width, greaterThan(boldRect.width));
        expect(scaledRect.height, greaterThan(boldRect.height));
      },
    );
  });

  group('AetherSurfaceBox accessibility adaptation', () {
    testWidgets('renders safely without an AetherTheme ancestor', (
      tester,
    ) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: AetherSurfaceBox(
              borderRadius: BorderRadius.all(Radius.circular(12)),
              fill: Color(0x802563EB),
              child: SizedBox(width: 80, height: 40),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final decorated = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(AetherSurfaceBox),
          matching: find.byType(DecoratedBox),
        ),
      );
      final box = decorated.decoration as BoxDecoration;
      expect(box.color, const Color(0x802563EB));
      expect(box.border, isNull);
    });

    testWidgets(
      'enforces opaque fill under reduceTransparency with and without SurfaceLab',
      (tester) async {
        const translucent = Color(0x991C2028);
        final theme = AetherThemeData(reduceTransparency: true);

        // Flat (DecoratedBox) path.
        await tester.pumpWidget(
          _mount(
            theme: theme,
            child: const AetherSurfaceBox(
              borderRadius: BorderRadius.all(Radius.circular(12)),
              fill: translucent,
              child: SizedBox(width: 120, height: 48),
            ),
          ),
        );
        final decorated = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byType(AetherSurfaceBox),
            matching: find.byType(DecoratedBox),
          ),
        );
        final box = decorated.decoration as BoxDecoration;
        expect(box.color?.a, 1.0);

        // SurfaceLab (AetherSurfaceFinishPainter) path.
        await tester.pumpWidget(
          _mount(
            theme: theme,
            child: AetherSurfaceLab.preset(
              AetherSurfacePreset.subtle,
              child: const AetherSurfaceBox(
                inheritLab: true,
                borderRadius: BorderRadius.all(Radius.circular(12)),
                fill: translucent,
                child: SizedBox(width: 120, height: 48),
              ),
            ),
          ),
        );
        final finishPainter = tester
            .widgetList<CustomPaint>(
              find.descendant(
                of: find.byType(AetherSurfaceBox),
                matching: find.byType(CustomPaint),
              ),
            )
            .map((w) => w.painter)
            .whereType<AetherSurfaceFinishPainter>()
            .single;
        expect(finishPainter.fill.a, 1.0);
      },
    );

    testWidgets(
      'renders crisp high-contrast border when contrastLevel >= 0.8 (via OS High Contrast or explicit theme)',
      (tester) async {
        final theme = AetherThemeData();

        // Standard contrast: no border when borderColor is omitted.
        await tester.pumpWidget(
          _mount(
            theme: theme,
            highContrast: false,
            child: const AetherSurfaceBox(
              borderRadius: BorderRadius.all(Radius.circular(12)),
              fill: Color(0xFF1C2028),
              child: SizedBox(width: 120, height: 48),
            ),
          ),
        );
        var decorated = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byType(AetherSurfaceBox),
            matching: find.byType(DecoratedBox),
          ),
        );
        expect((decorated.decoration as BoxDecoration).border, isNull);

        // OS High Contrast active -> contrastLevel becomes 1.0 -> 2px outline border.
        await tester.pumpWidget(
          _mount(
            theme: theme,
            highContrast: true,
            child: const AetherSurfaceBox(
              borderRadius: BorderRadius.all(Radius.circular(12)),
              fill: Color(0xFF1C2028),
              child: SizedBox(width: 120, height: 48),
            ),
          ),
        );
        decorated = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byType(AetherSurfaceBox),
            matching: find.byType(DecoratedBox),
          ),
        );
        final border =
            (decorated.decoration as BoxDecoration).border as Border?;
        expect(border, isNotNull);
        expect(border!.top.width, greaterThanOrEqualTo(2.0));
        expect(border.top.color.a, 1.0);

        // Existing subtle translucent border is strengthened under SurfaceLab too.
        await tester.pumpWidget(
          _mount(
            theme: theme,
            highContrast: true,
            child: AetherSurfaceLab.preset(
              AetherSurfacePreset.subtle,
              child: const AetherSurfaceBox(
                inheritLab: true,
                borderRadius: BorderRadius.all(Radius.circular(12)),
                fill: Color(0xFF1C2028),
                borderColor: Color(0x668C909F),
                borderWidth: 1.0,
                child: SizedBox(width: 120, height: 48),
              ),
            ),
          ),
        );
        final finishPainter = tester
            .widgetList<CustomPaint>(
              find.descendant(
                of: find.byType(AetherSurfaceBox),
                matching: find.byType(CustomPaint),
              ),
            )
            .map((w) => w.painter)
            .whereType<AetherSurfaceFinishPainter>()
            .single;
        expect(finishPainter.borderColor?.a, 1.0);
        expect(finishPainter.borderWidth, greaterThanOrEqualTo(2.0));
      },
    );
  });
}
