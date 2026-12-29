import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '../core/motion_effects.dart';
import '../interaction/magnetic.dart';
import '_internal/control_primitives.dart';

class AetherSwitch extends StatefulWidget {
  const AetherSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.description,
    this.loading = false,
    this.checkedIcon,
    this.uncheckedIcon,
    this.tone = AetherTone.primary,
    this.size = AetherControlSize.standard,
    this.focusNode,
  });
  final bool value, loading;
  final ValueChanged<bool>? onChanged;
  final String? label, description;
  final AetherTone tone;
  final AetherControlSize size;
  final AetherIconName? checkedIcon, uncheckedIcon;
  final FocusNode? focusNode;
  @override
  State<AetherSwitch> createState() => _SwitchState();
}

class _SwitchState extends State<AetherSwitch>
    with ControlSpringsMixin<AetherSwitch> {
  final detent = ControlMovingDetent();
  late final pos = spring(widget.value ? 1 : 0), press = spring();
  late final flexY = spring();
  final _trackColor = AetherTimedColor(Colors.transparent);
  final _trackBorderColor = AetherTimedColor(Colors.transparent);
  final _thumbFill = AetherTimedColor(Colors.transparent);
  final _trackStateOpacity = AetherTimedScalar(0);
  bool _colorsPrimed = false;
  double? grabY;
  double? drag, dragTarget;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _trackColor.reduceMotion = reduced;
    _trackBorderColor.reduceMotion = reduced;
    _thumbFill.reduceMotion = reduced;
    _trackStateOpacity.reduceMotion = reduced;
  }

  @override
  void dispose() {
    detent.reset();
    _trackColor.dispose();
    _trackBorderColor.dispose();
    _thumbFill.dispose();
    _trackStateOpacity.dispose();
    super.dispose();
  }

  void _reset() {
    detent.reset();
    dragTarget = null;
    setState(() => drag = null);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget,
        c = AetherTheme.colorsOf(context),
        visuallyEnabled = w.onChanged != null,
        interactive = visuallyEnabled && !w.loading;
    final ink = (w.tone == AetherTone.neutral ? AetherTone.secondary : w.tone)
        .resolve(c);
    final width = 36.0 + 8 * w.size.index,
        h = 20.0 + 4 * w.size.index,
        base = h - 6;
    final icon = w.value ? w.checkedIcon : w.uncheckedIcon;
    final lab = visuallyEnabled ? AetherSurfaceLab.maybeOf(context) : null;
    final feel = reduced || !interactive ? null : lab?.feel;
    final follow = feel?.follow ?? AetherMotionTokens.switchThumb;
    final dark = c.scheme.brightness == Brightness.dark;
    final hairline = AetherTheme.layoutOf(context).hairline;
    if (!interactive) {
      detent.reset();
      drag = dragTarget = null;
    }
    return MergeSemantics(
      child: Semantics(
        toggled: w.value,
        enabled: interactive,
        value: w.loading ? 'Loading' : null,
        child: ControlAction(
          focusNode: w.focusNode,
          haptic: AetherHapticStyle.selection,
          activate: interactive ? () => w.onChanged!(!w.value) : null,
          dragStart: (_) {
            detent.reset();
            dragTarget = drag = w.value ? 1 : 0;
          },
          dragUpdate: (d) {
            final raw = (drag ?? 0) + d.delta.dx / (width - h);
            final bound = raw.clamp(0.0, 1.0);
            drag = feel == null ? bound : raw;
            if (feel == null) {
              dragTarget = bound;
            } else {
              final moving = detent.track(raw, feel.detent, 1, (value) {
                dragTarget = value;
                pos.drive(follow, false, value);
              });
              dragTarget = raw == bound
                  ? feel.engage(moving)
                  : bound +
                        feel.stretch((raw - bound) * (width - h), 7) /
                            (width - h);
            }
            pos.drive(follow, true, dragTarget);
          },
          dragEnd: (_) {
            final next = (drag ?? pos.target) >= .5;
            _reset();
            if (next != w.value) {
              controlFeedback();
              w.onChanged!(next);
            }
          },
          dragCancel: () {
            if (drag != null) _reset();
          },
          builder: (hover, down, focus) {
            final activeDown = interactive && down;
            final activeHover = interactive && hover;
            pos.drive(
              follow,
              activeDown || drag != null,
              dragTarget ?? (w.value ? 1 : 0),
            );
            press.drive(
              feel?.grip ?? AetherMotionTokens.sliderBloom,
              activeDown,
            );
            final bg = !visuallyEnabled
                ? (w.value ? c.outlineVariant : c.surfaceContainer)
                : w.value
                ? ink.base
                : c.surfaceContainerHighest;
            final fill = !visuallyEnabled
                ? (w.value
                      ? (dark ? c.onSurfaceVariant : c.surfaceContainerLowest)
                      : (dark ? c.outlineVariant : c.outline))
                : w.value
                ? ink.onBase
                : dark
                ? (activeHover || activeDown ? c.onSurface : c.onSurfaceVariant)
                : c.surfaceContainerLowest;
            final border = !visuallyEnabled
                ? c.outlineVariant
                : activeHover || focus
                ? c.onSurface
                : c.outline;
            final thumbBorderWidth = (visuallyEnabled && w.value && !activeDown)
                ? 0.0
                : hairline;
            final thumbBorderColor = !visuallyEnabled
                ? c.outlineVariant
                : dark
                ? c.outlineVariant
                : c.outline;
            final trackStateColor = w.value ? ink.onBase : c.onSurface;
            final trackStateTarget = !interactive
                ? 0.0
                : activeDown
                ? .12
                : activeHover
                ? .08
                : 0.0;
            if (!_colorsPrimed) {
              _colorsPrimed = true;
              _trackColor.snapTo(bg);
              _trackBorderColor.snapTo(border);
              _thumbFill.snapTo(fill);
              _trackStateOpacity.snapTo(trackStateTarget);
            } else {
              _trackColor.animateTo(
                bg,
                duration: const Duration(milliseconds: 140),
              );
              _trackBorderColor.animateTo(
                border,
                duration: const Duration(milliseconds: 120),
              );
              _thumbFill.animateTo(
                fill,
                duration: const Duration(milliseconds: 120),
              );
              _trackStateOpacity.animateTo(
                trackStateTarget,
                duration: Duration(milliseconds: activeDown ? 60 : 120),
              );
            }
            final thumbShadows = lab == null
                ? AetherTheme.elevationOf(context).shadows(
                    !visuallyEnabled ? 0 : (activeDown ? 3 : 1),
                    color: c.shadow,
                  )
                : const <BoxShadow>[];
            final iconColor = w.value
                ? ink.base
                : dark
                ? c.surfaceContainerHighest
                : c.onSurfaceVariant;
            double amount() => lab?.handleLift(press.value) ?? press.value;
            double give() => feel == null ? 0 : flexY.value;
            double thumbWidth() =>
                base + amount() * (w.size == AetherControlSize.small ? 3 : 4);
            double center() =>
                3 +
                thumbWidth() / 2 +
                (feel == null
                        ? pos.value.clamp(0, 1)
                        : pos.value.clamp(-.5, 1.5)) *
                    (width - 6 - thumbWidth());
            final indicator = AetherFocusRing(
              focused: focus,
              borderRadius: BorderRadius.circular(h / 2),
              child: SizedBox(
                width: width,
                height: h,
                child: CustomPaint(
                  painter: ControlPaint(
                    [
                      pos,
                      press,
                      _trackColor,
                      _trackBorderColor,
                      _thumbFill,
                      _trackStateOpacity,
                      ?lab?.preview,
                      ?lab?.pageLight?.scroll,
                      if (feel != null) flexY,
                    ],
                    (canvas, s) {
                      final track = RRect.fromRectAndRadius(
                        Offset.zero & s,
                        Radius.circular(h / 2),
                      );
                      canvas.drawRRect(
                        track,
                        Paint()..color = _trackColor.value,
                      );
                      lab?.rim(
                        canvas,
                        Path()..addRRect(track),
                        inset: true,
                        anchor: context,
                      );
                      if (!w.value || !visuallyEnabled) {
                        drawControlStroke(
                          canvas,
                          track,
                          _trackBorderColor.value,
                          1.5,
                        );
                      }
                      final stateAlpha = _trackStateOpacity.value;
                      if (stateAlpha > .001) {
                        canvas.drawRRect(
                          track,
                          Paint()
                            ..color = trackStateColor.withValues(
                              alpha: trackStateColor.a * stateAlpha,
                            ),
                        );
                      }
                      final v = reduced
                          ? 0.0
                          : math.min(1.0, pos.velocity.abs() / 14);
                      final lift = amount() * 10;
                      final rect = Rect.fromCenter(
                        center: Offset(center(), h / 2 + give()),
                        width: (thumbWidth() + lift) * (1 + .14 * v),
                        height: (base + lift) * (1 - .08 * v),
                      );
                      final thumb = RRect.fromRectAndRadius(
                        rect,
                        Radius.circular(rect.height / 2),
                      );
                      final path = lab == null
                          ? null
                          : (Path()..addRRect(thumb));
                      if (lab != null) {
                        lab.cast(
                          canvas,
                          path!,
                          fill: _thumbFill.value,
                          anchor: context,
                          travel: amount(),
                          motion: Offset(
                            pos.velocity.clamp(-12.0, 12.0) * .32,
                            0,
                          ),
                        );
                      } else {
                        drawControlShadow(canvas, thumb, thumbShadows);
                      }
                      canvas.drawRRect(
                        thumb,
                        Paint()..color = _thumbFill.value,
                      );
                      if (lab != null) {
                        lab.rim(
                          canvas,
                          path!,
                          travel: amount(),
                          anchor: context,
                        );
                      }
                      if (thumbBorderWidth > 0) {
                        drawControlStroke(
                          canvas,
                          thumb,
                          thumbBorderColor,
                          thumbBorderWidth,
                        );
                      }
                    },
                  ),
                  child: icon == null && !w.loading
                      ? null
                      : MotionTransform(
                          motion: Listenable.merge([
                            pos,
                            press,
                            lab?.preview,
                            if (feel != null) flexY,
                          ]),
                          matrix: (s) {
                            final v = reduced
                                ? 0.0
                                : math.min(1.0, pos.velocity.abs() / 14);
                            final tw = thumbWidth();
                            final lift = amount() * 10;
                            final sx =
                                ((tw + lift) / math.max(12.0, tw)) *
                                (1 + .14 * v);
                            final sy =
                                ((base + lift) / math.max(12.0, base)) *
                                (1 - .08 * v);
                            return Matrix4.identity()
                              ..translateByDouble(
                                center() - width / 2 + s.width * (1 - sx) / 2,
                                give() + s.height * (1 - sy) / 2,
                                0,
                                1,
                              )
                              ..scaleByDouble(sx, sy, 1, 1);
                          },
                          child: Center(
                            child: w.loading
                                ? ControlBusySpinner(
                                    math.max(8, base - 8),
                                    iconColor,
                                  )
                                : Opacity(
                                    opacity: visuallyEnabled ? 1.0 : .55,
                                    child: AetherIcon(
                                      icon,
                                      size: math.max(10, base - 6),
                                      color: iconColor,
                                    ),
                                  ),
                          ),
                        ),
                ),
              ),
            );
            void release(PointerEvent e) {
              grabY = null;
              flexY.drive(follow, false);
            }

            return buildLabeledControl(
              context,
              feel == null
                  ? indicator
                  : Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (e) {
                        if (e.kind == PointerDeviceKind.mouse &&
                            e.buttons == kPrimaryButton) {
                          grabY = e.position.dy;
                        }
                      },
                      onPointerMove: (e) {
                        if (grabY != null) {
                          flexY.drive(
                            follow,
                            true,
                            feel.stretch(e.position.dy - grabY!, 16),
                          );
                        }
                      },
                      onPointerUp: release,
                      onPointerCancel: release,
                      child: indicator,
                    ),
              w.size,
              w.label,
              w.description,
              visuallyEnabled,
            );
          },
        ),
      ),
    );
  }
}
