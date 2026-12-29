import 'package:flutter/widgets.dart';

import '../core/motion_effects.dart';
import '../theme/theme.dart';
import 'controller.dart';
import 'spring_spec.dart';

/// Owns the lifetime and `reduceMotion` accessibility policy of a widget's
/// motion channels (`AetherSpringController`, `AetherTimedScalar`,
/// `AetherTimedColor`, and `AetherShakeController`).
mixin AetherMotionChannelsMixin<W extends StatefulWidget> on State<W> {
  final _springs = <AetherSpringController>[];
  final _scalars = <AetherTimedScalar>[];
  final _colors = <AetherTimedColor>[];
  final _shakes = <AetherShakeController>[];

  bool reduced = false;

  /// Creates and registers an [AetherSpringController].
  AetherSpringController spring([double value = 0, AetherSpringSpec? spec]) {
    final controller = spec == null
        ? AetherSpringController(value: value)
        : AetherSpringController(value: value, spec: spec);
    return registerSpring(controller);
  }

  /// Registers an existing [AetherSpringController] for `reduceMotion` syncing
  /// and automatic disposal.
  AetherSpringController registerSpring(AetherSpringController controller) {
    controller.reduceMotion = reduced;
    _springs.add(controller);
    return controller;
  }

  /// Creates and registers an [AetherTimedScalar].
  AetherTimedScalar timedScalar([double initial = 0.0]) =>
      registerTimedScalar(AetherTimedScalar(initial));

  /// Registers an existing [AetherTimedScalar] for `reduceMotion` syncing and
  /// automatic disposal.
  AetherTimedScalar registerTimedScalar(AetherTimedScalar channel) {
    channel.reduceMotion = reduced;
    _scalars.add(channel);
    return channel;
  }

  /// Removes a previously registered [AetherTimedScalar] early and optionally
  /// disposes it (useful for dynamic channel lists).
  void unregisterTimedScalar(AetherTimedScalar channel, {bool dispose = true}) {
    _scalars.remove(channel);
    if (dispose) channel.dispose();
  }

  /// Creates and registers an [AetherTimedColor].
  AetherTimedColor timedColor(Color initial) =>
      registerTimedColor(AetherTimedColor(initial));

  /// Registers an existing [AetherTimedColor] for `reduceMotion` syncing and
  /// automatic disposal.
  AetherTimedColor registerTimedColor(AetherTimedColor channel) {
    channel.reduceMotion = reduced;
    _colors.add(channel);
    return channel;
  }

  /// Creates and registers an [AetherShakeController].
  AetherShakeController shakeController({
    AetherShakeStyle style = AetherShakeStyle.standard,
  }) => registerShake(AetherShakeController(style: style));

  /// Registers an existing [AetherShakeController] for `reduceMotion` syncing
  /// and automatic disposal.
  AetherShakeController registerShake(AetherShakeController controller) {
    controller.reduceMotion = reduced;
    _shakes.add(controller);
    return controller;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = AetherTheme.motionOf(context).reduceMotion;
    for (final s in _springs) {
      s.reduceMotion = reduced;
    }
    for (final t in _scalars) {
      t.reduceMotion = reduced;
    }
    for (final c in _colors) {
      c.reduceMotion = reduced;
    }
    for (final k in _shakes) {
      k.reduceMotion = reduced;
    }
  }

  @override
  void dispose() {
    for (final s in _springs) {
      s.dispose();
    }
    for (final t in _scalars) {
      t.dispose();
    }
    for (final c in _colors) {
      c.dispose();
    }
    for (final k in _shakes) {
      k.dispose();
    }
    super.dispose();
  }
}
