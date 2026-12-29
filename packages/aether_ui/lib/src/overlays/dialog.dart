import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '../core/motion_effects.dart';
import '_internal/dialog_route.dart';
import '_internal/overlay_primitives.dart';
import 'overlay_host.dart';

class _DialogIconBadge extends StatefulWidget {
  const _DialogIconBadge({required this.icon, required this.tone});

  final AetherIconName icon;
  final AetherTone tone;

  @override
  State<_DialogIconBadge> createState() => _DialogIconBadgeState();
}

class _DialogIconBadgeState extends State<_DialogIconBadge> {
  final _scale = AetherSpringController(
    value: 0.58,
    spec: overlaySpringSpec(650, .52),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    _scale.reduceMotion = reduce;
    if (!_started) {
      _started = true;
      if (reduce) {
        _scale.snapTo(1.0);
      } else {
        _scale.animateTo(1.0);
      }
    }
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AetherTheme.colorsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    final ink = widget.tone.resolve(colors);
    return ListenableBuilder(
      listenable: _scale,
      builder: (_, child) =>
          Transform.scale(scale: math.max(0.0, _scale.value), child: child),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: ink.container,
          borderRadius: BorderRadius.circular(shapes.md),
        ),
        alignment: Alignment.center,
        child: AetherIcon(widget.icon, size: 18, color: ink.onContainer),
      ),
    );
  }
}

Widget buildOverlayDialogSurface({
  required BuildContext context,
  required double width,
  required double progress,
  required double travel,
  required Widget body,
  Widget? header,
  Widget? footer,
  bool destructive = false,
  EdgeInsetsGeometry padding = const EdgeInsets.all(24),
  BorderRadius? borderRadius,
  bool showDragHandle = false,
  bool bottomSafeArea = false,
  double? maxHeight,
}) {
  final theme = AetherTheme.of(context);
  final dark = theme.brightness == Brightness.dark;
  final lab = AetherSurfaceLab.maybeOf(context);
  final radius =
      borderRadius ?? BorderRadius.circular(theme.shapes.lgIncreased);
  final scroll = SingleChildScrollView(
    padding: padding,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (header != null)
          DefaultTextStyle(
            style: Theme.of(context).textTheme.titleLarge!,
            child: header,
          ),
        body,
        ?footer,
      ],
    ),
  );
  final content = Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (showDragHandle)
        SizedBox(
          height: 18,
          width: double.infinity,
          child: Center(
            child: Container(
              margin: const EdgeInsets.only(top: 6),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colors.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      Flexible(
        child: bottomSafeArea ? SafeArea(top: false, child: scroll) : scroll,
      ),
    ],
  );
  final inner = destructive
      ? Stack(
          children: [
            Positioned(
              top: 1,
              left: 3,
              right: 3,
              height: 54,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        theme.colors.danger.withValues(
                          alpha: dark ? 0.14 : 0.08,
                        ),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: (theme.shapes.lgIncreased * 0.55).roundToDouble(),
              right: (theme.shapes.lgIncreased * 0.55).roundToDouble(),
              height: 2,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colors.danger.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
            ),
            content,
          ],
        )
      : content;
  final box = SizedBox(
    width: width,
    child: AetherSurfaceBox(
      lab: lab,
      borderRadius: radius,
      fill: theme.colors.surfaceContainerHigh,
      borderColor: destructive
          ? theme.colors.danger.withValues(alpha: dark ? 0.45 : 0.35)
          : null,
      borderWidth: destructive ? theme.layout.hairline : 0,
      elevation: 4,
      height: 2.0,
      travel: travel,
      child: inner,
    ),
  );
  return maxHeight == null
      ? box
      : ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: box,
        );
}

class AetherDialog extends StatefulWidget {
  const AetherDialog({
    super.key,
    required this.trigger,
    required this.body,
    this.header,
    this.footer,
    this.controller,
    this.width = 420,
    this.acceptText = 'OK',
    this.cancelText = 'Cancel',
    this.acceptLoading = false,
    this.destructive = false,
    this.dismissOnOutsideClick,
    this.onAccept,
    this.onCancel,
    this.icon,
    this.subtitle,
    this.tone = AetherTone.primary,
    this.showCloseButton = false,
  });
  final AetherTriggerBuilder trigger;
  final Widget body;
  final Widget? header, footer;
  final double width;
  final String acceptText, cancelText;
  final String? subtitle;
  final AetherIconName? icon;
  final AetherTone tone;
  final bool destructive, acceptLoading, showCloseButton;
  final bool? dismissOnOutsideClick;
  final FutureOr<void> Function()? onAccept;
  final VoidCallback? onCancel;
  final AetherOverlayController? controller;

  @override
  State<AetherDialog> createState() => _AetherDialogState();
}

class _AetherDialogState extends State<AetherDialog> {
  final _local = AetherOverlayController();
  static const _enterScaleCurve = AetherOutBackCurve(1.08);

  @override
  Widget build(BuildContext context) {
    final handle = widget.controller ?? _local;
    final effectiveTone = widget.destructive ? AetherTone.danger : widget.tone;
    return AetherOverlayAnchor(
      controller: handle,
      modal: true,
      layer: AetherOverlayLayer.dialog,
      dismissOnOutsideClick:
          widget.dismissOnOutsideClick ?? !widget.destructive,
      onDismissBlocked: handle.shake,
      shakeStyle: AetherShakeStyle.dialog,
      transitionDurations: const (
        enter: Duration(milliseconds: 240),
        exit: Duration(milliseconds: 120),
      ),
      transitionCurves: const (enter: Curves.linear, exit: Curves.linear),
      childBuilder: (context, h) => widget.trigger(context, h.open),
      builder: (context, rect, size, c) {
        final owner = overlayAnchorOf(c)!;
        Widget? resolvedHeader = widget.header;
        if (widget.icon != null ||
            widget.subtitle != null ||
            widget.showCloseButton) {
          resolvedHeader = Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: 12,
            children: [
              if (widget.icon != null)
                _DialogIconBadge(icon: widget.icon!, tone: effectiveTone),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    ?widget.header,
                    if (widget.subtitle != null)
                      Text(
                        widget.subtitle!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AetherTheme.colorsOf(context).onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.showCloseButton)
                AetherIconButton(
                  icon: AetherIcons.close,
                  semanticLabel: 'Close',
                  size: AetherControlSize.small,
                  variant: AetherIconButtonVariant.standard,
                  onPressed: c.close,
                ),
            ],
          );
        }
        return SafeArea(
          minimum: const EdgeInsets.all(16),
          child: Padding(
            padding: MediaQuery.viewInsetsOf(context),
            child: Center(
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  owner.width,
                  owner.shakeListenable,
                ]),
                builder: (_, child) {
                  final raw = owner.width.value.clamp(0.0, 1.0);
                  final closing = owner.isClosing;
                  final double opacity, scale, riseY;
                  if (owner.width.reduceMotion) {
                    opacity = closing ? 0.0 : 1.0;
                    scale = 1.0;
                    riseY = 0.0;
                  } else if (closing) {
                    final e = 1.0 - Curves.easeInCubic.transform(1.0 - raw);
                    opacity = e;
                    scale = 0.94 + 0.06 * e;
                    riseY = 0.0;
                  } else {
                    opacity = Curves.easeOutCubic.transform(
                      (raw * 240.0 / 150.0).clamp(0.0, 1.0),
                    );
                    scale = 0.90 + 0.10 * _enterScaleCurve.transform(raw);
                    riseY =
                        12.0 *
                        (1.0 -
                            Curves.easeOutCubic.transform(
                              (raw * 240.0 / 220.0).clamp(0.0, 1.0),
                            ));
                  }
                  return Transform.translate(
                    offset: Offset(owner.shakeOffset, riseY),
                    child: Opacity(
                      opacity: opacity.clamp(0.0, 1.0),
                      child: Transform.scale(scale: scale, child: child),
                    ),
                  );
                },
                child: Semantics(
                  scopesRoute: true,
                  explicitChildNodes: true,
                  child: ListenableBuilder(
                    listenable: owner.width,
                    builder: (ctx, _) => buildOverlayDialogSurface(
                      context: ctx,
                      width: widget.width,
                      progress: owner.width.value,
                      travel: owner.width.value - 1,
                      header: resolvedHeader,
                      body: widget.body,
                      destructive: widget.destructive,
                      footer:
                          widget.footer ??
                          OverlayActions(
                            c,
                            widget.destructive,
                            widget.acceptLoading,
                            widget.acceptText,
                            widget.cancelText,
                            widget.onAccept,
                            widget.onCancel,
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
  }
}

Future<T?> showAetherDialog<T>({
  required BuildContext context,
  WidgetBuilder? builder,
  Widget? header,
  Widget? body,
  Widget? footer,
  double width = 420,
  EdgeInsetsGeometry? padding,
  bool adaptToBottomSheet = false,
  bool destructive = false,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  String? barrierLabel,
}) {
  assert((builder == null) != (body == null), 'Provide either builder or body');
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
    AetherDialogRoute<T>(
      contentBuilder: builder ?? (_) => body!,
      width: width,
      padding: padding,
      adaptToBottomSheet: adaptToBottomSheet,
      destructive: destructive,
      header: header,
      footer: footer,
      scrimColor: scrim,
      isDark: isDark,
      reduceMotion: reduceMotion,
      dismissible: barrierDismissible,
      label: resolvedLabel,
      capturedTheme: theme,
      capturedInput: input,
      capturedLab: lab,
      settings: routeSettings,
    ),
  );
}

/// Imperative confirmation dialog returning `true` when confirmed, `false`
/// when cancelled, or `null` when dismissed via barrier/Escape.
Future<bool?> showAetherConfirmDialog({
  required BuildContext context,
  required String title,
  String? message,
  Widget? body,
  String confirmText = 'Confirm',
  String cancelText = 'Cancel',
  bool destructive = false,
  bool adaptToBottomSheet = false,
  bool? barrierDismissible,
  double width = 420,
  FutureOr<void> Function()? onConfirm,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
}) {
  assert(message != null || body != null, 'Provide message or body');
  return showAetherDialog<bool>(
    context: context,
    width: width,
    adaptToBottomSheet: adaptToBottomSheet,
    destructive: destructive,
    header: Text(title),
    barrierDismissible: barrierDismissible ?? !destructive,
    useRootNavigator: useRootNavigator,
    routeSettings: routeSettings,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (message != null)
          Text(message, style: Theme.of(ctx).textTheme.bodyMedium),
        ?body,
        _ConfirmDialogActions(
          confirmText: confirmText,
          cancelText: cancelText,
          destructive: destructive,
          onConfirm: onConfirm,
        ),
      ],
    ),
  );
}

class _ConfirmDialogActions extends StatefulWidget {
  const _ConfirmDialogActions({
    required this.confirmText,
    required this.cancelText,
    required this.destructive,
    this.onConfirm,
  });

  final String confirmText, cancelText;
  final bool destructive;
  final FutureOr<void> Function()? onConfirm;

  @override
  State<_ConfirmDialogActions> createState() => _ConfirmDialogActionsState();
}

class _ConfirmDialogActionsState extends State<_ConfirmDialogActions> {
  bool _waiting = false;

  Future<void> _submit() async {
    if (_waiting) return;
    setState(() => _waiting = true);
    try {
      await widget.onConfirm?.call();
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    alignment: WrapAlignment.end,
    children: [
      AetherButton(
        label: widget.cancelText,
        variant: AetherButtonVariant.text,
        tone: AetherTone.neutral,
        onPressed: _waiting ? null : () => Navigator.of(context).pop(false),
      ),
      AetherButton(
        label: widget.confirmText,
        tone: widget.destructive ? AetherTone.danger : AetherTone.primary,
        loading: _waiting,
        onPressed: _waiting ? null : _submit,
      ),
    ],
  );
}
