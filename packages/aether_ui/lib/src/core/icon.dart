import 'package:flutter/widgets.dart';

import '../foundation/icons.dart';
import '../theme/theme.dart';
import 'directionality.dart';

class AetherIcon extends StatelessWidget {
  const AetherIcon(
    this.name, {
    super.key,
    this.filled = false,
    this.size = 20,
    this.color,
    this.semanticLabel,
    this.matchTextDirection,
  }) : glyph = null,
       painter = null;
  const AetherIcon.glyph(
    IconData this.glyph, {
    super.key,
    this.size = 20,
    this.color,
    this.semanticLabel,
    this.matchTextDirection,
  }) : name = null,
       filled = false,
       painter = null;
  const AetherIcon.painter(
    CustomPainter this.painter, {
    super.key,
    this.size = 20,
    this.semanticLabel,
    this.matchTextDirection,
  }) : name = null,
       filled = false,
       glyph = null,
       color = null;
  final AetherIconName? name;
  final IconData? glyph;
  final CustomPainter? painter;
  final bool filled;
  final double size;
  final Color? color;
  final String? semanticLabel;
  final bool? matchTextDirection;

  @override
  Widget build(BuildContext context) {
    if (painter != null) {
      Widget painted = CustomPaint(size: Size.square(size), painter: painter);
      if ((matchTextDirection ?? false) && isAetherRtl(context)) {
        painted = Transform.flip(flipX: true, child: painted);
      }
      return Semantics(
        label: semanticLabel,
        image: semanticLabel != null,
        child: painted,
      );
    }
    final baseData = glyph ?? (filled ? name!.filled : name!.outline);
    final effectiveMatch =
        matchTextDirection ??
        name?.matchTextDirection ??
        glyph?.matchTextDirection ??
        false;
    final suppressMirror = !effectiveMatch && baseData.matchTextDirection;
    Widget iconWidget = Icon(
      baseData,
      size: size,
      color: color ?? AetherTheme.colorsOf(context).onSurface,
      semanticLabel: semanticLabel,
      textDirection: suppressMirror ? TextDirection.ltr : null,
    );
    if (effectiveMatch &&
        !baseData.matchTextDirection &&
        isAetherRtl(context)) {
      iconWidget = Transform.flip(flipX: true, child: iconWidget);
    }
    return iconWidget;
  }
}
