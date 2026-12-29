import 'package:flutter/widgets.dart';

import 'controller.dart';

/// Internal [Animation<double>] adapter that maps any [Listenable] (such as
/// [AetherSpringController], [ScrollController], [PageController], or
/// [Listenable.merge]) to a clamped `[0.0, 1.0]` opacity value for
/// [FadeTransition] without rebuilding child subtrees.
///
/// Listeners are forwarded directly to the underlying [Listenable], so this
/// adapter holds no subscriptions of its own and requires no disposal.
final class ListenableOpacityAnimation extends Animation<double> {
  ListenableOpacityAnimation(this._listenable, this._evaluate);

  final Listenable _listenable;
  final double Function() _evaluate;

  @override
  double get value {
    final v = _evaluate();
    if (v.isNaN) return 0.0;
    return v.clamp(0.0, 1.0);
  }

  @override
  AnimationStatus get status {
    final v = value;
    if (v <= 0.0) return AnimationStatus.dismissed;
    if (v >= 1.0) return AnimationStatus.completed;
    return AnimationStatus.forward;
  }

  @override
  void addListener(VoidCallback listener) => _listenable.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _listenable.removeListener(listener);

  @override
  void addStatusListener(AnimationStatusListener listener) {
    final listenable = _listenable;
    if (listenable is Animation) {
      listenable.addStatusListener(listener);
    }
  }

  @override
  void removeStatusListener(AnimationStatusListener listener) {
    final listenable = _listenable;
    if (listenable is Animation) {
      listenable.removeStatusListener(listener);
    }
  }
}

extension AetherSpringOpacityExtension on AetherSpringController {
  /// Returns an [Animation<double>] view of this spring's value, optionally
  /// transformed by [map] and clamped to `[0.0, 1.0]` for [FadeTransition].
  Animation<double> opacityAnimation([double Function(double value)? map]) {
    return ListenableOpacityAnimation(
      this,
      map == null ? () => value : () => map(value),
    );
  }
}
