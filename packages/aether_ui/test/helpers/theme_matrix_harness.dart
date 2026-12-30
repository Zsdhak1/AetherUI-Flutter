import 'dart:io';

import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Describes a single theme and accessibility configuration for matrix and
/// golden tests.
@immutable
class AetherMatrixConfig {
  const AetherMatrixConfig({
    required this.name,
    this.brightness = Brightness.light,
    this.contrastLevel = 0.0,
    this.highContrast = false,
    this.accessibleNavigation = false,
    this.disableAnimations = false,
    this.textDirection = TextDirection.ltr,
    this.density = AetherDensity.standard,
  });

  final String name;
  final Brightness brightness;
  final double contrastLevel;
  final bool highContrast;
  final bool accessibleNavigation;
  final bool disableAnimations;
  final TextDirection textDirection;
  final AetherDensity density;

  AetherThemeData toAetherThemeData({
    Color seedColor = const Color(0xff2563eb),
  }) => AetherThemeData(
    seedColor: seedColor,
    brightness: brightness,
    contrastLevel: contrastLevel,
    density: density,
    reduceMotion: disableAnimations,
  );
}

/// Core matrix covering brightness, high contrast, accessible navigation,
/// reduced motion, and RTL directionality.
const List<AetherMatrixConfig> kAetherMatrixPresets = [
  AetherMatrixConfig(name: 'light'),
  AetherMatrixConfig(name: 'dark', brightness: Brightness.dark),
  AetherMatrixConfig(
    name: 'high_contrast_light',
    contrastLevel: 1.0,
    highContrast: true,
  ),
  AetherMatrixConfig(
    name: 'high_contrast_dark',
    brightness: Brightness.dark,
    contrastLevel: 1.0,
    highContrast: true,
  ),
  AetherMatrixConfig(name: 'accessible_navigation', accessibleNavigation: true),
  AetherMatrixConfig(name: 'disable_animations', disableAnimations: true),
  AetherMatrixConfig(name: 'rtl', textDirection: TextDirection.rtl),
];

/// Four-up preset used by grouped component golden sheets.
const List<AetherMatrixConfig> kAetherGoldenPresets = [
  AetherMatrixConfig(name: 'Light', disableAnimations: true),
  AetherMatrixConfig(
    name: 'Dark',
    brightness: Brightness.dark,
    disableAnimations: true,
  ),
  AetherMatrixConfig(
    name: 'High Contrast',
    brightness: Brightness.dark,
    contrastLevel: 1.0,
    highContrast: true,
    disableAnimations: true,
  ),
  AetherMatrixConfig(
    name: 'RTL',
    textDirection: TextDirection.rtl,
    disableAnimations: true,
  ),
];

bool _fontsLoaded = false;

/// Loads the bundled AetherRounded and AetherRoundedFilled icon fonts so
/// golden captures render deterministic vector icons instead of missing-glyph
/// tofu boxes.
Future<void> loadAetherTestFonts() async {
  if (_fontsLoaded) return;
  for (final suffix in ['', 'Filled']) {
    final fileName =
        'MaterialSymbolsRounded${suffix.isEmpty ? '' : '-Filled'}-Subset.ttf';
    final file = File('assets/fonts/$fileName');
    final ByteData data;
    if (file.existsSync()) {
      final bytes = await file.readAsBytes();
      data = ByteData.sublistView(bytes);
    } else {
      data = await rootBundle.load('assets/fonts/$fileName');
    }
    for (final family in [
      'AetherRounded$suffix',
      'packages/aether_ui/AetherRounded$suffix',
    ]) {
      final loader = FontLoader(family)..addFont(Future<ByteData>.value(data));
      await loader.load();
    }
  }
  _fontsLoaded = true;
}

/// Wraps [child] in a deterministic [MediaQuery], [Directionality],
/// [MaterialApp], [AetherTheme], [AetherOverlayHost], and optional
/// [AetherShaderScope] Canvas fallback.
Widget buildAetherMatrixHost({
  required AetherMatrixConfig config,
  required Widget child,
  bool forceShaderFallback = true,
  Size size = const Size(800, 600),
  EdgeInsetsGeometry padding = const EdgeInsets.all(16),
}) {
  final themeData = config.toAetherThemeData();
  Widget body = Padding(padding: padding, child: child);
  if (forceShaderFallback) {
    body = AetherShaderScope(forceFallback: true, child: body);
  }
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      devicePixelRatio: 1.0,
      highContrast: config.highContrast,
      accessibleNavigation: config.accessibleNavigation,
      disableAnimations: config.disableAnimations,
    ),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: themeData.toThemeData(),
      builder: (context, appChild) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          size: size,
          devicePixelRatio: 1.0,
          highContrast: config.highContrast,
          accessibleNavigation: config.accessibleNavigation,
          disableAnimations: config.disableAnimations,
        ),
        child: Directionality(
          textDirection: config.textDirection,
          child: AetherTheme(
            data: themeData,
            child: appChild ?? const SizedBox.shrink(),
          ),
        ),
      ),
      home: AetherOverlayHost(
        key: ValueKey('matrix-overlay-${config.name}'),
        child: Material(color: themeData.colors.surface, child: body),
      ),
    ),
  );
}

/// Builds a compact, self-contained matrix cell suitable for placing multiple
/// [AetherMatrixConfig] variants side by side inside a single golden sheet.
Widget buildAetherGoldenCell({
  required AetherMatrixConfig config,
  required Widget child,
  double width = 340,
}) {
  final themeData = config.toAetherThemeData();
  return SizedBox(
    width: width,
    child: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 600),
        devicePixelRatio: 1.0,
        highContrast: config.highContrast,
        accessibleNavigation: config.accessibleNavigation,
        disableAnimations: config.disableAnimations,
      ),
      child: Directionality(
        textDirection: config.textDirection,
        child: AetherShaderScope(
          forceFallback: true,
          child: AetherTheme(
            data: themeData,
            child: AetherOverlayHost(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: themeData.colors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: config.contrastLevel >= 0.8
                        ? themeData.colors.outline
                        : themeData.colors.outlineVariant,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: themeData.colors.onSurface),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          config.name,
                          style: themeData.typography.textTheme.labelMedium
                              ?.copyWith(
                                color: themeData.colors.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        const SizedBox(height: 10),
                        child,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Pumps [widget] under [config] and advances a fixed duration without using
/// [WidgetTester.pumpAndSettle] (safe for looping animations).
Future<void> pumpAetherMatrix(
  WidgetTester tester, {
  required AetherMatrixConfig config,
  required Widget child,
  bool forceShaderFallback = true,
  Size size = const Size(800, 600),
  Duration settleDuration = const Duration(milliseconds: 250),
}) async {
  await tester.pumpWidget(
    buildAetherMatrixHost(
      config: config,
      child: child,
      forceShaderFallback: forceShaderFallback,
      size: size,
    ),
  );
  await tester.pump();
  await tester.pump(settleDuration);
}
