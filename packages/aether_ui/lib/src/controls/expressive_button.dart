import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../core/motion_effects.dart';
import '../interaction/magnetic.dart';
import '_internal/button_surface.dart';
import '_internal/control_primitives.dart';

class AetherExpressiveButton extends StatefulWidget {
  const AetherExpressiveButton({
    super.key,
    required this.onPressed,
    this.semanticLabel,
    this.restShape = AetherShapeType.circle,
    this.activeShape = AetherShapeType.cookie9,
    this.pressedShape,
    this.running = false,
    this.checked = false,
    this.pulse = false,
    this.spinWhenActive = true,
    this.illuminated = true,
    this.loading = false,
    this.icon = AetherIcons.playArrow,
    this.activeIcon = AetherIcons.pause,
    this.size = AetherControlSize.large,
    this.heroSize,
    this.tone = AetherTone.primary,
    this.variant = AetherButtonVariant.filled,
    this.magneticHover = true,
    this.badge,
    this.focusNode,
  });
  final VoidCallback? onPressed;
  final String? semanticLabel;
  final AetherShapeType restShape, activeShape;
  final AetherShapeType? pressedShape;
  final bool running, checked, pulse, spinWhenActive, loading, magneticHover;

  /// Opt into the original highlight and glow. Motion is independent of lighting.
  final bool illuminated;
  final AetherIconName icon, activeIcon;
  final AetherControlSize size;
  final double? heroSize;
  final AetherTone tone;
  final AetherButtonVariant variant;
  final Widget? badge;
  final FocusNode? focusNode;
  bool get active => running || checked;
  @override
  State<AetherExpressiveButton> createState() => _ExpressiveState();
}

class _ExpressiveState extends State<AetherExpressiveButton>
    with
        SingleTickerProviderStateMixin,
        ControlSpringsMixin<AetherExpressiveButton> {
  late final scale = spring(), pop = spring(1);
  final _shapeKey = GlobalKey<AetherExpressiveShapeState>();
  final _mag = AetherMagneticController(
    maxOffsetX: 4.2,
    maxOffsetY: 4.2,
    pressedRetention: .45,
  );
  final _pulsePhase = ValueNotifier<double>(0);
  late final _pulseTicker = createTicker(_onPulseTick);
  Duration _lastPulse = Duration.zero;
  final _iconOpacity = AetherTimedScalar(1);
  final _spinnerOpacity = AetherTimedScalar(0);
  final _spinnerScale = AetherTimedScalar(0.72);
  final _focusOpacity = AetherTimedScalar(0);
  ValueListenable<bool>? _keyboard;
  bool _focused = false;
  bool _visible = false;
  AetherIconName _icon(AetherExpressiveButton w) =>
      w.active ? w.activeIcon : w.icon;

  void _onPulseTick(Duration elapsed) {
    final dt = math.min(.05, (elapsed - _lastPulse).inMicroseconds / 1e6);
    _lastPulse = elapsed;
    _pulsePhase.value = (_pulsePhase.value + dt * 2.4) % (math.pi * 2);
  }

  void _syncPulse() {
    final enabled = widget.onPressed != null && !widget.loading;
    final run =
        widget.pulse && widget.active && enabled && !reduced && _visible;
    if (run == _pulseTicker.isActive) return;
    if (run) {
      _lastPulse = Duration.zero;
      _pulseTicker.start();
    } else {
      _pulseTicker.stop();
    }
  }

  void _syncFocus() {
    final show = _focused && (_keyboard?.value ?? false);
    _focusOpacity.animateTo(
      show ? 1 : 0,
      duration: const Duration(milliseconds: 120),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _keyboard?.removeListener(_syncFocus);
    _keyboard = AetherTheme.inputOf(context).keyboardHighlight
      ..addListener(_syncFocus);
    _iconOpacity.reduceMotion = reduced;
    _spinnerOpacity.reduceMotion = reduced;
    _spinnerScale.reduceMotion = reduced;
    _focusOpacity.reduceMotion = reduced;
    _syncPulse();
    _syncFocus();
  }

  @override
  void didUpdateWidget(AetherExpressiveButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_icon(oldWidget) != _icon(widget) && !reduced) {
      pop
        ..snapTo(.72)
        ..drive(AetherMotionTokens.expressiveIconPop, true);
    }
    _syncPulse();
  }

  @override
  void dispose() {
    _keyboard?.removeListener(_syncFocus);
    _pulseTicker.dispose();
    _pulsePhase.dispose();
    _mag.dispose();
    _iconOpacity.dispose();
    _spinnerOpacity.dispose();
    _spinnerScale.dispose();
    _focusOpacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget,
        c = AetherTheme.colorsOf(context),
        m = AetherTheme.metricsOf(context),
        shapes = AetherTheme.shapesOf(context);
    final dark = c.scheme.brightness == Brightness.dark;
    final enabled = w.onPressed != null && !w.loading;
    final h =
        w.heroSize ??
        ([44, 56, 72][w.size.index] * m.controlHeight / 34).roundToDouble();
    final glyph = math.max(16.0, (h * .4).roundToDouble());
    final magRange = w.variant == AetherButtonVariant.text ? 2.4 : 4.2;
    final filled = w.variant == AetherButtonVariant.filled;
    final showIllumination =
        enabled &&
        w.illuminated &&
        w.variant != AetherButtonVariant.text &&
        w.variant != AetherButtonVariant.outlined;
    final ringWidth = shapes.focusRingWidth;
    final ringPad = shapes.focusRingGap + ringWidth;
    return AetherViewportActivity(
      onChanged: (active) {
        _visible = active;
        _syncPulse();
      },
      child: Semantics(
        button: true,
        enabled: enabled,
        toggled: w.active,
        label: w.semanticLabel ?? _icon(w).name,
        child: ControlAction(
          activate: enabled ? w.onPressed : null,
          focusNode: w.focusNode,
          shapeHit: true,
          builder: (hover, down, focused) {
            if (_focused != focused) {
              _focused = focused;
              _syncFocus();
            }
            controlScaleCanvas(
              scale,
              down,
              hover,
              AetherMotionTokens.buttonPress,
            );
            _iconOpacity.animateTo(
              w.loading
                  ? 0
                  : down
                  ? .82
                  : 1,
              duration: Duration(milliseconds: down ? 30 : 130),
            );
            _spinnerOpacity.animateTo(
              w.loading ? 1 : 0,
              duration: const Duration(milliseconds: 150),
            );
            _spinnerScale.animateTo(
              w.loading ? 1 : .72,
              duration: const Duration(milliseconds: 150),
            );
            final ink = resolveControlButtonInk(
              c,
              w.tone,
              w.variant,
              enabled || w.loading,
              hover || down,
              expressive: true,
            );
            final glowBase = dark
                ? (w.active ? .5 : .3)
                : (w.active ? .36 : .22);
            final overlayTint = down
                ? Colors.black
                : (filled ? Colors.white : ink.fg);
            final overlayStrength = !enabled
                ? 0.0
                : down
                ? (filled ? .20 : .12)
                : hover
                ? (filled ? .12 : .08)
                : (w.variant == AetherButtonVariant.text && w.active
                      ? .08
                      : 0.0);
            final currentShape = down && w.pressedShape != null
                ? w.pressedShape!
                : w.active
                ? w.activeShape
                : w.restShape;
            final showTopHighlight =
                enabled &&
                w.illuminated &&
                (filled ||
                    w.variant == AetherButtonVariant.tonal ||
                    w.variant == AetherButtonVariant.elevated);
            final shape = ValueListenableBuilder<double>(
              valueListenable: _pulsePhase,
              builder: (_, phase, child) {
                final pulseWave = (w.pulse && w.active && enabled && !reduced)
                    ? (.88 + .16 * math.sin(phase))
                    : 1.0;
                final effGlow =
                    (glowBase *
                            (down
                                ? .72
                                : hover
                                ? 1.15
                                : 1.0) *
                            pulseWave)
                        .clamp(0.0, 1.0);
                return AetherExpressiveShape(
                  key: _shapeKey,
                  shape: currentShape,
                  size: h,
                  amplitude: down && w.pressedShape == null ? .78 : 1,
                  spinning: enabled && w.active && w.spinWhenActive,
                  pulse: false,
                  color: ink.bg,
                  overlayColor: overlayTint,
                  overlayOpacity: overlayStrength,
                  strokeColor: ink.border ?? Colors.transparent,
                  strokeWidth: ink.border == null ? 0 : ringWidth * .5,
                  glowRadius: showIllumination
                      ? math.max(12.0, (h * .24).roundToDouble())
                      : 0,
                  glowColor: w.tone.resolve(c).base,
                  glowOpacity: effGlow,
                  highlight: !showTopHighlight
                      ? 0
                      : down
                      ? .08
                      : hover
                      ? .95
                      : .65,
                  child: child,
                );
              },
              child: MotionTransform(
                motion: _mag,
                matrix: (size) => centeredMatrix(size, 1, _mag.offset * .35),
                child: Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: Listenable.merge([pop, _iconOpacity]),
                        builder: (_, _) => Opacity(
                          opacity: _iconOpacity.value.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: pop.value,
                            child: AetherIcon(
                              _icon(w),
                              filled: true,
                              color: ink.fg,
                              size: glyph,
                            ),
                          ),
                        ),
                      ),
                      AnimatedBuilder(
                        animation: Listenable.merge([
                          _spinnerOpacity,
                          _spinnerScale,
                        ]),
                        builder: (_, _) {
                          final op = _spinnerOpacity.value.clamp(0.0, 1.0);
                          if (!w.loading && op <= .01) {
                            return const SizedBox.shrink();
                          }
                          return Opacity(
                            opacity: op,
                            child: Transform.scale(
                              scale: _spinnerScale.value,
                              child: ControlBusySpinner(glyph * .85, ink.fg),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
            final withFocus = Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                shape,
                Positioned(
                  left: -ringPad,
                  top: -ringPad,
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _focusOpacity,
                      builder: (_, _) {
                        final op = _focusOpacity.value.clamp(0.0, 1.0);
                        if (op <= .005) return const SizedBox.shrink();
                        return Opacity(
                          opacity: op,
                          child: AetherExpressiveShape(
                            shape: currentShape,
                            size: h + ringPad * 2,
                            color: Colors.transparent,
                            strokeColor: w.tone == AetherTone.danger
                                ? c.danger
                                : c.primary,
                            strokeWidth: ringWidth,
                            glowRadius: 0,
                            morphEnabled: true,
                            rotationListenable:
                                _shapeKey.currentState?.rotationNotifier,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            );
            final withBadge = w.badge == null
                ? withFocus
                : Stack(
                    clipBehavior: Clip.none,
                    children: [
                      withFocus,
                      PositionedDirectional(
                        top: 0,
                        end: 0,
                        child: IgnorePointer(
                          child: MotionTransform(
                            motion: _mag,
                            matrix: (s) =>
                                centeredMatrix(s, 1, _mag.offset * .45),
                            child: FractionalTranslation(
                              translation: const Offset(.25, -.25),
                              child: w.badge!,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
            return AetherMagneticRegion(
              controller: _mag,
              enabled: enabled && w.magneticHover,
              pressed: down,
              scale: scale,
              pressScale: .9,
              hoverScale: 1.055,
              pressTravel: 2,
              hoverTravel: -1.5,
              deferToChild: true,
              maxOffsetX: magRange,
              maxOffsetY: magRange,
              pressedRetention: .45,
              child: withBadge,
            );
          },
        ),
      ),
    );
  }
}

/// Item descriptor for [AetherToggleGroup].
