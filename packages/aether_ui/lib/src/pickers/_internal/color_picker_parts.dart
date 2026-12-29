import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_color_utilities/material_color_utilities.dart'
    show Hct;
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../interaction/cell_hover.dart';
import 'color_picker_painters.dart';

class ColorSurfaceTrack extends StatelessWidget {
  const ColorSurfaceTrack({
    super.key,
    required this.name,
    required this.height,
    required this.xSpring,
    required this.ySpring,
    required this.grabSpring,
    required this.canvasPreview,
    required this.isDragging,
    required this.isCanvas,
    required this.hct,
    required this.hue,
    required this.color,
    required this.fill,
    required this.onPointerDownStart,
    required this.onMove,
    required this.onPointerUpEnd,
    required this.onPointerCancelEnd,
    this.thumbColor,
  });

  final String name;
  final double height, hue;
  final AetherSpringController xSpring, grabSpring, canvasPreview;
  final AetherSpringController? ySpring;
  final bool isDragging, isCanvas, hct;
  final Color color;
  final Color? thumbColor;
  final Widget fill;
  final VoidCallback onPointerDownStart, onPointerUpEnd, onPointerCancelEnd;
  final void Function(double, double) onMove;

  Widget _elevationRing({
    required Color fill,
    required double scale,
    required int elevation,
    double size = 16,
    bool showPreview = false,
    double previewProg = 0.0,
  }) {
    final r = size / 2;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Transform.scale(
            scale: scale,
            child: AetherElevationShadow(
              elevation: elevation,
              borderRadius: BorderRadius.circular(r),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: fill,
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x55000000),
                      spreadRadius: 1,
                      blurRadius: 0,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (showPreview && previewProg > 0.01)
            Positioned(
              left: (size - 28) * 0.5,
              top: -28 - 10 + (1.0 - previewProg) * 6.0,
              child: IgnorePointer(
                child: Opacity(
                  opacity: previewProg.clamp(0.0, 1.0),
                  child: Transform.scale(
                    alignment: Alignment.bottomCenter,
                    scale: 0.78 + previewProg * 0.22,
                    child: AetherElevationShadow(
                      elevation: 3,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color.withValues(alpha: 1),
                          border: Border.all(color: Colors.white, width: 2.5),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x44000000),
                              spreadRadius: 1,
                              blurRadius: 0,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        void move(Offset point) {
          if (isCanvas) {
            onMove(
              (point.dx / math.max(1.0, width)).clamp(0.0, 1.0),
              (point.dy / math.max(1.0, height)).clamp(0.0, 1.0),
            );
          } else {
            const pad = 8.0;
            final usable = math.max(1.0, width - 16.0);
            onMove(((point.dx - pad) / usable).clamp(0.0, 1.0), 0.5);
          }
        }

        final listenable = ySpring == null
            ? Listenable.merge([xSpring, grabSpring])
            : Listenable.merge([
                xSpring,
                ySpring,
                grabSpring,
                if (isCanvas) canvasPreview,
              ]);
        return Semantics(
          label: name,
          child: MouseRegion(
            cursor: isCanvas
                ? SystemMouseCursors.precise
                : SystemMouseCursors.click,
            child: RawGestureDetector(
              gestures: {
                EagerGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      EagerGestureRecognizer
                    >(EagerGestureRecognizer.new, (_) {}),
              },
              child: Listener(
                key: ValueKey(name),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) {
                  onPointerDownStart();
                  move(e.localPosition);
                },
                onPointerMove: (e) => move(e.localPosition),
                onPointerUp: (_) => onPointerUpEnd(),
                onPointerCancel: (_) => onPointerCancelEnd(),
                child: SizedBox(
                  height: height,
                  width: width,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(isCanvas ? 8 : 6),
                          child: RepaintBoundary(child: fill),
                        ),
                      ),
                      ListenableBuilder(
                        listenable: listenable,
                        builder: (_, _) {
                          final nx = xSpring.value.clamp(0.0, 1.0);
                          final ny = (ySpring?.value ?? 0.5).clamp(0.0, 1.0);
                          final left = isCanvas
                              ? nx * width - 8.0
                              : nx * math.max(0.0, width - 16.0);
                          final top = isCanvas
                              ? ny * height - 8.0
                              : (height - 16.0) * 0.5;
                          final resolvedFill =
                              thumbColor ??
                              (name == 'Hue'
                                  ? hct
                                        ? Color(Hct.from(hue, 80, 60).toInt())
                                        : HSVColor.fromAHSV(
                                            1,
                                            hue,
                                            1,
                                            1,
                                          ).toColor()
                                  : isCanvas
                                  ? color.withValues(alpha: 1)
                                  : color);
                          return Positioned(
                            left: left,
                            top: top,
                            child: IgnorePointer(
                              child: _elevationRing(
                                fill: resolvedFill,
                                scale: 1.0 + grabSpring.value * 0.22,
                                elevation: isDragging ? 3 : 2,
                                showPreview: isCanvas,
                                previewProg: isCanvas
                                    ? canvasPreview.value.clamp(0.0, 1.0)
                                    : 0.0,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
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

class ColorChannelSection extends StatelessWidget {
  const ColorChannelSection({
    super.key,
    required this.showSliders,
    required this.labels,
    required this.channels,
    required this.maxes,
    required this.hexController,
    required this.hexFocus,
    required this.hexInvalid,
    required this.ratio,
    required this.grade,
    required this.onChannelEdit,
    required this.onChannelCommit,
    required this.onSliderStart,
    required this.onSliderChanged,
    required this.onSliderEnd,
    required this.onHexChanged,
    required this.onHexSubmitted,
  });

  final bool showSliders, hexInvalid;
  final String labels, grade;
  final List<double> channels, maxes;
  final AetherTextFieldController hexController;
  final FocusNode hexFocus;
  final double ratio;
  final void Function(int index, String value) onChannelEdit;
  final VoidCallback onChannelCommit;
  final VoidCallback onSliderStart, onSliderEnd;
  final void Function(int index, double value) onSliderChanged;
  final ValueChanged<String> onHexChanged, onHexSubmitted;

  Widget _channelInput(int i) => ColorChannelInput(
    key: ValueKey(labels[i]),
    name: labels[i],
    value: channels[i].round().toString(),
    onEdit: (s) => onChannelEdit(i, s),
    onCommit: onChannelCommit,
  );

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (showSliders)
          Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              for (var i = 0; i < 3; i++)
                Row(
                  spacing: 6,
                  children: [
                    Expanded(
                      child: AetherSlider(
                        key: ValueKey('slider_${labels[i]}'),
                        min: 0,
                        max: maxes[i],
                        divisions: maxes[i].round(),
                        value: channels[i].clamp(0.0, maxes[i]),
                        size: AetherControlSize.small,
                        showValueBubble: false,
                        semanticLabel: '${labels[i]} slider',
                        onChangeStart: (_) => onSliderStart(),
                        onChanged: (val) => onSliderChanged(i, val),
                        onChangeEnd: (_) => onSliderEnd(),
                      ),
                    ),
                    SizedBox(width: 72, child: _channelInput(i)),
                  ],
                ),
            ],
          )
        else
          Row(
            spacing: 6,
            children: [
              for (var i = 0; i < 3; i++) Expanded(child: _channelInput(i)),
            ],
          ),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: AetherTextField(
                key: const ValueKey('Hex'),
                controller: hexController,
                focusNode: hexFocus,
                semanticLabel: 'Hex',
                size: AetherControlSize.small,
                monospace: true,
                tabularFigures: true,
                invalid: hexInvalid,
                onChanged: onHexChanged,
                onSubmitted: onHexSubmitted,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: c.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 6,
                  horizontal: 10,
                ),
                child: Text(
                  '${ratio.toStringAsFixed(2)}:1  $grade',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: c.onPrimaryContainer,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class ColorSwatchGrid extends StatelessWidget {
  const ColorSwatchGrid({
    super.key,
    required this.swatches,
    required this.color,
    required this.pressedSwatchIdx,
    required this.swatchHover,
    required this.swatchGrab,
    required this.normalize,
    required this.isSwatchActive,
    required this.swatchIndexAt,
    required this.onSwatchPointerDown,
    required this.onSwatchPointerMove,
    required this.onSwatchPointerUp,
    required this.onSwatchPointerCancel,
    required this.onSwatchTap,
  });

  final List<Color> swatches;
  final Color color;
  final int pressedSwatchIdx;
  final AetherHoverIndicatorController swatchHover;
  final AetherSpringController swatchGrab;
  final Color Function(Color) normalize;
  final bool Function(int) isSwatchActive;
  final int Function(Offset, double, int) swatchIndexAt;
  final void Function(int idx) onSwatchPointerDown;
  final void Function(int idx) onSwatchPointerMove;
  final VoidCallback onSwatchPointerUp;
  final VoidCallback onSwatchPointerCancel;
  final ValueChanged<Color> onSwatchTap;

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    final dark = AetherTheme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, box) {
        final cols = (box.maxWidth / 34).floor().clamp(1, swatches.length);
        final cellW = box.maxWidth / cols;
        return CellHover(
          controller: swatchHover,
          count: swatches.length,
          stride: 38,
          columns: cols,
          inset: 0,
          hideOnSelected: true,
          selected: isSwatchActive,
          showFill: false,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: SwatchHoverRingPainter(
                      hover: swatchHover,
                      color: c.primary,
                      radius: shapes.sm + 2,
                      cellWidth: cellW,
                    ),
                  ),
                ),
              ),
              RawGestureDetector(
                gestures: {
                  EagerGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        EagerGestureRecognizer
                      >(EagerGestureRecognizer.new, (_) {}),
                },
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => onSwatchPointerDown(
                    swatchIndexAt(e.localPosition, box.maxWidth, cols),
                  ),
                  onPointerMove: (e) => onSwatchPointerMove(
                    swatchIndexAt(e.localPosition, box.maxWidth, cols),
                  ),
                  onPointerUp: (_) => onSwatchPointerUp(),
                  onPointerCancel: (_) => onSwatchPointerCancel(),
                  child: Wrap(
                    textDirection: TextDirection.ltr,
                    children: [
                      for (var i = 0; i < swatches.length; i++)
                        Builder(
                          key: ValueKey<(int, int)>((
                            i,
                            swatches[i].toARGB32(),
                          )),
                          builder: (_) {
                            final normalized = normalize(swatches[i]);
                            final isActive = normalized == color;
                            final isPressed = i == pressedSwatchIdx;
                            final checkColor =
                                AetherColorMath.contrastRatio(
                                      normalized,
                                      Colors.white,
                                    ) >=
                                    4.5
                                ? Colors.white
                                : const Color(0xFF111827);
                            return SizedBox(
                              width: cellW,
                              height: 38,
                              child: Semantics(
                                button: true,
                                label: colorToHex(normalized),
                                selected: isActive,
                                onTap: () => onSwatchTap(normalized),
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: Center(
                                    child: ListenableBuilder(
                                      listenable: swatchGrab,
                                      builder: (_, child) => isActive
                                          ? Transform.scale(
                                              scale:
                                                  1.0 + swatchGrab.value * 0.12,
                                              child: child,
                                            )
                                          : AnimatedScale(
                                              scale: isPressed ? 0.92 : 1.0,
                                              duration:
                                                  AetherTheme.motionOf(context)
                                                      .reduceMotion
                                                  ? Duration.zero
                                                  : const Duration(
                                                      milliseconds: 100,
                                                    ),
                                              curve: Curves.easeOutCubic,
                                              child: child,
                                            ),
                                      child: Container(
                                        width: 26,
                                        height: 26,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            shapes.sm,
                                          ),
                                          color: normalized,
                                          border: Border.all(
                                            color: isActive
                                                ? c.primary
                                                : (dark
                                                      ? const Color(0x28FFFFFF)
                                                      : const Color(
                                                          0x22000000,
                                                        )),
                                            width: isActive
                                                ? 2
                                                : AetherTheme.layoutOf(context)
                                                      .hairline,
                                          ),
                                        ),
                                        child: isActive
                                            ? Center(
                                                child: AetherIcon(
                                                  AetherIcons.check,
                                                  size: 14,
                                                  color: checkColor,
                                                ),
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
