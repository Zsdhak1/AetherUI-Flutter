import 'package:aether_ui/aether_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget capture(void Function(AetherThemeData) read) => Builder(
  builder: (context) {
    read(AetherTheme.of(context));
    return const SizedBox.shrink();
  },
);

void main() {
  test('Material bridge survives layout and input-only changes', () {
    final data = AetherThemeData();
    final theme = data.toThemeData();
    expect(
      data
          .copyWith(
            layout: const AetherLayoutMetrics(width: 1280),
            modality: AetherInputModality.pen,
          )
          .toThemeData(),
      same(theme),
    );
    expect(data.copyWith(reduceMotion: true).toThemeData(), isNot(same(theme)));
    expect(
      data.copyWith(density: AetherDensity.compact).toThemeData(),
      isNot(same(theme)),
    );
  });
  testWidgets('nested overrides, object reuse and reset', (tester) async {
    final root = AetherThemeData(variant: DynamicSchemeVariant.fidelity);
    late AetherThemeData effectiveRoot, outer, inner, leaf;
    Widget tree(bool override) => AetherTheme(
      data: root,
      child: Builder(
        builder: (context) {
          effectiveRoot = AetherTheme.of(context);
          return AetherThemeScope(
            density: override ? AetherDensity.compact : null,
            child: Builder(
              builder: (context) {
                outer = AetherTheme.of(context);
                return AetherThemeScope(
                  colorMode: override ? AetherColorMode.light : null,
                  accentSeed: override ? Colors.red : null,
                  contrastLevel: override ? 0.5 : null,
                  child: Builder(
                    builder: (context) {
                      inner = AetherTheme.of(context);
                      return AetherThemeScope(
                        child: capture((data) => leaf = data),
                      );
                    },
                  ),
                );
              },
            ),
          );
        },
      ),
    );
    await tester.pumpWidget(tree(true));
    expect(outer.colors, same(root.colors));
    expect(outer.density, AetherDensity.compact);
    expect(inner.metrics, same(outer.metrics));
    expect(inner.typography, same(root.typography));
    expect(inner.motion, same(root.motion));
    expect(inner.variant, root.variant);
    expect(inner.brightness, Brightness.light);
    expect(inner.seedColor, Colors.red);
    expect(inner.contrastLevel, .5);
    expect(inner.colors, isNot(same(root.colors)));
    expect(leaf, same(inner));
    await tester.pumpWidget(tree(false));
    expect(leaf, same(effectiveRoot));
    expect(leaf.colors, same(root.colors));
    expect(leaf.metrics, same(root.metrics));
  });

  testWidgets('metrics update does not rebuild colors subscriber', (
    tester,
  ) async {
    var colors = 0, metrics = 0;
    final child = Row(
      textDirection: TextDirection.ltr,
      children: [
        Builder(
          builder: (context) {
            AetherTheme.colorsOf(context);
            colors++;
            return const SizedBox.shrink();
          },
        ),
        Builder(
          builder: (context) {
            AetherTheme.metricsOf(context);
            metrics++;
            return const SizedBox.shrink();
          },
        ),
      ],
    );
    Widget tree(AetherThemeData data) => AetherTheme(
      data: data,
      child: AetherThemeScope(child: child),
    );
    final data = AetherThemeData();
    await tester.pumpWidget(tree(data));
    await tester.pumpWidget(tree(data.copyWith(density: AetherDensity.touch)));
    expect((colors, metrics), (1, 2));
    await tester.pumpWidget(
      tree(
        data.copyWith(density: AetherDensity.touch, seedColor: Colors.green),
      ),
    );
    expect((colors, metrics), (2, 2));
    await tester.pumpWidget(
      tree(
        data.copyWith(
          density: AetherDensity.touch,
          seedColor: Colors.green,
          modality: AetherInputModality.touch,
        ),
      ),
    );
    expect((colors, metrics), (2, 2));
  });

  testWidgets('explicit system follows platform inside fixed parent', (
    tester,
  ) async {
    late AetherThemeData resolved;
    final child = AetherTheme(
      data: AetherThemeData(),
      child: AetherThemeScope(
        colorMode: AetherColorMode.system,
        child: capture((data) => resolved = data),
      ),
    );
    for (final mode in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            platformBrightness: mode,
            size: const Size(900, 600),
            devicePixelRatio: 1.5,
            disableAnimations: true,
          ),
          child: child,
        ),
      );
      expect(resolved.brightness, mode);
      expect(resolved.motion.reduceMotion, isTrue);
      expect(resolved.layout.sizeClass, AetherWindowSizeClass.expanded);
      expect(resolved.layout.hairline, closeTo(4 / 3, .001));
    }
  });

  testWidgets('Material boundary has effective extensions and typography', (
    tester,
  ) async {
    await tester.pumpWidget(
      AetherTheme(
        data: AetherThemeData(),
        child: AetherThemeScope(
          accentSeed: Colors.red,
          density: AetherDensity.touch,
          child: Builder(
            builder: (context) {
              final m = Theme.of(context), a = AetherTheme.of(context);
              expect(m.useMaterial3, isTrue);
              expect(m.colorScheme, a.colors.scheme);
              expect(m.textTheme.labelLarge!.fontSize, 13.5);
              expect(m.extension<AetherMetrics>(), same(a.metrics));
              expect(
                m.extension<AetherSemanticColors>(),
                same(a.colors.semantic),
              );
              expect(m.extension<AetherMotionTokens>(), same(a.motion));
              expect(m.extension<AetherElevationTokens>(), same(a.elevation));
              expect(m.extension<AetherShapeTokens>(), same(a.shapes));
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
  });

  testWidgets(
    'AetherTheme.maybeOf returns null outside theme and data inside',
    (tester) async {
      AetherThemeData? outside;
      AetherThemeData? inside;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(
            builder: (ctx) {
              outside = AetherTheme.maybeOf(ctx);
              return AetherTheme(
                data: AetherThemeData(brightness: Brightness.light),
                child: Builder(
                  builder: (inner) {
                    inside = AetherTheme.maybeOf(inner);
                    return const SizedBox.shrink();
                  },
                ),
              );
            },
          ),
        ),
      );
      expect(outside, isNull);
      expect(inside?.brightness, Brightness.light);
    },
  );

  testWidgets('HUD preset and scoped performance overrides', (tester) async {
    final hud = AetherThemeData.hud();
    expect(hud.brightness, Brightness.dark);
    expect(hud.density, AetherDensity.compact);
    expect(hud.motion.reduceMotion, isTrue);
    expect(hud.accessibility.reduceTransparency, isTrue);
    expect(hud.performance, AetherPerformanceProfile.lowOverhead);
    expect(hud.performance.isLowOverhead, isTrue);
    expect(hud.performance.forceShaderFallback, isTrue);
    expect(hud.performance.dynamicLiftEnabled, isFalse);
    expect(hud.performance.decorativeMotionEnabled, isFalse);

    final std = AetherThemeData();
    expect(
      std
          .copyWith(performance: AetherPerformanceProfile.lowOverhead)
          .toThemeData(),
      same(std.toThemeData()),
    );

    var colorsBuilds = 0, perfBuilds = 0;
    late AetherPerformanceProfile scopedPerf;
    late bool scopedReduceMotion, scopedReduceTransparency;
    final subscribers = Row(
      textDirection: TextDirection.ltr,
      children: [
        Builder(
          builder: (ctx) {
            AetherTheme.colorsOf(ctx);
            colorsBuilds++;
            return const SizedBox.shrink();
          },
        ),
        Builder(
          builder: (ctx) {
            AetherTheme.performanceOf(ctx);
            perfBuilds++;
            return const SizedBox.shrink();
          },
        ),
      ],
    );
    Widget buildTree(
      AetherPerformanceProfile rootPerf, {
      bool override = false,
    }) => AetherTheme(
      data: AetherThemeData(performance: rootPerf),
      child: Row(
        textDirection: TextDirection.ltr,
        children: [
          subscribers,
          AetherThemeScope(
            performance: override ? AetherPerformanceProfile.lowOverhead : null,
            reduceMotion: override ? true : null,
            reduceTransparency: override ? true : null,
            child: Builder(
              builder: (ctx) {
                scopedPerf = AetherTheme.performanceOf(ctx);
                scopedReduceMotion = AetherTheme.motionOf(ctx).reduceMotion;
                scopedReduceTransparency = AetherTheme.accessibilityOf(ctx)
                    .reduceTransparency;
                return const SizedBox.shrink();
              },
            ),
          ),
        ],
      ),
    );

    await tester.pumpWidget(buildTree(AetherPerformanceProfile.standard));
    expect((colorsBuilds, perfBuilds), (1, 1));
    expect(scopedPerf, AetherPerformanceProfile.standard);
    expect(scopedReduceMotion, isFalse);
    expect(scopedReduceTransparency, isFalse);

    await tester.pumpWidget(buildTree(AetherPerformanceProfile.lowOverhead));
    expect((colorsBuilds, perfBuilds), (1, 2));
    expect(scopedPerf, AetherPerformanceProfile.lowOverhead);

    await tester.pumpWidget(
      buildTree(AetherPerformanceProfile.standard, override: true),
    );
    expect(scopedPerf, AetherPerformanceProfile.lowOverhead);
    expect(scopedReduceMotion, isTrue);
    expect(scopedReduceTransparency, isTrue);

    await tester.pumpWidget(buildTree(AetherPerformanceProfile.standard));
    expect(scopedPerf, AetherPerformanceProfile.standard);
    expect(scopedReduceMotion, isFalse);
    expect(scopedReduceTransparency, isFalse);
  });

  test('AetherThemeData implements value equality and hashCode', () {
    final a = AetherThemeData();
    final b = AetherThemeData();
    expect(a, equals(b));
    expect(a.hashCode, equals(b.hashCode));

    final hudA = AetherThemeData.hud();
    final hudB = AetherThemeData.hud();
    expect(hudA, equals(hudB));
    expect(hudA.hashCode, equals(hudB.hashCode));

    final customA = AetherThemeData(
      seedColor: const Color(0xff10b981),
      brightness: Brightness.light,
      variant: DynamicSchemeVariant.fidelity,
      contrastLevel: 0.85,
      density: AetherDensity.compact,
      reduceMotion: true,
      reduceTransparency: true,
      pauseAnimationsWhenHidden: false,
      performance: AetherPerformanceProfile.lowOverhead,
      modality: AetherInputModality.touch,
      layout: const AetherLayoutMetrics(
        width: 1280,
        dpr: 2,
        safeAreaBottom: 16,
        keyboardHeight: 240,
      ),
      typography: AetherTypography(TargetPlatform.linux),
    );
    final customB = AetherThemeData(
      seedColor: const Color(0xff10b981),
      brightness: Brightness.light,
      variant: DynamicSchemeVariant.fidelity,
      contrastLevel: 0.85,
      density: AetherDensity.compact,
      reduceMotion: true,
      reduceTransparency: true,
      pauseAnimationsWhenHidden: false,
      performance: AetherPerformanceProfile.lowOverhead,
      modality: AetherInputModality.touch,
      layout: const AetherLayoutMetrics(
        width: 1280,
        dpr: 2,
        safeAreaBottom: 16,
        keyboardHeight: 240,
      ),
      typography: AetherTypography(TargetPlatform.linux),
    );
    expect(customA, equals(customB));
    expect(customA.hashCode, equals(customB.hashCode));

    expect(a == a.copyWith(seedColor: Colors.red), isFalse);
    expect(a == a.copyWith(brightness: Brightness.light), isFalse);
    expect(a == a.copyWith(variant: DynamicSchemeVariant.neutral), isFalse);
    expect(a == a.copyWith(contrastLevel: 0.5), isFalse);
    expect(a == a.copyWith(density: AetherDensity.compact), isFalse);
    expect(a == a.copyWith(reduceMotion: true), isFalse);
    expect(a == a.copyWith(reduceTransparency: true), isFalse);
    expect(a == a.copyWith(pauseAnimationsWhenHidden: false), isFalse);
    expect(
      a == a.copyWith(performance: AetherPerformanceProfile.lowOverhead),
      isFalse,
    );
    expect(a == a.copyWith(modality: AetherInputModality.touch), isFalse);
    expect(
      a == a.copyWith(layout: const AetherLayoutMetrics(width: 800)),
      isFalse,
    );
    expect(
      a ==
          a.copyWith(
            typography: AetherTypography(
              a.typography.platform == TargetPlatform.macOS
                  ? TargetPlatform.linux
                  : TargetPlatform.macOS,
            ),
          ),
      isFalse,
    );
  });

  testWidgets('identical AetherThemeData rebuild does not notify dependents', (
    tester,
  ) async {
    var fullBuilds = 0;
    var colorsBuilds = 0;
    final child = Row(
      textDirection: TextDirection.ltr,
      children: [
        Builder(
          builder: (context) {
            AetherTheme.of(context);
            fullBuilds++;
            return const SizedBox.shrink();
          },
        ),
        Builder(
          builder: (context) {
            AetherTheme.colorsOf(context);
            colorsBuilds++;
            return const SizedBox.shrink();
          },
        ),
      ],
    );

    await tester.pumpWidget(AetherTheme(data: AetherThemeData(), child: child));
    expect((fullBuilds, colorsBuilds), (1, 1));

    await tester.pumpWidget(AetherTheme(data: AetherThemeData(), child: child));
    expect((fullBuilds, colorsBuilds), (1, 1));
  });

  testWidgets(
    'hairlineOf and physicalHairlineOf only rebuild when dpr changes',
    (tester) async {
      var hairlineBuilds = 0;
      var physicalBuilds = 0;
      var layoutBuilds = 0;
      late double lastHairline;
      late double lastPhysical;

      final child = Row(
        textDirection: TextDirection.ltr,
        children: [
          Builder(
            builder: (context) {
              lastHairline = AetherTheme.hairlineOf(context);
              hairlineBuilds++;
              return const SizedBox.shrink();
            },
          ),
          Builder(
            builder: (context) {
              lastPhysical = AetherTheme.physicalHairlineOf(context);
              physicalBuilds++;
              return const SizedBox.shrink();
            },
          ),
          Builder(
            builder: (context) {
              AetherTheme.layoutOf(context);
              layoutBuilds++;
              return const SizedBox.shrink();
            },
          ),
        ],
      );

      Widget tree(AetherLayoutMetrics layout) => RawView(
        view: tester.view,
        child: AetherTheme(
          data: AetherThemeData(layout: layout),
          child: child,
        ),
      );

      await tester.pumpWidget(
        tree(const AetherLayoutMetrics(width: 800, dpr: 1.5)),
        wrapWithView: false,
      );
      expect((hairlineBuilds, physicalBuilds, layoutBuilds), (1, 1, 1));
      expect(lastHairline, closeTo(4 / 3, 1e-6));
      expect(lastPhysical, closeTo(2 / 3, 1e-6));

      // Changing width, safeAreaBottom, and keyboardHeight with unchanged dpr
      // must not rebuild hairlineOf or physicalHairlineOf dependents.
      await tester.pumpWidget(
        tree(
          const AetherLayoutMetrics(
            width: 1200,
            dpr: 1.5,
            safeAreaBottom: 34,
            keyboardHeight: 320,
          ),
        ),
        wrapWithView: false,
      );
      expect((hairlineBuilds, physicalBuilds, layoutBuilds), (1, 1, 2));

      // Changing dpr must rebuild both hairlineOf and physicalHairlineOf.
      await tester.pumpWidget(
        tree(
          const AetherLayoutMetrics(
            width: 1200,
            dpr: 2.0,
            safeAreaBottom: 34,
            keyboardHeight: 320,
          ),
        ),
        wrapWithView: false,
      );
      expect((hairlineBuilds, physicalBuilds, layoutBuilds), (2, 2, 3));
      expect(lastHairline, closeTo(1.0, 1e-6));
      expect(lastPhysical, closeTo(0.5, 1e-6));
    },
  );

  testWidgets('contrastOf ignores layout, modality, and density updates', (
    tester,
  ) async {
    var contrastBuilds = 0;
    late double lastContrast;

    final child = Builder(
      builder: (context) {
        lastContrast = AetherTheme.contrastOf(context);
        contrastBuilds++;
        return const SizedBox.shrink();
      },
    );

    Widget tree(AetherThemeData data) => AetherTheme(data: data, child: child);

    final base = AetherThemeData();
    await tester.pumpWidget(tree(base));
    expect(contrastBuilds, 1);
    expect(lastContrast, 0.0);

    await tester.pumpWidget(
      tree(
        base.copyWith(
          layout: const AetherLayoutMetrics(
            width: 1440,
            dpr: 2.0,
            keyboardHeight: 280,
          ),
          modality: AetherInputModality.touch,
          density: AetherDensity.compact,
        ),
      ),
    );
    expect(contrastBuilds, 1);
    expect(lastContrast, 0.0);

    await tester.pumpWidget(tree(base.copyWith(contrastLevel: 0.9)));
    expect(contrastBuilds, 2);
    expect(lastContrast, 0.9);
  });

  testWidgets(
    'MediaQuery resize and keyboard frames do not rebuild hairline or contrast subscribers',
    (tester) async {
      var hairlineBuilds = 0;
      var physicalBuilds = 0;
      var contrastBuilds = 0;
      var layoutBuilds = 0;
      late double lastHairline;

      final child = AetherTheme(
        data: AetherThemeData(),
        child: Row(
          textDirection: TextDirection.ltr,
          children: [
            Builder(
              builder: (context) {
                lastHairline = AetherTheme.hairlineOf(context);
                hairlineBuilds++;
                return const SizedBox.shrink();
              },
            ),
            Builder(
              builder: (context) {
                AetherTheme.physicalHairlineOf(context);
                physicalBuilds++;
                return const SizedBox.shrink();
              },
            ),
            Builder(
              builder: (context) {
                AetherTheme.contrastOf(context);
                contrastBuilds++;
                return const SizedBox.shrink();
              },
            ),
            Builder(
              builder: (context) {
                AetherTheme.layoutOf(context);
                layoutBuilds++;
                return const SizedBox.shrink();
              },
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(900, 700),
            devicePixelRatio: 2.0,
          ),
          child: child,
        ),
      );
      expect(
        (hairlineBuilds, physicalBuilds, contrastBuilds, layoutBuilds),
        (1, 1, 1, 1),
      );
      expect(lastHairline, closeTo(1.0, 1e-6));

      // Simulate desktop window resize + mobile keyboard animation frames.
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(1024, 700),
            devicePixelRatio: 2.0,
            viewPadding: EdgeInsets.only(bottom: 24),
            viewInsets: EdgeInsets.only(bottom: 260),
          ),
          child: child,
        ),
      );
      expect(
        (hairlineBuilds, physicalBuilds, contrastBuilds, layoutBuilds),
        (1, 1, 1, 2),
      );

      // Moving to a different DPI display rebuilds hairline subscribers.
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(1024, 700),
            devicePixelRatio: 1.5,
            viewPadding: EdgeInsets.only(bottom: 24),
            viewInsets: EdgeInsets.only(bottom: 260),
          ),
          child: child,
        ),
      );
      expect(
        (hairlineBuilds, physicalBuilds, contrastBuilds, layoutBuilds),
        (2, 2, 1, 3),
      );
      expect(lastHairline, closeTo(4 / 3, 1e-6));
    },
  );

  testWidgets(
    'AetherTheme.inputOf throws descriptive FlutterError when absent',
    (tester) async {
      late BuildContext bareContext;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            bareContext = context;
            return const SizedBox.shrink();
          },
        ),
      );
      expect(AetherTheme.maybeInputOf(bareContext), isNull);
      expect(
        () => AetherTheme.inputOf(bareContext),
        throwsA(
          isA<FlutterError>().having(
            (e) => e.message,
            'message',
            allOf(contains('AetherTheme'), contains('maybeInputOf')),
          ),
        ),
      );

      late AetherInputModalityController input;
      late AetherInputModalityController? maybeInput;
      await tester.pumpWidget(
        AetherTheme(
          data: AetherThemeData(),
          child: Builder(
            builder: (context) {
              input = AetherTheme.inputOf(context);
              maybeInput = AetherTheme.maybeInputOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(maybeInput, same(input));
    },
  );

  testWidgets(
    'AetherToastManager.maybeOf returns null and of throws FlutterError when absent',
    (tester) async {
      late BuildContext bareContext;
      await tester.pumpWidget(
        MaterialApp(
          home: AetherTheme(
            data: AetherThemeData(),
            child: Builder(
              builder: (context) {
                bareContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(AetherToastManager.maybeOf(bareContext), isNull);
      expect(
        () => AetherToastManager.of(bareContext),
        throwsA(
          isA<FlutterError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('AetherToastManager'),
              contains('AetherOverlayHost'),
              contains('maybeOf'),
            ),
          ),
        ),
      );

      late AetherToastQueue? maybeQueue;
      late AetherToastQueue queue;
      await tester.pumpWidget(
        MaterialApp(
          home: AetherTheme(
            data: AetherThemeData(),
            child: AetherOverlayHost(
              child: Builder(
                builder: (context) {
                  maybeQueue = AetherToastManager.maybeOf(context);
                  queue = AetherToastManager.of(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );
      expect(maybeQueue, isNotNull);
      expect(maybeQueue, same(queue));
    },
  );

  test('AetherThemeData font convenience parameters and Material cache invalidation', () {
    final data = AetherThemeData(
      fontFamily: 'MiSans',
      monoFontFamily: 'JetBrains Mono',
      fontFamilyFallback: const ['PingFang SC', 'sans-serif'],
    );
    expect(data.typography.fontFamily, 'MiSans');
    expect(data.typography.monoFontFamily, 'JetBrains Mono');
    expect(data.typography.fontFamilyFallback, ['PingFang SC', 'sans-serif']);

    final material = data.toThemeData();
    expect(material.textTheme.bodyMedium!.fontFamily, 'MiSans');
    expect(material.textTheme.bodyMedium!.fontFamilyFallback, [
      'PingFang SC',
      'sans-serif',
    ]);

    // No-op font override returns the same instance and preserves ThemeData.
    expect(data.copyWith(fontFamily: 'MiSans'), same(data));
    expect(
      data
          .copyWith(
            layout: const AetherLayoutMetrics(width: 1440),
            modality: AetherInputModality.touch,
          )
          .toThemeData(),
      same(material),
    );

    // Typography changes invalidate cached Material ThemeData.
    final updatedByParam = data.copyWith(fontFamily: 'Inter');
    expect(updatedByParam.toThemeData(), isNot(same(material)));
    expect(
      updatedByParam.toThemeData().textTheme.bodyMedium!.fontFamily,
      'Inter',
    );
    expect(updatedByParam.typography.monoFontFamily, 'JetBrains Mono');

    final updatedByTypography = data.copyWith(
      typography: const AetherTypography(
        TargetPlatform.macOS,
        fontFamily: 'SF Pro Text',
      ),
    );
    expect(updatedByTypography.toThemeData(), isNot(same(material)));
    expect(
      updatedByTypography.toThemeData().textTheme.bodyMedium!.fontFamily,
      'SF Pro Text',
    );

    final hud = AetherThemeData.hud(
      fontFamily: 'MiSans',
      monoFontFamily: 'JetBrains Mono',
      fontFamilyFallback: const ['Noto Sans CJK SC'],
    );
    expect(hud.density, AetherDensity.compact);
    expect(hud.performance, AetherPerformanceProfile.lowOverhead);
    expect(hud.typography.fontFamily, 'MiSans');
    expect(hud.typography.monoFontFamily, 'JetBrains Mono');
    expect(hud.typography.fontFamilyFallback, ['Noto Sans CJK SC']);
  });

  testWidgets(
    'typography updates in AetherTheme and AetherThemeScope only rebuild typographyOf dependents',
    (tester) async {
      var colorsBuilds = 0;
      var metricsBuilds = 0;
      var typographyBuilds = 0;
      late AetherTypography observedTypography;
      late String? observedMaterialFont;

      final child = Row(
        textDirection: TextDirection.ltr,
        children: [
          Builder(
            builder: (context) {
              AetherTheme.colorsOf(context);
              colorsBuilds++;
              return const SizedBox.shrink();
            },
          ),
          Builder(
            builder: (context) {
              AetherTheme.metricsOf(context);
              metricsBuilds++;
              return const SizedBox.shrink();
            },
          ),
          Builder(
            builder: (context) {
              observedTypography = AetherTheme.typographyOf(context);
              observedMaterialFont = Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.fontFamily;
              typographyBuilds++;
              return const SizedBox.shrink();
            },
          ),
        ],
      );

      Widget tree({
        required AetherThemeData rootData,
        AetherTypography? scopedTypography,
      }) => AetherTheme(
        data: rootData,
        child: AetherThemeScope(typography: scopedTypography, child: child),
      );

      final base = AetherThemeData(fontFamily: 'MiSans');
      await tester.pumpWidget(tree(rootData: base));
      expect((colorsBuilds, metricsBuilds, typographyBuilds), (1, 1, 1));
      expect(observedTypography.fontFamily, 'MiSans');
      expect(observedMaterialFont, 'MiSans');

      // Updating root typography only rebuilds typographyOf dependents.
      final rootUpdated = base.copyWith(fontFamily: 'Inter');
      await tester.pumpWidget(tree(rootData: rootUpdated));
      expect((colorsBuilds, metricsBuilds, typographyBuilds), (1, 1, 2));
      expect(observedTypography.fontFamily, 'Inter');
      expect(observedMaterialFont, 'Inter');

      // Overriding via AetherThemeScope only rebuilds typographyOf dependents.
      const scoped = AetherTypography(
        TargetPlatform.macOS,
        fontFamily: 'IBM Plex Sans',
        monoFontFamily: 'JetBrains Mono',
      );
      await tester.pumpWidget(
        tree(rootData: rootUpdated, scopedTypography: scoped),
      );
      expect((colorsBuilds, metricsBuilds, typographyBuilds), (1, 1, 3));
      expect(observedTypography, equals(scoped));
      expect(observedMaterialFont, 'IBM Plex Sans');

      // Resetting AetherThemeScope typography to null inherits root again.
      await tester.pumpWidget(tree(rootData: rootUpdated));
      expect((colorsBuilds, metricsBuilds, typographyBuilds), (1, 1, 4));
      expect(observedTypography.fontFamily, 'Inter');
      expect(observedMaterialFont, 'Inter');
    },
  );

  testWidgets(
    'AetherText inherits custom brand and monospace fonts from AetherTheme and AetherThemeScope',
    (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AetherTheme(
            data: AetherThemeData(
              fontFamily: 'MiSans',
              monoFontFamily: 'JetBrains Mono',
              fontFamilyFallback: const ['PingFang SC', 'sans-serif'],
            ),
            child: Column(
              children: [
                const AetherText('Body sample'),
                const AetherText('Mono sample', role: AetherTypeRole.monoBody),
                AetherThemeScope(
                  typography: const AetherTypography(
                    TargetPlatform.macOS,
                    fontFamily: 'IBM Plex Sans',
                  ),
                  child: const AetherText('Scoped sample'),
                ),
              ],
            ),
          ),
        ),
      );

      final bodyText = tester.widget<Text>(find.text('Body sample'));
      expect(bodyText.style!.fontFamily, 'MiSans');
      expect(bodyText.style!.fontFamilyFallback, ['PingFang SC', 'sans-serif']);

      final monoText = tester.widget<Text>(find.text('Mono sample'));
      expect(monoText.style!.fontFamily, 'JetBrains Mono');

      final scopedText = tester.widget<Text>(find.text('Scoped sample'));
      expect(scopedText.style!.fontFamily, 'IBM Plex Sans');
      expect(scopedText.style!.fontFamilyFallback, [
        '.AppleSystemUIFont',
        'SF Pro Text',
        'PingFang SC',
        'Helvetica Neue',
        'sans-serif',
      ]);
    },
  );
}
