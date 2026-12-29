import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FragmentShader;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../core/motion_effects.dart';
import '../rendering/runtime_shader.dart';
import '_internal/control_primitives.dart';

class AetherBusyIndicator extends StatefulWidget {
  const AetherBusyIndicator({
    super.key,
    this.size = 18,
    this.morphing = true,
    this.forceFallback = false,
    this.running = true,
    this.contained = false,
    this.wavy = false,
    this.waveAmplitude = 2.0,
    this.waveLength = 16.0,
    this.trackGap = 4.0,
    this.strokeWidth,
    this.showTrack,
    this.value,
    this.enabled = true,
    this.color,
    this.trackColor,
  });
  final double size, waveAmplitude, waveLength, trackGap;
  final double? value, strokeWidth;
  final bool morphing, forceFallback, running, contained, wavy, enabled;
  final bool? showTrack;
  final Color? color, trackColor;
  @override
  State<AetherBusyIndicator> createState() => _BusyState();
}

class _BusyState extends State<AetherBusyIndicator>
    with
        SingleTickerProviderStateMixin,
        ControlSpringsMixin<AetherBusyIndicator>,
        RuntimeShader<AetherBusyIndicator> {
  double get _fraction => (widget.value ?? 0.0).clamp(0.0, 1.0);
  bool get _indeterminate => widget.value == null;
  bool get _shouldShow =>
      (_indeterminate || widget.morphing) ? widget.running : true;
  late final _progress = spring(_fraction);
  late final _showFactor = AetherTimedScalar(_shouldShow ? 1.0 : 0.0);
  late final _waveAmpFactor = AetherTimedScalar(
    widget.wavy && widget.enabled ? 1.0 : 0.0,
  );
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  double _lastPos = 0.0;
  bool _init = false;

  @override
  void initState() {
    super.initState();
    _lastPos = _fraction;
    _init = true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _showFactor.reduceMotion = reduced;
    _waveAmpFactor.reduceMotion = reduced;
    if (reduced) {
      _progress.snapTo(_fraction);
      _pulse
        ..stop()
        ..value = 0.0;
    }
  }

  @override
  void didUpdateWidget(AetherBusyIndicator old) {
    super.didUpdateWidget(old);
    if (_init &&
        !_indeterminate &&
        !widget.morphing &&
        !reduced &&
        _lastPos < 0.995 &&
        _fraction >= 0.995) {
      unawaited(_pulse.forward(from: 0.0));
    }
    _lastPos = _fraction;
    _showFactor.animateTo(
      _shouldShow ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
    );
    _waveAmpFactor.animateTo(
      widget.wavy && widget.enabled ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _showFactor.dispose();
    _waveAmpFactor.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final morphing = widget.morphing;
    final indeterminate = _indeterminate;
    final shader = shaderFor(
      'aether_circular_progress',
      forceFallback: widget.forceFallback,
    );
    final aa = .7 / View.of(context).devicePixelRatio;
    final ink = widget.color ?? c.primary;
    final track = !widget.enabled
        ? c.onSurface.withValues(alpha: 0.12)
        : (widget.trackColor ?? c.secondaryContainer);
    final showTrack = widget.showTrack ?? !indeterminate;
    final effStroke =
        widget.strokeWidth ??
        ((widget.size * 0.23).round() / 2.0).clamp(2.0, 4.5);
    _progress.drive(AetherMotionTokens.progress, true, _fraction);
    _showFactor.animateTo(
      _shouldShow ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
    );
    _waveAmpFactor.animateTo(
      widget.wavy && widget.enabled ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
    final loopRunning =
        (widget.running && (indeterminate || morphing)) ||
        (widget.wavy &&
            !morphing &&
            widget.enabled &&
            (indeterminate
                ? widget.running
                : _fraction > 0.005 && _fraction < 0.995));
    final period = widget.wavy && !morphing
        ? 5332 * 1350
        : (morphing ? 3250 : 5332);
    return Semantics(
      label: indeterminate ? 'Loading' : null,
      value: indeterminate ? null : '${(_fraction * 100).round()}%',
      child: ListenableBuilder(
        listenable: _showFactor,
        builder: (_, child) {
          final v = _showFactor.value.clamp(0.0, 1.0);
          if (v <= 0.001) return SizedBox.square(dimension: widget.size);
          return Opacity(
            opacity: v,
            child: Transform.scale(scale: 0.84 + 0.16 * v, child: child),
          );
        },
        child: SizedBox.square(
          dimension: widget.size,
          child: ControlLoop(
            spring: _progress,
            running: loopRunning,
            period: period,
            builder: (clock) => CustomPaint(
              painter: AetherCircularProgressPainter(
                clock: clock,
                ink: ink,
                trackColor: track,
                shader: shader,
                aa: aa,
                progress: _progress,
                indeterminate: indeterminate,
                morphing: morphing,
                contained: widget.contained,
                wavy: widget.wavy,
                waveAmplitude: widget.waveAmplitude,
                waveAmpFactor: _waveAmpFactor,
                waveLength: widget.waveLength,
                strokeWidth: effStroke,
                trackGap: widget.trackGap,
                showTrack: showTrack,
                completionPulse: _pulse,
                periodMs: period,
                reduced: reduced,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AetherCircularProgressPainter extends CustomPainter {
  AetherCircularProgressPainter({
    required this.clock,
    required this.ink,
    this.trackColor = const Color(0x00000000),
    this.shader,
    this.aa = .7,
    this.progress,
    this.indeterminate = true,
    this.morphing = false,
    this.contained = false,
    this.wavy = false,
    this.waveAmplitude = 2.0,
    this.waveAmpFactor,
    this.waveLength = 16.0,
    this.strokeWidth,
    this.trackGap = 4.0,
    this.showTrack = false,
    this.completionPulse,
    this.periodMs = 5332,
    this.reduced = false,
  }) : super(
         repaint: Listenable.merge([
           clock,
           progress,
           waveAmpFactor,
           completionPulse,
         ]),
       );
  final Animation<double> clock;
  final Animation<double>? completionPulse;
  final AetherSpringController? progress;
  final AetherTimedScalar? waveAmpFactor;
  final Color ink, trackColor;
  final FragmentShader? shader;
  final double aa, waveAmplitude, waveLength, trackGap;
  final double? strokeWidth;
  final bool indeterminate, morphing, contained, wavy, showTrack, reduced;
  final int periodMs;

  static double _shapeRadiusFactor(int idx, double theta) => switch (idx) {
    0 => 0.87 + 0.13 * math.cos(8.0 * theta),
    1 => 0.78 + 0.22 * math.cos(4.0 * theta),
    2 => 0.88 + 0.12 * math.cos(5.0 * theta),
    3 => 0.76 + 0.24 * math.cos(2.0 * theta),
    _ => 0.83 + 0.17 * math.cos(6.0 * theta),
  };

  double get _pulseVal {
    final p = completionPulse;
    if (p == null || p.value <= 0.0 || p.value >= 1.0) return 0.0;
    return Curves.easeOutCubic.transform(p.value);
  }

  void _drawFlatArc(
    Canvas canvas,
    double cx,
    double cy,
    double r,
    double startRad,
    double sweepRad,
    double stroke,
    Color color,
  ) {
    if (sweepRad <= 0.004) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = stroke;
    if (sweepRad >= 2.0 * math.pi - 0.004) {
      canvas.drawCircle(Offset(cx, cy), r, paint);
      return;
    }
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: r),
      -math.pi * 0.5 + startRad,
      sweepRad,
      false,
      paint,
    );
  }

  @override
  void paint(Canvas canvas, Size s) {
    final side = s.shortestSide;
    if (side <= 2.0) return;
    final ms = clock.value * periodMs;
    final stroke = strokeWidth ?? ((side * 0.23).round() / 2.0).clamp(2.0, 4.5);
    final indetPhase = reduced ? 0.12 : (ms / 5332.0) % 1.0;
    final morphPhase = reduced ? 0.0 : (ms / 3250.0) % 1.0;
    final wavePhase = (ms / 1350.0) % 1.0;
    final pos = (progress?.value ?? 0.0).clamp(0.0, 1.0);
    final ampFactor = (waveAmpFactor?.value ?? (wavy ? 1.0 : 0.0)).clamp(
      0.0,
      1.0,
    );
    final pulse = _pulseVal;

    final effect = shader;
    if (effect != null) {
      effect
        ..setFloat(0, s.width)
        ..setFloat(1, s.height)
        ..setColor(2, ink)
        ..setColor(6, trackColor)
        ..setFloat(10, pos)
        ..setFloat(11, indeterminate ? 1.0 : 0.0)
        ..setFloat(12, indetPhase)
        ..setFloat(13, wavy ? 1.0 : 0.0)
        ..setFloat(14, waveAmplitude)
        ..setFloat(15, ampFactor)
        ..setFloat(16, waveLength)
        ..setFloat(17, wavePhase)
        ..setFloat(18, morphing ? 1.0 : 0.0)
        ..setFloat(19, contained ? 1.0 : 0.0)
        ..setFloat(20, morphPhase)
        ..setFloat(21, stroke)
        ..setFloat(22, trackGap)
        ..setFloat(23, showTrack ? 1.0 : 0.0)
        ..setFloat(24, pulse)
        ..setFloat(25, aa);
      canvas.drawRect(Offset.zero & s, Paint()..shader = effect);
      return;
    }

    final cx = s.width * 0.5;
    final cy = s.height * 0.5;
    const twoPi = 2.0 * math.pi;

    if (morphing) {
      if (contained) {
        final bgR = math.max(1.0, side * 0.5 - 0.75);
        canvas.drawCircle(Offset(cx, cy), bgR, Paint()..color = trackColor);
      }
      final shapeR = contained ? side * 0.34 : side * 0.45;
      final scaled = morphPhase * 5.0;
      final idx0 = scaled.floor() % 5;
      final idx1 = (idx0 + 1) % 5;
      final u = scaled - scaled.floor();
      final v = (u / 0.78).clamp(0.0, 1.0);
      final raw =
          1.0 -
          math.exp(-5.2 * v) *
              (math.cos(8.2 * v) + (5.2 / 8.2) * math.sin(8.2 * v));
      final raw1 =
          1.0 - math.exp(-5.2) * (math.cos(8.2) + (5.2 / 8.2) * math.sin(8.2));
      final eased = v <= 0.0 ? 0.0 : (v >= 1.0 ? 1.0 : raw / raw1);
      final rotRad = (idx0 + eased) * (math.pi * 0.5) + morphPhase * twoPi;
      const samples = 96;
      final path = Path();
      for (var i = 0; i < samples; i++) {
        final theta = (twoPi * i) / samples;
        final rf0 = _shapeRadiusFactor(idx0, theta);
        final rf1 = _shapeRadiusFactor(idx1, theta);
        final r = shapeR * (rf0 + (rf1 - rf0) * eased);
        final ang = theta + rotRad;
        final x = cx + r * math.cos(ang);
        final y = cy + r * math.sin(ang);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      canvas.drawPath(path, Paint()..color = ink);
      return;
    }

    final t = stroke.clamp(1.5, side * 0.25);
    final maxSafeAmp = math.max(0.0, math.min(3.5, side * 0.09));
    final ampSetting = math.min(math.max(0.0, waveAmplitude), maxSafeAmp);
    final baseAmp = ampSetting * ampFactor;
    final radiusMargin = t * 0.5 + (wavy ? ampSetting : 0.0) + 0.75;
    final r = math.max(3.0, side * 0.5 - radiusMargin);
    final gapPx = math.min(math.max(0.0, trackGap), r * 0.65);
    final gapAngleRad = math.min(0.95, (gapPx + t) / r);

    double startRad;
    double sweepRad;
    double effAmp;
    if (indeterminate) {
      final beatF = indetPhase * 4.0;
      final beat = beatF.floor();
      final u = beatF - beat;
      final headAdd = u < 0.5
          ? aetherCubicBezierY(u * 2.0, 0.4, 0, 0.2, 1) * 270.0
          : 270.0;
      final tailAdd = u < 0.5
          ? 0.0
          : aetherCubicBezierY((u - 0.5) * 2.0, 0.4, 0, 0.2, 1) * 270.0;
      final baseDeg = indetPhase * 720.0 + beat * 270.0;
      startRad = (baseDeg + tailAdd) * (math.pi / 180.0);
      sweepRad = (18.0 + (headAdd - tailAdd)) * (math.pi / 180.0);
      effAmp = wavy ? baseAmp : 0.0;
    } else {
      startRad = 0.0;
      sweepRad = pos * twoPi;
      final edgeEnv =
          aetherSmoothstep(0.0, 0.05, pos) * aetherSmoothstep(1.0, 0.95, pos);
      effAmp = wavy ? baseAmp * edgeEnv : 0.0;
    }

    if (showTrack) {
      if (sweepRad <= 0.004) {
        _drawFlatArc(canvas, cx, cy, r, 0.0, twoPi, t, trackColor);
      } else if (sweepRad < twoPi - 0.004) {
        final gapRamp = (sweepRad / math.max(0.05, t / r)).clamp(0.0, 1.0);
        final effGapRad = gapAngleRad * gapRamp;
        final trackStart = startRad + sweepRad + effGapRad;
        final trackSweep = (twoPi - sweepRad) - 2.0 * effGapRad;
        if (trackSweep > 0.01) {
          _drawFlatArc(
            canvas,
            cx,
            cy,
            r,
            trackStart,
            trackSweep,
            t,
            trackColor,
          );
        }
      }
    }

    if (sweepRad > 0.004) {
      final arcLen = r * sweepRad;
      final segAmp = effAmp * aetherSmoothstep(t * 1.15, t * 2.8, arcLen);
      if (segAmp <= 0.08) {
        _drawFlatArc(canvas, cx, cy, r, startRad, sweepRad, t, ink);
      } else {
        final waveCount = math.max(
          6,
          ((twoPi * r) / math.max(8.0, waveLength)).round(),
        );
        final steps = math.max(24, (arcLen / 1.2).ceil());
        final path = Path();
        for (var i = 0; i <= steps; i++) {
          final theta = startRad + (sweepRad * i) / steps;
          final rr =
              r + segAmp * math.sin(waveCount * theta - twoPi * wavePhase);
          final ang = -math.pi * 0.5 + theta;
          final x = cx + rr * math.cos(ang);
          final y = cy + rr * math.sin(ang);
          if (i == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = t,
        );
      }
    }

    if (!indeterminate && pulse > 0.001 && pulse < 0.999) {
      final pulseR = math.min(side * 0.5 - 1.0, r + pulse * 3.5);
      canvas.drawCircle(
        Offset(cx, cy),
        pulseR,
        Paint()
          ..color = ink.withValues(alpha: ink.a * 0.35 * (1.0 - pulse))
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, t * 0.45),
      );
    }
  }

  @override
  bool shouldRepaint(AetherCircularProgressPainter old) => true;
}
