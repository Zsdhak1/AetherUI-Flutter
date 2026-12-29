import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '../core/motion_effects.dart';
import '../interaction/magnetic.dart';
import '_internal/control_primitives.dart';

class AetherCheckBox extends StatelessWidget {
  const AetherCheckBox({
    super.key,
    required this.value,
    required this.onChanged,
    this.tristate = false,
    this.label,
    this.description,
    this.size = AetherControlSize.standard,
    this.tone = AetherTone.primary,
    this.invalid = false,
    this.focusNode,
  }) : assert(tristate || value != null);
  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final bool tristate, invalid;
  final String? label, description;
  final AetherControlSize size;
  final AetherTone tone;
  final FocusNode? focusNode;
  @override
  Widget build(BuildContext context) => _Choice(
    value: value,
    activate: onChanged == null
        ? null
        : () => onChanged!(
            value == true ? (tristate ? null : false) : value == false,
          ),
    label: label,
    description: description,
    size: size,
    tone: tone,
    invalid: invalid,
    focusNode: focusNode,
  );
}

/// Use a native `RadioGroup<T>` for roving focus or supply groupValue/onChanged.
class AetherRadioButton<T> extends StatefulWidget {
  const AetherRadioButton({
    super.key,
    required this.value,
    this.groupValue,
    this.onChanged,
    this.label,
    this.description,
    this.size = AetherControlSize.standard,
    this.tone = AetherTone.primary,
    this.invalid = false,
    this.enabled = true,
    this.focusNode,
  });
  final T value;
  final T? groupValue;
  final ValueChanged<T>? onChanged;
  final bool invalid, enabled;
  final String? label, description;
  final AetherControlSize size;
  final AetherTone tone;
  final FocusNode? focusNode;
  @override
  State<AetherRadioButton<T>> createState() => _RadioState<T>();
}

class _RadioState<T> extends State<AetherRadioButton<T>> with RadioClient<T> {
  final owned = FocusNode();
  @override
  FocusNode get focusNode => widget.focusNode ?? owned;
  @override
  T get radioValue => widget.value;
  @override
  bool get tristate => false;
  @override
  bool get enabled =>
      widget.enabled && (widget.onChanged != null || registry != null);
  @override
  void dispose() {
    registry = null;
    owned.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    registry = RadioGroup.maybeOf<T>(context);
    final w = widget;
    final selected =
        (registry == null ? w.groupValue : registry!.groupValue) == w.value;
    return _Choice(
      value: selected,
      radio: true,
      activate: !enabled
          ? null
          : () {
              if (!selected) {
                if (registry != null) {
                  registry!.onChanged(w.value);
                } else {
                  w.onChanged!(w.value);
                }
              }
            },
      label: w.label,
      description: w.description,
      size: w.size,
      tone: w.tone,
      invalid: w.invalid,
      focusNode: focusNode,
    );
  }
}

class _Choice extends StatefulWidget {
  const _Choice({
    required this.value,
    required this.activate,
    required this.size,
    required this.tone,
    required this.invalid,
    this.radio = false,
    this.label,
    this.description,
    this.focusNode,
  });
  final bool? value;
  final VoidCallback? activate;
  final AetherControlSize size;
  final AetherTone tone;
  final bool radio, invalid;
  final String? label, description;
  final FocusNode? focusNode;
  @override
  State<_Choice> createState() => _ChoiceState();
}

class _ChoiceState extends State<_Choice> with ControlSpringsMixin<_Choice> {
  late final box = spring(), glyph = spring(widget.value == false ? 0 : 1);
  final _haloOpacity = AetherTimedScalar(0);
  final _fillColor = AetherTimedColor(Colors.transparent);
  final _borderColor = AetherTimedColor(Colors.transparent);
  bool _colorsPrimed = false;
  late bool _lastMixed = widget.value == null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _haloOpacity.reduceMotion = reduced;
    _fillColor.reduceMotion = reduced;
    _borderColor.reduceMotion = reduced;
  }

  @override
  void dispose() {
    _haloOpacity.dispose();
    _fillColor.dispose();
    _borderColor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget,
        c = AetherTheme.colorsOf(context),
        active = w.value != false,
        enabled = w.activate != null;
    if (active) _lastMixed = w.value == null;
    final ink = (w.invalid ? AetherTone.danger : w.tone).resolve(c);
    final side = 16.0 + 2 * w.size.index;
    final radius = w.radio
        ? side / 2
        : w.size == AetherControlSize.small
        ? 4.0
        : 5.0;
    glyph.drive(
      w.radio ? AetherMotionTokens.radioDot : AetherMotionTokens.checkboxCheck,
      active,
    );
    return MergeSemantics(
      child: Semantics(
        enabled: enabled,
        checked: w.value == true,
        mixed: w.value == null ? true : null,
        inMutuallyExclusiveGroup: w.radio,
        child: ControlAction(
          activate: w.activate,
          haptic: AetherHapticStyle.selection,
          focusNode: w.focusNode,
          builder: (hover, down, focus) {
            box.drive(AetherMotionTokens.checkboxBox, down);
            final border = !enabled
                ? c.outlineVariant
                : w.invalid
                ? c.danger
                : hover || focus
                ? c.onSurface
                : c.outline;
            final fg = enabled ? ink.onBase : c.onSurfaceVariant;
            final fill = !enabled
                ? (active ? c.surfaceContainerHighest : c.surfaceContainer)
                : (active ? ink.base : c.surfaceContainerLowest);
            final haloColor = active
                ? ink.base
                : (w.invalid ? c.danger : c.onSurface);
            final haloTarget = !enabled
                ? 0.0
                : down
                ? .12
                : hover
                ? .08
                : 0.0;
            if (!_colorsPrimed) {
              _colorsPrimed = true;
              _fillColor.snapTo(fill);
              _borderColor.snapTo(border);
              _haloOpacity.snapTo(haloTarget);
            } else {
              _fillColor.animateTo(
                fill,
                duration: const Duration(milliseconds: 120),
              );
              _borderColor.animateTo(
                border,
                duration: const Duration(milliseconds: 120),
              );
              _haloOpacity.animateTo(
                haloTarget,
                duration: Duration(milliseconds: down ? 60 : 120),
              );
            }
            final lab = enabled ? AetherSurfaceLab.maybeOf(context) : null;
            final indicator = AetherFocusRing(
              focused: focus,
              invalid: w.invalid,
              borderRadius: BorderRadius.circular(radius),
              child: SizedBox.square(
                dimension: side,
                child: CustomPaint(
                  painter: ControlPaint(
                    [
                      box,
                      glyph,
                      _haloOpacity,
                      _fillColor,
                      _borderColor,
                      ?lab?.pageLight?.scroll,
                    ],
                    (canvas, size) {
                      final mid = size.center(Offset.zero);
                      final haloAlpha = _haloOpacity.value;
                      if (haloAlpha > .001) {
                        canvas.drawCircle(
                          mid,
                          side / 2 + 5,
                          Paint()
                            ..color = haloColor.withValues(
                              alpha: haloColor.a * haloAlpha,
                            ),
                        );
                      }
                      canvas.save();
                      canvas.translate(mid.dx, mid.dy);
                      canvas.scale(1 - .12 * box.value);
                      final rect = RRect.fromRectAndRadius(
                        Rect.fromCenter(
                          center: Offset.zero,
                          width: side,
                          height: side,
                        ),
                        Radius.circular(radius),
                      );
                      final currentFill = _fillColor.value;
                      final currentBorder = _borderColor.value;
                      if (lab != null) {
                        final shape = Path()..addRRect(rect);
                        if (active) {
                          lab.cast(
                            canvas,
                            shape,
                            fill: currentFill,
                            height: .65,
                            travel: -box.value,
                            anchor: context,
                          );
                          canvas.drawRRect(rect, Paint()..color = currentFill);
                          lab.rim(
                            canvas,
                            shape,
                            travel: -box.value,
                            anchor: context,
                          );
                        } else {
                          canvas.drawRRect(rect, Paint()..color = currentFill);
                          lab.rim(canvas, shape, inset: true, anchor: context);
                          drawControlStroke(canvas, rect, currentBorder, 1.5);
                        }
                      } else {
                        canvas.drawRRect(rect, Paint()..color = currentFill);
                        if (!active) {
                          drawControlStroke(canvas, rect, currentBorder, 1.5);
                        }
                      }
                      if (w.radio) {
                        final progress = math.max(0.0, glyph.value);
                        if (progress > .005) {
                          canvas.drawCircle(
                            Offset.zero,
                            (side == 16 ? 3.0 : 4.0) * progress,
                            Paint()..color = fg,
                          );
                        }
                      }
                      canvas.restore();
                    },
                  ),
                  child: w.radio
                      ? null
                      : MotionTransform(
                          motion: box,
                          matrix: (s) => centeredMatrix(s, 1 - .12 * box.value),
                          child: ListenableBuilder(
                            listenable: glyph,
                            builder: (_, _) {
                              final progress = math.max(0.0, glyph.value);
                              final opacity = progress.clamp(0.0, 1.0);
                              if (opacity <= .005) {
                                return const SizedBox.shrink();
                              }
                              return Opacity(
                                opacity: opacity,
                                child: Transform.scale(
                                  scale: .45 + .55 * progress,
                                  child: Center(
                                    child: AetherIcon(
                                      _lastMixed
                                          ? AetherIcons.remove
                                          : AetherIcons.check,
                                      size: side - 4,
                                      color: fg,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ),
            );
            return Padding(
              padding: const EdgeInsets.all(5),
              child: buildLabeledControl(
                context,
                indicator,
                w.size,
                w.label,
                w.description,
                enabled,
                invalid: w.invalid,
              ),
            );
          },
        ),
      ),
    );
  }
}
