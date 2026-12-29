import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../interaction/interactive_surface.dart';
import 'control_contract.dart';
import 'focus_ring.dart';

/// Shared keyboard-adjustable primitive for 1D and 2D value controls such as
/// sliders, wheels, color planes, and resize handles.
///
/// Built on [AetherFocusNodeOwner], [AetherInteractiveSurface.hover],
/// [AetherFocusRing], and `control_contract.dart` to unify focus ownership,
/// arrow-key stepping, `Shift+Arrow` / `PageUp` / `PageDown` coarse stepping,
/// `Home` / `End` bounds, key-release activation, and slider semantics.
class AetherAdjustable extends StatefulWidget {
  const AetherAdjustable({
    super.key,
    required this.builder,
    this.enabled = true,
    this.axis = Axis.horizontal,
    this.invertVertical = false,
    this.coarseMultiplier = 10.0,
    this.onStep,
    this.onStep2D,
    this.onHome,
    this.onEnd,
    this.onActivate,
    this.onKeyEvent,
    this.onFocusChange,
    this.onHoverChange,
    this.focusNode,
    this.autofocus = false,
    this.canRequestFocus = true,
    this.requestFocusOnPointerDown = true,
    this.cursor = MouseCursor.defer,
    this.showFocusRing = true,
    this.focusRingColor,
    this.focusRingBorderRadius = const BorderRadius.all(Radius.circular(8)),
    this.focusRingGap,
    this.focusRingWidth,
    this.tooltip,
    this.semanticLabel,
    this.semanticHint,
    this.semanticValue,
    this.increasedValue,
    this.decreasedValue,
    this.onIncrease,
    this.onDecrease,
  }) : assert(coarseMultiplier > 0);

  /// Builds the visual control given `(context, hovered, focused)`.
  final Widget Function(BuildContext context, bool hovered, bool focused)
  builder;

  final bool enabled;

  /// Primary axis for 1D adjustment (ignored when [onStep2D] is provided).
  final Axis axis;

  /// When `true` on a vertical axis, `ArrowDown` produces `+1` (next item) and
  /// `ArrowUp` produces `-1` (previous item), matching wheel/list order.
  final bool invertVertical;

  /// Step multiplier applied when `Shift` is held or `PageUp`/`PageDown` is
  /// pressed.
  final double coarseMultiplier;

  /// 1D step callback receiving a signed step count (e.g. `-1`, `+1`,
  /// `+/-coarseMultiplier`).
  final ValueChanged<double>? onStep;

  /// 2D step callback receiving `(dx, dy)` where `dx > 0` is right and `dy > 0`
  /// is up (increasing value), scaled by [coarseMultiplier] when `Shift` is
  /// held.
  final ValueChanged<Offset>? onStep2D;

  /// Invoked when `Home` is pressed.
  final VoidCallback? onHome;

  /// Invoked when `End` is pressed.
  final VoidCallback? onEnd;

  /// Optional activation callback invoked on `Enter`, numpad `Enter`, or
  /// `Space` key release.
  final VoidCallback? onActivate;

  /// Optional custom key event hook run before default adjustment keys.
  final FocusOnKeyEventCallback? onKeyEvent;

  final ValueChanged<bool>? onFocusChange;
  final ValueChanged<bool>? onHoverChange;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool canRequestFocus;
  final bool requestFocusOnPointerDown;
  final MouseCursor cursor;

  final bool showFocusRing;
  final Color? focusRingColor;
  final BorderRadius focusRingBorderRadius;
  final double? focusRingGap;
  final double? focusRingWidth;

  final String? tooltip;
  final String? semanticLabel;
  final String? semanticHint;
  final String? semanticValue;
  final String? increasedValue;
  final String? decreasedValue;
  final VoidCallback? onIncrease;
  final VoidCallback? onDecrease;

  @override
  State<AetherAdjustable> createState() => _AetherAdjustableState();
}

class _AetherAdjustableState extends State<AetherAdjustable> {
  late final AetherFocusNodeOwner _focusOwner = AetherFocusNodeOwner(
    external: widget.focusNode,
    onKeyEvent: _handleKey,
    onFocusChanged: _handleFocusChange,
  );
  bool _focused = false;
  bool _activatePressed = false;

  FocusNode get _node => _focusOwner.node;

  void _handleFocusChange() {
    final hasFocus = _node.hasFocus;
    if (!hasFocus) _activatePressed = false;
    if (_focused == hasFocus) return;
    if (mounted) {
      setState(() => _focused = hasFocus);
    } else {
      _focused = hasFocus;
    }
    widget.onFocusChange?.call(hasFocus);
  }

  @override
  void initState() {
    super.initState();
    _focused = _node.hasFocus;
  }

  @override
  void didUpdateWidget(AetherAdjustable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _focusOwner.update(widget.focusNode);
      _focused = _node.hasFocus;
      _activatePressed = false;
    }
    if (!widget.enabled) {
      _activatePressed = false;
    }
  }

  @override
  void dispose() {
    _focusOwner.dispose();
    super.dispose();
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (!widget.enabled || !node.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    if (widget.onKeyEvent != null) {
      final custom = widget.onKeyEvent!(node, event);
      if (custom != KeyEventResult.ignored) return custom;
    }
    final key = event.logicalKey;
    if (widget.onActivate != null &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.space)) {
      if (event is KeyDownEvent) {
        _activatePressed = true;
      } else if (event is KeyUpEvent && _activatePressed) {
        _activatePressed = false;
        widget.onActivate!();
      }
      return KeyEventResult.handled;
    }
    if (event is KeyUpEvent) return KeyEventResult.ignored;

    final shift = HardwareKeyboard.instance.isShiftPressed;
    final mult = shift ? widget.coarseMultiplier : 1.0;

    if (key == LogicalKeyboardKey.home && widget.onHome != null) {
      widget.onHome!();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.end && widget.onEnd != null) {
      widget.onEnd!();
      return KeyEventResult.handled;
    }

    if (widget.onStep2D != null) {
      if (key == LogicalKeyboardKey.arrowRight) {
        widget.onStep2D!(Offset(mult, 0));
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowLeft) {
        widget.onStep2D!(Offset(-mult, 0));
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowUp) {
        widget.onStep2D!(Offset(0, mult));
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowDown) {
        widget.onStep2D!(Offset(0, -mult));
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.pageUp) {
        widget.onStep2D!(Offset(0, widget.coarseMultiplier));
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.pageDown) {
        widget.onStep2D!(Offset(0, -widget.coarseMultiplier));
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (widget.onStep != null) {
      if (key == LogicalKeyboardKey.pageUp) {
        widget.onStep!(
          widget.axis == Axis.vertical && widget.invertVertical
              ? -widget.coarseMultiplier
              : widget.coarseMultiplier,
        );
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.pageDown) {
        widget.onStep!(
          widget.axis == Axis.vertical && widget.invertVertical
              ? widget.coarseMultiplier
              : -widget.coarseMultiplier,
        );
        return KeyEventResult.handled;
      }
      if (widget.axis == Axis.horizontal) {
        if (key == LogicalKeyboardKey.arrowRight ||
            key == LogicalKeyboardKey.arrowUp) {
          widget.onStep!(mult);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowLeft ||
            key == LogicalKeyboardKey.arrowDown) {
          widget.onStep!(-mult);
          return KeyEventResult.handled;
        }
      } else {
        final upDelta = widget.invertVertical ? -mult : mult;
        final downDelta = widget.invertVertical ? mult : -mult;
        if (key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.arrowLeft) {
          widget.onStep!(upDelta);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowDown ||
            key == LogicalKeyboardKey.arrowRight) {
          widget.onStep!(downDelta);
          return KeyEventResult.handled;
        }
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final allowFocus = widget.enabled && widget.canRequestFocus;
    final hasValue =
        widget.semanticValue != null && widget.semanticValue!.isNotEmpty;
    final rawIncVal = widget.increasedValue;
    final rawDecVal = widget.decreasedValue;
    final hasExplicitInc = rawIncVal != null && rawIncVal.isNotEmpty;
    final hasExplicitDec = rawDecVal != null && rawDecVal.isNotEmpty;
    final callerProvidesBounds = hasExplicitInc || hasExplicitDec;

    final effectiveIncrease = widget.enabled
        ? (widget.onIncrease ??
              (widget.onStep != null
                  ? () => widget.onStep!(1)
                  : (widget.onStep2D != null
                        ? () => widget.onStep2D!(const Offset(1, 0))
                        : null)))
        : null;
    final effectiveDecrease = widget.enabled
        ? (widget.onDecrease ??
              (widget.onStep != null
                  ? () => widget.onStep!(-1)
                  : (widget.onStep2D != null
                        ? () => widget.onStep2D!(const Offset(-1, 0))
                        : null)))
        : null;

    final exposeIncrease =
        effectiveIncrease != null &&
        (!hasValue || !callerProvidesBounds || hasExplicitInc);
    final exposeDecrease =
        effectiveDecrease != null &&
        (!hasValue || !callerProvidesBounds || hasExplicitDec);

    final effectiveIncVal = exposeIncrease
        ? (hasExplicitInc
              ? rawIncVal
              : (hasValue ? widget.semanticValue : null))
        : null;
    final effectiveDecVal = exposeDecrease
        ? (hasExplicitDec
              ? rawDecVal
              : (hasValue ? widget.semanticValue : null))
        : null;

    final body = Semantics(
      slider: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      hint: widget.semanticHint,
      value: widget.semanticValue,
      increasedValue: effectiveIncVal,
      decreasedValue: effectiveDecVal,
      onIncrease: exposeIncrease ? effectiveIncrease : null,
      onDecrease: exposeDecrease ? effectiveDecrease : null,
      child: Focus(
        focusNode: _node,
        autofocus: widget.autofocus,
        canRequestFocus: allowFocus,
        child: AetherInteractiveSurface.hover(
          enabled: widget.enabled,
          cursor: widget.enabled ? widget.cursor : MouseCursor.defer,
          onHoverChanged: widget.onHoverChange,
          hoverBuilder: (context, hovered) {
            Widget content = widget.builder(context, hovered, _focused);
            if (widget.showFocusRing) {
              content = AetherFocusRing(
                focused: _focused && widget.enabled,
                color: widget.focusRingColor,
                borderRadius: widget.focusRingBorderRadius,
                gap: widget.focusRingGap,
                width: widget.focusRingWidth,
                child: content,
              );
            }
            return Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: widget.requestFocusOnPointerDown && allowFocus
                  ? (_) => _node.requestFocus()
                  : null,
              child: content,
            );
          },
        ),
      ),
    );
    return wrapAetherControlTooltip(tooltip: widget.tooltip, child: body);
  }
}
