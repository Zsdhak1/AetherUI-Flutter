import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '_internal/bottom_sheet_frame.dart';
import '_internal/mobile_primitives.dart';
import '_internal/sheet_route.dart';

class AetherBottomSheet extends StatefulWidget {
  const AetherBottomSheet({
    super.key,
    required this.trigger,
    required this.child,
    this.controller,
    this.sheetController,
    this.header,
    this.footer,
    this.initialDetent = AetherSheetDetent.half,
    this.detentRatios,
    this.onDetentChanged,
    this.modal = true,
    this.dismissible = true,
    this.nestedScroll = true,
  });
  final AetherTriggerBuilder trigger;
  final Widget child;
  final Widget? header, footer;
  final AetherOverlayController? controller;
  final AetherSheetController? sheetController;
  final AetherSheetDetent initialDetent;
  final AetherSheetDetentRatios? detentRatios;
  final ValueChanged<AetherSheetDetent>? onDetentChanged;
  final bool modal, dismissible, nestedScroll;
  @override
  State<AetherBottomSheet> createState() => _AetherBottomSheetState();
}

class _AetherBottomSheetState extends State<AetherBottomSheet> {
  final _scrim = ValueNotifier<double>(1.0);
  @override
  void dispose() {
    _scrim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AetherOverlayAnchor(
    controller: widget.controller,
    modal: widget.modal,
    layer: AetherOverlayLayer.dialog,
    dismissible: widget.dismissible,
    dismissOnOutsideClick: widget.modal && widget.dismissible,
    scrimFactor: widget.modal ? _scrim : null,
    transitionDurations: const (
      enter: Duration(milliseconds: 280),
      exit: Duration(milliseconds: 200),
    ),
    transitionCurves: const (
      enter: Curves.easeOutQuint,
      exit: Curves.easeInCubic,
    ),
    builder: (context, _, size, c) => MobileBottomSheetFrame(
      progressListenable: c.progress,
      progressValue: () => c.progress.value,
      onClose: ([_]) => c.close(),
      config: BottomSheetConfig(
        child: widget.child,
        header: widget.header,
        footer: widget.footer,
        sheetController: widget.sheetController,
        initialDetent: widget.initialDetent,
        detentRatios: widget.detentRatios,
        onDetentChanged: widget.onDetentChanged,
        dismissible: widget.dismissible,
        nestedScroll: widget.nestedScroll,
      ),
      scrimFactor: widget.modal ? _scrim : null,
    ),
    childBuilder: (context, handle) => widget.trigger(context, handle.open),
  );
}

/// Inline non-modal persistent bottom sheet suitable for placing inside a
/// [Stack] over a canvas without blocking background pointer interaction.
class AetherPersistentBottomSheet extends StatefulWidget {
  const AetherPersistentBottomSheet({
    super.key,
    required this.visible,
    required this.child,
    this.header,
    this.footer,
    this.controller,
    this.initialDetent = AetherSheetDetent.half,
    this.detentRatios,
    this.onDetentChanged,
    this.onDismissed,
    this.dismissible = true,
    this.nestedScroll = true,
  });

  final bool visible, dismissible, nestedScroll;
  final Widget child;
  final Widget? header, footer;
  final AetherSheetController? controller;
  final AetherSheetDetent initialDetent;
  final AetherSheetDetentRatios? detentRatios;
  final ValueChanged<AetherSheetDetent>? onDetentChanged;
  final VoidCallback? onDismissed;

  @override
  State<AetherPersistentBottomSheet> createState() =>
      _AetherPersistentBottomSheetState();
}

class _AetherPersistentBottomSheetState
    extends State<AetherPersistentBottomSheet> {
  late final AetherSpringController _open = mobileSpring(
    widget.visible ? 1.0 : 0.0,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _open.reduceMotion = AetherTheme.motionOf(context).reduceMotion;
  }

  @override
  void didUpdateWidget(AetherPersistentBottomSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) {
      _open.animateTo(widget.visible ? 1.0 : 0.0);
    }
  }

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _open,
    builder: (context, _) {
      if (!widget.visible && _open.value <= 0.002 && !_open.isAnimating) {
        return const SizedBox.shrink();
      }
      return IgnorePointer(
        ignoring: !widget.visible,
        child: MobileBottomSheetFrame(
          progressListenable: _open,
          progressValue: () => _open.value,
          onClose: ([_]) {
            _open.animateTo(0.0);
            widget.onDismissed?.call();
          },
          config: BottomSheetConfig(
            child: widget.child,
            header: widget.header,
            footer: widget.footer,
            sheetController: widget.controller,
            initialDetent: widget.initialDetent,
            detentRatios: widget.detentRatios,
            onDetentChanged: widget.onDetentChanged,
            dismissible: widget.dismissible,
            nestedScroll: widget.nestedScroll,
          ),
        ),
      );
    },
  );
}

/// Imperatively presents a modal [AetherBottomSheet] integrated with [Navigator]
/// so Android system back dismisses it naturally.
Future<T?> showAetherBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Widget? header,
  Widget? footer,
  AetherSheetController? sheetController,
  AetherSheetDetent initialDetent = AetherSheetDetent.half,
  AetherSheetDetentRatios? detentRatios,
  ValueChanged<AetherSheetDetent>? onDetentChanged,
  bool isDismissible = true,
  bool nestedScroll = true,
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
      enterDuration: const Duration(milliseconds: 280),
      exitDuration: const Duration(milliseconds: 200),
      capturedTheme: theme,
      capturedInput: input,
      capturedLab: lab,
      settings: routeSettings,
      sheetBuilder: (ctx, animation, scrimFactor, close) =>
          MobileBottomSheetFrame(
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
            config: BottomSheetConfig(
              child: Builder(builder: builder),
              header: header,
              footer: footer,
              sheetController: sheetController,
              initialDetent: initialDetent,
              detentRatios: detentRatios,
              onDetentChanged: onDetentChanged,
              dismissible: isDismissible,
              nestedScroll: nestedScroll,
            ),
          ),
    ),
  );
}
