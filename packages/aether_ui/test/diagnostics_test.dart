import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, DiagnosticsNode> _collectProperties(Diagnosticable target) {
  final builder = DiagnosticPropertiesBuilder();
  // ignore: invalid_use_of_protected_member
  target.debugFillProperties(builder);
  return {
    for (final node in builder.properties)
      if (node.name != null) node.name!: node,
  };
}

void main() {
  group('Theme diagnostics', () {
    test('AetherThemeData mixes in Diagnosticable and exposes properties', () {
      final data = AetherThemeData(
        seedColor: const Color(0xFF10B981),
        brightness: Brightness.light,
        variant: DynamicSchemeVariant.fidelity,
        contrastLevel: 0.5,
        density: AetherDensity.compact,
        performance: AetherPerformanceProfile.lowOverhead,
        reduceMotion: true,
        reduceTransparency: true,
      );

      expect(data, isA<Diagnosticable>());
      final props = _collectProperties(data);
      expect(props['seedColor']?.value, const Color(0xFF10B981));
      expect(props['brightness']?.value, Brightness.light);
      expect(props['variant']?.value, DynamicSchemeVariant.fidelity);
      expect(props['contrastLevel']?.value, 0.5);
      expect(props['density']?.value, AetherDensity.compact);
      expect(props['performance']?.value, AetherPerformanceProfile.lowOverhead);
      expect(props['reduceMotion']?.value, isTrue);
      expect(props['reduceTransparency']?.value, isTrue);
      expect(props['layout']?.value, isA<AetherLayoutMetrics>());
    });

    test('AetherTheme exposes data and inputController flag', () {
      final data = AetherThemeData();
      final controller = AetherInputModalityController();
      addTearDown(controller.dispose);

      final widget = AetherTheme(
        data: data,
        inputController: controller,
        child: const SizedBox.shrink(),
      );

      final props = _collectProperties(widget);
      expect(props['data']?.value, same(data));
      expect(props['inputController']?.value, isTrue);
    });

    test('AetherThemeScope exposes configured overrides', () {
      const scope = AetherThemeScope(
        colorMode: AetherColorMode.light,
        density: AetherDensity.touch,
        reduceMotion: true,
        child: SizedBox.shrink(),
      );

      final props = _collectProperties(scope);
      expect(props['colorMode']?.value, AetherColorMode.light);
      expect(props['density']?.value, AetherDensity.touch);
      expect(props['reduceMotion']?.value, isTrue);
      expect(props['accentSeed']?.value, isNull);
    });
  });

  group('Core widget diagnostics', () {
    test('AetherButton exposes variant, tone, size, loading, and enabled', () {
      void handlePress() {}
      final enabledButton = AetherButton(
        label: 'Save',
        onPressed: handlePress,
        variant: AetherButtonVariant.outlined,
        tone: AetherTone.success,
        size: AetherControlSize.large,
        pill: false,
      );

      final enabledProps = _collectProperties(enabledButton);
      expect(enabledProps['label']?.value, 'Save');
      expect(enabledProps['variant']?.value, AetherButtonVariant.outlined);
      expect(enabledProps['tone']?.value, AetherTone.success);
      expect(enabledProps['size']?.value, AetherControlSize.large);
      expect(enabledProps['loading']?.value, isFalse);
      expect(enabledProps['enabled']?.value, isTrue);
      expect(enabledProps['pill']?.value, isFalse);
      expect(enabledProps.containsKey('onPressed'), isFalse);

      const loadingButton = AetherButton(
        label: 'Saving',
        onPressed: null,
        loading: true,
      );
      final loadingProps = _collectProperties(loadingButton);
      expect(loadingProps['loading']?.value, isTrue);
      expect(loadingProps['enabled']?.value, isFalse);
    });

    test('controls expose key diagnostic properties without closures', () {
      final slider = AetherSlider(
        value: 0.4,
        min: 0,
        max: 10,
        divisions: 5,
        onChanged: (_) {},
      );
      final sliderProps = _collectProperties(slider);
      expect(sliderProps['value']?.value, 0.4);
      expect(sliderProps['max']?.value, 10);
      expect(sliderProps['divisions']?.value, 5);
      expect(sliderProps['enabled']?.value, isTrue);
      expect(sliderProps.containsKey('onChanged'), isFalse);

      const textField = AetherTextField(
        label: 'API Key',
        password: true,
        readOnly: true,
        invalid: true,
      );
      final fieldProps = _collectProperties(textField);
      expect(fieldProps['label']?.value, 'API Key');
      expect(fieldProps['password']?.value, isTrue);
      expect(fieldProps['readOnly']?.value, isTrue);
      expect(fieldProps['invalid']?.value, isTrue);
    });

    test('core, navigation, and overlay widgets expose diagnostics', () {
      const text = AetherText(
        'Status',
        role: AetherTypeRole.titleSmall,
        emphasized: true,
        copyable: true,
      );
      final textProps = _collectProperties(text);
      expect(textProps['data']?.value, 'Status');
      expect(textProps['role']?.value, AetherTypeRole.titleSmall);
      expect(textProps['emphasized']?.value, isTrue);
      expect(textProps['copyable']?.value, isTrue);

      const appBar = AetherTopAppBar(
        title: 'Workspace',
        variant: AetherTopAppBarVariant.medium,
        scrolledUnder: true,
      );
      final barProps = _collectProperties(appBar);
      expect(barProps['title']?.value, 'Workspace');
      expect(barProps['variant']?.value, AetherTopAppBarVariant.medium);
      expect(barProps['scrolledUnder']?.value, isTrue);

      const tooltip = AetherTooltip(
        message: 'Copy link',
        shortcut: 'Ctrl+C',
        placement: AetherTooltipPlacement.bottom,
        child: SizedBox.shrink(),
      );
      final tipProps = _collectProperties(tooltip);
      expect(tipProps['message']?.value, 'Copy link');
      expect(tipProps['shortcut']?.value, 'Ctrl+C');
      expect(tipProps['placement']?.value, AetherTooltipPlacement.bottom);

      const overlayHost = AetherOverlayHost(
        toastAlignTop: true,
        child: SizedBox.shrink(),
      );
      final hostProps = _collectProperties(overlayHost);
      expect(hostProps['toastAlignTop']?.value, isTrue);
      expect(hostProps['toastAlignRight']?.value, isTrue);
    });
  });
}
