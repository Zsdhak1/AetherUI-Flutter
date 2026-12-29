import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FragmentShader;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../core/motion_effects.dart';
import '../rendering/runtime_shader.dart';
import '_internal/control_primitives.dart';

class AetherProgressBar extends StatefulWidget {
  const AetherProgressBar({
    super.key,
    this.value,
    this.wavy = false,
    this.forceFallback = false,
    this.showStopIndicator = true,
    this.enabled = true,
    this.trackGap = 4.0,
    this.waveAmplitude = 3.0,
    this.waveLength = 32.0,
    this.tone,
    this.color,
    this.trackColor,
    this.height,
  }) : assert(height == null || height > 0);

  /// Null selects an indeterminate sweep.
  final double? value;
  final bool forceFallback, wavy, showStopIndicator, enabled;
  final double trackGap, waveAmplitude, waveLength;
  final AetherTone? tone;
  final Color? color, trackColor;
  final double? height;
  @override
  State<AetherProgressBar> createState() => _ProgressState();
}

class _ProgressState extends State<AetherProgressBar>
    with
        SingleTickerProviderStateMixin,
        ControlSpringsMixin<AetherProgressBar>,
        RuntimeShader<AetherProgressBar> {
  double get fraction => (widget.value ?? 0).clamp(0.0, 1.0);
  late final progress = spring(fraction);
  late final _waveAmpFactor = AetherTimedScalar(
    widget.wavy && widget.enabled ? 1.0 : 0.0,
  );
  late final _sheen = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  double _lastPos = 0.0;
  bool _init = false;

  @override
  void initState() {
    super.initState();
    _lastPos = fraction;
    _init = true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _waveAmpFactor.reduceMotion = reduced;
    if (reduced) {
      progress.snapTo(fraction);
      _sheen
        ..stop()
        ..value = 0.0;
    }
  }

  @override
  void didUpdateWidget(AetherProgressBar old) {
    super.didUpdateWidget(old);
    final sweep = widget.value == null;
    if (_init && !sweep && !reduced && _lastPos < 0.995 && fraction >= 0.995) {
      unawaited(_sheen.forward(from: 0.0));
    }
    _lastPos = fraction;
    _waveAmpFactor.animateTo(
      widget.wavy && widget.enabled ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _waveAmpFactor.dispose();
    _sheen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context), sweep = widget.value == null;
    final thickness = widget.height ?? 4.0;
    final paintHeight = widget.wavy
        ? math.max(
            12.0,
            thickness + math.max(0.0, widget.waveAmplitude) * 2 + 2,
          )
        : thickness;
    final shader = thickness >= 4.0
        ? shaderFor(
            'aether_linear_progress',
            forceFallback: widget.forceFallback,
          )
        : null;
    final group = widget.tone?.resolve(c);
    final ink = !widget.enabled
        ? c.onSurface.withValues(alpha: 0.38)
        : (widget.color ?? group?.base ?? c.primary);
    final track = !widget.enabled
        ? c.onSurface.withValues(alpha: 0.12)
        : (widget.trackColor ??
              (group != null
                  ? group.container
                  : widget.color != null
                  ? widget.color!.withValues(alpha: .18)
                  : c.secondaryContainer));
    final aa = .7 / View.of(context).devicePixelRatio;
    progress.drive(AetherMotionTokens.progress, true, fraction);
    _waveAmpFactor.animateTo(
      widget.wavy && widget.enabled ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
    return Semantics(
      value: sweep ? null : '${(fraction * 100).round()}%',
      child: ControlLoop(
        spring: progress,
        running:
            sweep ||
            (widget.wavy &&
                widget.enabled &&
                fraction > 0.005 &&
                fraction < 0.995),
        builder: (clock) => CustomPaint(
          size: Size(200, paintHeight),
          painter: AetherLinearProgressPainter(
            clock: clock,
            progress: progress,
            ink: ink,
            trackColor: track,
            wavy: widget.wavy,
            sweep: sweep,
            showStopIndicator: widget.showStopIndicator,
            strokeWidth: thickness,
            shader: shader,
            aa: aa,
            waveAmpFactor: _waveAmpFactor,
            waveAmplitude: widget.waveAmplitude,
            waveLength: widget.waveLength,
            trackGap: widget.trackGap,
            sheen: _sheen,
            reduced: reduced,
          ),
        ),
      ),
    );
  }
}

class AetherLinearProgressPainter extends CustomPainter {
  AetherLinearProgressPainter({
    required this.clock,
    required this.progress,
    required this.ink,
    required this.trackColor,
    required this.wavy,
    required this.sweep,
    required this.showStopIndicator,
    this.strokeWidth = 4,
    this.shader,
    this.aa = .7,
    this.waveAmpFactor,
    this.waveAmplitude = 3.0,
    this.waveLength = 32.0,
    this.trackGap = 4.0,
    this.sheen,
    this.reduced = false,
  }) : super(
         repaint: Listenable.merge([clock, progress, waveAmpFactor, sheen]),
       );
  final Animation<double> clock;
  final AetherSpringController progress;
  final Color ink, trackColor;
  final bool wavy, sweep, showStopIndicator, reduced;
  final FragmentShader? shader;
  final double aa, strokeWidth, waveAmplitude, waveLength, trackGap;
  final AetherTimedScalar? waveAmpFactor;
  final Animation<double>? sheen;

  double get _sheenPos {
    final s = sheen;
    if (s == null || s.value <= 0.0 || s.value >= 1.0) return -1.0;
    return -0.25 + 1.5 * Curves.easeOutCubic.transform(s.value);
  }

  void _drawFlatPill(
    Canvas canvas,
    double x0,
    double x1,
    double cy,
    double thickness,
    Color color,
    double totalWidth,
  ) {
    final left = math.max(0.0, x0);
    final right = math.min(totalWidth, x1);
    final w = right - left;
    if (w <= 0.25) return;
    final rad = math.min(w, thickness) * 0.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, cy - thickness * 0.5, w, thickness),
        Radius.circular(rad),
      ),
      Paint()..color = color,
    );
  }

  void _drawWavySegment(
    Canvas canvas,
    double x0,
    double x1,
    double cy,
    double thickness,
    double effAmp,
    double wl,
    double phaseCycles,
    Color color,
    double sheenPos,
    double totalWidth,
  ) {
    final left = math.max(0.0, x0);
    final right = math.min(totalWidth, x1);
    final w = right - left;
    if (w <= 0.25) return;
    final segAmp = wavy
        ? effAmp * aetherSmoothstep(thickness * 1.15, thickness * 3.0, w)
        : 0.0;
    if (segAmp <= 0.08) {
      _drawFlatPill(canvas, left, right, cy, thickness, color, totalWidth);
      if (sheenPos >= -0.25 && sheenPos <= 1.25 && w > thickness) {
        final rad = math.min(w, thickness) * 0.5;
        final rect = Rect.fromLTWH(left, cy - thickness * 0.5, w, thickness);
        final sheenW = math.max(44.0, w * 0.26);
        final sheenCenter = left + sheenPos * w;
        canvas.save();
        canvas.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(rad)));
        canvas.drawRect(
          rect,
          Paint()
            ..shader =
                LinearGradient(
                  colors: const [
                    Color(0x00FFFFFF),
                    Color(0x5CFFFFFF),
                    Color(0x00FFFFFF),
                  ],
                ).createShader(
                  Rect.fromLTWH(
                    sheenCenter - sheenW * 0.5,
                    cy - thickness * 0.5,
                    sheenW,
                    thickness,
                  ),
                ),
        );
        canvas.restore();
      }
      return;
    }
    final c0 = left + thickness * 0.5;
    final c1 = right - thickness * 0.5;
    final span = c1 - c0;
    if (span <= 0.5) {
      _drawFlatPill(canvas, left, right, cy, thickness, color, totalWidth);
      return;
    }
    final steps = math.max(12, (span / 1.5).ceil());
    const twoPi = 2.0 * math.pi;
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final x = c0 + (span * i) / steps;
      final y = cy + segAmp * math.sin(twoPi * (x / wl - phaseCycles));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = thickness;
    canvas.drawPath(path, pen);
    if (sheenPos >= -0.25 && sheenPos <= 1.25) {
      final sheenCenter = left + sheenPos * w;
      final halfW = math.max(28.0, w * 0.14);
      final sheenPen = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = thickness
        ..shader =
            LinearGradient(
              colors: const [
                Color(0x00FFFFFF),
                Color(0x5CFFFFFF),
                Color(0x00FFFFFF),
              ],
            ).createShader(
              Rect.fromLTWH(
                sheenCenter - halfW,
                cy - segAmp - thickness,
                halfW * 2.0,
                (segAmp + thickness) * 2.0,
              ),
            );
      canvas.drawPath(path, sheenPen);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0.5 || h <= 0.5) return;
    final ms = clock.value * 41400;
    final cy = h * 0.5;
    final t = math.max(4.0, strokeWidth);
    final r = t * 0.5;
    final gap = math.max(0.0, trackGap);
    final ampFactor = (waveAmpFactor?.value ?? (wavy ? 1.0 : 0.0)).clamp(
      0.0,
      1.0,
    );
    final maxAllowedAmp = math.max(0.0, (h - t) * 0.5 - 0.75);
    final baseAmp =
        math.min(math.max(0.0, waveAmplitude), maxAllowedAmp) * ampFactor;
    final wl = math.max(12.0, waveLength);
    final indetPhase = reduced ? 0.26 : (ms / 1800.0) % 1.0;
    final wavePhase = (ms / 1150.0) % 1.0;
    final pos = progress.value.clamp(0.0, 1.0);
    final sheenPos = _sheenPos;

    final effect = shader;
    if (effect != null && strokeWidth >= 4.0) {
      effect
        ..setFloat(0, w)
        ..setFloat(1, h)
        ..setColor(2, ink)
        ..setColor(6, trackColor)
        ..setFloat(10, pos)
        ..setFloat(11, sweep ? 1.0 : 0.0)
        ..setFloat(12, indetPhase)
        ..setFloat(13, wavy ? 1.0 : 0.0)
        ..setFloat(14, waveAmplitude)
        ..setFloat(15, ampFactor)
        ..setFloat(16, wl)
        ..setFloat(17, wavePhase)
        ..setFloat(18, t)
        ..setFloat(19, gap)
        ..setFloat(20, showStopIndicator ? 1.0 : 0.0)
        ..setFloat(21, sheenPos)
        ..setFloat(22, aa);
      canvas.drawRect(Offset.zero & size, Paint()..shader = effect);
      return;
    }

    if (!sweep) {
      final activeEnd = pos * w;
      final dotD = math.min(4.0, t);
      final dotCx = w - r;
      if (activeEnd <= 0.25) {
        _drawFlatPill(canvas, 0.0, w, cy, t, trackColor, w);
        if (showStopIndicator) {
          canvas.drawCircle(
            Offset(dotCx, cy),
            dotD * 0.5,
            Paint()..color = ink,
          );
        }
        return;
      }
      final gapScale = (activeEnd / t).clamp(0.0, 1.0);
      final effGap = gap * gapScale;
      final trackStart = activeEnd + effGap;
      if (w - trackStart > 0.5) {
        _drawFlatPill(canvas, trackStart, w, cy, t, trackColor, w);
      }
      if (showStopIndicator) {
        final clearance = (dotCx - dotD * 0.5) - activeEnd;
        final stopFactor = (clearance / math.max(1.0, gap + dotD)).clamp(
          0.0,
          1.0,
        );
        if (stopFactor > 0.01) {
          final dotRad = (dotD * 0.5) * (0.4 + 0.6 * stopFactor);
          canvas.drawCircle(
            Offset(dotCx, cy),
            dotRad,
            Paint()..color = ink.withValues(alpha: ink.a * stopFactor),
          );
        }
      }
      final edgeEnv =
          aetherSmoothstep(0.0, 0.05, pos) * aetherSmoothstep(1.0, 0.95, pos);
      final effAmp = baseAmp * edgeEnv;
      _drawWavySegment(
        canvas,
        0.0,
        activeEnd,
        cy,
        t,
        effAmp,
        wl,
        wavePhase,
        ink,
        sheenPos,
        w,
      );
      return;
    }

    // Material 3 dual-bar staggered cubic-bezier indeterminate sweep.
    const bar1HeadEnd = 750.0 / 1800.0;
    const bar1TailStart = 333.0 / 1800.0;
    const bar1TailDur = 850.0 / 1800.0;
    const bar1TailEnd = 1183.0 / 1800.0;
    const bar2HeadStart = 1000.0 / 1800.0;
    const bar2HeadDur = 567.0 / 1800.0;
    const bar2HeadEnd = 1567.0 / 1800.0;
    const bar2TailStart = 1267.0 / 1800.0;
    const bar2TailDur = 533.0 / 1800.0;

    final h1 = indetPhase <= 0.0
        ? 0.0
        : (indetPhase >= bar1HeadEnd
              ? 1.0
              : aetherCubicBezierY(indetPhase / bar1HeadEnd, 0.2, 0, 0.4, 1));
    final t1 = indetPhase <= bar1TailStart
        ? 0.0
        : (indetPhase >= bar1TailEnd
              ? 1.0
              : aetherCubicBezierY(
                  (indetPhase - bar1TailStart) / bar1TailDur,
                  0.4,
                  0,
                  0.2,
                  1,
                ));
    final h2 = indetPhase <= bar2HeadStart
        ? 0.0
        : (indetPhase >= bar2HeadEnd
              ? 1.0
              : aetherCubicBezierY(
                  (indetPhase - bar2HeadStart) / bar2HeadDur,
                  0.1,
                  0,
                  0.3,
                  1,
                ));
    final t2 = indetPhase <= bar2TailStart
        ? 0.0
        : (indetPhase >= 1.0
              ? 1.0
              : aetherCubicBezierY(
                  (indetPhase - bar2TailStart) / bar2TailDur,
                  0.4,
                  0,
                  0.2,
                  1,
                ));

    final segments = <(double, double)>[
      if (h1 * w - t1 * w > 0.5) (t1 * w, h1 * w),
      if (h2 * w - t2 * w > 0.5) (t2 * w, h2 * w),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    var cursor = 0.0;
    for (final (a, b) in segments) {
      final segLen = b - a;
      final ramp = (segLen / t).clamp(0.0, 1.0);
      final leftGap = a > 0.5 ? gap * ramp : 0.0;
      final rightGap = b < w - 0.5 ? gap * ramp : 0.0;
      final pieceEnd = a - leftGap;
      if (pieceEnd - cursor > 0.5) {
        _drawFlatPill(canvas, cursor, pieceEnd, cy, t, trackColor, w);
      }
      cursor = math.max(cursor, b + rightGap);
    }
    if (w - cursor > 0.5) {
      _drawFlatPill(canvas, cursor, w, cy, t, trackColor, w);
    }
    for (final (a, b) in segments) {
      _drawWavySegment(
        canvas,
        a,
        b,
        cy,
        t,
        baseAmp,
        wl,
        wavePhase,
        ink,
        -1.0,
        w,
      );
    }
  }

  @override
  bool shouldRepaint(AetherLinearProgressPainter old) => true;
}
