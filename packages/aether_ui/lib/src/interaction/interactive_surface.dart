import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/control_contract.dart';
import '../input/haptics.dart';
import '../input/modality.dart';
import '../theme/theme.dart';

/// Shared internal interactive primitive centralizing `Focus`, keyboard
/// activation (Enter, Space, numpad Enter, optional Delete/Backspace),
/// modality-aware `MouseRegion` hover suppression, press tracking, tap/drag
/// gestures, and haptics.
///
/// Use [AetherInteractiveSurface.hover] for surfaces that own custom pointer
/// or drag state machines (sliders, color pickers, resize handles, etc.) and
/// only need modality-aware hover suppression and cursor handling without
/// competing tap or drag recognizers.
class AetherInteractiveSurface extends StatefulWidget {
  const AetherInteractiveSurface({
    super.key,
    required this.activate,
    required this.builder,
    this.shapeHit = false,
    this.excludeFromSemantics = false,
    this.onDelete,
    this.focusNode,
    this.autofocus = false,
    this.canRequestFocus = true,
    this.haptic = AetherHapticStyle.light,
    this.triggerHaptics = true,
    this.cursor,
    this.onHoverChanged,
    this.onFocusChanged,
    this.dragStart,
    this.dragUpdate,
    this.dragEnd,
    this.dragCancel,
  }) : _hoverOnly = false,
       hoverBuilder = null,
       child = null,
       onPointerEnter = null,
       onPointerHover = null,
       onPointerExit = null,
       hitTestBehavior = null,
       opaque = true,
       enabled = true;

  /// Hover-only sub-mode that enforces `AetherTheme.modalityOf(context).hoverSuppressed`
  /// without adding competing `Focus`, `Listener`, or `GestureDetector` widgets.
  const AetherInteractiveSurface.hover({
    super.key,
    this.cursor = MouseCursor.defer,
    this.hitTestBehavior,
    this.opaque = true,
    this.enabled = true,
    this.onHoverChanged,
    this.onPointerEnter,
    this.onPointerHover,
    this.onPointerExit,
    this.hoverBuilder,
    this.child,
  }) : assert(
         hoverBuilder != null || child != null,
         'Either hoverBuilder or child must be provided.',
       ),
       _hoverOnly = true,
       activate = null,
       builder = null,
       shapeHit = false,
       excludeFromSemantics = false,
       onDelete = null,
       focusNode = null,
       autofocus = false,
       canRequestFocus = false,
       haptic = AetherHapticStyle.light,
       triggerHaptics = false,
       onFocusChanged = null,
       dragStart = null,
       dragUpdate = null,
       dragEnd = null,
       dragCancel = null;

  final bool _hoverOnly;
  final VoidCallback? activate, onDelete, dragCancel;
  final GestureDragStartCallback? dragStart;
  final GestureDragUpdateCallback? dragUpdate;
  final GestureDragEndCallback? dragEnd;
  final bool shapeHit,
      excludeFromSemantics,
      canRequestFocus,
      autofocus,
      triggerHaptics;
  final FocusNode? focusNode;
  final AetherHapticStyle haptic;
  final MouseCursor? cursor;
  final Widget Function(bool hover, bool pressed, bool focused)? builder;

  // Hover-only sub-mode fields.
  final HitTestBehavior? hitTestBehavior;
  final bool opaque;
  final bool enabled;
  final ValueChanged<bool>? onHoverChanged;
  final ValueChanged<bool>? onFocusChanged;
  final PointerEnterEventListener? onPointerEnter;
  final PointerHoverEventListener? onPointerHover;
  final PointerExitEventListener? onPointerExit;
  final Widget Function(BuildContext context, bool hovered)? hoverBuilder;
  final Widget? child;

  @override
  State<AetherInteractiveSurface> createState() =>
      _AetherInteractiveSurfaceState();
}

class _AetherInteractiveSurfaceState extends State<AetherInteractiveSurface> {
  bool _hover = false, _pressed = false, _focus = false;
  bool _externalCanRequestFocus = true;
  bool? _lastWrittenCanRequestFocus;
  AetherFocusNodeOwner? _focusOwner;

  FocusNode get _node =>
      (_focusOwner ??= AetherFocusNodeOwner(external: widget.focusNode)).node;

  void _press(bool down) {
    if (_pressed != down) setState(() => _pressed = down);
  }

  void _setHover(bool value) {
    if (_hover == value) return;
    if (widget.hoverBuilder != null) {
      setState(() => _hover = value);
    } else {
      _hover = value;
    }
    widget.onHoverChanged?.call(value);
  }

  void _setInteractiveHover(bool value) {
    if (_hover == value) return;
    setState(() => _hover = value);
    widget.onHoverChanged?.call(value);
  }

  void _invoke() {
    if (widget.activate != null) {
      if (widget.triggerHaptics) {
        unawaited(AetherHaptics.shared.trigger(widget.haptic));
      }
      widget.activate!();
    }
  }

  @override
  void initState() {
    super.initState();
    _externalCanRequestFocus = widget.focusNode?.canRequestFocus ?? true;
  }

  @override
  void didUpdateWidget(AetherInteractiveSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode != oldWidget.focusNode) {
      _focusOwner?.update(widget.focusNode);
      _externalCanRequestFocus = widget.focusNode?.canRequestFocus ?? true;
      _lastWrittenCanRequestFocus = null;
    }
  }

  @override
  void dispose() {
    _focusOwner?.dispose();
    super.dispose();
  }

  Widget _buildHoverOnly(BuildContext context) {
    final suppressed = AetherTheme.modalityOf(context).hoverSuppressed;
    final active = widget.enabled && !suppressed;
    if (!active && _hover) {
      _hover = false;
      if (widget.onHoverChanged != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_hover) widget.onHoverChanged?.call(false);
        });
      }
    }
    return MouseRegion(
      cursor: widget.cursor ?? MouseCursor.defer,
      hitTestBehavior: widget.hitTestBehavior,
      opaque: widget.opaque,
      onEnter: (e) {
        if (!active) return;
        widget.onPointerEnter?.call(e);
        _setHover(true);
      },
      onHover: (e) {
        if (!active) return;
        widget.onPointerHover?.call(e);
        if (!_hover) _setHover(true);
      },
      onExit: (e) {
        _setHover(false);
        widget.onPointerExit?.call(e);
      },
      child: widget.hoverBuilder != null
          ? widget.hoverBuilder!(context, active && _hover)
          : widget.child!,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget._hoverOnly) return _buildHoverOnly(context);

    final enabled = widget.activate != null;
    final suppressed = AetherTheme.modalityOf(context).hoverSuppressed;
    if ((suppressed || !enabled) && _hover) {
      _hover = false;
      if (widget.onHoverChanged != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_hover) widget.onHoverChanged?.call(false);
        });
      }
    }
    if (!enabled) _pressed = false;
    if (widget.focusNode != null &&
        _lastWrittenCanRequestFocus != null &&
        widget.focusNode!.canRequestFocus != _lastWrittenCanRequestFocus) {
      _externalCanRequestFocus = widget.focusNode!.canRequestFocus;
    }
    final allowFocus =
        widget.canRequestFocus &&
        _externalCanRequestFocus &&
        (enabled || widget.onDelete != null);
    _lastWrittenCanRequestFocus = allowFocus;
    final behavior = widget.shapeHit
        ? HitTestBehavior.deferToChild
        : HitTestBehavior.opaque;
    final node = _node;

    return Focus(
      focusNode: node,
      autofocus: widget.autofocus,
      canRequestFocus: allowFocus,
      onFocusChange: (v) {
        if (mounted) {
          setState(() {
            _focus = v;
            if (!v) _pressed = false;
          });
          widget.onFocusChanged?.call(v);
        }
      },
      onKeyEvent: (node, event) {
        if (!node.hasPrimaryFocus) return KeyEventResult.ignored;
        final key = event.logicalKey;
        if (widget.onDelete != null &&
            (key == LogicalKeyboardKey.delete ||
                key == LogicalKeyboardKey.backspace)) {
          if (event is KeyDownEvent) {
            if (widget.triggerHaptics) {
              unawaited(
                AetherHaptics.shared.trigger(AetherHapticStyle.selection),
              );
            }
            widget.onDelete!();
          }
          return KeyEventResult.handled;
        }
        if (!enabled) return KeyEventResult.ignored;
        if (key != LogicalKeyboardKey.enter &&
            key != LogicalKeyboardKey.space &&
            key != LogicalKeyboardKey.numpadEnter) {
          return KeyEventResult.ignored;
        }
        if (event is KeyDownEvent) _press(true);
        if (event is KeyUpEvent && _pressed) {
          _press(false);
          _invoke();
        }
        return KeyEventResult.handled;
      },
      child: MouseRegion(
        hitTestBehavior: behavior,
        cursor: enabled
            ? (widget.cursor ?? SystemMouseCursors.click)
            : MouseCursor.defer,
        onEnter: (_) {
          if (enabled && !suppressed) _setInteractiveHover(true);
        },
        onHover: (_) {
          if (enabled && !suppressed && !_hover) _setInteractiveHover(true);
        },
        onExit: (_) => _setInteractiveHover(false),
        child: Listener(
          behavior: behavior,
          onPointerDown: enabled
              ? (e) {
                  if (e.buttons == kPrimaryButton) {
                    if (allowFocus) node.requestFocus();
                    _press(true);
                  }
                }
              : null,
          onPointerUp: (_) => _press(false),
          onPointerCancel: (_) => _press(false),
          child: GestureDetector(
            excludeFromSemantics: widget.excludeFromSemantics,
            behavior: behavior,
            onTap: enabled ? _invoke : null,
            onTapCancel: widget.dragStart == null ? () => _press(false) : null,
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: enabled ? widget.dragStart : null,
            onHorizontalDragUpdate: enabled ? widget.dragUpdate : null,
            onHorizontalDragEnd: enabled ? widget.dragEnd : null,
            onHorizontalDragCancel: enabled ? widget.dragCancel : null,
            child: widget.builder!(enabled && _hover, _pressed, _focus),
          ),
        ),
      ),
    );
  }
}
