import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '../core/motion_effects.dart';
import '_internal/color_picker_painters.dart';

class AetherColorWell extends StatefulWidget {
  const AetherColorWell({
    super.key,
    required this.value,
    required this.onChanged,
    this.onCommit,
    this.onClosed,
    this.alphaEnabled = true,
    this.referenceBackground,
    this.showHex = true,
    this.size = AetherControlSize.standard,
    this.swatches,
    this.onClear,
    this.clearLabel = 'Reset',
    this.isDefault = false,
    this.invalid = false,
  });
  final Color value;
  final ValueChanged<Color> onChanged;
  final ValueChanged<Color>? onCommit, onClosed;
  final bool alphaEnabled, showHex, isDefault, invalid;
  final Color? referenceBackground;
  final AetherControlSize size;
  final List<Color>? swatches;
  final VoidCallback? onClear;
  final String clearLabel;
  @override
  State<AetherColorWell> createState() => _Well();
}

class _Well extends State<AetherColorWell> {
  final handle = AetherOverlayController();
  bool focused = false, hovered = false, pressed = false, opened = false;
  late final _focusExpand = AetherSpringController(
    spec: colorPickerSpringSpec(560, 0.52),
  );
  late final _press = AetherSpringController(
    spec: colorPickerSpringSpec(900, 0.62),
  );
  late final _chevron = AetherSpringController(
    spec: colorPickerSpringSpec(560, 0.56),
  );
  final _stateOpacity = AetherTimedScalar(0.0);
  AetherTimedColor? _bgColor, _borderColor;
  bool _wasActive = false, _primed = false;
  late Color _latestColor = widget.alphaEnabled
      ? widget.value
      : widget.value.withValues(alpha: 1);
  bool _dirtySinceCommit = false;
  bool _clearedOnClose = false;

  @override
  void didUpdateWidget(AetherColorWell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value ||
        widget.alphaEnabled != oldWidget.alphaEnabled) {
      _latestColor = widget.alphaEnabled
          ? widget.value
          : widget.value.withValues(alpha: 1);
    }
  }

  void _syncActive() {
    final active = focused || opened;
    _focusExpand.updateSpec(
      active
          ? colorPickerSpringSpec(520, 0.42)
          : colorPickerSpringSpec(560, 0.52),
    );
    if (active && !_wasActive && !_focusExpand.reduceMotion) {
      _focusExpand.kick(math.max(0.0, 12.0 - _focusExpand.velocity));
    }
    _wasActive = active;
    _focusExpand.animateTo(active ? 1.0 : 0.0);
  }

  void _setPressed(bool down) {
    if (pressed == down) return;
    setState(() => pressed = down);
    _press.updateSpec(
      down
          ? colorPickerSpringSpec(1600, 0.85)
          : colorPickerSpringSpec(900, 0.62),
    );
    _press.animateTo(down ? 1.0 : 0.0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    _focusExpand.reduceMotion = reduce;
    _press.reduceMotion = reduce;
    _chevron.reduceMotion = reduce;
    _stateOpacity.reduceMotion = reduce;
    _bgColor?.reduceMotion = reduce;
    _borderColor?.reduceMotion = reduce;
  }

  @override
  void dispose() {
    _focusExpand.dispose();
    _press.dispose();
    _chevron.dispose();
    _stateOpacity.dispose();
    _bgColor?.dispose();
    _borderColor?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = focused || opened;
    final theme = AetherTheme.of(context);
    final c = theme.colors;
    final m = theme.metrics;
    final dark = theme.brightness == Brightness.dark;
    final line = AetherTheme.layoutOf(context).hairline;
    final h = widget.size.height(m);
    final baseRadius = widget.size == AetherControlSize.small ? 8.0 : 10.0;
    final swatchSize = widget.showHex
        ? (h - 10).clamp(16.0, 24.0)
        : math.max(12.0, h - 8);
    final color = widget.alphaEnabled
        ? widget.value
        : widget.value.withValues(alpha: 1);

    final bgTarget = dark ? c.surfaceContainerLow : c.surfaceContainerLowest;
    final borderTarget = widget.invalid
        ? c.danger
        : active
        ? c.primary
        : hovered
        ? c.outline
        : c.outlineVariant;
    _bgColor ??= AetherTimedColor(bgTarget);
    _borderColor ??= AetherTimedColor(borderTarget);
    _bgColor!.animateTo(
      bgTarget,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
    );
    _borderColor!.animateTo(
      borderTarget,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
    );
    final stateTarget = pressed
        ? 0.12
        : hovered
        ? 0.08
        : 0.0;
    if (!_primed) {
      _primed = true;
      _stateOpacity.snapTo(stateTarget);
    } else {
      _stateOpacity.animateTo(
        stateTarget,
        duration: Duration(milliseconds: pressed ? 60 : 120),
        curve: Curves.easeOutCubic,
      );
    }

    final swatchBox = ClipRRect(
      borderRadius: BorderRadius.circular(
        widget.size == AetherControlSize.small ? 5 : 6,
      ),
      child: CustomPaint(
        painter: const ColorCheckerPainter(),
        foregroundPainter: widget.isDefault
            ? ColorDiagonalSlashPainter(c.danger)
            : null,
        child: Container(
          width: swatchSize,
          height: swatchSize,
          decoration: BoxDecoration(
            color: widget.isDefault ? Colors.transparent : color,
            border: Border.all(
              color: c.outlineVariant.withValues(alpha: .7),
              width: line,
            ),
            borderRadius: BorderRadius.circular(
              widget.size == AetherControlSize.small ? 5 : 6,
            ),
          ),
        ),
      ),
    );
    final triggerContent = widget.showHex
        ? Padding(
            padding: EdgeInsets.symmetric(
              horizontal: widget.size == AetherControlSize.small ? 6 : 10,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: widget.size == AetherControlSize.small ? 6 : 8,
              children: [
                swatchBox,
                Text(
                  colorToHex(color),
                  style: AetherTheme.typographyOf(context)
                      .style(widget.size.body)
                      .copyWith(
                        color: c.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
                ListenableBuilder(
                  listenable: _chevron,
                  builder: (_, child) => Transform.rotate(
                    angle: _chevron.value * math.pi / 180.0,
                    child: child,
                  ),
                  child: AetherIcon(
                    AetherIcons.expandMore,
                    size: widget.size == AetherControlSize.small ? 14 : 16,
                    color: c.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        : Center(child: swatchBox);
    final lab = AetherSurfaceLab.maybeOf(context);
    final haloAccent = widget.invalid ? c.danger : c.primary;
    final haloColor = haloAccent.withValues(alpha: dark ? 0.26 : 0.18);

    return AetherPopover(
      controller: handle,
      width: 352,
      maxHeight: widget.onClear == null ? 560 : 608,
      preferredEdge: AetherPopoverEdge.auto,
      showArrow: true,
      onChanged: (v) {
        final wasOpened = opened;
        if (v) {
          _dirtySinceCommit = false;
          _clearedOnClose = false;
          _latestColor = color;
        }
        setState(() => opened = v);
        _chevron.animateTo(v ? 180.0 : 0.0);
        _syncActive();
        if (!v && wasOpened) {
          if (_dirtySinceCommit && !_clearedOnClose) {
            _dirtySinceCommit = false;
            widget.onCommit?.call(_latestColor);
          }
          _clearedOnClose = false;
          widget.onClosed?.call(_latestColor);
        }
      },
      trigger: (_, open) => Semantics(
        button: true,
        label: widget.isDefault ? widget.clearLabel : colorToHex(color),
        child: Focus(
          onFocusChange: (v) {
            setState(() => focused = v);
            _syncActive();
          },
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent &&
                (event.logicalKey == LogicalKeyboardKey.enter ||
                    event.logicalKey == LogicalKeyboardKey.numpadEnter ||
                    event.logicalKey == LogicalKeyboardKey.space ||
                    (event.logicalKey == LogicalKeyboardKey.arrowDown &&
                        !opened))) {
              open();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => hovered = true),
            onExit: (_) {
              setState(() => hovered = false);
              _setPressed(false);
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapDown: (_) => _setPressed(true),
              onTapUp: (_) => _setPressed(false),
              onTapCancel: () => _setPressed(false),
              onTap: open,
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  _focusExpand,
                  _press,
                  _bgColor!,
                  _borderColor!,
                  _stateOpacity,
                ]),
                builder: (_, child) {
                  final scale = 1.0 - _press.value * 0.025;
                  final exp = _focusExpand.value * 2.0;
                  final bgR = baseRadius + math.max(0.0, exp) * 0.5;
                  return Transform.scale(
                    scale: scale,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: -exp,
                          top: -exp,
                          right: -exp,
                          bottom: -exp,
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _WellFocusHaloPainter(
                                spread: math.max(0.0, _focusExpand.value),
                                radius: bgR,
                                haloColor: haloColor,
                              ),
                              child: AetherSurfaceBox(
                                lab: lab,
                                borderRadius: BorderRadius.circular(bgR),
                                fill: _bgColor!.value,
                                borderColor: _borderColor!.value,
                                borderWidth: line,
                                height: .65,
                                travel: pressed ? -0.8 : 0.0,
                                child: CustomPaint(
                                  painter: _WellStatePainter(
                                    opacity: _stateOpacity.value,
                                    color: c.onSurface,
                                    radius: BorderRadius.circular(bgR),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        child!,
                      ],
                    ),
                  );
                },
                child: SizedBox(
                  height: h,
                  width: widget.showHex ? null : h,
                  child: triggerContent,
                ),
              ),
            ),
          ),
        ),
      ),
      contentBuilder: (_) {
        final picker = AetherColorPicker(
          value: color,
          onChanged: (next) {
            if (next != _latestColor) _dirtySinceCommit = true;
            _latestColor = next;
            widget.onChanged(next);
          },
          onCommit: (committed) {
            if (!opened || _clearedOnClose) return;
            _latestColor = committed;
            _dirtySinceCommit = false;
            widget.onCommit?.call(committed);
          },
          alphaEnabled: widget.alphaEnabled,
          referenceBackground: widget.referenceBackground,
          swatches: widget.swatches ?? AetherColorPicker.defaultSwatches,
        );
        final clear = widget.onClear;
        if (clear == null) return picker;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            picker,
            Align(
              alignment: Alignment.centerRight,
              child: TextFieldTapRegion(
                child: AetherButton(
                  label: widget.clearLabel,
                  leadingIcon: AetherIcons.restartAlt,
                  variant: AetherButtonVariant.text,
                  tone: AetherTone.neutral,
                  size: AetherControlSize.small,
                  canRequestFocus: false,
                  onPressed: () {
                    _clearedOnClose = true;
                    _dirtySinceCommit = false;
                    handle.close();
                    clear();
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WellFocusHaloPainter extends CustomPainter {
  const _WellFocusHaloPainter({
    required this.spread,
    required this.radius,
    required this.haloColor,
  });
  final double spread, radius;
  final Color haloColor;
  @override
  void paint(Canvas canvas, Size size) {
    final op = math.min(1.0, spread);
    if (op <= 0.005) return;
    final rect = (Offset.zero & size).inflate(3.0 * spread);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius + 3.0 * spread)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = haloColor.withValues(alpha: haloColor.a * op),
    );
  }

  @override
  bool shouldRepaint(_WellFocusHaloPainter old) =>
      old.spread != spread ||
      old.radius != radius ||
      old.haloColor != haloColor;
}

class _WellStatePainter extends CustomPainter {
  const _WellStatePainter({
    required this.opacity,
    required this.color,
    required this.radius,
  });
  final double opacity;
  final Color color;
  final BorderRadius radius;
  @override
  void paint(Canvas canvas, Size size) {
    final a = opacity.clamp(0.0, 0.16);
    if (a <= 0.0005 || color.a <= 0) return;
    canvas.drawRRect(
      radius.toRRect(Offset.zero & size),
      Paint()..color = color.withValues(alpha: color.a * a),
    );
  }

  @override
  bool shouldRepaint(_WellStatePainter old) =>
      old.opacity != opacity || old.color != color || old.radius != radius;
}
