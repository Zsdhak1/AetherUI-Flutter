import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Defines the available density options.
enum AetherDensity {
  /// The compact option.
  compact,

  /// The standard option.
  standard,

  /// The touch option.
  touch,
}

/// Theme extension carrying metrics.
final class AetherMetrics extends ThemeExtension<AetherMetrics> {
  const AetherMetrics._(
    this.density,
    this.controlHeight,
    this.smallControlHeight,
    this.touchTargetMin,
    this.rowHeight,
    this.menuItemHeight,
    this.menuPaddingH,
    this.toolbarHeight,
    this.railCollapsedWidth,
    this.railExpandedWidth,
    this.formPaddingH,
    this.iconSizeButton,
    this.iconSizeNav,
  );

  /// Creates an [AetherMetrics].
  factory AetherMetrics(AetherDensity density) => switch (density) {
    AetherDensity.compact => const AetherMetrics._(
      AetherDensity.compact,
      28,
      24,
      28,
      28,
      26,
      10,
      40,
      52,
      208,
      8,
      16,
      18,
    ),
    AetherDensity.standard => const AetherMetrics._(
      AetherDensity.standard,
      34,
      28,
      34,
      36,
      32,
      12,
      48,
      60,
      240,
      12,
      18,
      20,
    ),
    AetherDensity.touch => const AetherMetrics._(
      AetherDensity.touch,
      44,
      36,
      44,
      48,
      42,
      16,
      56,
      72,
      264,
      16,
      20,
      24,
    ),
  };

  /// The density configuration.
  final AetherDensity density;

  /// The control height configuration.
  final double controlHeight;

  /// The small control height configuration.
  final double smallControlHeight;

  /// The touch target min configuration.
  final double touchTargetMin;

  /// The row height configuration.
  final double rowHeight;

  /// The menu item height configuration.
  final double menuItemHeight;

  /// The menu padding h configuration.
  final double menuPaddingH;

  /// The toolbar height configuration.
  final double toolbarHeight;

  /// The rail collapsed width configuration.
  final double railCollapsedWidth;

  /// The rail expanded width configuration.
  final double railExpandedWidth;

  /// The form padding h configuration.
  final double formPaddingH;

  /// The icon size button configuration.
  final double iconSizeButton;

  /// The icon size nav configuration.
  final double iconSizeNav;

  /// The large control height value.
  double get largeControlHeight => controlHeight + 6;
  @override
  AetherMetrics copyWith({AetherDensity? density}) =>
      AetherMetrics(density ?? this.density);
  @override
  AetherMetrics lerp(AetherMetrics? other, double t) =>
      t < .5 ? this : other ?? this;
}

/// Theme extension carrying shape tokens.
final class AetherShapeTokens extends ThemeExtension<AetherShapeTokens> {
  /// Creates an [AetherShapeTokens].
  const AetherShapeTokens();

  /// The none value.
  double get none => 0;

  /// The xs value.
  double get xs => 4;

  /// The sm value.
  double get sm => 8;

  /// The md value.
  double get md => 12;

  /// The lg value.
  double get lg => 16;

  /// The lg increased value.
  double get lgIncreased => 20;

  /// The xl value.
  double get xl => 28;

  /// The full value.
  double get full => 9999;

  /// The focus ring width value.
  double get focusRingWidth => 2;

  /// The focus ring gap value.
  double get focusRingGap => 2;
  @override
  AetherShapeTokens copyWith() => this;
  @override
  AetherShapeTokens lerp(AetherShapeTokens? other, double t) => this;
}

/// Configuration and model for spacing.
abstract final class AetherSpacing {
  /// The s 2 configuration.
  static const double s2 = 2,
  /// The s 4 configuration.
  s4 = 4,
  /// The s 6 configuration.
  s6 = 6,
  /// The s 8 configuration.
  s8 = 8,
  /// The s 12 configuration.
  s12 = 12,
  /// The s 16 configuration.
  s16 = 16,
  /// The s 20 configuration.
  s20 = 20,
  /// The s 24 configuration.
  s24 = 24,
  /// The s 32 configuration.
  s32 = 32;

  /// The scale configuration.
  static const scale = [s2, s4, s6, s8, s12, s16, s20, s24, s32];
}

/// Defines the available window size class options.
enum AetherWindowSizeClass {
  /// The compact option.
  compact,

  /// The medium option.
  medium,

  /// The expanded option.
  expanded,

  /// The large option.
  large,

  /// The extra large option.
  extraLarge,
}

/// Configuration and model for layout metrics.
@immutable
final class AetherLayoutMetrics {
  /// Creates an [AetherLayoutMetrics].
  const AetherLayoutMetrics({
    required this.width,
    this.dpr = 1,
    this.safeAreaBottom = 0,
    this.keyboardHeight = 0,
  }) : assert(width >= 0),
       assert(dpr > 0);

  /// The width configuration.
  final double width, dpr, safeAreaBottom, keyboardHeight;

  /// The hairline value.
  double get hairline => math.max(1, dpr.round()) / dpr;

  /// The physical hairline value.
  double get physicalHairline => 1 / dpr;

  /// Performs align.
  double align(double position) => (position * dpr).round() / dpr;

  /// The bottom inset value.
  double get bottomInset => math.max(safeAreaBottom, keyboardHeight);

  /// The size class value.
  AetherWindowSizeClass get sizeClass => switch (width) {
    < 600 => AetherWindowSizeClass.compact,
    < 840 => AetherWindowSizeClass.medium,
    < 1200 => AetherWindowSizeClass.expanded,
    < 1600 => AetherWindowSizeClass.large,
    _ => AetherWindowSizeClass.extraLarge,
  };

  /// The columns value.
  int get columns => const [4, 8, 12, 12, 12][sizeClass.index];

  /// The content columns value.
  int get contentColumns => const [1, 2, 2, 3, 4][sizeClass.index];

  /// The page margin value.
  double get pageMargin => width < 600 ? 16 : 24;

  /// The gutter value.
  double get gutter => width < 600
      ? 8
      : width < 1200
      ? 16
      : 24;

  /// The max content width value.
  double get maxContentWidth => const <double>[
    double.infinity,
    double.infinity,
    960,
    1080,
    1160,
  ][sizeClass.index];
  @override
  bool operator ==(Object other) =>
      other is AetherLayoutMetrics &&
      (width, dpr, safeAreaBottom, keyboardHeight) ==
          (other.width, other.dpr, other.safeAreaBottom, other.keyboardHeight);
  @override
  int get hashCode => Object.hash(width, dpr, safeAreaBottom, keyboardHeight);
}
