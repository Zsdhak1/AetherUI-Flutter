import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../foundation/icons.dart';
import '../theme/theme.dart';

/// An Aether icon widget.
class AetherIcon extends StatelessWidget {
  /// Creates an [AetherIcon].
  const AetherIcon(
    this.name, {
    super.key,
    this.filled = false,
    this.size = 20,
    this.color,
    this.semanticLabel,
  }) : glyph = null,
       painter = null;

  /// Creates a glyph [AetherIcon].
  const AetherIcon.glyph(
    IconData this.glyph, {
    super.key,
    this.size = 20,
    this.color,
    this.semanticLabel,
  }) : name = null,
       filled = false,
       painter = null;

  /// Creates a painter [AetherIcon].
  const AetherIcon.painter(
    CustomPainter this.painter, {
    super.key,
    this.size = 20,
    this.semanticLabel,
  }) : name = null,
       filled = false,
       glyph = null,
       color = null;

  /// The name configuration.
  final AetherIconName? name;

  /// The glyph configuration.
  final IconData? glyph;

  /// The painter configuration.
  final CustomPainter? painter;

  /// Whether filled is enabled.
  final bool filled;

  /// Sizing configuration for this widget.
  final double size;

  /// Optional color override.
  final Color? color;

  /// Accessibility label for screen readers.
  final String? semanticLabel;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<AetherIconName>('name', name, defaultValue: null),
    );
    properties.add(
      DiagnosticsProperty<IconData>('glyph', glyph, defaultValue: null),
    );
    properties.add(
      FlagProperty(
        'filled',
        value: filled,
        ifTrue: 'filled',
        defaultValue: false,
      ),
    );
    properties.add(DoubleProperty('size', size, defaultValue: 20));
    properties.add(ColorProperty('color', color, defaultValue: null));
    properties.add(
      StringProperty('semanticLabel', semanticLabel, defaultValue: null),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (painter != null) {
      return Semantics(
        label: semanticLabel,
        image: semanticLabel != null,
        child: CustomPaint(size: Size.square(size), painter: painter),
      );
    }
    return Icon(
      glyph ?? (filled ? name!.filled : name!.outline),
      size: size,
      color: color ?? AetherTheme.colorsOf(context).onSurface,
      semanticLabel: semanticLabel,
    );
  }
}
