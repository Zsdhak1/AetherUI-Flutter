import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '_internal/menu_rows.dart';

sealed class AetherMenuEntry {
  const AetherMenuEntry();
}

class AetherMenuSectionHeader extends AetherMenuEntry {
  const AetherMenuSectionHeader(this.label);
  final String label;
}

class AetherMenuSeparator extends AetherMenuEntry {
  const AetherMenuSeparator();
}

class AetherMenuItem extends AetherMenuEntry {
  const AetherMenuItem(
    this.label, {
    this.icon,
    this.iconWidget,
    this.shortcut,
    this.enabled = true,
    this.destructive = false,
    this.checked,
    this.onPressed,
    this.submenu = const [],
    this.keepOpen = false,
  });
  final String label;
  final String? shortcut;
  final AetherIconName? icon;
  final Widget? iconWidget;
  final bool enabled, destructive, keepOpen;
  final bool? checked;
  final VoidCallback? onPressed;
  final List<AetherMenuEntry> submenu;
}

typedef AetherTriggerBuilder = Widget Function(
  BuildContext context,
  VoidCallback open,
);

class AetherMenu extends StatelessWidget {
  const AetherMenu({
    super.key,
    required this.items,
    required this.trigger,
    this.width = 224,
    this.onChanged,
    this.controller,
    this.morphEnabled = true,
    this.adaptToMobileSheet = false,
  });
  final List<AetherMenuEntry> items;
  final AetherTriggerBuilder trigger;
  final AetherOverlayController? controller;
  final double width;
  final ValueChanged<bool>? onChanged;
  final bool morphEnabled, adaptToMobileSheet;
  @override
  Widget build(BuildContext context) => AetherOverlayAnchor(
    layer: AetherOverlayLayer.menu,
    controller: controller,
    onChanged: onChanged,
    kind: AetherPopupKind.menu,
    morphEnabled: morphEnabled,
    closeTimeout: morphEnabled
        ? const Duration(milliseconds: 185)
        : Duration.zero,
    builder: (context, rect, size, c) {
      final useMobileSheet =
          adaptToMobileSheet &&
          (AetherTheme.layoutOf(context).sizeClass ==
                  AetherWindowSizeClass.compact ||
              AetherTheme.modalityOf(context).hoverSuppressed);
      return buildOverlayMenu(
        context,
        rect,
        size,
        c,
        items,
        width,
        c.close,
        morphEnabled: morphEnabled,
        mobileSheet: useMobileSheet,
      );
    },
    childBuilder: (context, handle) => GestureDetector(
      onSecondaryTapDown: (e) => handle.openAt(e.globalPosition),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.f10, shift: true):
              handle.open,
          const SingleActivator(LogicalKeyboardKey.contextMenu): handle.open,
        },
        child: trigger(context, handle.open),
      ),
    ),
  );
}
