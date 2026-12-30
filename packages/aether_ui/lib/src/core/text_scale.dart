import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Internal helper for scaling fixed pixel heights and strides with the active
/// [MediaQuery.textScalerOf].
///
/// At 1.0x scaling ([TextScaler.noScaling]), [height] returns the exact [base]
/// value so default layout geometry remains identical.
abstract final class AetherTextScale {
  /// Scales [base] with [MediaQuery.textScalerOf(context)], never shrinking
  /// below [base].
  static double height(BuildContext context, double base) {
    if (base <= 0) return base;
    return math.max(base, MediaQuery.textScalerOf(context).scale(base));
  }

  /// Scales [base] using an explicit [TextScaler], never shrinking below
  /// [base].
  static double scale(TextScaler scaler, double base) {
    if (base <= 0) return base;
    return math.max(base, scaler.scale(base));
  }
}
