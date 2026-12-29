import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:material_color_utilities/material_color_utilities.dart'
    show Hct;

import '../../rendering/runtime_shader.dart';
import '../backlight.dart';

// Path.addRRect and addRSuperellipse need not share a seam or winding.
// Locate the upward ray once, then use clockwise arc length everywhere.
class BacklightRing {
  BacklightRing(RRect box, bool superellipse)
    : center = box.center,
      metric =
          (superellipse
                  ? (Path()..addRSuperellipse(
                      ui.RSuperellipse.fromRectAndCorners(
                        box.outerRect,
                        topLeft: box.tlRadius,
                        topRight: box.trRadius,
                        bottomLeft: box.blRadius,
                        bottomRight: box.brRadius,
                      ),
                    ))
                  : (Path()..addRRect(box)))
              .computeMetrics()
              .first {
    final tangent = metric.getTangentForOffset(0)!;
    final v = tangent.position - center;
    direction = v.dx * tangent.vector.dy - v.dy * tangent.vector.dx >= 0
        ? 1
        : -1;
    final initial = math.atan2(v.dx, -v.dy);
    var lo = 0.0;
    var hi = metric.length;
    final target = -initial % (2 * math.pi);
    for (var i = 0; i < 18; i++) {
      final mid = (lo + hi) * .5;
      final p = _at(mid) - center;
      if ((math.atan2(p.dx, -p.dy) - initial) % (2 * math.pi) < target) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    start = (lo + hi) * .5;
  }

  final Offset center;
  final ui.PathMetric metric;
  late final double direction;
  late final double start;

  Offset _at(double d) =>
      metric.getTangentForOffset((d * direction) % metric.length)!.position;

  Offset point(double t) => _at(start + t * metric.length);
}

// Each column links matching clock positions on nested contours. The GPU
// interpolates source color along the contour and distance across it.
// Canvas uses the same columns with more radial samples of the same flux.
class BacklightContour {
  BacklightContour(this.box, this.superellipse);

  final RRect box;
  final bool superellipse;
  late final double inset = math.min(
    box.shortestSide * .2,
    (box.shortestSide * .075).clamp(2.5, 4.0),
  );
  late final BacklightRing emitter = ring(-inset);
  late final int count = (emitter.metric.length / 2).ceil().clamp(64, 1024);
  late final points = List.generate(count, (i) => emitter.point(i / count));
  late final orbitField = Float64List(count);
  late final orbitBeam = Float64List(count);
  late final sourceAlpha = Float64List(count);
  BacklightMesh? _cached;

  BacklightRing ring(double d) {
    final rect = box.outerRect.inflate(d);
    Radius radius(Radius r) =>
        Radius.elliptical(math.max(0.0, r.x + d), math.max(0.0, r.y + d));
    return BacklightRing(
      RRect.fromRectAndCorners(
        rect,
        topLeft: radius(box.tlRadius),
        topRight: radius(box.trRadius),
        bottomRight: radius(box.brRadius),
        bottomLeft: radius(box.blRadius),
      ).scaleRadii(),
      superellipse,
    );
  }

  BacklightMesh mesh(double inner, double outer, bool gpu) {
    final old = _cached;
    if (old != null &&
        old.inner == inner &&
        old.outer == outer &&
        old.gpu == gpu) {
      return old;
    }
    return _cached = BacklightMesh(this, inner, outer, gpu);
  }
}

class BacklightMesh {
  BacklightMesh(BacklightContour shape, this.inner, this.outer, this.gpu) {
    distances = [
      -inner,
      if (!gpu) ...[-inner * .75, -inner * .5, -inner * .25],
      0,
      if (!gpu)
        for (var i = 1; i < 16; i++) outer * i / 16,
      outer,
    ];
    final n = shape.count;
    final rows = distances.length;
    positions = Float32List(n * rows * 2);
    if (gpu) uv = Float32List(positions.length);
    indices = Uint16List(n * (rows - 1) * 6);
    var k = 0;
    for (var j = 0; j < rows; j++) {
      final d = distances[j];
      final ring = shape.ring(d);
      for (var i = 0; i < n; i++) {
        final a = j * n + i;
        final p = ring.point(i / n);
        positions[2 * a] = p.dx;
        positions[2 * a + 1] = p.dy;
        if (gpu) {
          uv![2 * a] = (d + inner) * 4;
          uv![2 * a + 1] = (i % 2).toDouble();
        }
        if (j == rows - 1) continue;
        final b = j * n + (i + 1) % n;
        indices[k++] = a;
        indices[k++] = b;
        indices[k++] = a + n;
        indices[k++] = a + n;
        indices[k++] = b;
        indices[k++] = b + n;
      }
    }
  }

  final double inner, outer;
  final bool gpu;
  late final List<double> distances;
  late final Float32List positions;
  late final colors = Int32List(positions.length ~/ 2);
  Float32List? uv;
  late final Uint16List indices;
}

double _smooth(double x) {
  final t = x.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

class _Flux {
  _Flux(
    this.spread,
    this.inner,
    this.inset,
    this.power,
    bool dark, {
    this.pulsePhase = -1.0,
  }) : near = dark ? .62 : .64,
       far = dark ? .30 : .32;

  final double spread, inner, inset, power, near, far, pulsePhase;

  // Keep these normalized Lambert kernels in sync with aether_backlight.frag.
  double at(double d) {
    final r = inset + math.max(0.0, d);
    double lambert(double h) {
      final q = (inset * inset + h * h) / (r * r + h * h);
      return q * q;
    }

    final dotFlux = near * lambert(.48 * spread) + far * lambert(1.18 * spread);
    if (pulsePhase >= 0.0) {
      final p = pulsePhase.clamp(0.0, 1.0);
      final inv = 1.0 - p;
      final u = 1.0 - inv * inv * inv;
      final flash = _smooth(p / .08) * (1.0 - _smooth((p - .08) / .34));
      final baseFlux = (.14 + .58 * flash) * dotFlux;
      final x = math.max(0.0, d);
      final wavePos = u * spread * .86;
      final waveSigma = math.max(1.0, spread * (.11 + .10 * u));
      final z = (x - wavePos) / waveSigma;
      final wave = math.exp(-.5 * z * z);
      final env = _smooth(p / .09) * (1.0 - _smooth((p - .55) / .45));
      final waveFlux = (near + far) * (.78 * (1.0 - .30 * u)) * wave * env;
      final pulseMask =
          _smooth(1 + d / inner) * _smooth((spread - d) / (.22 * spread));
      return (power * pulseMask * (baseFlux + waveFlux)).clamp(0.0, 1.0);
    }
    final mask =
        _smooth(1 + d / inner) * _smooth((spread - d) / (.32 * spread));
    return (power * mask * dotFlux).clamp(0.0, 1.0);
  }

  void bind(ui.FragmentShader shader, RRect box, Color tint, bool contour) {
    shader
      ..setFloat(0, box.width)
      ..setFloat(1, box.height)
      ..setFloat(2, box.tlRadiusX)
      ..setFloat(3, box.trRadiusX)
      ..setFloat(4, box.brRadiusX)
      ..setFloat(5, box.blRadiusX)
      ..setColor(6, tint.withValues(alpha: power))
      ..setFloat(10, near)
      ..setFloat(11, far)
      ..setFloat(12, spread)
      ..setFloat(13, inset)
      ..setFloat(14, inner)
      ..setFloat(15, contour ? 1 : 0)
      ..setFloat(16, pulsePhase);
  }
}

class BacklightPainter extends CustomPainter {
  BacklightPainter({
    required this.fade,
    required this.phase,
    required this.style,
    required this.mode,
    required this.color,
    required this.dark,
    required this.reduced,
    required this.shader,
    required this.geometry,
    required this.surface,
    required this.pad,
  }) : super(
         repaint: Listenable.merge([fade, phase, surface.radiusListenable]),
       );

  final Animation<double> fade;
  final ValueListenable<double> phase;
  final AetherBacklightStyle style;
  final AetherBacklightMode mode;
  final Color color;
  final bool dark, reduced;
  final ui.FragmentShader? shader;
  final BacklightContour Function(RRect, bool) geometry;
  final AetherBacklight surface;
  final double pad;

  late final Color _emitterColor = _resolveEmitterColor();
  Color _resolveEmitterColor() {
    if (dark || color.a == 0) return color;
    final hct = Hct.fromInt(color.toARGB32());
    if (hct.chroma < 12) return color;
    final vivid = Hct.from(
      hct.hue,
      math.max(hct.chroma * 1.30, 60.0),
      hct.tone < 54.0 ? 54.0 : hct.tone.clamp(54.0, 64.0),
    );
    return Color(vivid.toInt()).withValues(alpha: color.a);
  }

  late final List<int> _tones = _analogous();
  List<int> _analogous() {
    final base = Hct.fromInt(_emitterColor.toARGB32());
    return [
      for (final delta in const [0, 32, -32])
        Hct.from(base.hue + delta, base.chroma, base.tone).toInt(),
    ];
  }

  // Match Color.lerp's normalized sRGB interpolation before rounding to bytes.
  static int _lerpChannel(int a, int b, double t) {
    final x = (a & 0xff) / 255;
    final y = (b & 0xff) / 255;
    return ((x * (1 - t) + y * t) * 255).round();
  }

  static const _samples = 16;
  static final _weights = _trailWeights();
  static List<double> _trailWeights() {
    final weights = List.generate(
      _samples,
      (i) => math.exp(-3.5 * i / (_samples - 1)),
    );
    final sum = weights.reduce((a, b) => a + b);
    return [for (final w in weights) w / sum];
  }

  // Integrate finite emitters, then calibrate each beam to the same peak.
  // Overlap cannot overdrive the surface, even with four beams on an icon.
  Float64List _orbit(BacklightContour shape, double spread) {
    final field = shape.orbitField..fillRange(0, shape.count, 0);
    final beam = shape.orbitBeam;
    final step = style.sweepFraction / (_samples - 1);
    final sigma = math.max(
      spread * .70,
      shape.emitter.metric.length * step * .83,
    );
    final inv = .5 / (sigma * sigma);
    for (var b = 0; b < style.beamCount; b++) {
      final head = phase.value + b / style.beamCount;
      beam.fillRange(0, beam.length, 0);
      for (var j = 0; j < _samples; j++) {
        final source = shape.emitter.point(head - step * j);
        for (var i = 0; i < beam.length; i++) {
          final p = shape.points[i];
          final dx = p.dx - source.dx;
          final dy = p.dy - source.dy;
          final d = (dx * dx + dy * dy) * inv;
          if (d < 10) beam[i] += _weights[j] * math.exp(-d);
        }
      }
      final peak = beam.reduce(math.max);
      if (peak > 0) {
        for (var i = 0; i < beam.length; i++) {
          field[i] = math.max(field[i], beam[i] / peak);
        }
      }
    }
    return field;
  }

  // Circular convolution of [0, progress] with a smooth finite kernel.
  // Both endpoints wrap across noon, including near-empty and near-full arcs.
  double _progress(double t, double feather) {
    final value = style.progress ?? 0;
    if (value <= 0) return .025;
    if (value >= 1) return 1;
    double edge(double x) => _smooth(.5 + x / (2 * feather));
    double interval(double x) => edge(x) - edge(x - value);
    return .025 + .975 * (interval(t - 1) + interval(t) + interval(t + 1));
  }

  // Project source radiance onto the columns of the receiving surface.
  // Keep source alpha in _Flux so HCT conversion cannot change it.
  void _fillMeshColors(
    BacklightContour shape,
    BacklightMesh mesh,
    _Flux flux,
    double spread,
  ) {
    final t = phase.value;
    final box = shape.box;
    final count = shape.count;
    final colors = mesh.colors;
    final tint = _emitterColor.toARGB32() & 0xffffff;
    // Canvas needs full precision until the radial gain has been applied.
    final sourceAlpha = mesh.gpu ? null : shape.sourceAlpha;
    void write(int i, int rgb, double energy) {
      final alpha = energy.clamp(0.0, 1.0);
      if (sourceAlpha == null) {
        colors[i] = rgb | ((alpha * 255).round() << 24);
      } else {
        colors[i] = rgb;
        sourceAlpha[i] = alpha;
      }
    }

    switch (mode) {
      case AetherBacklightMode.orbit:
        final field = _orbit(shape, spread);
        for (var i = 0; i < count; i++) {
          write(i, tint, .07 + .93 * field[i]);
        }
      case AetherBacklightMode.shimmer:
        const slope = .42;
        final extent = box.width + slope * box.height;
        final sigma = math.max(spread * .75, extent * .095);
        final center = (extent + 6 * sigma) * t - 3 * sigma;
        final envelope = _smooth(math.min(t, 1 - t) * 8);
        for (var i = 0; i < count; i++) {
          final p = shape.points[i];
          final x = (p.dx + slope * p.dy - center) / sigma;
          write(i, tint, .10 + .90 * math.exp(-.5 * x * x) * envelope);
        }
      case AetherBacklightMode.pendulum:
        // Travel on the bottom arc, including a portion of the curved ends
        // on pill and circular buttons. Align the ellipse with its tangent.
        final length = shape.emitter.metric.length;
        final travel = math.min(.19, (box.width * .42 - shape.inset) / length);
        final u = .5 + travel * math.cos(2 * math.pi * t);
        final center = shape.emitter.point(u);
        final axis =
            shape.emitter.point(u + .002) - shape.emitter.point(u - .002);
        final tangent = axis / math.max(axis.distance, .0001);
        final rx = math.max(box.width * .19, spread);
        final ry = math.max(shape.inset, spread * .72);
        for (var i = 0; i < count; i++) {
          final dx = shape.points[i].dx - center.dx;
          final dy = shape.points[i].dy - center.dy;
          final x = (dx * tangent.dx + dy * tangent.dy) / rx;
          final y = (dy * tangent.dx - dx * tangent.dy) / ry;
          write(i, tint, .07 + .93 * (1 - _smooth(.5 * (x * x + y * y))));
        }
      case AetherBacklightMode.aurora:
        final tones = _tones;
        for (var i = 0; i < count; i++) {
          final u = ((i / count - t) % 1) * 3;
          final index = u.floor();
          final a = tones[index % 3];
          final b = tones[(index + 1) % 3];
          final f = _smooth(u - index);
          final rgb =
              (_lerpChannel(a >> 16, b >> 16, f) << 16) |
              (_lerpChannel(a >> 8, b >> 8, f) << 8) |
              _lerpChannel(a, b, f);
          write(i, rgb, 1);
        }
      case AetherBacklightMode.progress:
        final feather = (spread * .5 / shape.emitter.metric.length).clamp(
          .01,
          .10,
        );
        for (var i = 0; i < count; i++) {
          write(i, tint, _progress(i / count, feather));
        }
      default:
        colors.fillRange(0, count, 0xff000000 | tint);
        sourceAlpha?.fillRange(0, count, 1);
    }

    final rows = mesh.distances.length;
    if (sourceAlpha == null) {
      for (var row = 1; row < rows; row++) {
        colors.setRange(row * count, (row + 1) * count, colors);
      }
    } else {
      // Work backwards so the first row can supply unattenuated RGB.
      for (var row = rows - 1; row >= 0; row--) {
        final gain = 255 * flux.at(mesh.distances[row]);
        for (var i = 0; i < count; i++) {
          final alpha = (sourceAlpha[i] * gain).round().clamp(0, 255);
          colors[row * count + i] = (colors[i] & 0xffffff) | (alpha << 24);
        }
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final layoutRect = (Offset.zero & size).deflate(pad);
    final inflate = surface.inflateResolver?.call() ?? 0.0;
    final rect = layoutRect.inflate(inflate);
    if (rect.shortestSide < .01 ||
        rect.isEmpty ||
        color.a == 0 ||
        fade.value <= 0) {
      return;
    }
    final radius = surface.radiusResolver?.call() ?? surface.borderRadius;
    final box = radius.toRRect(Offset.zero & rect.size).scaleRadii();
    final shape = geometry(box, surface.superellipse);
    final short = rect.shortestSide;
    final circularIcon =
        short <= 56 &&
        box.longestSide <= short * 1.1 &&
        box.tlRadiusX >= short * .40 &&
        box.trRadiusX >= short * .40 &&
        box.blRadiusX >= short * .40 &&
        box.brRadiusX >= short * .40;
    var spread = math.min(style.spread, short * (circularIcon ? .36 : .65));
    if (spread <= 0) return;
    var power = color.a * style.intensity * fade.value;
    if (circularIcon) {
      power *= .85;
    }
    if (!surface.opaqueSurface) {
      spread *= .78;
      power *= .86;
    }
    if (reduced) {
      spread = math.min(3.0, spread);
      power *= .75;
    }
    final t = phase.value;
    double extent = spread;
    double pulsePhase = -1.0;
    if (mode == AetherBacklightMode.breathe) {
      extent = spread * 1.06;
      final wave = t < .44
          ? .5 - .5 * math.cos(math.pi * t / .44)
          : .5 + .5 * math.cos(math.pi * (t - .44) / .56);
      final breath = math.pow(wave, 1.35).toDouble();
      power *= .10 + .90 * breath;
      spread *= .74 + .32 * breath;
    } else if (mode == AetherBacklightMode.pulse) {
      spread = math.min(spread * 1.35, short * (circularIcon ? .48 : .85));
      extent = spread;
      pulsePhase = t;
    }
    if (power <= 0) return;
    final inner = math.min(
      short * .25,
      surface.opaqueSurface ? 1.25 : math.min(4.0, extent * .55),
    );
    final flux = _Flux(
      spread,
      inner,
      shape.inset,
      power,
      dark,
      pulsePhase: pulsePhase,
    );
    final paint = Paint()
      ..blendMode = dark ? BlendMode.screen : BlendMode.srcOver;
    final program = shader;
    final uniform =
        mode == AetherBacklightMode.solid ||
        mode == AetherBacklightMode.breathe ||
        mode == AetherBacklightMode.pulse;
    final analytic =
        program != null &&
        uniform &&
        !surface.superellipse &&
        box.tlRadiusX == box.tlRadiusY &&
        box.trRadiusX == box.trRadiusY &&
        box.blRadiusX == box.blRadiusY &&
        box.brRadiusX == box.brRadiusY;
    canvas.save();
    canvas.translate(rect.left, rect.top);
    try {
      if (program != null) {
        flux.bind(
          program,
          box,
          analytic ? _emitterColor : const Color(0xffffffff),
          !analytic,
        );
        paint.shader = program;
      }
      if (analytic) {
        paint.isAntiAlias = false;
        canvas.drawRect(box.outerRect.inflate(extent), paint);
        return;
      }
      final mesh = shape.mesh(inner, extent, program != null);
      // Reuse the packed buffer. Vertices.raw copies it into the display list.
      _fillMeshColors(shape, mesh, flux, spread);
      final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        mesh.positions,
        colors: mesh.colors,
        indices: mesh.indices,
        textureCoordinates: mesh.uv,
      );
      canvas.drawVertices(vertices, BlendMode.modulate, paint);
      vertices.dispose();
    } finally {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(BacklightPainter old) =>
      old.style != style ||
      old.mode != mode ||
      old.color != color ||
      old.dark != dark ||
      old.reduced != reduced ||
      old.shader != shader ||
      old.surface.opaqueSurface != surface.opaqueSurface ||
      old.surface.borderRadius != surface.borderRadius ||
      old.surface.radiusListenable != surface.radiusListenable ||
      old.surface.radiusResolver != surface.radiusResolver ||
      old.surface.inflateResolver != surface.inflateResolver ||
      old.surface.superellipse != surface.superellipse ||
      old.pad != pad;

  @override
  bool hitTest(Offset position) => false;
}
