import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../../surface_lab.dart';
import '../../core/motion_effects.dart';
import '../../interaction/magnetic.dart';
import 'control_primitives.dart';

class ControlButtonContent extends StatelessWidget {
  const ControlButtonContent({
    super.key,
    required this.height,
    required this.glyph,
    required this.pad,
    required this.iconOnly,
    required this.disabled,
    required this.checked,
    required this.loading,
    required this.size,
    required this.fg,
    required this.label,
    required this.leading,
    required this.leadingWidget,
    required this.trailing,
    required this.contentOpacity,
    required this.contentScale,
    required this.spinnerOpacity,
    required this.spinnerScale,
  });

  final double height, glyph, pad;
  final bool iconOnly, disabled, checked, loading;
  final AetherControlSize size;
  final Color fg;
  final String label;
  final AetherIconName? leading, trailing;
  final Widget? leadingWidget;
  final AetherTimedScalar contentOpacity,
      contentScale,
      spinnerOpacity,
      spinnerScale;

  @override
  Widget build(BuildContext context) {
    final content = iconOnly
        ? (leadingWidget != null
              ? buildControlCustomIcon(
                  leadingWidget!,
                  size: glyph,
                  color: fg,
                  disabled: disabled,
                )
              : AetherIcon(leading!, size: glyph, color: fg, filled: checked))
        : Padding(
            padding: EdgeInsets.symmetric(horizontal: pad),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 6,
              children: [
                if (leadingWidget != null)
                  buildControlCustomIcon(
                    leadingWidget!,
                    size: glyph,
                    color: fg,
                    disabled: disabled,
                  )
                else if (leading != null)
                  AetherIcon(leading, size: glyph, color: fg),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AetherTheme.typographyOf(context)
                        .style(
                          size == AetherControlSize.small
                              ? AetherTypeRole.labelMedium
                              : AetherTypeRole.labelLarge,
                        )
                        .copyWith(color: fg),
                  ),
                ),
                if (trailing != null)
                  AetherIcon(trailing, size: glyph, color: fg),
              ],
            ),
          );
    return Container(
      height: height,
      width: iconOnly ? height : null,
      constraints: BoxConstraints(minWidth: height),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: Listenable.merge([contentOpacity, contentScale]),
            child: content,
            builder: (_, child) => Transform.scale(
              scale: contentScale.value,
              child: Opacity(
                opacity: contentOpacity.value.clamp(0.0, 1.0),
                alwaysIncludeSemantics: true,
                child: child,
              ),
            ),
          ),
          AnimatedBuilder(
            animation: Listenable.merge([spinnerOpacity, spinnerScale]),
            builder: (_, _) {
              final op = spinnerOpacity.value.clamp(0.0, 1.0);
              if (!loading && op <= .01) return const SizedBox.shrink();
              return Positioned.fill(
                child: Center(
                  child: Opacity(
                    opacity: op,
                    child: Transform.scale(
                      scale: spinnerScale.value,
                      child: ControlBusySpinner(glyph, fg),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class ControlButtonFace extends StatelessWidget {
  const ControlButtonFace({
    super.key,
    required this.focused,
    required this.invalid,
    required this.flatToolbar,
    required this.textVariant,
    required this.iconOnly,
    required this.hover,
    required this.down,
    required this.checked,
    required this.loading,
    required this.decorative,
    required this.level,
    required this.line,
    required this.borderRadius,
    required this.bg,
    required this.fg,
    required this.scrim,
    required this.brightness,
    required this.backlight,
    required this.lab,
    required this.badge,
    required this.radius,
    required this.scale,
    required this.mag,
    required this.borderColor,
    required this.textPillOpacity,
    required this.textPillScale,
    required this.hoverLift,
    required this.specular,
    required this.pressScrim,
    required this.liveRadius,
    required this.child,
  });

  final bool focused,
      invalid,
      flatToolbar,
      textVariant,
      iconOnly,
      hover,
      down,
      checked,
      loading,
      decorative;
  final int level;
  final double line;
  final BorderRadius borderRadius;
  final Color bg, fg, scrim;
  final Brightness brightness;
  final AetherBacklightStyle? backlight;
  final AetherSurfaceLab? lab;
  final Widget? badge;
  final AetherSpringController radius, scale;
  final AetherMagneticController mag;
  final AetherTimedColor borderColor;
  final AetherTimedScalar textPillOpacity,
      textPillScale,
      hoverLift,
      specular,
      pressScrim;
  final double Function() liveRadius;
  final Widget child;

  double _liveTravel() => scale.value < 0 ? scale.value : scale.value * .45;

  RRect _liveBox(Size size) => RRect.fromRectAndRadius(
    Offset.zero & size,
    Radius.circular(liveRadius()),
  );

  void _paintSurface(BuildContext context, Canvas canvas, Size size) {
    final curR = liveRadius();
    final curBorderRadius = BorderRadius.circular(curR);
    final rect = Offset.zero & size;
    final box = _liveBox(size);
    canvas.drawRRect(box, Paint()..color = bg);
    lab?.rim(
      canvas,
      Path()..addRRect(box),
      travel: _liveTravel(),
      anchor: context,
    );
    if (!flatToolbar && textVariant && textPillOpacity.value > .002) {
      final sc = textPillScale.value;
      final pillRect = Rect.fromCenter(
        center: rect.center,
        width: rect.width * sc,
        height: rect.height * sc,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pillRect, Radius.circular(curR * sc)),
        Paint()
          ..color = fg.withValues(
            alpha: fg.a * textPillOpacity.value.clamp(0, 1),
          ),
      );
    }
    if (!flatToolbar && !textVariant && hoverLift.value > .002) {
      canvas.drawRRect(
        box,
        Paint()
          ..color = fg.withValues(alpha: fg.a * hoverLift.value.clamp(0, 1)),
      );
    }
    if (decorative && !flatToolbar && specular.value > .005) {
      final ptr = mag.localPosition;
      final Offset glowCenter;
      final double glowSize;
      if (iconOnly) {
        final diam = math.min(size.width, size.height);
        glowSize = diam * .84;
        final maxD = diam * .06;
        glowCenter = Offset(
          size.width * .5 +
              ((ptr.dx - size.width * .5) * .20).clamp(-maxD, maxD),
          size.height * .5 +
              ((ptr.dy - size.height * .5) * .20).clamp(-maxD, maxD),
        );
      } else {
        glowSize = math.min(size.height * .90, size.width * .88);
        final safeX = math.min(size.width * .5, math.max(curR, glowSize * .5));
        final clampedDy = ((ptr.dy - size.height * .5) * .12).clamp(
          -size.height * .04,
          size.height * .04,
        );
        glowCenter = Offset(
          ptr.dx.clamp(safeX, math.max(safeX, size.width - safeX)),
          size.height * .5 + clampedDy,
        );
      }
      drawAetherSpecularGlow(
        canvas,
        rect,
        curBorderRadius,
        center: glowCenter,
        radius: glowSize * .5,
        opacity: specular.value.clamp(0, 1),
      );
    }
    if (!flatToolbar && pressScrim.value > .002) {
      canvas.drawRRect(
        box,
        Paint()
          ..color = scrim.withValues(
            alpha: scrim.a * pressScrim.value.clamp(0, 1),
          ),
      );
    }
    if (borderColor.value.a > .002) {
      drawControlStroke(canvas, box, borderColor.value, line);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paintChannels = <Listenable>[
      radius,
      scale,
      mag,
      borderColor,
      textPillOpacity,
      textPillScale,
      hoverLift,
      specular,
      pressScrim,
      ?lab?.pageLight?.scroll,
    ];
    final face = AetherFocusRing(
      focused: focused,
      invalid: invalid,
      borderRadius: borderRadius,
      radiusListenable: radius,
      radiusResolver: () => BorderRadius.circular(liveRadius()),
      child: CustomPaint(
        painter: lab == null && level == 0
            ? null
            : ControlPaint([radius, scale, mag, ?lab?.pageLight?.scroll], (
                canvas,
                size,
              ) {
                final box = _liveBox(size);
                if (lab == null && level > 0) {
                  drawControlShadow(
                    canvas,
                    box.shift(mag.offset * -0.30),
                    AetherElevationTokens(brightness).shadows(level),
                  );
                }
                final travel = _liveTravel();
                lab?.cast(
                  canvas,
                  Path()..addRRect(box),
                  fill: bg,
                  anchor: context,
                  travel: lab!.depth == null ? travel : math.min(0.0, travel),
                  motion: Offset(0, -scale.value * 1.5),
                );
              }),
        child: AetherBacklight(
          style: backlight,
          borderRadius: borderRadius,
          radiusListenable: radius,
          radiusResolver: () => BorderRadius.circular(liveRadius()),
          includeSemantics: !loading,
          opaqueSurface: bg.a > .05,
          child: CustomPaint(
            painter: ControlPaint(
              paintChannels,
              (canvas, size) => _paintSurface(context, canvas, size),
            ),
            child: flatToolbar
                ? AetherStateLayer(
                    hovered: hover,
                    pressed: down,
                    selected: checked,
                    color: fg,
                    borderRadius: borderRadius,
                    child: child,
                  )
                : MotionTransform(
                    motion: mag,
                    matrix: (s) => centeredMatrix(s, 1, mag.offset * .35),
                    child: child,
                  ),
          ),
        ),
      ),
    );
    if (badge == null) return face;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        face,
        PositionedDirectional(
          top: 0,
          end: 0,
          child: IgnorePointer(
            child: MotionTransform(
              motion: mag,
              matrix: (s) => centeredMatrix(
                s,
                1,
                flatToolbar ? Offset.zero : mag.offset * (iconOnly ? .48 : .45),
              ),
              child: FractionalTranslation(
                translation: const Offset(.25, -.25),
                child: badge!,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
