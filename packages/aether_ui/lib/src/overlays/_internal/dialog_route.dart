import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../../surface_lab.dart';
import '../../core/motion_effects.dart';
import '../dialog.dart' show buildOverlayDialogSurface;

class AetherDialogRoute<T> extends PopupRoute<T> {
  AetherDialogRoute({
    required this.contentBuilder,
    required this.width,
    required this.padding,
    required this.adaptToBottomSheet,
    required this.destructive,
    required this.header,
    required this.footer,
    required this.scrimColor,
    required this.isDark,
    required this.reduceMotion,
    required this.dismissible,
    required this.label,
    required this.capturedTheme,
    required this.capturedInput,
    required this.capturedLab,
    super.settings,
  });

  final WidgetBuilder contentBuilder;
  final double width;
  final EdgeInsetsGeometry? padding;
  final bool adaptToBottomSheet, destructive;
  final Widget? header, footer;
  final Color scrimColor;
  final bool isDark, reduceMotion, dismissible;
  final String label;
  final AetherThemeData? capturedTheme;
  final AetherInputModalityController? capturedInput;
  final AetherSurfaceLab? capturedLab;

  static const _enterScaleCurve = AetherOutBackCurve(1.08);

  @override
  Color? get barrierColor => scrimColor.withValues(alpha: isDark ? .46 : .32);

  @override
  bool get barrierDismissible => dismissible;

  @override
  String? get barrierLabel => label;

  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 240);

  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 120);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final content = Builder(builder: contentBuilder);
    Widget dialog = AnimatedBuilder(
      animation: animation,
      child: content,
      builder: (ctx, child) {
        final t = animation.value.clamp(0.0, 1.0);
        final reverse = animation.status == AnimationStatus.reverse;
        final screen = MediaQuery.sizeOf(ctx);
        final isCompact = screen.width < 600;
        final viewInsets = MediaQuery.viewInsetsOf(ctx);
        final effectivePadding = padding ?? EdgeInsets.all(isCompact ? 16 : 24);
        if (adaptToBottomSheet && isCompact) {
          final sheetTheme = AetherTheme.maybeOf(ctx) ?? capturedTheme;
          final corner = sheetTheme?.shapes.lgIncreased ?? 20.0;
          final slideP = reduceMotion
              ? (reverse ? 0.0 : 1.0)
              : reverse
              ? 1.0 - Curves.easeInCubic.transform(1.0 - t)
              : Curves.easeOutQuint.transform(t);
          final maxH = math.max(
            120.0,
            screen.height -
                MediaQuery.paddingOf(ctx).top -
                viewInsets.bottom -
                24,
          );
          return Padding(
            padding: EdgeInsets.only(bottom: viewInsets.bottom),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionalTranslation(
                translation: Offset(0, 1 - slideP),
                child: Opacity(
                  opacity: math.min(1.0, slideP * 2.2).clamp(0.0, 1.0),
                  child: Semantics(
                    scopesRoute: true,
                    explicitChildNodes: true,
                    child: Material(
                      type: MaterialType.transparency,
                      child: buildOverlayDialogSurface(
                        context: ctx,
                        width: screen.width,
                        progress: slideP,
                        travel: slideP - 1,
                        padding: effectivePadding,
                        destructive: destructive,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(corner),
                        ),
                        showDragHandle: true,
                        bottomSafeArea: true,
                        maxHeight: maxH,
                        header: header,
                        body: child!,
                        footer: footer,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        final double opacity, scale, riseY, surfaceP;
        if (reduceMotion) {
          opacity = reverse ? 0.0 : 1.0;
          scale = 1.0;
          riseY = 0.0;
          surfaceP = opacity;
        } else if (reverse) {
          final e = 1.0 - Curves.easeInCubic.transform(1.0 - t);
          opacity = e;
          scale = 0.94 + 0.06 * e;
          riseY = 0.0;
          surfaceP = e;
        } else {
          opacity = Curves.easeOutCubic.transform(
            (t * 240.0 / 150.0).clamp(0.0, 1.0),
          );
          scale = 0.90 + 0.10 * _enterScaleCurve.transform(t);
          riseY =
              12.0 *
              (1.0 -
                  Curves.easeOutCubic.transform(
                    (t * 240.0 / 220.0).clamp(0.0, 1.0),
                  ));
          surfaceP = t;
        }
        final outerMargin = isCompact ? 12.0 : 16.0;
        final effectiveWidth = math.min(
          width,
          math.max(0.0, screen.width - outerMargin * 2),
        );
        return SafeArea(
          minimum: EdgeInsets.all(outerMargin),
          child: Padding(
            padding: viewInsets,
            child: Center(
              child: Transform.translate(
                offset: Offset(0, riseY),
                child: Opacity(
                  opacity: opacity.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: scale,
                    child: Semantics(
                      scopesRoute: true,
                      explicitChildNodes: true,
                      child: Material(
                        type: MaterialType.transparency,
                        child: buildOverlayDialogSurface(
                          context: ctx,
                          width: effectiveWidth,
                          progress: surfaceP,
                          travel: surfaceP - 1,
                          padding: effectivePadding,
                          destructive: destructive,
                          header: header,
                          body: child!,
                          footer: footer,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    if (!AetherOverlayHost.hasHost(context)) {
      dialog = AetherOverlayHost(child: dialog);
    }
    final lab = capturedLab;
    if (lab != null && AetherSurfaceLab.maybeOf(context) != lab) {
      dialog = AetherSurfaceLab(
        finish: lab.finish,
        lighting: lab.lighting,
        restDistance: lab.restDistance,
        depth: lab.depth,
        tactile: lab.tactile,
        enabled: lab.enabled,
        pageLight: lab.pageLight,
        preview: lab.preview,
        child: dialog,
      );
    }
    final theme = capturedTheme;
    if (theme != null && AetherTheme.maybeOf(context) != theme) {
      dialog = AetherTheme(
        data: theme,
        inputController: capturedInput,
        child: dialog,
      );
    }
    return dialog;
  }
}

/// Imperatively presents a modal dialog sharing [AetherDialog]'s surface,
