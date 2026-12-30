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
  bool tickersEnabled = true;

  /// Creates and registers an [AetherSpringController].
  AetherSpringController spring([double value = 0, AetherSpringSpec? spec]) {
    final controller = spec == null
        ? AetherSpringController(value: value)
        : AetherSpringController(value: value, spec: spec);
    return registerSpring(controller);
  }

  /// Registers an existing [AetherSpringController] for `reduceMotion` and
  /// `TickerMode` syncing and automatic disposal.
  AetherSpringController registerSpring(AetherSpringController controller) {
    controller
      ..reduceMotion = reduced
      ..tickerEnabled = tickersEnabled;
    _springs.add(controller);
    return controller;
  }

  /// Removes a previously registered [AetherSpringController] early and
  /// optionally disposes it (useful for dynamic channel lists).
  void unregisterSpring(
    AetherSpringController controller, {
    bool dispose = true,
  }) {
    _springs.remove(controller);
    if (dispose) controller.dispose();
  }

  /// Creates and registers an [AetherTimedScalar].
  AetherTimedScalar timedScalar([double initial = 0.0]) =>
      registerTimedScalar(AetherTimedScalar(initial));

  /// Registers an existing [AetherTimedScalar] for `reduceMotion` and
  /// `TickerMode` syncing and automatic disposal.
  AetherTimedScalar registerTimedScalar(AetherTimedScalar channel) {
    channel
      ..reduceMotion = reduced
      ..tickerEnabled = tickersEnabled;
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

  /// Registers an existing [AetherTimedColor] for `reduceMotion` and
  /// `TickerMode` syncing and automatic disposal.
  AetherTimedColor registerTimedColor(AetherTimedColor channel) {
    channel
      ..reduceMotion = reduced
      ..tickerEnabled = tickersEnabled;
    _colors.add(channel);
    return channel;
  }

  /// Creates and registers an [AetherShakeController].
  AetherShakeController shakeController({
    AetherShakeStyle style = AetherShakeStyle.standard,
  }) => registerShake(AetherShakeController(style: style));

  /// Registers an existing [AetherShakeController] for `reduceMotion` and
  /// `TickerMode` syncing and automatic disposal.
  AetherShakeController registerShake(AetherShakeController controller) {
    controller
      ..reduceMotion = reduced
      ..tickerEnabled = tickersEnabled;
    _shakes.add(controller);
    return controller;
  }

  /// Removes a previously registered [AetherShakeController] early and
  /// optionally disposes it.
  void unregisterShake(
    AetherShakeController controller, {
    bool dispose = true,
  }) {
    _shakes.remove(controller);
    if (dispose) controller.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = AetherTheme.motionOf(context).reduceMotion;
    tickersEnabled = TickerMode.valuesOf(context).enabled;
    for (final s in _springs) {
      s
        ..reduceMotion = reduced
        ..tickerEnabled = tickersEnabled;
    }
    for (final t in _scalars) {
      t
        ..reduceMotion = reduced
        ..tickerEnabled = tickersEnabled;
    }
    for (final c in _colors) {
      c
        ..reduceMotion = reduced
        ..tickerEnabled = tickersEnabled;
    }
    for (final k in _shakes) {
      k
        ..reduceMotion = reduced
        ..tickerEnabled = tickersEnabled;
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
