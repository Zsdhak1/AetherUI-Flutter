import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '../core/motion_effects.dart';
import '_internal/control_primitives.dart';
import '_internal/range_parts.dart';

class AetherRangeSlider extends StatefulWidget {
  const AetherRangeSlider({
    super.key,
    required this.values,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.minSpan = 0,
    this.divisions,
    this.showTicks = false,
    this.showValueBubble = true,
    this.alwaysShowBubble = false,
    this.prefix = '',
    this.suffix = '',
    this.decimals = 0,
    this.tone = AetherTone.primary,
    this.size = AetherControlSize.standard,
    this.focusNode,
    this.semanticLabel,
  }) : assert(max > min && minSpan >= 0 && minSpan <= max - min),
       assert(divisions == null || divisions > 0),
       assert(decimals >= 0 && decimals <= 20);
  final RangeValues values;
  final ValueChanged<RangeValues>? onChanged;
  final double min, max, minSpan;
  final int? divisions;
  final int decimals;
  final bool showTicks, showValueBubble, alwaysShowBubble;
  final String prefix, suffix;
  final String? semanticLabel;
  final AetherTone tone;
  final AetherControlSize size;
  final FocusNode? focusNode;
  @override
  State<AetherRangeSlider> createState() => _RangeState();
}

class _RangeState extends State<AetherRangeSlider>
    with ControlSpringsMixin<AetherRangeSlider> {
  final _ownedFirstFocus = FocusNode();
  final _secondFocus = FocusNode();
  FocusNode get _firstFocus => widget.focusNode ?? _ownedFirstFocus;

  double get span => widget.max - widget.min;
  double get thumbSize => 14.0 + widget.size.index * 4;
  double get baseTrackH => 4.0 + widget.size.index;
  double get step => span / (widget.divisions ?? 100);
  double get low =>
      widget.values.start.clamp(widget.min, widget.max - widget.minSpan);
  double get high => widget.values.end.clamp(
    math.min(widget.max, low + widget.minSpan),
    widget.max,
  );
  double ratio(double v) => (v - widget.min) / span;

  late final a = spring(ratio(low)),
      b = spring(ratio(high)),
      firstPress = spring(),
      secondPress = spring(),
      firstBubble = spring(
        widget.alwaysShowBubble &&
                widget.onChanged != null &&
                widget.showValueBubble
            ? 1
            : 0,
      ),
      secondBubble = spring(
        widget.alwaysShowBubble &&
                widget.onChanged != null &&
                widget.showValueBubble
            ? 1
            : 0,
      ),
      mergedBubble = spring();
  final _firstHalo = AetherTimedScalar(0);
  final _secondHalo = AetherTimedScalar(0);
  bool _halosPrimed = false;
  bool upper = false, ambiguous = false;
  bool firstHover = false, secondHover = false;
  bool firstFocused = false, secondFocused = false;
  int lastActiveHandle = 1;
  int? pointer;
  double origin = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _firstHalo.reduceMotion = reduced;
    _secondHalo.reduceMotion = reduced;
  }

  @override
  void dispose() {
    _firstHalo.dispose();
    _secondHalo.dispose();
    _ownedFirstFocus.dispose();
    _secondFocus.dispose();
    super.dispose();
  }

  double _snap(double v) {
    final n = widget.divisions;
    if (n == null) return v;
    final s = span / n;
    return widget.min + ((v - widget.min) / s).round() * s;
  }

  void change(bool right, double value) {
    final snapped = _snap(value);
    final v = right
        ? RangeValues(
            low,
            snapped.clamp(
              math.min(widget.max, low + widget.minSpan),
              widget.max,
            ),
          )
        : RangeValues(
            snapped.clamp(
              widget.min,
              math.max(widget.min, high - widget.minSpan),
            ),
            high,
          );
    if (v != widget.values) {
      if (widget.divisions != null) {
        controlFeedback();
      }
      widget.onChanged?.call(v);
    }
  }

  String fmt(double v) =>
      '${widget.prefix}${v.toStringAsFixed(widget.decimals)}${widget.suffix}';

  void _updateHover(
    Offset local,
    double width,
    double controlHeight,
    bool suppressed,
  ) {
    if (suppressed || widget.onChanged == null) {
      if (firstHover || secondHover) {
        setState(() {
          firstHover = false;
          secondHover = false;
        });
      }
      return;
    }
    final travel = math.max(1.0, width - thumbSize);
    final x = thumbSize / 2 + travel * a.value.clamp(0.0, 1.0);
    final y = math.max(x, thumbSize / 2 + travel * b.value.clamp(0.0, 1.0));
    final hitR = thumbSize / 2 + 6;
    final cy = controlHeight / 2;
    final d1 = (local - Offset(x, cy)).distance;
    final d2 = (local - Offset(y, cy)).distance;
    bool h1 = false, h2 = false;
    if (d1 <= hitR && d2 <= hitR) {
      final z1 = (pointer != null && !upper) ? 5 : (firstHover ? 4 : 2);
      final z2 = (pointer != null && upper) ? 5 : (secondHover ? 4 : 3);
      if (z1 > z2) {
        h1 = true;
      } else {
        h2 = true;
      }
    } else if (d1 <= hitR) {
      h1 = true;
    } else if (d2 <= hitR) {
      h2 = true;
    }
    if (h1 != firstHover || h2 != secondHover) {
      setState(() {
        firstHover = h1;
        secondHover = h2;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: AetherTheme.inputOf(context).keyboardHighlight,
    builder: (context, keyboard, _) => _buildRange(context, keyboard),
  );

  Widget _buildRange(BuildContext context, bool keyboard) {
    final w = widget,
        c = AetherTheme.colorsOf(context),
        m = AetherTheme.metricsOf(context),
        shapes = AetherTheme.shapesOf(context),
        dark = c.scheme.brightness == Brightness.dark,
        enabled = w.onChanged != null,
        down = pointer != null,
        suppressed = AetherTheme.modalityOf(context).hoverSuppressed,
        lab = enabled ? AetherSurfaceLab.maybeOf(context) : null;
    if (suppressed) {
      firstHover = false;
      secondHover = false;
    }
    if (!enabled) {
      pointer = null;
      firstHover = false;
      secondHover = false;
    }
    final firstDown = enabled && down && !upper && !ambiguous;
    final secondDown = enabled && down && upper && !ambiguous;
    final visualFocus = enabled && keyboard && (firstFocused || secondFocused);
    final posPair = w.divisions == null
        ? AetherMotionTokens.sliderContinuous
        : AetherMotionTokens.sliderDiscrete;
    final ink = w.tone.resolve(c);
    final accent = enabled ? ink.base : c.outlineVariant;
    final focusColor = w.tone == AetherTone.neutral ? c.primary : accent;
    final thumbFill = !enabled
        ? c.surfaceContainerLow
        : dark
        ? c.onSurface
        : c.surfaceContainerLowest;
    final controlHeight = math.max(m.smallControlHeight, thumbSize + 6);
    final handleTopY = ((controlHeight - thumbSize) / 2).roundToDouble();
    final bubbleStyle = AetherTheme.typographyOf(context)
        .style(AetherTypeRole.labelSmall, tabularNumbers: true)
        .copyWith(color: c.inverseOnSurface);

    a.drive(posPair, firstDown, ratio(low));
    b.drive(posPair, secondDown, ratio(high));
    firstPress.drive(AetherMotionTokens.sliderBloom, firstDown);
    secondPress.drive(AetherMotionTokens.sliderBloom, secondDown);
    final h1Target = !enabled
        ? 0.0
        : (firstDown ? .12 : (firstHover ? .08 : 0.0));
    final h2Target = !enabled
        ? 0.0
        : (secondDown ? .12 : (secondHover ? .08 : 0.0));
    if (!_halosPrimed) {
      _halosPrimed = true;
      _firstHalo.snapTo(h1Target);
      _secondHalo.snapTo(h2Target);
    } else {
      _firstHalo.animateTo(
        h1Target,
        duration: Duration(milliseconds: firstDown ? 60 : 120),
      );
      _secondHalo.animateTo(
        h2Target,
        duration: Duration(milliseconds: secondDown ? 60 : 120),
      );
    }
    final tickCount = w.showTicks && w.divisions != null && w.divisions! > 0
        ? math.min(25, w.divisions! + 1)
        : 0;
    final wheelStep = w.divisions != null ? span / w.divisions! : span / 100;

    return LayoutBuilder(
      builder: (_, constraints) {
        final width = constraints.constrainWidth(220),
            travel = math.max(1.0, width - thumbSize);
        void move(double dx) {
          if (ambiguous) {
            if (dx == origin) return;
            setState(() {
              upper = dx > origin;
              lastActiveHandle = upper ? 1 : 0;
              ambiguous = false;
            });
          }
          change(upper, w.min + span * (dx - thumbSize / 2) / travel);
        }

        void release(PointerEvent e) {
          if (e.pointer == pointer) setState(() => pointer = null);
        }

        return MouseRegion(
          cursor: enabled
              ? (down ? SystemMouseCursors.grabbing : SystemMouseCursors.click)
              : MouseCursor.defer,
          onEnter: (e) =>
              _updateHover(e.localPosition, width, controlHeight, suppressed),
          onHover: (e) =>
              _updateHover(e.localPosition, width, controlHeight, suppressed),
          onExit: (_) {
            if (firstHover || secondHover) {
              setState(() {
                firstHover = false;
                secondHover = false;
              });
            }
          },
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: !enabled
                ? null
                : (e) {
                    if (pointer != null || e.buttons != kPrimaryButton) return;
                    origin = e.localPosition.dx;
                    final mid =
                        thumbSize / 2 + travel * (a.value + b.value) / 2;
                    final nextAmbiguous =
                        (origin - mid).abs() < .5 &&
                        (a.value - b.value).abs() * travel < thumbSize;
                    final nextUpper = origin > mid;
                    setState(() {
                      pointer = e.pointer;
                      ambiguous = nextAmbiguous;
                      upper = nextUpper;
                      if (!nextAmbiguous) lastActiveHandle = nextUpper ? 1 : 0;
                    });
                    (nextUpper ? _secondFocus : _firstFocus).requestFocus();
                    move(origin);
                  },
            onPointerUp: release,
            onPointerCancel: release,
            onPointerMove: (e) {
              if (e.pointer == pointer) move(e.localPosition.dx);
              _updateHover(e.localPosition, width, controlHeight, suppressed);
            },
            onPointerSignal: (e) {
              if (e is PointerScrollEvent &&
                  enabled &&
                  (firstFocused || secondFocused)) {
                final delta = e.scrollDelta.dy != 0
                    ? e.scrollDelta.dy
                    : e.scrollDelta.dx;
                final step = w.divisions != null
                    ? span / w.divisions!
                    : span * .02;
                if (delta == 0 || step <= 0) return;
                final targetSecond =
                    secondHover || (lastActiveHandle == 1 && !firstHover);
                final current = targetSecond ? high : low;
                GestureBinding.instance.pointerSignalResolver.register(
                  e,
                  (_) => change(targetSecond, current - delta.sign * step),
                );
              }
            },
            child: RangeTrackSurface(
              width: width,
              travel: travel,
              controlHeight: controlHeight,
              thumbSize: thumbSize,
              baseTrackH: baseTrackH,
              handleTopY: handleTopY,
              radiusSm: shapes.sm,
              tickCount: tickCount,
              enabled: enabled,
              reduced: reduced,
              keyboard: keyboard,
              visualFocus: visualFocus,
              showValueBubble: w.showValueBubble,
              alwaysShowBubble: w.alwaysShowBubble,
              firstDown: firstDown,
              secondDown: secondDown,
              firstHover: firstHover,
              secondHover: secondHover,
              firstFocused: firstFocused,
              secondFocused: secondFocused,
              low: low,
              high: high,
              minVal: w.min,
              maxVal: w.max,
              minSpan: w.minSpan,
              wheelStep: wheelStep,
              semanticLabel: w.semanticLabel,
              colors: c,
              ink: ink,
              accent: accent,
              focusColor: focusColor,
              thumbFill: thumbFill,
              bubbleStyle: bubbleStyle,
              lab: lab,
              a: a,
              b: b,
              firstPress: firstPress,
              secondPress: secondPress,
              firstBubble: firstBubble,
              secondBubble: secondBubble,
              mergedBubble: mergedBubble,
              firstHalo: _firstHalo,
              secondHalo: _secondHalo,
              firstFocus: _firstFocus,
              secondFocus: _secondFocus,
              formatValue: fmt,
              onFocusChanged: (right, val) {
                if (mounted) {
                  setState(() {
                    if (right) {
                      secondFocused = val;
                    } else {
                      firstFocused = val;
                    }
                    if (val) lastActiveHandle = right ? 1 : 0;
                  });
                }
              },
              onStep: (right, n) =>
                  change(right, (right ? high : low) + n * wheelStep),
            ),
          ),
        );
      },
    );
  }
}
