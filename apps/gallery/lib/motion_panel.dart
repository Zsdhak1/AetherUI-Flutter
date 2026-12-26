import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

class MotionPanel extends StatefulWidget {
  const MotionPanel({super.key});
  @override
  State<MotionPanel> createState() => _MotionPanelState();
}

typedef _Point = ({double ms, double x, double v});

class _MotionPanelState extends State<MotionPanel>
    with SingleTickerProviderStateMixin {
  static final presets = {
    'Micro snappy': AetherMotionTokens.microSnappy,
    'Popover snappy': AetherMotionTokens.popoverSnappy,
    'Sheet smooth': AetherMotionTokens.sheetSmooth,
    'Dialog enter': AetherMotionTokens.dialogEnter,
    'Focus expansion': AetherMotionTokens.inputFocus.enter,
  };
  String selected = 'Focus expansion';
  late final scheduler = AetherMotionScheduler(vsync: this);
  late final spring = AetherSpringController(
    scheduler: scheduler,
    spec: presets[selected]!,
    value: 1,
  )..addListener(_record);
  final points = ListQueue<_Point>();
  final clock = GestureBinding.instance.samplingClock.stopwatch();
  Timer? interrupt;

  @override
  void initState() {
    super.initState();
    final sim = AetherSpringSimulation(spring.spec, 0, 1);
    for (var i = 0; i <= 800; i += 4) {
      final state = sim.sample(i / 1000);
      points.add((ms: i.toDouble(), x: state.position, v: state.velocity));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    spring.reduceMotion = AetherTheme.motionOf(context).reduceMotion;
    if (spring.reduceMotion) interrupt?.cancel();
  }

  void _record() {
    if (spring.reduceMotion) {
      points
        ..clear()
        ..add((ms: 0, x: spring.value, v: 0))
        ..add((ms: 800, x: spring.value, v: 0));
      clock.stop();
      return;
    }
    final ms = clock.elapsedMicroseconds / 1000;
    if (points.isNotEmpty && points.last.ms == ms) points.removeLast();
    points.add((ms: ms, x: spring.value, v: spring.velocity));
    while (points.length > 2 && points.first.ms < ms - 820) {
      points.removeFirst();
    }
    if (!spring.isAnimating) clock.stop();
  }

  void _resume() {
    clock.start();
    spring.resume();
  }

  void _reverse() {
    if (spring.isPaused) _resume();
    interrupt?.cancel();
    if (!spring.isAnimating) {
      points.clear();
      clock.reset();
      points.add((ms: 0, x: spring.value, v: spring.velocity));
    }
    clock.start();
    spring.animateTo(1 - spring.target);
  }

  void _demo() {
    spring.snapTo(0);
    _reverse();
    if (!spring.reduceMotion) {
      interrupt = Timer(const Duration(milliseconds: 90), _reverse);
    }
  }

  @override
  void dispose() {
    interrupt?.cancel();
    spring.dispose();
    scheduler.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = AetherTheme.of(context);
    final c = a.colors;
    final text = Theme.of(context).textTheme;
    final velocity = c.warning;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(a.shapes.lgIncreased),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text('Spring response', style: text.titleLarge),
              SizedBox(
                width: 184,
                child: AetherComboBox<String>(
                  value: selected,
                  items: presets.keys.toList(),
                  onChanged: (name) {
                    if (name == null) return;
                    setState(() => selected = name);
                    spring.updateSpec(presets[name]!);
                    _reverse();
                  },
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              Text(
                '●  Position',
                style: text.labelLarge?.copyWith(color: c.primary),
              ),
              Text(
                '●  Velocity / 24',
                style: text.labelLarge?.copyWith(color: velocity),
              ),
              Text(
                'k ${spring.spec.stiffness.round()}   ζ ${spring.spec.dampingRatio.toStringAsFixed(2)}',
                style: a.typography.monoBody.copyWith(
                  color: c.onSurfaceVariant,
                ),
              ),
            ],
          ),
          ListenableBuilder(
            listenable: spring,
            builder: (_, _) => Wrap(
              spacing: 16,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${scheduler.activeCount} active   ${scheduler.pausedCount} paused   ${scheduler.isTicking ? 1 : 0} ticker',
                  style: a.typography.monoBody,
                ),
                AetherButton(
                  variant: AetherButtonVariant.text,
                  size: AetherControlSize.small,
                  onPressed: spring.isPaused
                      ? _resume
                      : spring.isAnimating
                      ? spring.pause
                      : null,
                  label: spring.isPaused ? 'Resume' : 'Pause',
                ),
              ],
            ),
          ),
          Semantics(
            label: 'Spring position and scaled velocity over 800 milliseconds',
            image: true,
            child: RepaintBoundary(
              child: CustomPaint(
                size: const Size(double.infinity, 228),
                painter: _Curve(points, spring, c, a.typography.monoBody),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              AetherButton(
                onPressed: _reverse,
                leadingIcon: AetherIcons.swapHoriz,
                label: 'Reverse target',
              ),
              AetherButton(
                variant: AetherButtonVariant.outlined,
                onPressed: spring.reduceMotion ? null : _demo,
                label: 'Interrupt at 90 ms',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Curve extends CustomPainter {
  _Curve(this.points, this.spring, this.colors, this.mono)
    : super(repaint: spring);
  final ListQueue<_Point> points;
  final AetherSpringController spring;
  final AetherColorPalette colors;
  final TextStyle mono;
  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTRB(30, 8, size.width - 18, size.height - 32);
    final end = math.max(800.0, points.last.ms);
    double x(double time) => area.left + area.width * (1 + (time - end) / 800);
    double y(double value) => area.top + area.height * (1.35 - value) / 2.15;
    void label(String value, Offset offset) {
      final painter = TextPainter(
        text: TextSpan(
          text: value,
          style: mono.copyWith(fontSize: 11, color: colors.onSurfaceVariant),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, offset);
      painter.dispose();
    }

    final grid = Paint()
      ..color = colors.outlineVariant
      ..strokeWidth = 1;
    for (final level in [-.5, 0.0, .5, 1.0]) {
      canvas.drawLine(
        Offset(area.left, y(level)),
        Offset(area.right, y(level)),
        grid,
      );
      label(level.toStringAsFixed(1), Offset(0, y(level) - 9));
    }
    for (var i = 0; i <= 4; i++) {
      final dx = area.left + i * area.width / 4;
      canvas.drawLine(Offset(dx, area.top), Offset(dx, area.bottom), grid);
      label(
        '${(end - 800 + i * 200).round()} ms',
        Offset(dx - 17, area.bottom + 6),
      );
    }
    canvas.save();
    canvas.clipRect(area.inflate(5));
    void trace(Color color, double Function(_Point) value) {
      final path = Path();
      var first = true;
      for (final p in points) {
        if (first) {
          first = false;
          path.moveTo(x(p.ms), y(value(p)));
        } else {
          path.lineTo(x(p.ms), y(value(p)));
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
      final tail = Offset(x(points.last.ms), y(value(points.last)));
      canvas.drawCircle(tail, 7, Paint()..color = color.withValues(alpha: .18));
      canvas.drawCircle(tail, 3.5, Paint()..color = color);
    }

    trace(colors.warning, (p) => p.v / 24);
    trace(colors.primary, (p) => p.x);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Curve oldDelegate) =>
      oldDelegate.colors != colors ||
      oldDelegate.mono != mono ||
      oldDelegate.spring != spring;
}
