import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../core/motion_effects.dart';
import '_internal/overlay_primitives.dart';

/// Place once under the route's Overlay, above all anchors.
class AetherOverlayHost extends StatefulWidget {
  const AetherOverlayHost({
    super.key,
    required this.child,
    this.toastAlignTop = false,
    this.toastAlignRight = true,
    this.toastAlignCenter = false,
    this.toastAdaptToMobile = false,
    this.toastExtraMargin,
  });
  final Widget child;
  final bool toastAlignTop,
      toastAlignRight,
      toastAlignCenter,
      toastAdaptToMobile;
  final EdgeInsetsGeometry? toastExtraMargin;
  static bool hasHost(BuildContext context) =>
      context.findAncestorStateOfType<_Host>() != null;
  @override
  State<AetherOverlayHost> createState() => _Host();
}

class _Host extends State<AetherOverlayHost> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(escape);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(escape);
    super.dispose();
  }

  KeyEventResult escape(KeyEvent event) {
    if ((ModalRoute.of(context)?.isCurrent ?? true) &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      final top = active;
      if (top != null) {
        if (top.widget.dismissible) {
          top._dismissByUser();
        }
        return KeyEventResult.handled;
      }
      final passiveTips = [
        for (final e in entries)
          if (e.widget.passive && !e.isToast) e,
      ];
      if (passiveTips.isNotEmpty) {
        for (final tip in passiveTips) {
          tip.close();
        }
        return KeyEventResult.ignored;
      }
    }
    return KeyEventResult.ignored;
  }

  final entries = <OverlayAnchorState>[];
  void insert(OverlayAnchorState entry) {
    entries.remove(entry);
    // Portal.show raises an existing portal without remounting its subtree.
    final higher = entries
        .where((e) => e.widget.layer.z > entry.widget.layer.z)
        .toList();
    entries.insert(entries.length - higher.length, entry);
    entry.portal.show();
    for (final e in higher) {
      e.portal.show();
    }
  }

  OverlayAnchorState? get active =>
      entries.reversed.where((e) => !e.widget.passive).firstOrNull;
  @override
  Widget build(BuildContext context) => AetherToastManager(
    alignTop: widget.toastAlignTop,
    alignRight: widget.toastAlignRight,
    alignCenter: widget.toastAlignCenter,
    adaptToMobile: widget.toastAdaptToMobile,
    extraMargin: widget.toastExtraMargin,
    child: widget.child,
  );
}

class AetherOverlayController {
  OverlayAnchorState? _owner;
  AetherSpringController get progress => _owner!.width;
  bool get isOpen => _owner?.isOpen ?? false;
  void open() => _owner?.open();

  /// Show at the attached trigger.
  void popupFrom() => open();

  /// Global coordinates, for a context menu.
  void openAt(Offset position) => _owner?.open(position);
  void close() => _owner?.close();
  void toggle() => isOpen ? close() : open();
  void shake() => _owner?.triggerShake();
}

typedef AetherOverlayBuilder = Widget Function(
  BuildContext context,
  Rect anchor,
  Size viewport,
  AetherOverlayController controller,
);

/// The builder receives the anchor and viewport in the route overlay's space.
class AetherOverlayAnchor extends StatefulWidget {
  const AetherOverlayAnchor({
    super.key,
    this.child,
    this.childBuilder,
    required this.layer,
    required this.builder,
    this.controller,
    this.dismissOnOutsideClick = true,
    this.dismissible = true,
    this.onDismissBlocked,
    this.onCancel,
    this.scrimFactor,
    this.modal = false,
    this.passive = false,
    this.onChanged,
    this.kind,
    this.transitionDurations,
    this.transitionCurves,
    this.closeTimeout,
    this.morphEnabled = true,
    this.shakeStyle,
    this.springTimeScale = 1,
    this.motion,
    this.enabled = true,
  }) : assert((child == null) != (childBuilder == null));
  final Widget? child;
  final Widget Function(
    BuildContext context,
    AetherOverlayController controller,
  )?
  childBuilder;
  final AetherOverlayLayer layer;
  final AetherOverlayBuilder builder;
  final AetherOverlayController? controller;
  final bool dismissOnOutsideClick, dismissible, modal, passive, enabled;
  final bool morphEnabled;
  final VoidCallback? onDismissBlocked, onCancel;
  final ValueListenable<double>? scrimFactor;
  final ValueChanged<bool>? onChanged;
  final AetherPopupKind? kind;
  final ({Duration enter, Duration exit})? transitionDurations;
  final ({Curve enter, Curve exit})? transitionCurves;
  final Duration? closeTimeout;
  final AetherShakeStyle? shakeStyle;
  final AetherSpringPair? motion;

  /// Stretch spring time for inspection, keeping the original damping ratio.
  final double springTimeScale;
  @override
  State<AetherOverlayAnchor> createState() => OverlayAnchorState();
}

class OverlayAnchorState extends State<AetherOverlayAnchor>
    with SingleTickerProviderStateMixin {
  AnimationController? timed;
  Timer? _closeTimer;
  AetherShakeController? _keyShake;
  final portal = OverlayPortalController();
  final local = AetherOverlayController();
  AetherOverlayController get control => widget.controller ?? local;
  final scope = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  final width = AetherSpringController(), height = AetherSpringController();
  final shake = AetherSpringController(spec: overlaySpringSpec(950, .24));
  double get shakeOffset => _keyShake?.value ?? shake.value;
  Listenable get shakeListenable => _keyShake ?? shake;
  bool get isClosing => closing;
  void triggerShake() {
    if (_keyShake != null) {
      _keyShake!.trigger();
    } else {
      shake.kick(360);
    }
  }

  FocusNode? previous;
  Offset? point;
  _Host? _host;
  bool closing = false;
  // Menus relinquish input when dismissal starts. Modal overlays still own
  // their barrier and focus until their exit transition has completed.
  bool get isDropdown =>
      !widget.modal &&
      !widget.passive &&
      widget.dismissOnOutsideClick &&
      (widget.kind == AetherPopupKind.menu ||
          widget.kind == AetherPopupKind.expandingMenu ||
          widget.kind == AetherPopupKind.comboBox);
  bool get isOpen => portal.isShowing && !(closing && isDropdown);
  // Toast slots own their enter and exit transitions and never take focus.
  bool get isToast =>
      widget.layer == AetherOverlayLayer.toast && widget.passive;
  @override
  void initState() {
    super.initState();
    if (widget.shakeStyle != null) {
      _keyShake = AetherShakeController(style: widget.shakeStyle!);
    }
    bind();
    width.addListener(finish);
    height.addListener(finish);
  }

  void bind() {
    assert(control._owner == null, 'Use a separate controller per anchor');
    control._owner = this;
  }

  @override
  void didUpdateWidget(AetherOverlayAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      (oldWidget.controller ?? local)._owner = null;
      bind();
    }
    if (widget.shakeStyle != oldWidget.shakeStyle) {
      _keyShake?.dispose();
      _keyShake = widget.shakeStyle == null
          ? null
          : AetherShakeController(style: widget.shakeStyle!);
      _keyShake?.reduceMotion = width.reduceMotion;
    }
    if (!widget.enabled && portal.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.enabled) close();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextHost = context.findAncestorStateOfType<_Host>();
    if (nextHost != _host) {
      _host?.entries.remove(this);
      _host = nextHost;
    }
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    for (final s in [width, height, shake]) {
      s.reduceMotion = reduce;
    }
    _keyShake?.reduceMotion = reduce;
  }

  void drive(bool enter) {
    final durations = widget.transitionDurations;
    timed?.stop();
    if (!widget.morphEnabled && durations == null) {
      final v = enter ? 1.0 : 0.0;
      width.snapTo(v);
      height.snapTo(v);
      return;
    }
    if (durations != null && !width.reduceMotion) {
      final duration = enter ? durations.enter : durations.exit;
      if (duration <= Duration.zero) {
        final v = enter ? 1.0 : 0.0;
        width.snapTo(v);
        height.snapTo(v);
        return;
      }
      final clock = timed ??= AnimationController(vsync: this)
        ..addListener(() {
          final value = timed!.value;
          width.snapTo(value);
          height.snapTo(value);
        });
      clock.value = width.value.clamp(0, 1);
      final curve = enter
          ? (widget.transitionCurves?.enter ?? Curves.easeOutCubic)
          : (widget.transitionCurves?.exit ?? Curves.easeInCubic);
      unawaited(
        clock.animateTo(enter ? 1 : 0, duration: duration, curve: curve),
      );
      return;
    }
    final kind = widget.kind;
    final spec = enter ? widget.motion?.enter : widget.motion?.exit;
    final pair = spec == null ? kind?.springs(enter) : (spec, spec);
    AetherSpringSpec scaled(AetherSpringSpec s) {
      final scale = widget.springTimeScale.clamp(.25, 5.0);
      return scale == 1
          ? s
          : overlaySpringSpec(s.stiffness / (scale * scale), s.dampingRatio);
    }

    width.updateSpec(scaled(pair?.$1 ?? AetherMotionTokens.dialogEnter));
    height.updateSpec(scaled(pair?.$2 ?? AetherMotionTokens.dialogEnter));
    width.animateTo(enter ? 1 : 0);
    height.animateTo(enter ? 1 : 0);
  }

  void open([Offset? position]) {
    if (!widget.enabled || (portal.isShowing && !closing)) return;
    _closeTimer?.cancel();
    _closeTimer = null;
    if (closing) setState(() => closing = false);
    final overlay =
        Overlay.maybeOf(context)?.context.findRenderObject() as RenderBox?;
    point = position == null || overlay == null
        ? null
        : overlay.globalToLocal(position);
    previous = FocusManager.instance.primaryFocus;
    final overlayHost = _host;
    if (overlayHost != null) {
      overlayHost.insert(this);
    } else {
      portal.show();
    }
    if (isToast) return;
    drive(true);
    widget.onChanged?.call(true);
    if (!widget.passive &&
        (overlayHost == null || overlayHost.active == this)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            (overlayHost == null || overlayHost.active == this) &&
            !closing &&
            !scope.hasFocus) {
          scope.requestFocus();
        }
      });
    }
  }

  void _dismissByUser() {
    if (!portal.isShowing || closing || !widget.dismissible) return;
    close();
    widget.onCancel?.call();
  }

  void close() {
    if (!portal.isShowing || closing) return;
    _closeTimer?.cancel();
    _closeTimer = null;
    if (isToast) {
      _host?.entries.remove(this);
      portal.hide();
      return;
    }
    setState(() => closing = true);
    drive(false);
    final timeout = widget.closeTimeout;
    if (timeout != null &&
        timeout > Duration.zero &&
        widget.morphEnabled &&
        !width.reduceMotion) {
      _closeTimer = Timer(timeout, _finalizeClose);
    }
    finish();
    if (isDropdown) releaseInput();
  }

  void _finalizeClose() {
    if (!mounted || !closing) return;
    _closeTimer?.cancel();
    _closeTimer = null;
    timed?.stop();
    width.snapTo(0);
    height.snapTo(0);
    closing = false;
    portal.hide();
    if (!isDropdown) releaseInput();
  }

  void releaseInput() {
    final overlayHost = _host;
    final restore = overlayHost == null
        ? !widget.passive
        : overlayHost.active == this;
    overlayHost?.entries.remove(this);
    if (restore) {
      final node = previous;
      if (node != null && node.context != null && node.canRequestFocus) {
        node.requestFocus();
      } else {
        overlayHost?.active?.scope.requestFocus();
      }
    }
    widget.onChanged?.call(false);
  }

  void finish() {
    if (!closing ||
        width.target != 0 ||
        height.target != 0 ||
        width.isAnimating ||
        height.isAnimating) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !closing || width.isAnimating || height.isAnimating) {
        return;
      }
      _finalizeClose();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _closeTimer?.cancel();
    _host?.entries.remove(this);
    control._owner = null;
    timed?.dispose();
    scope.dispose();
    width.dispose();
    height.dispose();
    shake.dispose();
    _keyShake?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OverlayPortal.overlayChildLayoutBuilder(
    controller: portal,
    child: widget.childBuilder?.call(context, control) ?? widget.child!,
    overlayChildBuilder: (context, info) {
      final rect = point == null
          ? MatrixUtils.transformRect(
              info.childPaintTransform,
              Offset.zero & info.childSize,
            )
          : point! & Size.zero;
      final content = widget.builder(context, rect, info.overlaySize, control);
      if (widget.passive) {
        return isToast ? content : IgnorePointer(child: content);
      }
      final input = AetherTheme.inputOf(context);
      final theme = AetherTheme.of(context);
      final scrim = theme.colors.scrim;
      final baseScrim = theme.brightness == Brightness.dark ? 0.46 : 0.32;
      final canDismissOutside =
          widget.dismissible && widget.dismissOnOutsideClick;
      final scrimListenable = widget.scrimFactor == null
          ? width
          : Listenable.merge([width, widget.scrimFactor!]);
      final overlay = FocusScope(
        node: scope,

        // Clip the barrier and sliding panels together at the overlay bounds.
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (isDropdown) ...[
                // Observe outside downs without taking the gesture away from
                // the destination. The trigger itself only dismisses this menu.
                Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (_) => _dismissByUser(),
                ),
                if (!rect.isEmpty)
                  Positioned.fromRect(
                    rect: rect,
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (_) => _dismissByUser(),
                    ),
                  ),
              ] else if (widget.modal || canDismissOutside) ...[
                ListenableBuilder(
                  listenable: scrimListenable,
                  builder: (_, _) => ModalBarrier(
                    color: widget.modal
                        ? scrim.withValues(
                            alpha:
                                baseScrim *
                                width.value.clamp(0.0, 1.0) *
                                (widget.scrimFactor?.value ?? 1.0).clamp(
                                  0.0,
                                  1.0,
                                ),
                          )
                        : null,
                    dismissible: canDismissOutside,
                    onDismiss: _dismissByUser,
                  ),
                ),
                if (widget.modal &&
                    !canDismissOutside &&
                    widget.onDismissBlocked != null)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: widget.onDismissBlocked,
                    ),
                  ),
              ],
              Listener(
                onPointerDown: input.handlePointer,
                onPointerHover: input.handlePointer,
                onPointerMove: input.handlePointer,
                onPointerSignal: input.handlePointer,
                child: AbsorbPointer(
                  absorbing: closing && !isDropdown,
                  child: Material(
                    type: MaterialType.transparency,
                    child: content,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      if (!isDropdown) return overlay;
      return IgnorePointer(
        ignoring: closing,
        child: ExcludeFocus(
          excluding: closing,
          child: ExcludeSemantics(excluding: closing, child: overlay),
        ),
      );
    },
  );
}

OverlayAnchorState? overlayAnchorOf(AetherOverlayController controller) =>
    controller._owner;
