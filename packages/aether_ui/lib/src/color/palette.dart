import 'package:material_ui/material_ui.dart';

/// Configuration and model for color group.
@immutable
final class AetherColorGroup {
  /// Creates an [AetherColorGroup].
  const AetherColorGroup(
    this.base,
    this.onBase,
    this.container,
    this.onContainer,
  );

  /// The base configuration.
  final Color base, onBase, container, onContainer;

  /// Performs lerp.
  AetherColorGroup lerp(AetherColorGroup other, double t) => AetherColorGroup(
    Color.lerp(base, other.base, t)!,
    Color.lerp(onBase, other.onBase, t)!,
    Color.lerp(container, other.container, t)!,
    Color.lerp(onContainer, other.onContainer, t)!,
  );
}

/// Theme extension carrying semantic colors.
final class AetherSemanticColors extends ThemeExtension<AetherSemanticColors> {
  /// Creates an [AetherSemanticColors].
  const AetherSemanticColors({
    required this.info,
    required this.success,
    required this.warning,
    required this.danger,
  });

  /// The info configuration.
  final AetherColorGroup info, success, warning, danger;
  @override
  AetherSemanticColors copyWith({
    AetherColorGroup? info,
    AetherColorGroup? success,
    AetherColorGroup? warning,
    AetherColorGroup? danger,
  }) => AetherSemanticColors(
    info: info ?? this.info,
    success: success ?? this.success,
    warning: warning ?? this.warning,
    danger: danger ?? this.danger,
  );
  @override
  AetherSemanticColors lerp(AetherSemanticColors? other, double t) =>
      other == null
      ? this
      : AetherSemanticColors(
          info: info.lerp(other.info, t),
          success: success.lerp(other.success, t),
          warning: warning.lerp(other.warning, t),
          danger: danger.lerp(other.danger, t),
        );
}

/// The fixed background could not support the target. A joint correction
/// moves that background before repeating the foreground search.
typedef AetherContrastDiagnostic = ({
  String pair,
  double maximum,
  double target,
  double achieved,
});

/// Configuration and model for color palette.
@immutable
final class AetherColorPalette {
  /// Creates an [AetherColorPalette].
  AetherColorPalette({
    required this.scheme,
    required this.semantic,
    required List<AetherContrastDiagnostic> diagnostics,
  }) : diagnostics = List.unmodifiable(diagnostics);

  /// The scheme configuration.
  final ColorScheme scheme;

  /// The semantic configuration.
  final AetherSemanticColors semantic;

  /// The diagnostics configuration.
  final List<AetherContrastDiagnostic> diagnostics;

  /// The surface value.
  Color get surface => scheme.surface;

  /// The surface dim value.
  Color get surfaceDim => scheme.surfaceDim;

  /// The surface bright value.
  Color get surfaceBright => scheme.surfaceBright;

  /// The surface container lowest value.
  Color get surfaceContainerLowest => scheme.surfaceContainerLowest;

  /// The surface container low value.
  Color get surfaceContainerLow => scheme.surfaceContainerLow;

  /// The surface container value.
  Color get surfaceContainer => scheme.surfaceContainer;

  /// The surface container high value.
  Color get surfaceContainerHigh => scheme.surfaceContainerHigh;

  /// The surface container highest value.
  Color get surfaceContainerHighest => scheme.surfaceContainerHighest;

  /// The on surface value.
  Color get onSurface => scheme.onSurface;

  /// The on surface variant value.
  Color get onSurfaceVariant => scheme.onSurfaceVariant;

  /// The outline value.
  Color get outline => scheme.outline;

  /// The outline variant value.
  Color get outlineVariant => scheme.outlineVariant;

  /// The scrim value.
  Color get scrim => scheme.scrim;

  /// The shadow value.
  Color get shadow => scheme.shadow;

  /// The inverse surface value.
  Color get inverseSurface => scheme.inverseSurface;

  /// The inverse on surface value.
  Color get inverseOnSurface => scheme.onInverseSurface;

  /// The inverse primary value.
  Color get inversePrimary => scheme.inversePrimary;

  /// The primary value.
  Color get primary => scheme.primary;

  /// The on primary value.
  Color get onPrimary => scheme.onPrimary;

  /// The primary container value.
  Color get primaryContainer => scheme.primaryContainer;

  /// The on primary container value.
  Color get onPrimaryContainer => scheme.onPrimaryContainer;

  /// The secondary value.
  Color get secondary => scheme.secondary;

  /// The on secondary value.
  Color get onSecondary => scheme.onSecondary;

  /// The secondary container value.
  Color get secondaryContainer => scheme.secondaryContainer;

  /// The on secondary container value.
  Color get onSecondaryContainer => scheme.onSecondaryContainer;

  /// The tertiary value.
  Color get tertiary => scheme.tertiary;

  /// The on tertiary value.
  Color get onTertiary => scheme.onTertiary;

  /// The tertiary container value.
  Color get tertiaryContainer => scheme.tertiaryContainer;

  /// The on tertiary container value.
  Color get onTertiaryContainer => scheme.onTertiaryContainer;

  /// The error value.
  Color get error => scheme.error;

  /// The on error value.
  Color get onError => scheme.onError;

  /// The error container value.
  Color get errorContainer => scheme.errorContainer;

  /// The on error container value.
  Color get onErrorContainer => scheme.onErrorContainer;

  /// The info value.
  Color get info => semantic.info.base;

  /// The on info value.
  Color get onInfo => semantic.info.onBase;

  /// The info container value.
  Color get infoContainer => semantic.info.container;

  /// The on info container value.
  Color get onInfoContainer => semantic.info.onContainer;

  /// The success value.
  Color get success => semantic.success.base;

  /// The on success value.
  Color get onSuccess => semantic.success.onBase;

  /// The success container value.
  Color get successContainer => semantic.success.container;

  /// The on success container value.
  Color get onSuccessContainer => semantic.success.onContainer;

  /// The warning value.
  Color get warning => semantic.warning.base;

  /// The on warning value.
  Color get onWarning => semantic.warning.onBase;

  /// The warning container value.
  Color get warningContainer => semantic.warning.container;

  /// The on warning container value.
  Color get onWarningContainer => semantic.warning.onContainer;

  /// The danger value.
  Color get danger => semantic.danger.base;

  /// The on danger value.
  Color get onDanger => semantic.danger.onBase;

  /// The danger container value.
  Color get dangerContainer => semantic.danger.container;

  /// The on danger container value.
  Color get onDangerContainer => semantic.danger.onContainer;

  /// The roles value.
  Map<String, Color> get roles => {
    'surface': surface,
    'surfaceDim': surfaceDim,
    'surfaceBright': surfaceBright,
    'surfaceContainerLowest': surfaceContainerLowest,
    'surfaceContainerLow': surfaceContainerLow,
    'surfaceContainer': surfaceContainer,
    'surfaceContainerHigh': surfaceContainerHigh,
    'surfaceContainerHighest': surfaceContainerHighest,
    'onSurface': onSurface,
    'onSurfaceVariant': onSurfaceVariant,
    'outline': outline,
    'outlineVariant': outlineVariant,
    'scrim': scrim,
    'shadow': shadow,
    'inverseSurface': inverseSurface,
    'inverseOnSurface': inverseOnSurface,
    'inversePrimary': inversePrimary,
    'primary': primary,
    'onPrimary': onPrimary,
    'primaryContainer': primaryContainer,
    'onPrimaryContainer': onPrimaryContainer,
    'secondary': secondary,
    'onSecondary': onSecondary,
    'secondaryContainer': secondaryContainer,
    'onSecondaryContainer': onSecondaryContainer,
    'tertiary': tertiary,
    'onTertiary': onTertiary,
    'tertiaryContainer': tertiaryContainer,
    'onTertiaryContainer': onTertiaryContainer,
    'error': error,
    'onError': onError,
    'errorContainer': errorContainer,
    'onErrorContainer': onErrorContainer,
    'info': info,
    'onInfo': onInfo,
    'infoContainer': infoContainer,
    'onInfoContainer': onInfoContainer,
    'success': success,
    'onSuccess': onSuccess,
    'successContainer': successContainer,
    'onSuccessContainer': onSuccessContainer,
    'warning': warning,
    'onWarning': onWarning,
    'warningContainer': warningContainer,
    'onWarningContainer': onWarningContainer,
    'danger': danger,
    'onDanger': onDanger,
    'dangerContainer': dangerContainer,
    'onDangerContainer': onDangerContainer,
  };
}
