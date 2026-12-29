import 'package:material_ui/material_ui.dart';

/// Defines the available type role options.
enum AetherTypeRole {
  /// The display large option.
  displayLarge(48, 56, -.6),

  /// The display medium option.
  displayMedium(40, 48, -.4),

  /// The display small option.
  displaySmall(32, 40, -.25),

  /// The headline large option.
  headlineLarge(28, 36, -.2),

  /// The headline medium option.
  headlineMedium(24, 32, -.1),

  /// The headline small option.
  headlineSmall(20, 28, 0),

  /// The title large option.
  titleLarge(19, 26, 0),

  /// The title medium option.
  titleMedium(16, 22, .1),

  /// The title small option.
  titleSmall(14, 20, 0),

  /// The body large option.
  bodyLarge(15, 22, 0),

  /// The body medium option.
  bodyMedium(14, 20, 0),

  /// The body small option.
  bodySmall(12, 18, 0),

  /// The label large option.
  labelLarge(13.5, 20, .1),

  /// The label medium option.
  labelMedium(12, 16, .25),

  /// The label small option.
  labelSmall(11, 16, .35),

  /// The mono body option.
  monoBody(12.5, 20, 0);

  const AetherTypeRole(this.size, this.lineHeight, this.spacing);

  /// Sizing configuration for this widget.
  final double size, lineHeight, spacing;

  /// Performs weight.
  FontWeight weight(bool emphasized) {
    if (emphasized) {
      return index <= titleSmall.index || this == labelLarge
          ? FontWeight.w600
          : FontWeight.w500;
    }
    return switch (this) {
      titleMedium ||
      titleSmall ||
      labelLarge ||
      labelMedium ||
      labelSmall => FontWeight.w500,
      _ => FontWeight.w400,
    };
  }
}

/// Configuration and model for typography.
@immutable
final class AetherTypography {
  /// Creates an [AetherTypography].
  const AetherTypography(this.platform);

  /// The platform configuration.
  final TargetPlatform platform;

  /// Computes or performs tabular.
  static TextStyle tabular(TextStyle style) => style.copyWith(
    fontFeatures: [...?style.fontFeatures, const FontFeature.tabularFigures()],
  );

  /// Performs style.
  TextStyle style(
    AetherTypeRole role, {
    bool emphasized = false,
    bool tabularNumbers = false,
  }) {
    final mono = role == AetherTypeRole.monoBody;
    final fonts = switch (platform) {
      TargetPlatform.windows => [
        if (mono) ...['Cascadia Mono', 'Consolas'],
        'Segoe UI Variable Text',
        'Segoe UI',
        'Microsoft YaHei UI',
      ],
      TargetPlatform.linux =>
        mono
            ? const [
                'DejaVu Sans Mono',
                'Noto Sans Mono',
                'monospace',
                'Noto Sans CJK SC',
              ]
            : const ['Noto Sans CJK SC', 'Ubuntu', 'DejaVu Sans', 'sans-serif'],
      _ => [
        if (mono) 'monospace',
        'Roboto',
        'Noto Sans CJK SC',
        'Noto Sans SC',
        'sans-serif',
      ],
    };
    final style = TextStyle(
      fontFamily: fonts.first,
      fontFamilyFallback: fonts.sublist(1),
      fontSize: role.size,
      height: role.lineHeight / role.size,
      letterSpacing: role.spacing,
      fontWeight: role.weight(emphasized),
    );
    return tabularNumbers ? tabular(style) : style;
  }

  /// The mono body value.
  TextStyle get monoBody => style(AetherTypeRole.monoBody);

  /// The text theme value.
  TextTheme get textTheme => TextTheme(
    displayLarge: style(AetherTypeRole.displayLarge),
    displayMedium: style(AetherTypeRole.displayMedium),
    displaySmall: style(AetherTypeRole.displaySmall),
    headlineLarge: style(AetherTypeRole.headlineLarge),
    headlineMedium: style(AetherTypeRole.headlineMedium),
    headlineSmall: style(AetherTypeRole.headlineSmall),
    titleLarge: style(AetherTypeRole.titleLarge),
    titleMedium: style(AetherTypeRole.titleMedium),
    titleSmall: style(AetherTypeRole.titleSmall),
    bodyLarge: style(AetherTypeRole.bodyLarge),
    bodyMedium: style(AetherTypeRole.bodyMedium),
    bodySmall: style(AetherTypeRole.bodySmall),
    labelLarge: style(AetherTypeRole.labelLarge),
    labelMedium: style(AetherTypeRole.labelMedium),
    labelSmall: style(AetherTypeRole.labelSmall),
  );
}
