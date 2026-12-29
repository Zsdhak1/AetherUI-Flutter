/// Opt-in paint experiments for the Gallery. Normal controls only participate
/// when a lab scope is present above them.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'src/core/backlight.dart';
import 'src/core/elevation_shadow.dart';
import 'src/motion/controller.dart';
import 'src/motion/spring_spec.dart';
import 'src/tokens/motion.dart';

/// Defines the available finish options.
enum AetherFinish {
  /// The flat option.
  flat,

  /// The shadow option.
  shadow,

  /// The relief option.
  relief,

  /// The dynamic option.
  dynamic,
}

/// One latch per pointer gesture. Units are intervals between adjacent stops.
/// A wider escape radius prevents pointer noise from toggling the latch.
class AetherDetent {
  int? _held;

  /// Performs reset.
  void reset() => _held = null;

  /// Performs capture.
  int? capture(double position, double strength) {
    if (strength <= 0) {
      reset();
      return null;
    }
    final nearest = position.round();
    final radius = strength.clamp(0.0, 1.0) * (_held == nearest ? .38 : .26);
    _held = (position - nearest).abs() <= radius ? nearest : null;
    return _held;
  }
}

/// A shared light above the top centre of the visible page. Resolve the
/// moving face in view coordinates at paint time, including in overlay portals.
class AetherPageLight {
  /// Creates an [AetherPageLight].
  const AetherPageLight(this.page, this.scroll);

  /// The page configuration.
  final GlobalKey page;

  /// The scroll configuration.
  final Listenable scroll;

  /// Computes or performs project.
  static Offset project(Offset point, Size viewport) {
    if (viewport.isEmpty) return const Offset(0, 1);
    final x = (point.dx / viewport.width).clamp(0.0, 1.0);
    final y = (point.dy / viewport.height).clamp(0.0, 1.0);
    return Offset((2 * x - 1) * .92, .68 + .48 * y);
  }

  /// Performs at.
  Offset at(BuildContext anchor, Offset local) {
    final viewport = page.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.attached || !viewport.hasSize) {
      return const Offset(0, 1);
    }
    if (!anchor.mounted) return const Offset(0, 1);
    final box = anchor.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) {
      return const Offset(0, 1);
    }
    final point = viewport.globalToLocal(box.localToGlobal(local));
    return project(point, viewport.size);
  }
}

/// Opt-in mechanics of the right-hand depth specimen. Distances are logical
/// pixels. Pull, detent and rebound are fractions of their tuning ranges.
@immutable
class AetherDepth {
  /// Creates an [AetherDepth].
  AetherDepth({
    required this.thickness,
    required this.gap,
    required this.rise,
    required this.pull,
    required this.detent,
    required this.rebound,
  });

  /// The thickness configuration.
  final double thickness, gap, rise, pull, detent, rebound;

  @override
  bool operator ==(Object other) =>
      other is AetherDepth &&
      (thickness, gap, rise, pull, detent, rebound) ==
          (
            other.thickness,
            other.gap,
            other.rise,
            other.pull,
            other.detent,
            other.rebound,
          );

  @override
  int get hashCode => Object.hash(thickness, gap, rise, pull, detent, rebound);

  /// Performs clearance.
  double clearance(double amount) =>
      gap * (1 + amount.clamp(-1.0, 0.0)) + rise * amount.clamp(0.0, 1.0);

  // The derivative stays positive. Integers and midpoints never move, so the
  // detents cannot change which segment a release commits.
  /// Performs engage.
  double engage(double position) =>
      position -
      .36 * detent * math.sin(2 * math.pi * position) / (2 * math.pi);

  // Start close to 1:1, then increase resistance continuously near the limit.
  /// Performs stretch.
  double stretch(double distance, double limit) {
    final reach = limit * (.5 + pull);
    return distance / (1 + distance.abs() / reach);
  }

  /// The follow configuration.
  late final AetherSpringPair follow = (
    enter: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 9800 - 1800 * detent,
      dampingRatio: .89 - .16 * rebound,
    ),
    exit: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 840,
      dampingRatio: 1 - .65 * rebound,
    ),
  );

  /// The grip configuration.
  late final AetherSpringPair grip = (
    enter: AetherMotionTokens.grabLift.enter,
    exit: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 920,
      dampingRatio: 1 - .59 * rebound,
    ),
  );
}

/// Percentages are normalized to 0..1. Lengths are logical pixels.
/// [direction] is the horizontal offset of a light above the surface.
typedef AetherLighting = ({
  double direction,
  double intensity,
  double edge,
  double recess,
  double opacity,
  double distance,
  double blur,
  double lift,
  double parallax,
});

/// Official presets for [AetherSurfaceLab].
enum AetherSurfacePreset {
  /// The subtle option.
  subtle,

  /// The standard option.
  standard,

  /// The expressive option.
  expressive,
}

/// Immutable bundle of lighting and tactile depth tuning.
@immutable
class AetherSurfaceProfile {
  /// Creates an [AetherSurfaceProfile].
  const AetherSurfaceProfile({
    required this.finish,
    required this.lighting,
    this.restDistance,
    this.depth,
    this.tactile = true,
  });

  /// The finish configuration.
  final AetherFinish finish;

  /// The lighting configuration.
  final AetherLighting lighting;

  /// The rest distance configuration.
  final double? restDistance;

  /// The depth configuration.
  final AetherDepth? depth;

  /// Whether tactile is enabled.
  final bool tactile;
}

/// Inherited scope providing surface lab to descendants.
class AetherSurfaceLab extends InheritedWidget {
  /// Creates an [AetherSurfaceLab].
  const AetherSurfaceLab({
    super.key,
    required this.finish,
    required this.lighting,
    this.restDistance,
    this.depth,
    this.tactile = true,
    this.enabled = true,
    this.pageLight,
    this.preview,
    required super.child,
  });

  /// Apply an official preset without manually filling lighting/depth fields.
  factory AetherSurfaceLab.preset(
    AetherSurfacePreset preset, {
    Key? key,
    AetherPageLight? pageLight,
    AetherSpringController? preview,
    bool? tactile,
    bool enabled = true,
    required Widget child,
  }) {
    final profile = profileOf(preset);
    return AetherSurfaceLab(
      key: key,
      finish: profile.finish,
      lighting: profile.lighting,
      restDistance: profile.restDistance,
      depth: profile.depth,
      tactile: tactile ?? profile.tactile,
      enabled: enabled,
      pageLight: pageLight,
      preview: preview,
      child: child,
    );
  }

  /// Resolve the canonical lighting and depth profile for [preset].
  static AetherSurfaceProfile profileOf(AetherSurfacePreset preset) =>
      switch (preset) {
        AetherSurfacePreset.subtle => AetherSurfaceProfile(
          finish: AetherFinish.dynamic,
          lighting: (
            direction: 0.0,
            intensity: 0.55,
            edge: 0.22,
            recess: 1.25,
            opacity: 0.16,
            distance: 1.25,
            blur: 5.0,
            lift: 1.15,
            parallax: 0.35,
          ),
          restDistance: 1.0,
          depth: AetherDepth(
            thickness: 0.75,
            gap: 0.0,
            rise: 10.0,
            pull: 0.25,
            detent: 0.45,
            rebound: 0.35,
          ),
        ),
        AetherSurfacePreset.standard => AetherSurfaceProfile(
          finish: AetherFinish.dynamic,
          lighting: (
            direction: 0.0,
            intensity: 0.85,
            edge: 0.34,
            recess: 2.0,
            opacity: 0.30,
            distance: 2.0,
            blur: 6.0,
            lift: 1.6,
            parallax: 0.60,
          ),
          restDistance: 1.5,
          depth: AetherDepth(
            thickness: 1.25,
            gap: 0.0,
            rise: 18.0,
            pull: 0.40,
            detent: 0.60,
            rebound: 0.58,
          ),
        ),
        AetherSurfacePreset.expressive => AetherSurfaceProfile(
          finish: AetherFinish.dynamic,
          lighting: (
            direction: 0.0,
            intensity: 0.85,
            edge: 0.38,
            recess: 3.5,
            opacity: 0.36,
            distance: 3.0,
            blur: 5.5,
            lift: 2.4,
            parallax: 0.85,
          ),
          restDistance: 2.0,
          depth: AetherDepth(
            thickness: 1.5,
            gap: 0.0,
            rise: 24.0,
            pull: 0.48,
            detent: 0.68,
            rebound: 0.78,
          ),
        ),
      };

  /// The finish configuration.
  final AetherFinish finish;

  /// The lighting configuration.
  final AetherLighting lighting;

  /// Optional A/B override. The peak remains the M3 distance at full travel.
  final double? restDistance;

  /// The depth configuration.
  final AetherDepth? depth;

  /// Whether tactile is enabled.
  final bool tactile, enabled;

  /// The page light configuration.
  final AetherPageLight? pageLight;

  /// The feel value.
  AetherDepth? get feel => tactile ? depth : null;

  /// Shared lift floor for the comparison handles only. Does not claim input.
  final AetherSpringController? preview;

  /// Performs handle lift.
  double handleLift(double actual) {
    final floor = preview?.value ?? 0;
    return floor > 0 ? math.max(actual, floor) : actual;
  }

  /// Computes or performs maybe of.
  static AetherSurfaceLab? maybeOf(BuildContext context) {
    final lab = context.dependOnInheritedWidgetOfExactType<AetherSurfaceLab>();
    return lab != null && lab.enabled ? lab : null;
  }

  @override
  bool updateShouldNotify(AetherSurfaceLab oldWidget) =>
      finish != oldWidget.finish ||
      lighting != oldWidget.lighting ||
      restDistance != oldWidget.restDistance ||
      depth != oldWidget.depth ||
      tactile != oldWidget.tactile ||
      enabled != oldWidget.enabled ||
      pageLight != oldWidget.pageLight ||
      preview != oldWidget.preview;

  /// Whether animated is active.
  bool get animated => finish == AetherFinish.dynamic;

  /// Whether beveled is active.
  bool get beveled => animated || finish == AetherFinish.relief;

  // Cast shadows away from the light. Retain a vertical offset for top light.
  Offset _cast(BuildContext? anchor, Path face, Offset origin) =>
      pageLight != null && anchor != null
      ? pageLight!.at(anchor, origin + face.getBounds().center)
      : Offset(-lighting.direction * .72, 1);

  Paint _shade(double alpha, double sigma) {
    final paint = Paint()
      ..color = const Color(0xff000000)
          .withValues(alpha: alpha.clamp(0.0, 1.0));
    if (sigma > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, sigma);
    return paint;
  }

  /// Draw before the opaque face. Negative travel seats a pressed button;
  /// positive travel lifts a handle. Only the shadow lags behind the pointer.
  void cast(
    Canvas canvas,
    Path face, {
    Color fill = const Color(0xff808080),
    BuildContext? anchor,
    Offset origin = Offset.zero,
    double travel = 0,
    Offset motion = Offset.zero,
    double height = 1,
  }) {
    if (finish == AetherFinish.flat) return;
    final ray = _cast(anchor, face, origin);
    final body = depth;
    if (body != null) {
      // The side wall belongs to the solid. Its length and colour stay the
      // same in flight, including when the shadow is switched off.
      final h = body.clearance(travel) + (height - 1) * lighting.distance;
      final lag = motion * (lighting.parallax * (h / 8).clamp(0.0, 1.0));
      final base = Offset(0, body.thickness);
      final gap = math.max(0.0, h);
      final alpha = lighting.opacity * lighting.intensity;
      if (alpha > 0) {
        final sigma = lighting.blur * .5 * math.sqrt(1 + gap / 8);
        canvas.drawPath(
          face.shift(base + ray * gap - lag),
          _shade(alpha, sigma),
        );
        canvas.drawPath(
          face.shift(base + ray * .45),
          _shade(alpha * .65 / (1 + gap), .8),
        );
      }
      if (body.thickness > 0) {
        final edge = Color.alphaBlend(
          const Color(
            0xff000000,
          ).withValues(alpha: (.19 + .27 * lighting.intensity).clamp(0.0, 1.0)),
          fill,
        );
        final side = Paint()..color = edge;
        // Overlapping silhouettes fill narrow concavities as well as pills.
        final steps = body.thickness.ceil();
        for (int i = steps; i > 0; i--) {
          canvas.drawPath(face.shift(base * (i / steps)), side);
        }
      }
      return;
    }
    if (lighting.opacity <= 0) return;
    final extra = animated ? travel.clamp(-1.0, 1.0) * lighting.lift : 0.0;
    final z = math.max(0.0, height + extra);
    if (z == 0) return;
    final lag = animated ? motion * lighting.parallax : Offset.zero;
    // Only shorten the offset at rest. Keep the existing blur, contact shade,
    // press and parallax equations so the two paths converge at full lift.
    final rest = restDistance;
    final pullIn = animated && rest != null
        ? (lighting.distance - rest.clamp(0.0, lighting.distance)) *
              (1 - travel.clamp(0.0, 1.0)) *
              math.min(1.0, z)
        : 0.0;
    final delta = ray * (lighting.distance * z - pullIn) - lag;
    final sigma = lighting.blur * .5 * math.sqrt(z);
    final alpha = lighting.opacity * lighting.intensity * math.min(1.0, z);
    canvas.drawPath(face.shift(delta), _shade(alpha, sigma));
    // Narrow contact shading recedes as the object separates from its bed.
    if (sigma > 0) {
      canvas.drawPath(
        face.shift(delta * .32),
        _shade(alpha * .58 / math.max(1.0, z), sigma * .32),
      );
    }
  }

  /// Shade the rim only. Inverse coverage of a translated copy of the same
  /// outline also works for concave and morphing contours. No face gradient.
  void rim(
    Canvas canvas,
    Path face, {
    bool inset = false,
    double travel = 0,
    BuildContext? anchor,
    Offset origin = Offset.zero,
  }) {
    if (!beveled || lighting.intensity <= 0) return;
    final amount = animated ? travel.clamp(-1.0, 1.0) : 0.0;
    final strength = lighting.intensity * (1 + .28 * amount);
    final ray = _cast(anchor, face, origin);
    final direction = ray * (inset ? -1 : 1);
    final bounds = face.getBounds().inflate(24);
    Path outside(Offset delta) => Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(bounds)
      ..addPath(face, delta);
    canvas.save();
    canvas.clipPath(face, doAntiAlias: true);
    if (inset && lighting.recess > 0) {
      final d = lighting.recess * (1 - .35 * amount);
      canvas.drawPath(outside(ray * d), _shade(.37 * strength, d * .82));
    }
    if (lighting.edge > 0) {
      canvas.drawPath(
        outside(-direction * 1.15),
        _shade(lighting.edge * .70 * strength, 0),
      );
      canvas.drawPath(
        outside(direction * .95),
        Paint()
          ..color = const Color(0xffffffff)
              .withValues(alpha: (lighting.edge * strength).clamp(0.0, 1.0)),
      );
    }
    canvas.restore();
  }
}

/// Reusable painter that renders a rounded surface with [AetherSurfaceLab]
/// lighting (either raised cast+rim or recessed inset rim) and optional
/// hairline border. Automatically repaints on [AetherPageLight.scroll].
class AetherSurfaceFinishPainter extends CustomPainter {
  /// Creates an [AetherSurfaceFinishPainter].
  AetherSurfaceFinishPainter({
    required this.lab,
    required this.anchor,
    required this.borderRadius,
    required this.fill,
    this.borderColor,
    this.borderWidth = 0,
    this.inset = false,
    this.castShadow = true,
    this.paintFill = true,
    this.height = 1,
    this.travel = 0,
    this.motion = Offset.zero,
    this.origin = Offset.zero,
  }) : super(repaint: lab.pageLight?.scroll);

  /// The lab configuration.
  final AetherSurfaceLab lab;

  /// The anchor configuration.
  final BuildContext anchor;

  /// Corner radius geometry.
  final BorderRadius borderRadius;

  /// The fill configuration.
  final Color fill;

  /// The border color configuration.
  final Color? borderColor;

  /// The border width configuration.
  final double borderWidth, height, travel;

  /// Whether inset is enabled.
  final bool inset, castShadow, paintFill;

  /// The motion configuration.
  final Offset motion, origin;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final box = borderRadius.toRRect(Offset.zero & size).scaleRadii();
    final shape = Path()..addRRect(box);
    if (!inset && castShadow) {
      lab.cast(
        canvas,
        shape,
        fill: fill,
        height: height,
        travel: travel,
        motion: motion,
        anchor: anchor,
        origin: origin,
      );
    }
    if (paintFill && fill.a > 0) {
      canvas.drawRRect(box, Paint()..color = fill);
    }
    lab.rim(
      canvas,
      shape,
      inset: inset,
      travel: travel,
      anchor: anchor,
      origin: origin,
    );
    final line = borderColor;
    if (line != null && borderWidth > 0) {
      canvas.drawRRect(
        box.deflate(borderWidth / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth
          ..color = line,
      );
    }
  }

  @override
  bool shouldRepaint(AetherSurfaceFinishPainter old) =>
      old.lab != lab ||
      old.borderRadius != borderRadius ||
      old.fill != fill ||
      old.borderColor != borderColor ||
      old.borderWidth != borderWidth ||
      old.inset != inset ||
      old.castShadow != castShadow ||
      old.paintFill != paintFill ||
      old.height != height ||
      old.travel != travel ||
      old.motion != motion ||
      old.origin != origin;

  @override
  bool? hitTest(Offset position) => false;
}

class _AetherSurfaceCastPainter extends CustomPainter {
  _AetherSurfaceCastPainter({
    required this.lab,
    required this.anchor,
    required this.borderRadius,
    required this.fill,
    required this.height,
    required this.travel,
    required this.motion,
    required this.origin,
  }) : super(repaint: lab.pageLight?.scroll);

  final AetherSurfaceLab lab;
  final BuildContext anchor;
  final BorderRadius borderRadius;
  final Color fill;
  final double height, travel;
  final Offset motion, origin;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final box = borderRadius.toRRect(Offset.zero & size).scaleRadii();
    final shape = Path()..addRRect(box);
    lab.cast(
      canvas,
      shape,
      fill: fill,
      height: height,
      travel: travel,
      motion: motion,
      anchor: anchor,
      origin: origin,
    );
  }

  @override
  bool shouldRepaint(_AetherSurfaceCastPainter old) =>
      old.lab != lab ||
      old.anchor != anchor ||
      old.borderRadius != borderRadius ||
      old.fill != fill ||
      old.height != height ||
      old.travel != travel ||
      old.motion != motion ||
      old.origin != origin;

  @override
  bool hitTest(Offset position) => false;
}

/// Tree-stable surface container that switches between [AetherSurfaceLab]
/// lighting and standard [AetherElevationShadow] + [BoxDecoration] without
/// changing Element types or remounting [child].
class AetherSurfaceBox extends StatelessWidget {
  /// Creates an [AetherSurfaceBox].
  const AetherSurfaceBox({
    super.key,
    required this.borderRadius,
    required this.fill,
    this.lab,
    this.borderColor,
    this.borderWidth = 0,
    this.elevation = 0,
    this.inset = false,
    this.castShadow = true,
    this.paintFill = true,
    this.height = 1,
    this.travel = 0,
    this.motion = Offset.zero,
    this.origin = Offset.zero,
    this.boxShadow,
    this.borderStrokeAlign = BorderSide.strokeAlignInside,
    this.backlight,
    this.backlightOpaqueSurface,
    this.backlightIncludeSemantics = true,
    this.child,
  });

  /// Corner radius geometry.
  final BorderRadius borderRadius;

  /// The fill configuration.
  final Color fill;

  /// The lab configuration.
  final AetherSurfaceLab? lab;

  /// The border color configuration.
  final Color? borderColor;

  /// The border width configuration.
  final double borderWidth, height, travel, borderStrokeAlign;

  /// The elevation configuration.
  final int elevation;

  /// Whether inset is enabled.
  final bool inset, castShadow, paintFill;

  /// The motion configuration.
  final Offset motion, origin;

  /// The box shadow configuration.
  final List<BoxShadow>? boxShadow;

  /// Optional underlight spill configuration.
  final AetherBacklightStyle? backlight;

  /// Whether backlight opaque surface is enabled.
  final bool? backlightOpaqueSurface;

  /// Whether backlight include semantics is enabled.
  final bool backlightIncludeSemantics;

  /// The child widget below this widget in the tree.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final activeLab = lab;
    final useLab = activeLab != null;
    return AetherElevationShadow(
      elevation: useLab ? 0 : elevation,
      borderRadius: borderRadius,
      child: CustomPaint(
        painter: useLab && !inset && castShadow
            ? _AetherSurfaceCastPainter(
                lab: activeLab,
                anchor: context,
                borderRadius: borderRadius,
                fill: fill,
                height: height,
                travel: travel,
                motion: motion,
                origin: origin,
              )
            : null,
        child: AetherBacklight(
          style: backlight,
          borderRadius: borderRadius,
          opaqueSurface: backlightOpaqueSurface ?? (paintFill && fill.a >= .85),
          includeSemantics: backlightIncludeSemantics,
          child: CustomPaint(
            painter: useLab
                ? AetherSurfaceFinishPainter(
                    lab: activeLab,
                    anchor: context,
                    borderRadius: borderRadius,
                    fill: fill,
                    borderColor: borderColor,
                    borderWidth: borderWidth,
                    inset: inset,
                    castShadow: false,
                    paintFill: paintFill,
                    height: height,
                    travel: travel,
                    motion: motion,
                    origin: origin,
                  )
                : null,
            child: DecoratedBox(
              decoration: useLab
                  ? (boxShadow == null
                        ? const BoxDecoration()
                        : BoxDecoration(
                            borderRadius: borderRadius,
                            boxShadow: boxShadow,
                          ))
                  : BoxDecoration(
                      color: paintFill ? fill : null,
                      borderRadius: borderRadius,
                      border: borderColor != null && borderWidth > 0
                          ? Border.all(
                              color: borderColor!,
                              width: borderWidth,
                              strokeAlign: borderStrokeAlign,
                            )
                          : null,
                      boxShadow: boxShadow,
                    ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
