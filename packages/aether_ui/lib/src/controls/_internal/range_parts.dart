import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../../surface_lab.dart';
import '../../core/motion_effects.dart';
import 'control_primitives.dart';

class RangeValueBubble extends StatelessWidget {
  const RangeValueBubble({
    super.key,
    required this.left,
    required this.bottom,
    required this.progress,
    required this.text,
    required this.minWidth,
    required this.padH,
    required this.radiusSm,
    required this.backgroundColor,
    required this.textStyle,
  });

  final double left, bottom, progress, minWidth, padH, radiusSm;
  final String text;
  final Color backgroundColor;
  final TextStyle textStyle;

  @override
  Widget build(BuildContext context) {
    final prog = progress.clamp(0.0, 1.0);
    if (prog <= .01) return const SizedBox.shrink();
    return Positioned(
      left: left,
      bottom: bottom - (1.0 - prog) * 6.0,
      child: IgnorePointer(
        child: FractionalTranslation(
          translation: const Offset(-.5, 0),
          child: Opacity(
            opacity: prog,
            child: Transform.scale(
              scale: .82 + prog * .18,
              alignment: Alignment.bottomCenter,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  AetherElevationShadow(
                    elevation: 2,
                    borderRadius: BorderRadius.circular(radiusSm),
                    child: Container(
                      constraints: BoxConstraints(
                        minWidth: minWidth,
                        minHeight: 22,
                      ),
                      decoration: BoxDecoration(
                        color: backgroundColor,
                        borderRadius: BorderRadius.circular(radiusSm),
                      ),
                      padding: EdgeInsets.symmetric(
                        horizontal: padH,
                        vertical: 3,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        text,
                        maxLines: 1,
                        softWrap: false,
                        style: textStyle,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -3,
                    child: Transform.rotate(
                      angle: math.pi / 4,
                      child: Container(
                        width: 6,
                        height: 6,
                        color: backgroundColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RangeThumb extends StatelessWidget {
  const RangeThumb({
    super.key,
    required this.right,
    required this.pos,
    required this.thumbSize,
    required this.handleTopY,
    required this.enabled,
    required this.isDown,
    required this.isHover,
    required this.isFocused,
    required this.keyboard,
    required this.pressValue,
    required this.haloAlpha,
    required this.speed,
    required this.value,
    required this.minVal,
    required this.maxVal,
    required this.low,
    required this.high,
    required this.minSpan,
    required this.wheelStep,
    required this.semanticLabel,
    required this.formatValue,
    required this.focusNode,
    required this.accent,
    required this.focusColor,
    required this.thumbFill,
    required this.lab,
    required this.onFocusChange,
    required this.onStepBy,
  });

  final bool right, enabled, isDown, isHover, isFocused, keyboard;
  final double pos,
      thumbSize,
      handleTopY,
      pressValue,
      haloAlpha,
      speed,
      value,
      minVal,
      maxVal,
      low,
      high,
      minSpan,
      wheelStep;
  final String? semanticLabel;
  final String Function(double) formatValue;
  final FocusNode focusNode;
  final Color accent, focusColor, thumbFill;
  final AetherSurfaceLab? lab;
  final ValueChanged<bool> onFocusChange;
  final ValueChanged<int> onStepBy;

  @override
  Widget build(BuildContext context) {
    final pressScale = enabled
        ? 1.0 + pressValue * .22 + (!isDown && isHover ? .10 : 0.0)
        : 1.0;
    return Positioned(
      key: ValueKey(right),
      left: pos - thumbSize / 2,
      top: handleTopY,
      child: Semantics(
        slider: true,
        label: semanticLabel == null
            ? (right ? 'Upper' : 'Lower')
            : '$semanticLabel ${right ? 'upper' : 'lower'}',
        enabled: enabled,
        value: formatValue(value),
        increasedValue: formatValue(
          math.min(right ? maxVal : high - minSpan, value + wheelStep),
        ),
        decreasedValue: formatValue(
          math.max(right ? low + minSpan : minVal, value - wheelStep),
        ),
        onIncrease: enabled ? () => onStepBy(1) : null,
        onDecrease: enabled ? () => onStepBy(-1) : null,
        child: Focus(
          focusNode: focusNode,
          canRequestFocus: enabled,
          onFocusChange: onFocusChange,
          onKeyEvent: (_, e) {
            if (!enabled || e is KeyUpEvent) return KeyEventResult.ignored;
            if (e.logicalKey == LogicalKeyboardKey.home) {
              onStepBy(-1000000);
              return KeyEventResult.handled;
            }
            if (e.logicalKey == LogicalKeyboardKey.end) {
              onStepBy(1000000);
              return KeyEventResult.handled;
            }
            final d = controlKeyDirection(e.logicalKey);
            if (d == 0) return KeyEventResult.ignored;
            onStepBy(d);
            return KeyEventResult.handled;
          },
          child: SizedBox.square(
            dimension: thumbSize,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                if (haloAlpha > .001)
                  Positioned(
                    left: -6,
                    top: -6,
                    width: thumbSize + 12,
                    height: thumbSize + 12,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: accent.a * haloAlpha),
                        ),
                      ),
                    ),
                  ),
                Transform.scale(
                  scaleX: pressScale * (1 + speed * .12),
                  scaleY: pressScale * (1 - speed * .06),
                  child: AetherFocusRing(
                    focused: enabled && isFocused,
                    keyboardHighlight: keyboard,
                    color: focusColor,
                    borderRadius: BorderRadius.circular(thumbSize / 2),
                    child: SizedBox.square(
                      dimension: thumbSize,
                      child: AetherSurfaceBox(
                        lab: lab,
                        borderRadius: BorderRadius.circular(thumbSize / 2),
                        elevation: !enabled ? 0 : (isDown ? 3 : 1),
                        fill: thumbFill,
                        borderColor: accent,
                        borderWidth: isDown ? 2.5 : 2.0,
                        travel: pressValue,
                        origin: Offset(pos - thumbSize / 2, handleTopY),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RangeTrackSurface extends StatelessWidget {
  const RangeTrackSurface({
    super.key,
    required this.width,
    required this.travel,
    required this.controlHeight,
    required this.thumbSize,
    required this.baseTrackH,
    required this.handleTopY,
    required this.radiusSm,
    required this.tickCount,
    required this.enabled,
    required this.reduced,
    required this.keyboard,
    required this.visualFocus,
    required this.showValueBubble,
    required this.alwaysShowBubble,
    required this.firstDown,
    required this.secondDown,
    required this.firstHover,
    required this.secondHover,
    required this.firstFocused,
    required this.secondFocused,
    required this.low,
    required this.high,
    required this.minVal,
    required this.maxVal,
    required this.minSpan,
    required this.wheelStep,
    required this.semanticLabel,
    required this.colors,
    required this.ink,
    required this.accent,
    required this.focusColor,
    required this.thumbFill,
    required this.bubbleStyle,
    required this.lab,
    required this.a,
    required this.b,
    required this.firstPress,
    required this.secondPress,
    required this.firstBubble,
    required this.secondBubble,
    required this.mergedBubble,
    required this.firstHalo,
    required this.secondHalo,
    required this.firstFocus,
    required this.secondFocus,
    required this.formatValue,
    required this.onFocusChanged,
    required this.onStep,
  });

  final double width,
      travel,
      controlHeight,
      thumbSize,
      baseTrackH,
      handleTopY,
      radiusSm,
      low,
      high,
      minVal,
      maxVal,
      minSpan,
      wheelStep;
  final int tickCount;
  final bool enabled,
      reduced,
      keyboard,
      visualFocus,
      showValueBubble,
      alwaysShowBubble,
      firstDown,
      secondDown,
      firstHover,
      secondHover,
      firstFocused,
      secondFocused;
  final String? semanticLabel;
  final AetherColorPalette colors;
  final AetherColorGroup ink;
  final Color accent, focusColor, thumbFill;
  final TextStyle bubbleStyle;
  final AetherSurfaceLab? lab;
  final AetherSpringController a,
      b,
      firstPress,
      secondPress,
      firstBubble,
      secondBubble,
      mergedBubble;
  final AetherTimedScalar firstHalo, secondHalo;
  final FocusNode firstFocus, secondFocus;
  final String Function(double) formatValue;
  final void Function(bool right, bool focused) onFocusChanged;
  final void Function(bool right, int delta) onStep;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: controlHeight,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          a,
          b,
          firstPress,
          secondPress,
          firstBubble,
          secondBubble,
          mergedBubble,
          firstHalo,
          secondHalo,
        ]),
        builder: (_, _) {
          final effA = a.value.clamp(0.0, 1.0);
          final effB = b.value.clamp(0.0, 1.0);
          final x = thumbSize / 2 + travel * effA;
          final y = math.max(x, thumbSize / 2 + travel * effB);
          final h =
              baseTrackH + math.max(firstPress.value, secondPress.value) * 1.5;
          final bubblesClose = (y - x).abs() < 44.0;
          final firstWants =
              showValueBubble &&
              enabled &&
              (alwaysShowBubble || firstDown || visualFocus);
          final secondWants =
              showValueBubble &&
              enabled &&
              (alwaysShowBubble || secondDown || visualFocus);
          firstBubble.drive(
            AetherMotionTokens.sliderBubble,
            firstWants && !bubblesClose,
          );
          secondBubble.drive(
            AetherMotionTokens.sliderBubble,
            secondWants && !bubblesClose,
          );
          mergedBubble.drive(
            AetherMotionTokens.sliderBubble,
            bubblesClose && (firstWants || secondWants),
          );
          final z1 = firstDown ? 5 : (firstHover ? 4 : 2);
          final z2 = secondDown ? 5 : (secondHover ? 4 : 3);
          Widget thumb(bool right) => RangeThumb(
            right: right,
            pos: right ? y : x,
            thumbSize: thumbSize,
            handleTopY: handleTopY,
            enabled: enabled,
            isDown: right ? secondDown : firstDown,
            isHover: right ? secondHover : firstHover,
            isFocused: right ? secondFocused : firstFocused,
            keyboard: keyboard,
            pressValue: right ? secondPress.value : firstPress.value,
            haloAlpha: right ? secondHalo.value : firstHalo.value,
            speed: reduced
                ? 0.0
                : ((right ? b : a).velocity.abs() / 16.0).clamp(0.0, 1.0),
            value: right ? high : low,
            minVal: minVal,
            maxVal: maxVal,
            low: low,
            high: high,
            minSpan: minSpan,
            wheelStep: wheelStep,
            semanticLabel: semanticLabel,
            formatValue: formatValue,
            focusNode: right ? secondFocus : firstFocus,
            accent: accent,
            focusColor: focusColor,
            thumbFill: thumbFill,
            lab: lab,
            onFocusChange: (val) => onFocusChanged(right, val),
            onStepBy: (delta) => onStep(right, delta),
          );
          final bubbleBottom = controlHeight - handleTopY + 10;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: thumbSize / 2,
                right: thumbSize / 2,
                top: (controlHeight - h) / 2,
                height: h,
                child: AetherSurfaceBox(
                  lab: lab,
                  borderRadius: BorderRadius.circular(h / 2),
                  fill: enabled
                      ? colors.surfaceContainerHighest
                      : colors.surfaceContainer,
                  inset: true,
                  castShadow: false,
                ),
              ),
              Positioned(
                left: x,
                width: math.max(0.0, y - x),
                top: (controlHeight - h) / 2,
                height: h,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(h / 2),
                  ),
                ),
              ),
              for (var i = 0; i < tickCount; i++)
                Positioned(
                  left: thumbSize / 2 + i / (tickCount - 1) * travel - 1.5,
                  top: (controlHeight - 3) / 2,
                  width: 3,
                  height: 3,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            ((i / (tickCount - 1) >= effA - .001 &&
                                        i / (tickCount - 1) <= effB + .001)
                                    ? ink.onBase
                                    : colors.onSurfaceVariant)
                                .withValues(alpha: enabled ? .72 : .35),
                      ),
                    ),
                  ),
                ),
              if (z1 > z2) ...[
                thumb(true),
                thumb(false),
              ] else ...[
                thumb(false),
                thumb(true),
              ],
              RangeValueBubble(
                left: x,
                bottom: bubbleBottom,
                progress: firstBubble.value,
                text: formatValue(low),
                minWidth: 30,
                padH: 7,
                radiusSm: radiusSm,
                backgroundColor: colors.inverseSurface,
                textStyle: bubbleStyle,
              ),
              RangeValueBubble(
                left: y,
                bottom: bubbleBottom,
                progress: secondBubble.value,
                text: formatValue(high),
                minWidth: 30,
                padH: 7,
                radiusSm: radiusSm,
                backgroundColor: colors.inverseSurface,
                textStyle: bubbleStyle,
              ),
              RangeValueBubble(
                left: (x + y) / 2,
                bottom: bubbleBottom,
                progress: mergedBubble.value,
                text: '${formatValue(low)} \u2013 ${formatValue(high)}',
                minWidth: 46,
                padH: 8,
                radiusSm: radiusSm,
                backgroundColor: colors.inverseSurface,
                textStyle: bubbleStyle,
              ),
            ],
          );
        },
      ),
    );
  }
}
