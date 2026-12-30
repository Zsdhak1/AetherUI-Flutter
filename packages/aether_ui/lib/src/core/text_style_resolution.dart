import 'package:flutter/widgets.dart';

/// Resolves [style] with [FontWeight.bold] when OS Bold Text is enabled,
/// matching Flutter's [Text] and [EditableText] behavior for direct
/// [TextPainter] measurement and painting.
TextStyle resolveAetherBoldTextStyle(BuildContext context, TextStyle style) {
  if (MediaQuery.maybeBoldTextOf(context) ?? false) {
    return style.merge(const TextStyle(fontWeight: FontWeight.bold));
  }
  return style;
}
