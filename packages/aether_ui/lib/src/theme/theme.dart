import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../color/palette.dart';
import '../color/palette_engine.dart';
import '../input/modality.dart';
import '../input/modality_controller.dart';
import '../tokens/elevation.dart';
import '../tokens/geometry.dart';
import '../tokens/motion.dart';
import '../tokens/typography.dart';

/// Granular theme slices used by [AetherTheme] to limit widget rebuilds.
enum AetherThemeAspect {
  /// Palette and color scheme tokens.
  colors,

  /// Density and spacing metrics.
  metrics,

  /// Typography scale and font families.
  typography,

  /// Corner radius and shape tokens.
  shapes,

  /// Elevation and shadow tokens.
  elevation,

  /// Motion, spring, and reduced-motion tokens.
  motion,

  /// Accessibility flags such as reduced motion and transparency.
  accessibility,

  /// Active input modality (mouse, touch, pen, or keyboard).
  modality,

  /// Viewport width, device pixel ratio, and inset metrics.
  layout,

  /// Performance profile governing shaders and decorative motion.
  performance,
}

/// Color brightness preference for [AetherThemeScope].
enum AetherColorMode {
  /// Follow the platform brightness reported by the environment.
  system,

  /// Force light brightness.
  light,

  /// Force dark brightness.
  dark,
}

/// Performance tier controlling shader usage and decorative motion.
enum AetherPerformanceProfile {
  /// Full visual fidelity with shaders, dynamic lift, and hover motion.
  standard,

  /// Low-overhead mode favoring Canvas fallbacks and reduced visual effects.
  lowOverhead;

  /// Whether this profile uses low-overhead rendering.
  bool get isLowOverhead => this == lowOverhead;

  /// Whether runtime fragment shaders should fall back to Canvas painters.
  bool get forceShaderFallback => this == lowOverhead;

  /// Whether dynamic elevation lift on hover is enabled.
  bool get dynamicLiftEnabled => this != lowOverhead;

  /// Whether decorative hover and ambient motion effects are enabled.
  bool get decorativeMotionEnabled => this != lowOverhead;
}

/// Accessibility preferences exposed by [AetherThemeData].
typedef AetherAccessibility = ({bool reduceMotion, bool reduceTransparency});

/// Immutable configuration bundle for an Aether UI theme.
@immutable
final class AetherThemeData with Diagnosticable {
  /// Creates an [AetherThemeData] from a seed color, brightness, and tokens.
  factory AetherThemeData({
    Color seedColor = const Color(0xff2563eb),
    Brightness brightness = Brightness.dark,
    DynamicSchemeVariant variant = DynamicSchemeVariant.tonalSpot,
    double contrastLevel = 0,
    AetherDensity density = AetherDensity.standard,
    bool reduceMotion = false,
    bool reduceTransparency = false,
    bool pauseAnimationsWhenHidden = true,
    AetherPerformanceProfile performance = AetherPerformanceProfile.standard,
    AetherInputModality modality = AetherInputModality.mouse,
    AetherLayoutMetrics layout = const AetherLayoutMetrics(width: 0),
    AetherTypography? typography,
  }) {
    final contrast = contrastLevel.clamp(0.0, 1.0);
    return AetherThemeData._(
      seedColor,
      variant,
      contrast,
      AetherPaletteEngine.shared.generate(
        seedColor: seedColor,
        brightness: brightness,
        variant: variant,
        contrastLevel: contrast,
      ),
      AetherMetrics(density),
      typography ?? _typography[defaultTargetPlatform]!,
      _elevation(brightness),
      _motion(reduceMotion, pauseAnimationsWhenHidden),
      (reduceMotion: reduceMotion, reduceTransparency: reduceTransparency),
      performance,
      modality,
      layout,
    );
  }

  /// Low-overhead preset tailored for thermally constrained HUD / real-time
  /// video clients: compact density, reduced motion and transparency, Canvas
  /// shader fallback, and no dynamic lift or decorative hover motion.
  factory AetherThemeData.hud({
    Color seedColor = const Color(0xff2563eb),
    Brightness brightness = Brightness.dark,
    DynamicSchemeVariant variant = DynamicSchemeVariant.tonalSpot,
    double contrastLevel = 0,
    AetherDensity density = AetherDensity.compact,
    bool reduceMotion = true,
    bool reduceTransparency = true,
    bool pauseAnimationsWhenHidden = true,
    AetherPerformanceProfile performance = AetherPerformanceProfile.lowOverhead,
    AetherInputModality modality = AetherInputModality.mouse,
    AetherLayoutMetrics layout = const AetherLayoutMetrics(width: 0),
    AetherTypography? typography,
  }) => AetherThemeData(
    seedColor: seedColor,
    brightness: brightness,
    variant: variant,
    contrastLevel: contrastLevel,
    density: density,
    reduceMotion: reduceMotion,
    reduceTransparency: reduceTransparency,
    pauseAnimationsWhenHidden: pauseAnimationsWhenHidden,
    performance: performance,
    modality: modality,
    layout: layout,
    typography: typography,
  );
  AetherThemeData._(
    this.seedColor,
    this.variant,
    this.contrastLevel,
    this.colors,
    this.metrics,
    this.typography,
    this.elevation,
    this.motion,
    this.accessibility,
    this.performance,
    this.modality,
    this.layout, {
    ThemeData? material,
  }) : _inheritedMaterial = material;
  static final _typography = {
    for (final p in TargetPlatform.values) p: AetherTypography(p),
  };
  static AetherElevationTokens _elevation(Brightness b) => b == Brightness.dark
      ? const AetherElevationTokens(Brightness.dark)
      : const AetherElevationTokens(Brightness.light);
  static AetherMotionTokens _motion(bool reduce, bool pause) =>
      switch ((reduce, pause)) {
        (false, true) => const AetherMotionTokens(),
        (true, true) => const AetherMotionTokens(reduceMotion: true),
        (false, false) => const AetherMotionTokens(
          pauseAnimationsWhenHidden: false,
        ),
        (true, false) => const AetherMotionTokens(
          reduceMotion: true,
          pauseAnimationsWhenHidden: false,
        ),
      };

  /// The seed color used to generate [colors].
  final Color seedColor;

  /// The Material dynamic color scheme variant used to derive [colors].
  final DynamicSchemeVariant variant;

  /// The normalized contrast level in the range `[0.0, 1.0]`.
  final double contrastLevel;

  /// The effective brightness of [colors].
  Brightness get brightness => colors.scheme.brightness;

  /// The effective UI density of [metrics].
  AetherDensity get density => metrics.density;

  /// Corner radius and shape tokens.
  final AetherShapeTokens shapes = const AetherShapeTokens();

  /// Generated tonal and semantic color palette.
  final AetherColorPalette colors;

  /// Density-aware spacing and sizing metrics.
  final AetherMetrics metrics;

  /// Typography scale and platform font families.
  final AetherTypography typography;

  /// Surface elevation and shadow tokens.
  final AetherElevationTokens elevation;

  /// Motion, spring, and reduced-motion tokens.
  final AetherMotionTokens motion;

  /// Accessibility preferences for motion and transparency.
  final AetherAccessibility accessibility;

  /// Performance profile controlling shader fallbacks and decorative effects.
  final AetherPerformanceProfile performance;

  /// Currently active pointer or keyboard input modality.
  final AetherInputModality modality;

  /// Current viewport layout and safe-area metrics.
  final AetherLayoutMetrics layout;

  /// Returns a copy of this theme with the given fields replaced.
  AetherThemeData copyWith({
    Color? seedColor,
    Brightness? brightness,
    AetherDensity? density,
    DynamicSchemeVariant? variant,
    double? contrastLevel,
    AetherLayoutMetrics? layout,
    AetherInputModality? modality,
    AetherPerformanceProfile? performance,
    bool? reduceMotion,
    bool? reduceTransparency,
    bool? pauseAnimationsWhenHidden,
    AetherTypography? typography,
  }) {
    final seed = seedColor ?? this.seedColor;
    final mode = brightness ?? this.brightness;
    final scheme = variant ?? this.variant;
    final contrast = contrastLevel?.clamp(0.0, 1.0) ?? this.contrastLevel;
    final size = density ?? this.density;
    final nextPerformance = performance ?? this.performance;
    final nextMotion = _motion(
      reduceMotion ?? motion.reduceMotion,
      pauseAnimationsWhenHidden ?? motion.pauseAnimationsWhenHidden,
    );
    final nextAccess = (
      reduceMotion: nextMotion.reduceMotion,
      reduceTransparency:
          reduceTransparency ?? accessibility.reduceTransparency,
    );
    final sameColors =
        seed == this.seedColor &&
        mode == this.brightness &&
        scheme == this.variant &&
        contrast == this.contrastLevel;
    if (sameColors &&
        size == this.density &&
        nextMotion == motion &&
        nextAccess == accessibility &&
        nextPerformance == this.performance &&
        (layout ?? this.layout) == this.layout &&
        (modality ?? this.modality) == this.modality &&
        (typography ?? this.typography) == this.typography) {
      return this;
    }
    return AetherThemeData._(
      seed,
      scheme,
      contrast,
      sameColors
          ? colors
          : AetherPaletteEngine.shared.generate(
              seedColor: seed,
              brightness: mode,
              variant: scheme,
              contrastLevel: contrast,
            ),
      size == this.density ? metrics : AetherMetrics(size),
      typography ?? this.typography,
      _elevation(mode),
      nextMotion,
      nextAccess,
      nextPerformance,
      modality ?? this.modality,
      layout ?? this.layout,
      material:
          sameColors &&
              size == this.density &&
              nextMotion == motion &&
              (typography ?? this.typography) == this.typography
          ? toThemeData()
          : null,
    );
  }

  // Resizes, keyboard insets and input changes preserve the Material bridge.
  final ThemeData? _inheritedMaterial;

  /// Converts this Aether theme into a bridged Material [ThemeData].
  ThemeData toThemeData() => _material;
  late final ThemeData _material =
      _inheritedMaterial ??
      ThemeData(
        useMaterial3: true,
        useSystemColors: false,
        colorScheme: colors.scheme,
        scaffoldBackgroundColor: colors.surface,
        textTheme: typography.textTheme.apply(
          bodyColor: colors.onSurface,
          displayColor: colors.onSurface,
        ),
        visualDensity: switch (density) {
          AetherDensity.compact => VisualDensity.compact,
          AetherDensity.standard => VisualDensity.standard,
          AetherDensity.touch => const VisualDensity(
            horizontal: 1,
            vertical: 1,
          ),
        },
        extensions: [colors.semantic, metrics, shapes, elevation, motion],
      );

  Object _aspect(AetherThemeAspect aspect) => switch (aspect) {
    AetherThemeAspect.colors => colors,
    AetherThemeAspect.metrics => metrics,
    AetherThemeAspect.typography => typography,
    AetherThemeAspect.shapes => shapes,
    AetherThemeAspect.elevation => elevation,
    AetherThemeAspect.motion => motion,
    AetherThemeAspect.accessibility => accessibility,
    AetherThemeAspect.modality => modality,
    AetherThemeAspect.layout => layout,
    AetherThemeAspect.performance => performance,
  };

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(ColorProperty('seedColor', seedColor));
    properties.add(EnumProperty<Brightness>('brightness', brightness));
    properties.add(EnumProperty<DynamicSchemeVariant>('variant', variant));
    properties.add(
      DoubleProperty('contrastLevel', contrastLevel, defaultValue: 0),
    );
    properties.add(EnumProperty<AetherDensity>('density', density));
    properties.add(
      EnumProperty<AetherPerformanceProfile>(
        'performance',
        performance,
        defaultValue: AetherPerformanceProfile.standard,
      ),
    );
    properties.add(
      EnumProperty<AetherInputModality>(
        'modality',
        modality,
        defaultValue: AetherInputModality.mouse,
      ),
    );
    properties.add(
      FlagProperty(
        'reduceMotion',
        value: accessibility.reduceMotion,
        ifTrue: 'reduced motion',
        defaultValue: false,
      ),
    );
    properties.add(
      FlagProperty(
        'reduceTransparency',
        value: accessibility.reduceTransparency,
        ifTrue: 'reduced transparency',
        defaultValue: false,
      ),
    );
    properties.add(DiagnosticsProperty<AetherLayoutMetrics>('layout', layout));
  }
}

/// Root theme widget that provides [AetherThemeData] and input modality
/// tracking to descendant widgets.
class AetherTheme extends StatefulWidget {
  /// Creates an [AetherTheme] wrapping [child] with [data].
  const AetherTheme({
    super.key,
    required this.data,
    required this.child,
    this.inputController,
  });

  /// Optional external controller for tracking active input modality.
  final AetherInputModalityController? inputController;

  /// The base theme configuration supplied to descendants.
  final AetherThemeData data;

  /// The widget subtree that inherits this theme.
  final Widget child;

  /// Returns the nearest [AetherThemeData] for [context], or `null` if none
  /// is found, optionally subscribing only to [aspect].
  static AetherThemeData? maybeOf(
    BuildContext context, [
    AetherThemeAspect? aspect,
  ]) => InheritedModel.inheritFrom<_Model>(context, aspect: aspect)?.data;

  static AetherThemeData _read(
    BuildContext context, [
    AetherThemeAspect? aspect,
  ]) {
    final data = maybeOf(context, aspect);
    if (data == null) throw FlutterError('AetherTheme ancestor required');
    return data;
  }

  /// Returns the nearest [AetherThemeData], subscribing to all theme aspects.
  static AetherThemeData of(BuildContext context) => _read(context);

  /// Returns the nearest [AetherInputModalityController], or `null` if absent.
  static AetherInputModalityController? maybeInputOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_InputScope>()?.input;

  /// Returns the nearest [AetherInputModalityController].
  static AetherInputModalityController inputOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_InputScope>()!.input;

  /// Returns the color palette from the nearest [AetherTheme].
  static AetherColorPalette colorsOf(BuildContext context) =>
      _read(context, AetherThemeAspect.colors).colors;

  /// Returns the density metrics from the nearest [AetherTheme].
  static AetherMetrics metricsOf(BuildContext context) =>
      _read(context, AetherThemeAspect.metrics).metrics;

  /// Returns the typography tokens from the nearest [AetherTheme].
  static AetherTypography typographyOf(BuildContext context) =>
      _read(context, AetherThemeAspect.typography).typography;

  /// Returns the shape tokens from the nearest [AetherTheme].
  static AetherShapeTokens shapesOf(BuildContext context) =>
      _read(context, AetherThemeAspect.shapes).shapes;

  /// Returns the elevation tokens from the nearest [AetherTheme].
  static AetherElevationTokens elevationOf(BuildContext context) =>
      _read(context, AetherThemeAspect.elevation).elevation;

  /// Returns the motion tokens from the nearest [AetherTheme].
  static AetherMotionTokens motionOf(BuildContext context) =>
      _read(context, AetherThemeAspect.motion).motion;

  /// Returns the accessibility flags from the nearest [AetherTheme].
  static AetherAccessibility accessibilityOf(BuildContext context) =>
      _read(context, AetherThemeAspect.accessibility).accessibility;

  /// Returns the active input modality from the nearest [AetherTheme].
  static AetherInputModality modalityOf(BuildContext context) =>
      _read(context, AetherThemeAspect.modality).modality;

  /// Returns the viewport layout metrics from the nearest [AetherTheme].
  static AetherLayoutMetrics layoutOf(BuildContext context) =>
      _read(context, AetherThemeAspect.layout).layout;

  /// Returns the performance profile from the nearest [AetherTheme].
  static AetherPerformanceProfile performanceOf(BuildContext context) =>
      _read(context, AetherThemeAspect.performance).performance;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<AetherThemeData>('data', data));
    properties.add(
      FlagProperty(
        'inputController',
        value: inputController != null,
        ifTrue: 'custom input controller',
        defaultValue: false,
      ),
    );
  }

  @override
  State<AetherTheme> createState() => _AetherThemeState();
}

class _InputScope extends InheritedWidget {
  const _InputScope({required this.input, required super.child});
  final AetherInputModalityController input;
  @override
  bool updateShouldNotify(_InputScope oldWidget) => oldWidget.input != input;
}

class _AetherThemeState extends State<AetherTheme> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_keyboard);
  }

  KeyEventResult _keyboard(KeyEvent event) {
    if (event is KeyDownEvent) _input.handleKeyboard();
    return KeyEventResult.ignored;
  }

  AetherInputModalityController? _owned;
  AetherInputModalityController get _input =>
      widget.inputController ??
      (_owned ??= AetherInputModalityController(initial: widget.data.modality));

  @override
  void didUpdateWidget(AetherTheme oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.inputController != null ||
        widget.data.modality != oldWidget.data.modality) {
      _owned?.dispose();
      _owned = null;
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_keyboard);
    _owned?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final size = MediaQuery.maybeSizeOf(context);
    final resolved = size == null
        ? data
        : data.copyWith(
            layout: AetherLayoutMetrics(
              width: size.width,
              dpr: MediaQuery.devicePixelRatioOf(context),
              safeAreaBottom: MediaQuery.viewPaddingOf(context).bottom,
              keyboardHeight: MediaQuery.viewInsetsOf(context).bottom,
            ),
            reduceMotion:
                data.motion.reduceMotion ||
                MediaQuery.disableAnimationsOf(context),
          );
    final input = _input;
    return _InputScope(
      input: input,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: input.handlePointer,
        onPointerMove: input.handlePointer,
        onPointerUp: input.handlePointer,
        onPointerHover: input.handlePointer,
        onPointerSignal: input.handlePointer,
        onPointerPanZoomStart: input.handlePointer,
        child: ListenableBuilder(
          listenable: input,
          child: widget.child,
          builder: (context, child) => _Model(
            data: resolved.copyWith(
              modality: input.modality,
              density: input.autoDensityOnTouch && input.hoverSuppressed
                  ? AetherDensity.touch
                  : null,
            ),
            child: child!,
          ),
        ),
      ),
    );
  }
}

/// Overrides selected [AetherThemeData] properties for a widget subtree.
class AetherThemeScope extends StatelessWidget {
  /// Creates an [AetherThemeScope] overriding non-null fields for [child].
  const AetherThemeScope({
    super.key,
    this.colorMode,
    this.accentSeed,
    this.density,
    this.contrastLevel,
    this.performance,
    this.reduceMotion,
    this.reduceTransparency,
    required this.child,
  });

  /// Color brightness override; `null` inherits from the nearest [AetherTheme].
  final AetherColorMode? colorMode;

  /// Seed color override for the descendant palette.
  final Color? accentSeed;

  /// Density override for descendant controls.
  final AetherDensity? density;

  /// Contrast level override in the range `[0.0, 1.0]`.
  final double? contrastLevel;

  /// Performance profile override for descendant widgets.
  final AetherPerformanceProfile? performance;

  /// Reduced-motion override for descendant animations.
  final bool? reduceMotion;

  /// Reduced-transparency override for descendant surfaces.
  final bool? reduceTransparency;

  /// The widget subtree receiving the overridden theme.
  final Widget child;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      EnumProperty<AetherColorMode>('colorMode', colorMode, defaultValue: null),
    );
    properties.add(ColorProperty('accentSeed', accentSeed, defaultValue: null));
    properties.add(
      EnumProperty<AetherDensity>('density', density, defaultValue: null),
    );
    properties.add(
      DoubleProperty('contrastLevel', contrastLevel, defaultValue: null),
    );
    properties.add(
      EnumProperty<AetherPerformanceProfile>(
        'performance',
        performance,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<bool>(
        'reduceMotion',
        reduceMotion,
        defaultValue: null,
      ),
    );
    properties.add(
      DiagnosticsProperty<bool>(
        'reduceTransparency',
        reduceTransparency,
        defaultValue: null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final parent = AetherTheme.of(context);
    final mode = switch (colorMode) {
      null => parent.brightness,
      AetherColorMode.system =>
        MediaQuery.maybePlatformBrightnessOf(context) ??
            View.of(context).platformDispatcher.platformBrightness,
      AetherColorMode.light => Brightness.light,
      AetherColorMode.dark => Brightness.dark,
    };
    final effective = parent.copyWith(
      brightness: mode,
      seedColor: accentSeed,
      density: density,
      contrastLevel: contrastLevel,
      performance: performance,
      reduceMotion: reduceMotion,
      reduceTransparency: reduceTransparency,
    );
    return _Model(data: effective, child: child);
  }
}

class _Model extends InheritedModel<AetherThemeAspect> {
  _Model({required this.data, required Widget child})
    : super(
        child: Theme(data: data.toThemeData(), child: child),
      );
  final AetherThemeData data;
  @override
  bool updateShouldNotify(_Model oldWidget) => data != oldWidget.data;
  @override
  bool updateShouldNotifyDependent(
    _Model oldWidget,
    Set<AetherThemeAspect> dependencies,
  ) => dependencies.any(
    (key) => data._aspect(key) != oldWidget.data._aspect(key),
  );
}
