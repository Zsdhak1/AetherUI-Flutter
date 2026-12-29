import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Basis: constant, superellipse, cos(4θ), cos(7θ), cos(9θ), cos(12θ), cos(8θ).
/// cos(4(θ-π/4)) = -cos(4θ). Blending stays in this fixed-size basis even
/// after arbitrarily many interrupted transitions.
enum AetherShapeType {
  /// The circle option.
  circle(AetherContour._(.94, 0, 0, 0, 0, 0, 0)),

  /// The squircle option.
  squircle(AetherContour._(0, .92, 0, 0, 0, 0, 0)),

  /// The cookie 4 option.
  cookie4(AetherContour._(.87, 0, -.11, 0, 0, 0, 0)),

  /// The cookie 7 option.
  cookie7(AetherContour._(.91, 0, 0, .085, 0, 0, 0)),

  /// The cookie 9 option.
  cookie9(AetherContour._(.915, 0, 0, 0, .075, 0, 0)),

  /// The cookie 12 option.
  cookie12(AetherContour._(.93, 0, 0, 0, 0, .060, 0)),

  /// The clover option.
  clover(AetherContour._(.80, 0, -.19, 0, 0, 0, 0)),

  /// The soft burst option.
  softBurst(AetherContour._(.86, 0, 0, 0, 0, 0, .13));

  const AetherShapeType(this.contour);

  /// The contour configuration.
  final AetherContour contour;
}

/// Configuration and model for contour.
@immutable
class AetherContour {
  const AetherContour._(
    this.base,
    this.square,
    this.c4,
    this.c7,
    this.c9,
    this.c12,
    this.c8,
  );

  /// The base configuration.
  final double base, square, c4, c7, c9, c12, c8;

  /// Performs blend.
  AetherContour blend(AetherContour to, double t) {
    if (t <= 0) return this;
    if (t == 1) return to;
    final f = math.min(t, 1.18);
    double mix(double x, double y) => x + (y - x) * f;
    return AetherContour._(
      mix(base, to.base),
      mix(square, to.square),
      mix(c4, to.c4),
      mix(c7, to.c7),
      mix(c9, to.c9),
      mix(c12, to.c12),
      mix(c8, to.c8),
    );
  }

  /// Performs radius at.
  double radiusAt(double theta) {
    var r = base;
    if (square != 0) {
      r +=
          square /
          math.pow(
            math.pow(math.cos(theta).abs(), 4.2) +
                math.pow(math.sin(theta).abs(), 4.2),
            1 / 4.2,
          );
    }
    if (c4 != 0) r += c4 * math.cos(4 * theta);
    if (c7 != 0) r += c7 * math.cos(7 * theta);
    if (c9 != 0) r += c9 * math.cos(9 * theta);
    if (c12 != 0) r += c12 * math.cos(12 * theta);
    if (c8 != 0) r += c8 * math.cos(8 * theta);
    return r;
  }
}

/// Configuration and model for shape geometry.
@immutable
class AetherShapeGeometry {
  /// Creates an [AetherShapeGeometry].
  const AetherShapeGeometry(
    this.contour, {
    this.amplitude = 1,
    this.rotation = 0,
  });

  /// The contour configuration.
  final AetherContour contour;

  /// The amplitude configuration.
  final double amplitude;

  /// Clockwise degrees.
  final double rotation;

  /// The radians value.
  double get radians => rotation * math.pi / 180;

  /// Conservative bound for the shader quad, including rotated squircles.
  /// The superellipse factor ranges from 1 to 2^(1/2 - 1/4.2).
  double get radiusBound {
    final c = contour;
    final square = c.square * amplitude;
    final waves =
        c.c4.abs() + c.c7.abs() + c.c9.abs() + c.c12.abs() + c.c8.abs();
    return .90 +
        (c.base - .90) * amplitude +
        square * (square > 0 ? 1.2 : 1) +
        waves * amplitude.abs();
  }

  /// Performs radius at.
  double radiusAt(double localTheta) =>
      math.max(.15, .90 + (contour.radiusAt(localTheta) - .90) * amplitude);

  /// Performs contains point.
  bool containsPoint(Offset point, Size size) {
    if (size.shortestSide <= 1) return false;
    final dx = 2 * point.dx / size.width - 1,
        dy = 2 * point.dy / size.height - 1;
    final r = radiusAt(math.atan2(dy, dx) - radians);
    return dx * dx + dy * dy <= r * r;
  }
}
