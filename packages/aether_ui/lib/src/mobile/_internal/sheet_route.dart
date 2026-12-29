import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../../surface_lab.dart';

class BottomSheetConfig {
  const BottomSheetConfig({
    required this.child,
    this.header,
    this.footer,
    this.sheetController,
    required this.initialDetent,
    this.detentRatios,
    this.onDetentChanged,
    required this.dismissible,
    required this.nestedScroll,
  });
  final Widget child;
  final Widget? header, footer;
  final AetherSheetController? sheetController;
  final AetherSheetDetent initialDetent;
  final AetherSheetDetentRatios? detentRatios;
  final ValueChanged<AetherSheetDetent>? onDetentChanged;
  final bool dismissible, nestedScroll;
}

class ActionSheetConfig {
  const ActionSheetConfig({
    this.title,
    this.message,
    required this.items,
    required this.cancelLabel,
    this.onCancel,
    required this.showCancel,
    this.dismissible = true,
  });
  final String? title, message;
  final List<AetherActionSheetItem> items;
  final String cancelLabel;
  final VoidCallback? onCancel;
  final bool showCancel, dismissible;
}

class AetherSheetRoute<T> extends PopupRoute<T> {
  AetherSheetRoute({
    required this.sheetBuilder,
    required this.scrimColor,
    required this.isDark,
    required this.reduceMotion,
    required this.dismissible,
    required this.label,
    required this.enterDuration,
    required this.exitDuration,
    required this.capturedTheme,
    required this.capturedInput,
    required this.capturedLab,
    super.settings,
  });

  final Widget Function(
    BuildContext context,
    Animation<double> animation,
    ValueNotifier<double> scrimFactor,
    void Function([Object? result]) close,
  )
  sheetBuilder;
  final Color scrimColor;
  final bool isDark, reduceMotion, dismissible;
  final String label;
  final Duration enterDuration, exitDuration;
  final AetherThemeData? capturedTheme;
  final AetherInputModalityController? capturedInput;
  final AetherSurfaceLab? capturedLab;

  final _scrim = ValueNotifier<double>(1.0);
  bool _popped = false;

  void _close([Object? result]) {
    if (_popped) return;
    _popped = true;
    final typed = result is T ? result : null;
    if (isCurrent) {
      navigator?.pop<T>(typed);
    } else if (isActive) {
      navigator?.removeRoute(this);
    }
  }

  @override
  bool didPop(T? result) {
    _popped = true;
    return super.didPop(result);
  }

  @override
  void dispose() {
    _scrim.dispose();
    super.dispose();
  }

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => dismissible;

  @override
  String? get barrierLabel => label;

  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : enterDuration;

  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : exitDuration;

  @override
  Widget buildModalBarrier() {
    final baseAlpha = isDark ? 0.46 : 0.32;
    return ListenableBuilder(
      listenable: Listenable.merge([animation!, _scrim]),
      builder: (_, _) {
        final t = animation!.value.clamp(0.0, 1.0);
        final curveT = reduceMotion
            ? t
            : animation!.status == AnimationStatus.reverse
            ? 1.0 - Curves.easeInCubic.transform(1.0 - t)
            : Curves.easeOutQuint.transform(t);
        return ModalBarrier(
          color: scrimColor.withValues(
            alpha: baseAlpha * curveT * _scrim.value.clamp(0.0, 1.0),
          ),
          dismissible: dismissible,
          onDismiss: _close,
          semanticsLabel: barrierLabel,
        );
      },
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    Widget page = PopScope(
      canPop: dismissible,
      child: sheetBuilder(context, animation, _scrim, _close),
    );
    if (!AetherOverlayHost.hasHost(context)) {
      page = AetherOverlayHost(child: page);
    }
    final lab = capturedLab;
    if (lab != null && AetherSurfaceLab.maybeOf(context) != lab) {
      page = AetherSurfaceLab(
        finish: lab.finish,
        lighting: lab.lighting,
        restDistance: lab.restDistance,
        depth: lab.depth,
        tactile: lab.tactile,
        enabled: lab.enabled,
        pageLight: lab.pageLight,
        preview: lab.preview,
        child: page,
      );
    }
    final theme = capturedTheme;
    if (theme != null && AetherTheme.maybeOf(context) != theme) {
      page = AetherTheme(
        data: theme,
        inputController: capturedInput,
        child: page,
      );
    }
    return page;
  }
}
