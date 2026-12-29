import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '_internal/action_sheet_frame.dart';
import '_internal/sheet_route.dart';

class AetherActionSheetItem {
  const AetherActionSheetItem(
    this.label, {
    this.value,
    this.icon,
    this.subtitle,
    this.destructive = false,
    this.disabled = false,
    this.onPressed,
  });
  final String label;
  final Object? value;
  final String? subtitle;
  final AetherIconName? icon;
  final bool destructive, disabled;
  final VoidCallback? onPressed;
}

class AetherActionSheet extends StatefulWidget {
  const AetherActionSheet({
    super.key,
    required this.trigger,
    required this.items,
    this.title,
    this.message,
    this.controller,
    this.cancelLabel = 'Cancel',
    this.onCancel,
    this.showCancel = true,
  });
  final AetherTriggerBuilder trigger;
  final List<AetherActionSheetItem> items;
  final String? title, message;
  final AetherOverlayController? controller;
  final String cancelLabel;
  final VoidCallback? onCancel;
  final bool showCancel;
  @override
  State<AetherActionSheet> createState() => _AetherActionSheetState();
}

class _AetherActionSheetState extends State<AetherActionSheet> {
  final _scrim = ValueNotifier<double>(1.0);
  @override
  void dispose() {
    _scrim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AetherOverlayAnchor(
    controller: widget.controller,
    modal: true,
    layer: AetherOverlayLayer.dialog,
    scrimFactor: _scrim,
    transitionDurations: const (
      enter: Duration(milliseconds: 240),
      exit: Duration(milliseconds: 165),
    ),
    transitionCurves: const (
      enter: Curves.easeOutQuint,
      exit: Curves.easeInCubic,
    ),
    builder: (context, _, size, c) => MobileActionSheetFrame(
      progressListenable: c.progress,
      progressValue: () => c.progress.value,
      onClose: ([_]) => c.close(),
      config: ActionSheetConfig(
        title: widget.title,
        message: widget.message,
        items: widget.items,
        cancelLabel: widget.cancelLabel,
        onCancel: widget.onCancel,
        showCancel: widget.showCancel,
      ),
      scrimFactor: _scrim,
    ),
    childBuilder: (context, handle) => widget.trigger(context, handle.open),
  );
}

/// Imperatively presents an [AetherActionSheet] returning the selected item's
/// [AetherActionSheetItem.value] (if assignable to [T]), or `null` when
/// cancelled or dismissed.
Future<T?> showAetherActionSheet<T>({
  required BuildContext context,
  String? title,
  String? message,
  required List<AetherActionSheetItem> items,
  String cancelLabel = 'Cancel',
  bool showCancel = true,
  VoidCallback? onCancel,
  bool isDismissible = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  String? barrierLabel,
}) {
  final theme = AetherTheme.maybeOf(context);
  final input = AetherTheme.maybeInputOf(context);
  final lab = AetherSurfaceLab.maybeOf(context);
  final scrim = theme?.colors.scrim ?? Theme.of(context).colorScheme.scrim;
  final isDark =
      (theme?.brightness ?? Theme.of(context).brightness) == Brightness.dark;
  final reduceMotion =
      (theme?.motion.reduceMotion ?? false) ||
      MediaQuery.disableAnimationsOf(context);
  final resolvedLabel =
      barrierLabel ??
      MaterialLocalizations.of(context).modalBarrierDismissLabel;
  return Navigator.of(context, rootNavigator: useRootNavigator).push<T>(
    AetherSheetRoute<T>(
      scrimColor: scrim,
      isDark: isDark,
      reduceMotion: reduceMotion,
      dismissible: isDismissible,
      label: resolvedLabel,
      enterDuration: const Duration(milliseconds: 240),
      exitDuration: const Duration(milliseconds: 165),
      capturedTheme: theme,
      capturedInput: input,
      capturedLab: lab,
      settings: routeSettings,
      sheetBuilder: (ctx, animation, scrimFactor, close) =>
          MobileActionSheetFrame(
            progressListenable: animation,
            progressValue: () {
              final t = animation.value.clamp(0.0, 1.0);
              if (reduceMotion) return t;
              return animation.status == AnimationStatus.reverse
                  ? 1.0 - Curves.easeInCubic.transform(1.0 - t)
                  : Curves.easeOutQuint.transform(t);
            },
            onClose: close,
            scrimFactor: scrimFactor,
            config: ActionSheetConfig(
              title: title,
              message: message,
              items: items,
              cancelLabel: cancelLabel,
              onCancel: onCancel,
              showCancel: showCancel,
              dismissible: isDismissible,
            ),
          ),
    ),
  );
}
