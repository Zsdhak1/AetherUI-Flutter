import 'dart:math' as math;

import '../../aether_ui.dart';

enum AetherControlSize {
  small,
  standard,
  large;

  double height(AetherMetrics m) =>
      [m.smallControlHeight, m.controlHeight, m.largeControlHeight][index];
  double icon(AetherMetrics m) =>
      math.max(14, m.iconSizeButton + 2 * (index - 1));
  AetherTypeRole get body => [
    AetherTypeRole.bodySmall,
    AetherTypeRole.bodyMedium,
    AetherTypeRole.bodyLarge,
  ][index];
}

enum AetherTone {
  primary,
  secondary,
  neutral,
  success,
  warning,
  danger;

  AetherColorGroup resolve(AetherColorPalette c) => switch (this) {
    primary => AetherColorGroup(
      c.primary,
      c.onPrimary,
      c.primaryContainer,
      c.onPrimaryContainer,
    ),
    secondary => AetherColorGroup(
      c.secondary,
      c.onSecondary,
      c.secondaryContainer,
      c.onSecondaryContainer,
    ),
    neutral => AetherColorGroup(
      c.inverseSurface,
      c.inverseOnSurface,
      c.surfaceContainerHigh,
      c.onSurface,
    ),
    success => c.semantic.success,
    warning => c.semantic.warning,
    danger => c.semantic.danger,
  };
}
