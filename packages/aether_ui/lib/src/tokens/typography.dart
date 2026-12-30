import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

enum AetherTypeRole {
  displayLarge(48, 56, -.6),
  displayMedium(40, 48, -.4),
  displaySmall(32, 40, -.25),
  headlineLarge(28, 36, -.2),
  headlineMedium(24, 32, -.1),
  headlineSmall(20, 28, 0),
  titleLarge(19, 26, 0),
  titleMedium(16, 22, .1),
  titleSmall(14, 20, 0),
  bodyLarge(15, 22, 0),
  bodyMedium(14, 20, 0),
  bodySmall(12, 18, 0),
  labelLarge(13.5, 20, .1),
  labelMedium(12, 16, .25),
  labelSmall(11, 16, .35),
  monoBody(12.5, 20, 0);

  const AetherTypeRole(this.size, this.lineHeight, this.spacing);
  final double size, lineHeight, spacing;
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

@immutable
final class AetherTypography {
  const AetherTypography(
    this.platform, {
    this.fontFamily,
    this.monoFontFamily,
    this.fontFamilyFallback,
    this.monoFontFamilyFallback,
  });

  final TargetPlatform platform;
  final String? fontFamily;
  final String? monoFontFamily;
  final List<String>? fontFamilyFallback;
  final List<String>? monoFontFamilyFallback;

  static TextStyle tabular(TextStyle style) => style.copyWith(
    fontFeatures: [...?style.fontFeatures, const FontFeature.tabularFigures()],
  );

  AetherTypography copyWith({
    TargetPlatform? platform,
    String? fontFamily,
    String? monoFontFamily,
    List<String>? fontFamilyFallback,
    List<String>? monoFontFamilyFallback,
  }) => AetherTypography(
    platform ?? this.platform,
    fontFamily: fontFamily ?? this.fontFamily,
    monoFontFamily: monoFontFamily ?? this.monoFontFamily,
    fontFamilyFallback: fontFamilyFallback ?? this.fontFamilyFallback,
    monoFontFamilyFallback:
        monoFontFamilyFallback ?? this.monoFontFamilyFallback,
  );

  TextStyle style(
    AetherTypeRole role, {
    bool emphasized = false,
    bool tabularNumbers = false,
  }) {
    final mono = role == AetherTypeRole.monoBody;
    final platformFonts = switch (platform) {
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
      TargetPlatform.macOS || TargetPlatform.iOS =>
        mono
            ? const ['SF Mono', 'Menlo', 'monospace', 'PingFang SC']
            : const [
                '.AppleSystemUIFont',
                'SF Pro Text',
                'PingFang SC',
                'Helvetica Neue',
                'sans-serif',
              ],
      _ => [
        if (mono) 'monospace',
        'Roboto',
        'Noto Sans CJK SC',
        'Noto Sans SC',
        'sans-serif',
      ],
    };
    final primary = mono ? monoFontFamily : fontFamily;
    final customFallback = mono ? monoFontFamilyFallback : fontFamilyFallback;
    final resolvedFamily = primary ?? platformFonts.first;
    final resolvedFallback =
        customFallback ??
        (primary == null ? platformFonts.sublist(1) : platformFonts);
    final style = TextStyle(
      fontFamily: resolvedFamily,
      fontFamilyFallback: resolvedFallback,
      fontSize: role.size,
      height: role.lineHeight / role.size,
      letterSpacing: role.spacing,
      fontWeight: role.weight(emphasized),
    );
    return tabularNumbers ? tabular(style) : style;
  }

  TextStyle get monoBody => style(AetherTypeRole.monoBody);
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

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AetherTypography &&
          platform == other.platform &&
          fontFamily == other.fontFamily &&
          monoFontFamily == other.monoFontFamily &&
          listEquals(fontFamilyFallback, other.fontFamilyFallback) &&
          listEquals(monoFontFamilyFallback, other.monoFontFamilyFallback);

  @override
  int get hashCode => Object.hash(
    platform,
    fontFamily,
    monoFontFamily,
    fontFamilyFallback == null ? null : Object.hashAll(fontFamilyFallback!),
    monoFontFamilyFallback == null
        ? null
        : Object.hashAll(monoFontFamilyFallback!),
  );
}
