import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Resolves the ambient [TextDirection], defaulting to [TextDirection.ltr]
/// when no [Directionality] ancestor is present.
TextDirection aetherTextDirectionOf(BuildContext context) =>
    Directionality.maybeOf(context) ?? TextDirection.ltr;

/// Returns `true` when the ambient [TextDirection] is [TextDirection.rtl].
bool isAetherRtl(BuildContext context) =>
    aetherTextDirectionOf(context) == TextDirection.rtl;

/// Maps horizontal arrow keys to a logical step direction (`+1` forward,
/// `-1` backward, `0` otherwise) taking [direction] into account.
///
/// In LTR: `arrowRight` -> `+1`, `arrowLeft` -> `-1`.
/// In RTL: `arrowLeft` -> `+1`, `arrowRight` -> `-1`.
int aetherHorizontalArrowStep(LogicalKeyboardKey key, TextDirection direction) {
  final sign = direction == TextDirection.rtl ? -1 : 1;
  if (key == LogicalKeyboardKey.arrowRight) return sign;
  if (key == LogicalKeyboardKey.arrowLeft) return -sign;
  return 0;
}

/// Maps 1D arrow keys to a logical step direction (`+1` increase,
/// `-1` decrease, `0` otherwise), inverting horizontal arrows in RTL while
/// keeping `arrowUp` (`+1`) and `arrowDown` (`-1`) direction-invariant.
int aetherStepDirection(LogicalKeyboardKey key, TextDirection direction) {
  final horizontal = aetherHorizontalArrowStep(key, direction);
  if (horizontal != 0) return horizontal;
  if (key == LogicalKeyboardKey.arrowUp) return 1;
  if (key == LogicalKeyboardKey.arrowDown) return -1;
  return 0;
}

/// Converts a physical horizontal coordinate [dx] into a clamped `0.0..1.0`
/// logical progress along a track starting at [startInset] with usable
/// length [travel].
double aetherHorizontalProgress(
  double dx,
  double startInset,
  double travel,
  TextDirection direction,
) {
  if (travel <= 0) return 0.0;
  final raw = ((dx - startInset) / travel).clamp(0.0, 1.0);
  return direction == TextDirection.rtl ? 1.0 - raw : raw;
}

/// Converts a logical `0.0..1.0` [progress] into a physical horizontal
/// coordinate along a track starting at [startInset] with usable length
/// [travel].
double aetherHorizontalPosition(
  double progress,
  double startInset,
  double travel,
  TextDirection direction,
) {
  final clamped = progress.clamp(0.0, 1.0);
  final visual = direction == TextDirection.rtl ? 1.0 - clamped : clamped;
  return startInset + travel * visual;
}

/// Converts between physical horizontal delta/offset [dx] and logical
/// forward delta/offset (`+` = leading-to-trailing). Because negation is an
/// involution, the same function maps logical offsets back to physical offsets.
double aetherHorizontalDelta(double dx, TextDirection direction) =>
    direction == TextDirection.rtl ? -dx : dx;
