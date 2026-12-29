import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '_internal/button_surface.dart';

enum AetherButtonVariant { filled, tonal, elevated, outlined, text }

enum AetherIconButtonVariant { standard, filled, tonal, elevated, outlined }

class AetherButton extends StatelessWidget {
  const AetherButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AetherButtonVariant.filled,
    this.tone = AetherTone.primary,
    this.size = AetherControlSize.standard,
    this.leadingIcon,
    this.iconWidget,
    this.trailingIcon,
    this.loading = false,
    this.badge,
    this.pill = true,
    this.magneticHover = true,
    this.canRequestFocus = true,
    this.focusNode,
    this.backlight,
  });
  final String label;
  final VoidCallback? onPressed;
  final AetherButtonVariant variant;
  final AetherTone tone;
  final AetherControlSize size;
  final AetherIconName? leadingIcon, trailingIcon;
  final Widget? iconWidget;
  final bool loading, pill, magneticHover, canRequestFocus;
  final Widget? badge;
  final FocusNode? focusNode;
  final AetherBacklightStyle? backlight;
  @override
  Widget build(BuildContext context) => ControlButtonSurface(
    label: label,
    onPressed: onPressed,
    variant: variant,
    tone: tone,
    size: size,
    leading: leadingIcon,
    leadingWidget: iconWidget,
    trailing: trailingIcon,
    loading: loading,
    badge: badge,
    pill: pill,
    magnetic: magneticHover,
    canRequestFocus: canRequestFocus,
    focusNode: focusNode,
    backlight: backlight,
  );
}

/// Opt-in scope that switches descendant [AetherIconButton]s to a flat,
/// shadow-free concentric style suited to floating toolbars.
class AetherToolbarButtonScope extends InheritedWidget {
  const AetherToolbarButtonScope({
    super.key,
    this.flat = true,
    required super.child,
  });
  final bool flat;

  static bool isFlat(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<AetherToolbarButtonScope>()
          ?.flat ??
      false;

  @override
  bool updateShouldNotify(AetherToolbarButtonScope oldWidget) =>
      flat != oldWidget.flat;
}

class AetherIconButton extends StatelessWidget {
  const AetherIconButton({
    super.key,
    this.icon,
    this.iconWidget,
    required this.semanticLabel,
    this.onPressed,
    this.selectedIcon,
    this.selected,
    this.onChanged,
    this.variant = AetherIconButtonVariant.standard,
    this.tone = AetherTone.neutral,
    this.size = AetherControlSize.standard,
    this.magneticHover = true,
    this.flat,
    this.circular = true,
    this.tooltip,
    this.shortcut,
    this.badge,
    this.canRequestFocus = true,
    this.focusNode,
    this.backlight,
  }) : assert(
         icon != null || iconWidget != null,
         'Provide either icon or iconWidget',
       );
  final AetherIconName? icon;
  final Widget? iconWidget;
  final AetherIconName? selectedIcon;
  final String semanticLabel;
  final String? tooltip, shortcut;
  final bool? selected, flat;
  final bool circular, canRequestFocus;
  final ValueChanged<bool>? onChanged;
  final VoidCallback? onPressed;
  final AetherIconButtonVariant variant;
  final AetherTone tone;
  final AetherControlSize size;
  final bool magneticHover;
  final Widget? badge;
  final FocusNode? focusNode;
  final AetherBacklightStyle? backlight;
  @override
  Widget build(BuildContext context) {
    final useFlat = flat ?? AetherToolbarButtonScope.isFlat(context);
    final button = AetherTouchHitArea(
      child: ControlButtonSurface(
        label: semanticLabel,
        onPressed: onChanged == null
            ? onPressed
            : () => onChanged!(!(selected ?? false)),
        variant: switch (variant) {
          AetherIconButtonVariant.standard => AetherButtonVariant.text,
          AetherIconButtonVariant.tonal => AetherButtonVariant.tonal,
          AetherIconButtonVariant.filled => AetherButtonVariant.filled,
          AetherIconButtonVariant.elevated => AetherButtonVariant.elevated,
          AetherIconButtonVariant.outlined => AetherButtonVariant.outlined,
        },
        tone: tone,
        size: size,
        leading: selected == true ? selectedIcon ?? icon : icon,
        leadingWidget: iconWidget,
        icon: true,
        flat: useFlat,
        pill: circular,
        selected: selected,
        badge: badge,
        magnetic: magneticHover,
        canRequestFocus: canRequestFocus,
        focusNode: focusNode,
        backlight: backlight,
      ),
    );
    return tooltip == null
        ? button
        : AetherTooltip(message: tooltip!, shortcut: shortcut, child: button);
  }
}
