import 'package:flutter/widgets.dart';

import '../input/modality.dart';
import '../interaction/interactive_surface.dart';
import 'control_contract.dart';
import 'focus_ring.dart';
import 'state_layer.dart';

/// Public interactive accessibility wrapper built directly on
/// [AetherInteractiveSurface], [AetherFocusRing], [AetherStateLayer], and
/// `control_contract.dart`.
///
/// Centralizes keyboard traversal, Enter/Space activation on key release,
/// optional Delete/Backspace handling, modality-aware hover suppression,
/// optional tooltip wrapping, and WCAG 2.2 SC 4.1.2 semantics.
class AetherInteractive extends StatelessWidget {
  const AetherInteractive({
    super.key,
    this.child,
    this.builder,
    this.onTap,
    this.onDoubleTap,
    this.onLongPress,
    this.onSecondaryTapDown,
    this.onDelete,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.canRequestFocus = true,
    this.tooltip,
    this.semanticLabel,
    this.semanticHint,
    this.semanticValue,
    this.button,
    this.checked,
    this.selected,
    this.toggled,
    this.expanded,
    this.excludeSemantics = false,
    this.onFocusChange,
    this.onHoverChange,
    this.cursor,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    this.superellipse = false,
    this.showFocusRing = true,
    this.focusRingColor,
    this.focusRingWidth,
    this.focusRingGap,
    this.showStateLayer = true,
    this.stateLayerColor,
    this.haptic = AetherHapticStyle.light,
    this.triggerHaptics = true,
  }) : assert(
         child != null || builder != null,
         'Either child or builder must be provided.',
       );

  /// Static child rendered when [builder] is omitted.
  final Widget? child;

  /// Optional builder receiving `(context, hovered, pressed, focused)`.
  final Widget Function(
    BuildContext context,
    bool hovered,
    bool pressed,
    bool focused,
  )?
  builder;

  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onLongPress;
  final GestureTapDownCallback? onSecondaryTapDown;
  final VoidCallback? onDelete;

  final bool enabled;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool canRequestFocus;

  final String? tooltip;
  final String? semanticLabel;
  final String? semanticHint;
  final String? semanticValue;
  final bool? button;
  final bool? checked;
  final bool? selected;
  final bool? toggled;
  final bool? expanded;
  final bool excludeSemantics;

  final ValueChanged<bool>? onFocusChange;
  final ValueChanged<bool>? onHoverChange;
  final MouseCursor? cursor;

  final BorderRadius borderRadius;
  final bool superellipse;
  final bool showFocusRing;
  final Color? focusRingColor;
  final double? focusRingWidth;
  final double? focusRingGap;
  final bool showStateLayer;
  final Color? stateLayerColor;
  final AetherHapticStyle haptic;
  final bool triggerHaptics;

  @override
  Widget build(BuildContext context) {
    final hasCallbacks =
        onTap != null ||
        onDoubleTap != null ||
        onLongPress != null ||
        onSecondaryTapDown != null ||
        onDelete != null;
    final effectiveEnabled = resolveAetherControlEnabled(
      enabled: enabled,
      hasCallback: hasCallbacks,
    );
    final hasExtraGestures =
        effectiveEnabled &&
        (onDoubleTap != null ||
            onLongPress != null ||
            onSecondaryTapDown != null);

    final surface = AetherInteractiveSurface(
      activate: effectiveEnabled ? onTap : null,
      onDelete: effectiveEnabled ? onDelete : null,
      focusNode: focusNode,
      autofocus: autofocus,
      canRequestFocus: canRequestFocus && effectiveEnabled,
      excludeFromSemantics: true,
      haptic: haptic,
      triggerHaptics: triggerHaptics,
      cursor: cursor,
      onFocusChanged: onFocusChange,
      onHoverChanged: onHoverChange,
      builder: (hovered, pressed, focused) {
        Widget content = builder != null
            ? builder!(context, hovered, pressed, focused)
            : child!;
        if (hasExtraGestures) {
          content = GestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            onDoubleTap: onDoubleTap,
            onLongPress: onLongPress,
            onSecondaryTapDown: onSecondaryTapDown,
            child: content,
          );
        }
        if (showStateLayer) {
          content = AetherStateLayer(
            hovered: hovered,
            pressed: pressed,
            selected: selected ?? false,
            color: stateLayerColor,
            borderRadius: borderRadius,
            superellipse: superellipse,
            child: content,
          );
        }
        if (showFocusRing) {
          content = AetherFocusRing(
            focused: focused && effectiveEnabled,
            borderRadius: borderRadius,
            superellipse: superellipse,
            color: focusRingColor,
            width: focusRingWidth,
            gap: focusRingGap,
            child: content,
          );
        }
        return content;
      },
    );

    final semantic = Semantics(
      container: true,
      label: semanticLabel,
      hint: semanticHint,
      value: semanticValue,
      button:
          button ??
          (onTap != null && checked == null && toggled == null ? true : null),
      checked: checked,
      selected: selected,
      toggled: toggled,
      expanded: expanded,
      enabled: effectiveEnabled,
      onTap: effectiveEnabled ? onTap : null,
      onLongPress: effectiveEnabled ? onLongPress : null,
      excludeSemantics: excludeSemantics,
      child: surface,
    );
    return wrapAetherControlTooltip(tooltip: tooltip, child: semantic);
  }
}
