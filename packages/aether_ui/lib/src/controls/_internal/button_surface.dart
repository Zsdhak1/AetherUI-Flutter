import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../../surface_lab.dart';
import '../../core/motion_effects.dart';
import 'button_parts.dart';
import 'control_primitives.dart';

typedef ControlButtonInk = ({Color bg, Color fg, Color? border});
ControlButtonInk resolveControlButtonInk(
  AetherColorPalette c,
  AetherTone tone,
  AetherButtonVariant variant,
  bool enabled,
  bool hot, {
  bool expressive = false,
}) {
  final colors = tone.resolve(c);
  final tonal = tone == AetherTone.primary && !expressive
      ? AetherTone.secondary.resolve(c)
      : colors;
  final text = tone == AetherTone.neutral ? c.onSurface : colors.base;
  final (bg, fg) = switch (variant) {
    AetherButtonVariant.filled => (colors.base, colors.onBase),
    AetherButtonVariant.tonal => (tonal.container, tonal.onContainer),
    AetherButtonVariant.elevated => (c.surfaceContainerLow, text),
    _ => (Colors.transparent, text),
  };
  return (
    bg: enabled || bg == Colors.transparent ? bg : c.surfaceContainerHighest,
    fg: enabled ? fg : c.onSurfaceVariant,
    border: variant != AetherButtonVariant.outlined
        ? null
        : !enabled
        ? c.outlineVariant
        : tone == AetherTone.neutral
        ? (hot ? c.onSurfaceVariant : c.outline)
        : colors.base,
  );
}

class ControlButtonSurface extends StatefulWidget {
  const ControlButtonSurface({
    super.key,
    required this.label,
    required this.onPressed,
    required this.variant,
    required this.tone,
    required this.size,
    this.leading,
    this.leadingWidget,
    this.trailing,
    this.icon = false,
    this.flat = false,
    this.selected,
    this.loading = false,
    this.badge,
    this.pill = true,
    required this.magnetic,
    this.canRequestFocus = true,
    this.focusNode,
    this.backlight,
  });
  final String label;
  final VoidCallback? onPressed;
  final AetherButtonVariant variant;
  final AetherTone tone;
  final AetherControlSize size;
  final AetherIconName? leading, trailing;
  final Widget? leadingWidget;
  final bool icon, flat, loading, pill, magnetic, canRequestFocus;
  final bool? selected;
  final Widget? badge;
  final FocusNode? focusNode;
  final AetherBacklightStyle? backlight;
  @override
  State<ControlButtonSurface> createState() => _ButtonState();
}

class _ButtonState extends State<ControlButtonSurface>
    with ControlSpringsMixin<ControlButtonSurface> {
  late final scale = spring(),
      radius = spring(!widget.icon && widget.selected == true ? 1 : 0);
  AetherMagneticController? _mag;
  final _borderColor = AetherTimedColor(Colors.transparent);
  final _textPillOpacity = AetherTimedScalar(0);
  final _textPillScale = AetherTimedScalar(0.90);
  final _hoverLift = AetherTimedScalar(0);
  final _specular = AetherTimedScalar(0);
  final _pressScrim = AetherTimedScalar(0);
  final _contentOpacity = AetherTimedScalar(1);
  final _contentScale = AetherTimedScalar(1);
  final _spinnerOpacity = AetherTimedScalar(0);
  final _spinnerScale = AetherTimedScalar(0.72);
  bool _borderPrimed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final t in <AetherTimedScalar>[
      _textPillOpacity,
      _textPillScale,
      _hoverLift,
      _specular,
      _pressScrim,
      _contentOpacity,
      _contentScale,
      _spinnerOpacity,
      _spinnerScale,
    ]) {
      t.reduceMotion = reduced;
    }
    _borderColor.reduceMotion = reduced;
  }

  @override
  void dispose() {
    _mag?.dispose();
    _borderColor.dispose();
    _textPillOpacity.dispose();
    _textPillScale.dispose();
    _hoverLift.dispose();
    _specular.dispose();
    _pressScrim.dispose();
    _contentOpacity.dispose();
    _contentScale.dispose();
    _spinnerOpacity.dispose();
    _spinnerScale.dispose();
    super.dispose();
  }

  ControlButtonInk _resolveInk(
    AetherColorPalette c,
    bool enabled,
    bool flatToolbar,
    bool dark,
    bool outlined,
    bool hover,
    bool down,
  ) {
    final w = widget;
    if (!flatToolbar) {
      return resolveControlButtonInk(
        c,
        w.tone,
        w.variant,
        w.onPressed != null || w.loading,
        hover || down,
      );
    }
    final effectiveTone = w.tone == AetherTone.neutral
        ? AetherTone.primary
        : w.tone;
    final toneColors = effectiveTone.resolve(c);
    final disabledFg = c.onSurfaceVariant.withValues(alpha: .38);
    if (w.selected == true) {
      return (
        bg: enabled
            ? toneColors.base.withValues(alpha: dark ? .22 : .14)
            : c.surfaceContainerHighest.withValues(alpha: .5),
        fg: enabled ? toneColors.base : disabledFg,
        border: null,
      );
    }
    return (
      bg: Colors.transparent,
      fg: enabled
          ? (w.tone == AetherTone.neutral
                ? c.onSurfaceVariant
                : toneColors.base)
          : disabledFg,
      border: outlined ? c.outlineVariant : null,
    );
  }

  void _syncChannels({
    required ControlButtonInk ink,
    required bool enabled,
    required bool flatToolbar,
    required bool text,
    required bool filled,
    required bool outlined,
    required bool dark,
    required bool hover,
    required bool down,
    required bool checked,
  }) {
    final w = widget;
    controlScaleCanvas(
      scale,
      down,
      hover,
      w.icon
          ? AetherMotionTokens.iconButtonPress
          : AetherMotionTokens.buttonPress,
    );
    radius.drive(
      w.icon ? AetherMotionTokens.iconRadius : AetherMotionTokens.buttonRadius,
      flatToolbar ? false : (w.icon ? down : (down || checked)),
    );
    final targetBorder = ink.border ?? Colors.transparent;
    if (!_borderPrimed) {
      _borderPrimed = true;
      _borderColor.snapTo(targetBorder);
    } else {
      _borderColor.animateTo(
        targetBorder,
        duration: const Duration(milliseconds: 120),
      );
    }
    if (!flatToolbar) {
      _textPillOpacity.animateTo(
        text && enabled
            ? (down
                  ? (w.icon ? .14 : .13)
                  : hover
                  ? (w.icon ? .09 : .08)
                  : checked
                  ? .08
                  : 0)
            : 0,
        duration: Duration(milliseconds: down ? (w.icon ? 45 : 50) : 140),
      );
      _textPillScale.animateTo(
        hover || down || checked ? 1.0 : (w.icon ? .84 : .90),
        duration: Duration(
          milliseconds: down ? (w.icon ? 55 : 60) : (w.icon ? 150 : 160),
        ),
      );
      _hoverLift.animateTo(
        !text && enabled
            ? ((hover && !down)
                  ? (filled ? .10 : .08)
                  : (checked && !down ? .08 : 0))
            : 0,
        duration: const Duration(milliseconds: 120),
      );
      _specular.animateTo(
        (hover && !down && enabled)
            ? (w.icon
                  ? (filled ? .22 : .14)
                  : (filled ? .24 : (dark ? .16 : .14)))
            : 0,
        duration: Duration(milliseconds: w.icon ? 140 : 150),
      );
      _pressScrim.animateTo(
        down && enabled ? ((outlined || text) ? .12 : (dark ? .24 : .18)) : 0,
        duration: Duration(milliseconds: down ? 30 : 130),
      );
    }
    _contentOpacity.animateTo(
      w.loading ? 0 : (down ? .80 : 1),
      duration: Duration(milliseconds: w.loading ? 130 : (down ? 30 : 130)),
    );
    _contentScale.animateTo(
      !w.icon && w.loading ? .90 : 1,
      duration: const Duration(milliseconds: 150),
    );
    _spinnerOpacity.animateTo(
      w.loading ? 1 : 0,
      duration: const Duration(milliseconds: 150),
    );
    _spinnerScale.animateTo(
      w.loading ? 1 : .72,
      duration: const Duration(milliseconds: 150),
    );
  }

  AetherMagneticController _ensureMagnetic(bool text) {
    final w = widget;
    final magSpec = w.icon
        ? AetherMotionTokens.iconMagnetic
        : AetherMotionTokens.magnetic;
    return _mag ??= AetherMagneticController(
      maxOffsetX: w.icon ? (text ? 2.4 : 3.2) : (text ? 2.6 : 4),
      maxOffsetY: w.icon ? (text ? 2.4 : 3.2) : (text ? 1.8 : 2.8),
      pressedRetention: w.icon ? .45 : .5,
      enterSpec: magSpec.enter,
      exitSpec: magSpec.exit,
    );
  }

  ({double h, double glyph, double pad, double base, double compressed})
  _resolveGeometry(BuildContext context, AetherMetrics m, bool flatToolbar) {
    final w = widget;
    final h = w.size.height(m);
    final glyph = w.size.icon(m);
    final pad = switch (w.size) {
      AetherControlSize.small => math.max(
        8.0,
        (m.formPaddingH * .85).roundToDouble(),
      ),
      AetherControlSize.standard => m.formPaddingH + 2,
      AetherControlSize.large => m.formPaddingH + 6,
    };
    final base = flatToolbar
        ? 8.0
        : w.pill
        ? h / 2
        : AetherTheme.shapesOf(context).sm;
    final compressed = flatToolbar
        ? 8.0
        : w.icon
        ? (w.pill
              ? math.max(5.0, h * .24)
              : math.max(2.5, math.min(base - 3.5, base * .62)))
        : math.max(3.0, math.min(base - 3.5, base * .62));
    return (h: h, glyph: glyph, pad: pad, base: base, compressed: compressed);
  }

  ({
    double pressScale,
    double hoverScale,
    double pressTravel,
    double hoverTravel,
  })
  _resolveMagneticMetrics(bool flatToolbar, bool bold, bool text) {
    final w = widget;
    return (
      pressScale: flatToolbar
          ? .94
          : w.icon
          ? .86
          : [.920, .935, .945][w.size.index],
      hoverScale: flatToolbar
          ? 1.0
          : w.icon
          ? (bold ? 1.07 : 1.05)
          : bold
          ? 1.028
          : text
          ? 1.015
          : 1.018,
      pressTravel: flatToolbar
          ? 0
          : text
          ? 1
          : w.icon
          ? 2
          : bold
          ? 2.25
          : 1.75,
      hoverTravel: flatToolbar
          ? 0
          : w.icon
          ? (bold ? -1.25 : -.75)
          : bold
          ? -1.5
          : text
          ? -.5
          : -1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final m = AetherTheme.metricsOf(context);
    final c = AetherTheme.colorsOf(context);
    final flatToolbar = w.flat && w.icon;
    final dark = c.scheme.brightness == Brightness.dark;
    final g = _resolveGeometry(context, m, flatToolbar);
    final text = w.variant == AetherButtonVariant.text;
    final elevated = w.variant == AetherButtonVariant.elevated;
    final filled = w.variant == AetherButtonVariant.filled;
    final outlined = w.variant == AetherButtonVariant.outlined;
    final bold = elevated || filled;
    final mag = _ensureMagnetic(text);
    final mm = _resolveMagneticMetrics(flatToolbar, bold, text);
    final line = AetherTheme.layoutOf(context).hairline;
    final decorative = AetherTheme.performanceOf(context)
        .decorativeMotionEnabled;
    final enabled = w.onPressed != null && !w.loading;
    final disabled = w.onPressed == null && !w.loading;
    final lab = !flatToolbar && enabled && !text && !outlined
        ? AetherSurfaceLab.maybeOf(context)
        : null;
    double liveRadius() =>
        (g.base + (g.compressed - g.base) * radius.value).clamp(0.0, g.h / 2);

    return Semantics(
      button: true,
      enabled: enabled,
      selected: w.selected,
      label: w.icon ? w.label : null,
      value: w.loading ? 'Loading' : null,
      child: ControlAction(
        activate: enabled ? w.onPressed : null,
        canRequestFocus: w.canRequestFocus,
        focusNode: w.focusNode,
        builder: (hover, down, focused) {
          final checked = w.selected == true;
          final ink = _resolveInk(
            c,
            enabled,
            flatToolbar,
            dark,
            outlined,
            hover,
            down,
          );
          _syncChannels(
            ink: ink,
            enabled: enabled,
            flatToolbar: flatToolbar,
            text: text,
            filled: filled,
            outlined: outlined,
            dark: dark,
            hover: hover,
            down: down,
            checked: checked,
          );
          final r = BorderRadius.circular(
            flatToolbar
                ? 8.0
                : (w.icon
                      ? (down ? g.compressed : g.base)
                      : (down || checked ? g.compressed : g.base)),
          );
          final level = flatToolbar || !enabled || down
              ? 0
              : elevated
              ? (hover ? 2 : 1)
              : bold && hover
              ? 1
              : 0;
          return AetherMagneticRegion(
            controller: mag,
            enabled: enabled && w.magnetic && !flatToolbar,
            pressed: down,
            scale: scale,
            limitWidePress: !w.icon,
            pressScale: mm.pressScale,
            hoverScale: mm.hoverScale,
            pressTravel: mm.pressTravel,
            hoverTravel: mm.hoverTravel,
            child: ControlButtonFace(
              focused: focused,
              invalid: w.tone == AetherTone.danger,
              flatToolbar: flatToolbar,
              textVariant: text,
              iconOnly: w.icon,
              hover: hover,
              down: down,
              checked: checked,
              loading: w.loading,
              decorative: decorative,
              level: level,
              line: line,
              borderRadius: r,
              bg: ink.bg,
              fg: ink.fg,
              scrim: c.scrim,
              brightness: c.scheme.brightness,
              backlight: w.backlight,
              lab: lab,
              badge: w.badge,
              radius: radius,
              scale: scale,
              mag: mag,
              borderColor: _borderColor,
              textPillOpacity: _textPillOpacity,
              textPillScale: _textPillScale,
              hoverLift: _hoverLift,
              specular: _specular,
              pressScrim: _pressScrim,
              liveRadius: liveRadius,
              child: ControlButtonContent(
                height: g.h,
                glyph: g.glyph,
                pad: g.pad,
                iconOnly: w.icon,
                disabled: disabled,
                checked: checked,
                loading: w.loading,
                size: w.size,
                fg: ink.fg,
                label: w.label,
                leading: w.leading,
                leadingWidget: w.leadingWidget,
                trailing: w.trailing,
                contentOpacity: _contentOpacity,
                contentScale: _contentScale,
                spinnerOpacity: _spinnerOpacity,
                spinnerScale: _spinnerScale,
              ),
            ),
          );
        },
      ),
    );
  }
}
