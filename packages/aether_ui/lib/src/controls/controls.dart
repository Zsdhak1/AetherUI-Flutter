import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FragmentShader;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '../core/control_contract.dart';
import '../core/motion_effects.dart';
import '../interaction/interactive_surface.dart';
import '../interaction/magnetic.dart';
import '../motion/motion_channels_mixin.dart';
import '../rendering/runtime_shader.dart';

export '../interaction/magnetic.dart'
    show AetherMagneticController, AetherMagneticRegion;

part 'buttons.dart';
part 'progress.dart';
part 'feedback.dart';
part 'numeric.dart';
part 'forms.dart';
part 'form_fields.dart';
part 'range.dart';
part 'containers.dart';
part 'fab.dart';

part 'badge.dart';
part 'card.dart';
part 'choices.dart';
part 'divider.dart';
part 'segmented_control.dart';
part 'slider.dart';
part 'tag.dart';
part 'text_field.dart';

enum AetherControlSize {
  small,
  standard,
  large;

  double height(AetherMetrics m) =>
      [m.smallControlHeight, m.controlHeight, m.largeControlHeight][index];
  double icon(AetherMetrics m) =>
      math.max(14, m.iconSizeButton + 2 * (index - 1));
  AetherTypeRole get body => [
    AetherTypeRole.bodySmall,
    AetherTypeRole.bodyMedium,
    AetherTypeRole.bodyLarge,
  ][index];
}

enum AetherTone {
  primary,
  secondary,
  neutral,
  success,
  warning,
  danger;

  AetherColorGroup resolve(AetherColorPalette c) => switch (this) {
    primary => AetherColorGroup(
      c.primary,
      c.onPrimary,
      c.primaryContainer,
      c.onPrimaryContainer,
    ),
    secondary => AetherColorGroup(
      c.secondary,
      c.onSecondary,
      c.secondaryContainer,
      c.onSecondaryContainer,
    ),
    neutral => AetherColorGroup(
      c.inverseSurface,
      c.inverseOnSurface,
      c.surfaceContainerHigh,
      c.onSurface,
    ),
    success => c.semantic.success,
    warning => c.semantic.warning,
    danger => c.semantic.danger,
  };
}

void _feedback([AetherHapticStyle style = AetherHapticStyle.selection]) =>
    unawaited(AetherHaptics.shared.trigger(style));

extension _Drive on AetherSpringController {
  void drive(AetherSpringPair pair, bool enter, [double? goal]) {
    updateSpec(enter ? pair.enter : pair.exit);
    animateTo(goal ?? (enter ? 1 : 0));
  }
}

/// A detent is a resting place, not a pointer dead zone. After a pause,
/// remember the grab offset so that a tiny reversal doesn't jump the handle.
class _MovingDetent {
  final latch = AetherDetent();
  int? captured;
  Timer? _idle;
  double? _anchor;
  double _bias = 0;

  void reset() {
    _idle?.cancel();
    _anchor = null;
    captured = null;
    latch.reset();
  }

  double track(
    double raw,
    double strength,
    int last,
    void Function(double) settle, {
    bool Function(int)? enabled,
  }) {
    _idle?.cancel();
    final stop = latch.capture(raw, strength);
    captured = stop;
    if (stop == null ||
        raw < 0 ||
        raw > last ||
        !(enabled?.call(stop) ?? true)) {
      _anchor = null;
      return raw;
    }
    final anchor = _anchor;
    final offset = anchor == null
        ? 0.0
        : _bias * (1 - (raw - anchor).abs() / .30).clamp(0.0, 1.0);
    _idle = Timer(const Duration(milliseconds: 90), () {
      _anchor = raw;
      _bias = raw - stop;
      settle(stop.toDouble());
    });
    return raw - offset;
  }
}

class _Paint extends CustomPainter {
  _Paint(List<Listenable> channels, this.draw, {required this.key})
    : super(repaint: Listenable.merge(channels));
  final void Function(Canvas, Size) draw;
  final Object key;
  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);
  @override
  bool shouldRepaint(_Paint old) => old.key != key;
  @override
  bool? hitTest(Offset position) => false;
}

void _shadow(Canvas canvas, RRect box, List<BoxShadow> layers) {
  for (final shadow in layers) {
    canvas.drawRRect(
      box.shift(shadow.offset).inflate(shadow.spreadRadius),
      shadow.toPaint(),
    );
  }
}

void _stroke(Canvas canvas, RRect box, Color color, double width) {
  canvas.drawRRect(
    box.deflate(width / 2),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color,
  );
}

class _Busy extends StatelessWidget {
  const _Busy(this.size, this.color);
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: _Loop(
      period: 1350,
      builder: (clock) => RotationTransition(
        turns: clock,
        child: CircularProgressIndicator(
          strokeWidth: 1.5,
          color: color,
          value: .7,
        ),
      ),
    ),
  );
}

int _direction(LogicalKeyboardKey key) {
  if (key == LogicalKeyboardKey.arrowLeft ||
      key == LogicalKeyboardKey.arrowDown) {
    return -1;
  }
  if (key == LogicalKeyboardKey.arrowRight ||
      key == LogicalKeyboardKey.arrowUp) {
    return 1;
  }
  return 0;
}
