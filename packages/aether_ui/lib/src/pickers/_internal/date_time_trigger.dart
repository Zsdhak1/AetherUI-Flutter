import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../core/motion_effects.dart';
import 'date_time_body.dart';

String dateTimeTwoDigits(int n) => n.toString().padLeft(2, '0');

AetherSpringSpec dateTimeSpringSpec(double k, double z) =>
    AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: k,
      dampingRatio: z,
    );

DateTime dateTimePickerChange(
  AetherDateTimePicker picker,
  DateTime d, {
  int? year,
  int? month,
  int? day,
  int? hour,
  int? minute,
  int? second,
}) {
  final y = (year ?? d.year).clamp(picker.minYear, picker.maxYear);
  final m = month ?? d.month;
  return d.copyWith(
    year: y,
    month: m,
    day: math.min(day ?? d.day, DateTime.utc(y, m + 1, 0).day),
    hour: hour,
    minute: (minute ?? d.minute) ~/ picker.minuteStep * picker.minuteStep,
    second: second,
  );
}

DateTime dateTimePickerSeed(AetherDateTimePicker picker) =>
    picker.normalized ??
    dateTimePickerChange(picker, picker.initialDate ?? DateTime.now());

class DateTimePopupPositioner extends StatelessWidget {
  const DateTimePopupPositioner({
    super.key,
    required this.picker,
    required this.anchor,
    required this.viewport,
    required this.controller,
    required this.popW,
    required this.popMaxH,
    required this.startRadius,
    required this.formattedText,
    required this.showClearInFooter,
  });

  final AetherDateTimePicker picker;
  final Rect anchor;
  final Size viewport;
  final AetherOverlayController controller;
  final double popW, popMaxH, startRadius;
  final String formattedText;
  final bool showClearInFooter;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    const margin = 8.0;
    final left = safe.left + margin;
    final right = viewport.width - safe.right - margin;
    final top = safe.top + margin;
    final bottom =
        viewport.height -
        MediaQuery.viewInsetsOf(context).bottom -
        safe.bottom -
        margin;
    final width = math.min(popW, math.max(0.0, right - left));
    final spaceBelow = bottom - (anchor.bottom + 6);
    final spaceAbove = anchor.top - 6 - top;
    final openAbove =
        spaceBelow < math.min(popMaxH, 300) && spaceAbove > spaceBelow;
    final alignRight =
        (right - anchor.left) < width && (anchor.right - left) >= width;
    final x = (alignRight ? anchor.right - width : anchor.left)
        .clamp(left, math.max(left, right - width))
        .toDouble();
    final availH = math.max(
      0.0,
      math.min(popMaxH, openAbove ? spaceAbove : spaceBelow),
    );
    final startSize = Size(
      math.max(48.0, math.min(width * 0.72, anchor.width)),
      math.max(24.0, math.min(availH * 0.20, anchor.height)),
    );
    final origin = Alignment(alignRight ? 1 : -1, openAbove ? 1 : -1);
    return Stack(
      children: [
        Positioned(
          left: x,
          width: width,
          top: openAbove ? null : anchor.bottom + 6,
          bottom: openAbove ? viewport.height - (anchor.top - 6) : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: availH),
            child: AetherMorphingPopup(
              controller: controller,
              origin: origin,
              triggerHeight: anchor.height,
              startSize: startSize,
              startRadius: startRadius,
              showArrow: false,
              elevation: 3,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(10),
                child: DateTimePickerBody(
                  picker,
                  controller: controller,
                  formattedText: formattedText,
                  showClearInFooter: showClearInFooter,
                  onClose: controller.close,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class DateTimeTriggerField extends StatelessWidget {
  const DateTimeTriggerField({
    super.key,
    required this.picker,
    required this.open,
    required this.handle,
    required this.focusNode,
    required this.shake,
    required this.focusExpand,
    required this.chevron,
    required this.clearSpring,
    required this.stateOpacity,
    required this.clearStateOpacity,
    required this.bgColor,
    required this.borderColor,
    required this.iconColor,
    required this.label,
    required this.hasValue,
    required this.hasDate,
    required this.opened,
    required this.showClear,
    required this.height,
    required this.padH,
    required this.iconSize,
    required this.clearBtnSize,
    required this.radiusSm,
    required this.hairline,
    required this.haloColor,
    required this.onFocusChange,
    required this.onHoveredChanged,
    required this.onPressedChanged,
    required this.onClearHoveredChanged,
    required this.onClearPressedChanged,
  });

  final AetherDateTimePicker picker;
  final AetherOverlayController open, handle;
  final FocusNode focusNode;
  final AetherShakeController shake;
  final AetherSpringController focusExpand, chevron, clearSpring;
  final AetherTimedScalar stateOpacity, clearStateOpacity;
  final AetherTimedColor bgColor, borderColor, iconColor;
  final String label;
  final bool hasValue, hasDate, opened, showClear;
  final double height, padH, iconSize, clearBtnSize, radiusSm, hairline;
  final Color haloColor;
  final ValueChanged<bool> onFocusChange;
  final ValueChanged<bool> onHoveredChanged;
  final ValueChanged<bool> onPressedChanged;
  final ValueChanged<bool> onClearHoveredChanged;
  final ValueChanged<bool> onClearPressedChanged;

  @override
  Widget build(BuildContext context) {
    final theme = AetherTheme.of(context);
    final colors = theme.colors;
    return ListenableBuilder(
      listenable: shake,
      builder: (_, child) =>
          Transform.translate(offset: Offset(shake.value, 0), child: child),
      child: Semantics(
        button: true,
        enabled: picker.enabled,
        label: label,
        child: Focus(
          focusNode: focusNode,
          canRequestFocus: picker.enabled,
          onFocusChange: onFocusChange,
          onKeyEvent: (_, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            final k = event.logicalKey;
            if (picker.enabled &&
                (k == LogicalKeyboardKey.space ||
                    k == LogicalKeyboardKey.enter ||
                    k == LogicalKeyboardKey.numpadEnter ||
                    k == LogicalKeyboardKey.arrowDown)) {
              open.open();
              return KeyEventResult.handled;
            }
            if (k == LogicalKeyboardKey.escape) {
              if (opened) {
                open.close();
                return KeyEventResult.handled;
              } else if (showClear) {
                picker.onClear?.call();
                return KeyEventResult.handled;
              }
            }
            return KeyEventResult.ignored;
          },
          child: MouseRegion(
            cursor: picker.enabled
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            onEnter: (_) => onHoveredChanged(true),
            onExit: (_) {
              onHoveredChanged(false);
              onPressedChanged(false);
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapDown: picker.enabled ? (_) => onPressedChanged(true) : null,
              onTapUp: picker.enabled ? (_) => onPressedChanged(false) : null,
              onTapCancel: picker.enabled
                  ? () => onPressedChanged(false)
                  : null,
              onTap: picker.enabled
                  ? () {
                      focusNode.requestFocus();
                      open.toggle();
                    }
                  : null,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: height,
                  minWidth: picker.mode == AetherDateTimeMode.dateTime
                      ? 224
                      : 172,
                ),
                child: IntrinsicWidth(
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.centerLeft,
                    children: [
                      Positioned.fill(
                        child: ListenableBuilder(
                          listenable: Listenable.merge([
                            focusExpand,
                            bgColor,
                            borderColor,
                            stateOpacity,
                          ]),
                          builder: (_, _) {
                            final exp = focusExpand.value * 2.0;
                            final r = picker.pill
                                ? (height + exp * 2.0) * 0.5
                                : radiusSm + math.max(0.0, exp) * 0.5;
                            return CustomPaint(
                              painter: DtTriggerBgPainter(
                                expand: exp,
                                spread: math.max(0.0, focusExpand.value),
                                radius: r,
                                bgColor: bgColor.value,
                                borderColor: borderColor.value,
                                borderWidth: hairline,
                                haloColor: haloColor,
                                stateOpacity: stateOpacity.value,
                                stateColor: colors.onSurface,
                              ),
                            );
                          },
                        ),
                      ),
                      SizedBox(
                        height: height,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: padH),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 6,
                            children: [
                              ListenableBuilder(
                                listenable: iconColor,
                                builder: (_, _) => AetherIcon(
                                  hasDate
                                      ? AetherIcons.calendarToday
                                      : AetherIcons.timer,
                                  size: iconSize,
                                  color: iconColor.value,
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.typography
                                      .style(picker.size.body)
                                      .copyWith(
                                        color: !picker.enabled
                                            ? colors.outline
                                            : hasValue
                                            ? colors.onSurface
                                            : colors.onSurfaceVariant,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ),
                              DateTimeClearButton(
                                showClear: showClear,
                                clearLabel: picker.clearLabel,
                                clearBtnSize: clearBtnSize,
                                iconSize: iconSize,
                                clearSpring: clearSpring,
                                clearStateOpacity: clearStateOpacity,
                                onHoveredChanged: onClearHoveredChanged,
                                onPressedChanged: onClearPressedChanged,
                                onClear: () {
                                  handle.close();
                                  picker.onClear?.call();
                                },
                              ),
                              ListenableBuilder(
                                listenable: chevron,
                                builder: (_, child) => Transform.rotate(
                                  angle: chevron.value * math.pi / 180.0,
                                  child: child,
                                ),
                                child: AetherIcon(
                                  AetherIcons.expandMore,
                                  size: 18,
                                  color: picker.invalid
                                      ? colors.danger
                                      : picker.enabled
                                      ? colors.onSurfaceVariant
                                      : colors.outline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DateTimeClearButton extends StatelessWidget {
  const DateTimeClearButton({
    super.key,
    required this.showClear,
    required this.clearLabel,
    required this.clearBtnSize,
    required this.iconSize,
    required this.clearSpring,
    required this.clearStateOpacity,
    required this.onHoveredChanged,
    required this.onPressedChanged,
    required this.onClear,
  });

  final bool showClear;
  final String clearLabel;
  final double clearBtnSize, iconSize;
  final AetherSpringController clearSpring;
  final AetherTimedScalar clearStateOpacity;
  final ValueChanged<bool> onHoveredChanged;
  final ValueChanged<bool> onPressedChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = AetherTheme.colorsOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([clearSpring, clearStateOpacity]),
      builder: (_, _) {
        final cv = clearSpring.value;
        if (!showClear && cv <= 0.02) {
          return const SizedBox.shrink();
        }
        return Semantics(
          button: true,
          label: clearLabel,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => onHoveredChanged(true),
            onExit: (_) {
              onHoveredChanged(false);
              onPressedChanged(false);
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => onPressedChanged(true),
              onTapUp: (_) => onPressedChanged(false),
              onTapCancel: () => onPressedChanged(false),
              onTap: onClear,
              child: Opacity(
                opacity: cv.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: math.max(0.0, cv),
                  child: SizedBox.square(
                    dimension: clearBtnSize,
                    child: CustomPaint(
                      painter: CircleStateLayerPainter(
                        opacity: clearStateOpacity.value,
                        color: colors.onSurface,
                      ),
                      child: Center(
                        child: AetherIcon(
                          AetherIcons.close,
                          size: math.max(12, iconSize - 2),
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class DtTriggerBgPainter extends CustomPainter {
  const DtTriggerBgPainter({
    required this.expand,
    required this.spread,
    required this.radius,
    required this.bgColor,
    required this.borderColor,
    required this.borderWidth,
    required this.haloColor,
    required this.stateOpacity,
    required this.stateColor,
  });
  final double expand, spread, radius, borderWidth, stateOpacity;
  final Color bgColor, borderColor, haloColor, stateColor;
  @override
  void paint(Canvas canvas, Size size) {
    final bgRect = Rect.fromLTWH(
      -expand,
      -expand,
      math.max(0.0, size.width + expand * 2.0),
      math.max(0.0, size.height + expand * 2.0),
    );
    final haloOp = math.min(1.0, spread);
    if (haloOp > 0.005) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          bgRect.inflate(3.0 * spread),
          Radius.circular(radius + 3.0 * spread),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = haloColor.withValues(alpha: haloColor.a * haloOp),
      );
    }
    final rr = RRect.fromRectAndRadius(bgRect, Radius.circular(radius));
    canvas.drawRRect(rr, Paint()..color = bgColor);
    if (stateOpacity > 0.0005 && stateColor.a > 0) {
      canvas.drawRRect(
        rr,
        Paint()
          ..color = stateColor.withValues(
            alpha: stateColor.a * stateOpacity.clamp(0.0, 0.16),
          ),
      );
    }
    if (borderWidth > 0) {
      canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth
          ..color = borderColor,
      );
    }
  }

  @override
  bool shouldRepaint(DtTriggerBgPainter old) =>
      old.expand != expand ||
      old.spread != spread ||
      old.radius != radius ||
      old.bgColor != bgColor ||
      old.borderColor != borderColor ||
      old.borderWidth != borderWidth ||
      old.haloColor != haloColor ||
      old.stateOpacity != stateOpacity ||
      old.stateColor != stateColor;
}

class CircleStateLayerPainter extends CustomPainter {
  const CircleStateLayerPainter({required this.opacity, required this.color});
  final double opacity;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final a = opacity.clamp(0.0, 0.16);
    if (a <= 0.0005 || color.a <= 0) return;
    canvas.drawCircle(
      size.center(Offset.zero),
      math.min(size.width, size.height) * 0.5,
      Paint()..color = color.withValues(alpha: color.a * a),
    );
  }

  @override
  bool shouldRepaint(CircleStateLayerPainter old) =>
      old.opacity != opacity || old.color != color;
}
