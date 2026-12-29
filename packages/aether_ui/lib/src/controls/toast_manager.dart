import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '_internal/control_primitives.dart';
import '_internal/toast_painter.dart';
import 'toast_banner.dart';

class _Notice {
  _Notice(
    this.message,
    this.title,
    this.tone,
    this.duration,
    this.actionLabel,
    this.onAction,
    this.dedupeKey,
  );
  String message;
  String? title;
  AetherFeedbackTone tone;
  Duration duration;
  String? actionLabel;
  VoidCallback? onAction;
  final String? dedupeKey;
  int repeatCount = 1;
  int revision = 0;
  bool closing = false;
}

/// FIFO. Waiting notices start their timeout only when mounted.
class AetherToastQueue extends ChangeNotifier {
  AetherToastQueue({this.maxVisible = 4}) : assert(maxVisible > 0);
  final int maxVisible;
  final _items = <_Notice>[];
  int get length => _items.length;
  int get visibleCount => math.min(maxVisible, length);
  VoidCallback show(
    String message, {
    String? title,
    AetherFeedbackTone tone = AetherFeedbackTone.info,
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
    String? dedupeKey,
  }) {
    if (dedupeKey != null && dedupeKey.isNotEmpty) {
      for (final existing in _items) {
        if (!existing.closing && existing.dedupeKey == dedupeKey) {
          existing
            ..message = message
            ..title = title
            ..tone = tone
            ..duration = duration
            ..actionLabel = actionLabel
            ..onAction = onAction
            ..repeatCount += 1
            ..revision += 1;
          notifyListeners();
          return () => _dismiss(existing);
        }
      }
    }
    final item = _Notice(
      message,
      title,
      tone,
      duration,
      actionLabel,
      onAction,
      dedupeKey,
    );
    _items.add(item);
    notifyListeners();
    return () => _dismiss(item);
  }

  void _dismiss(_Notice item) {
    final i = _items.indexOf(item);
    if (i < 0 || item.closing) return;
    if (i >= maxVisible) {
      _items.removeAt(i);
    } else {
      item.closing = true;
    }
    notifyListeners();
  }

  void dismissAll() {
    if (length > maxVisible) _items.removeRange(maxVisible, length);
    for (final item in _items) {
      item.closing = true;
    }
    notifyListeners();
  }

  void _remove(_Notice item) {
    if (_items.remove(item)) notifyListeners();
  }

  @override
  void dispose() {
    _items.clear();
    super.dispose();
  }
}

/// Installed automatically by AetherOverlayHost.
class AetherToastManager extends StatefulWidget {
  const AetherToastManager({
    super.key,
    required this.child,
    this.queue,
    this.alignTop = false,
    this.alignRight = true,
    this.alignCenter = false,
    this.adaptToMobile = false,
    this.extraMargin,
    this.stackSpacing = 10.0,
    this.maxWidth = 380.0,
    this.margin = 16.0,
  });
  final Widget child;
  final AetherToastQueue? queue;
  final bool alignTop, alignRight, alignCenter, adaptToMobile;
  final EdgeInsetsGeometry? extraMargin;
  final double stackSpacing, maxWidth, margin;
  static AetherToastQueue of(BuildContext context) =>
      context.findAncestorStateOfType<_ManagerState>()!.queue;
  @override
  State<AetherToastManager> createState() => _ManagerState();
}

class _ManagerState extends State<AetherToastManager> {
  final local = AetherToastQueue();
  AetherToastQueue get queue => widget.queue ?? local;
  final handle = AetherOverlayController();
  final _heights = <_Notice, double>{};
  int _layoutRev = 0;

  @override
  void initState() {
    super.initState();
    queue.addListener(sync);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) sync();
    });
  }

  @override
  void didUpdateWidget(AetherToastManager old) {
    super.didUpdateWidget(old);
    if (old.queue != widget.queue) {
      (old.queue ?? local).removeListener(sync);
      queue.addListener(sync);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) sync();
      });
    }
    if (old.alignTop != widget.alignTop ||
        old.alignRight != widget.alignRight ||
        old.alignCenter != widget.alignCenter ||
        old.adaptToMobile != widget.adaptToMobile ||
        old.extraMargin != widget.extraMargin ||
        old.stackSpacing != widget.stackSpacing) {
      _layoutRev++;
    }
  }

  void sync() {
    if (queue.length > 0) {
      handle.open();
    } else {
      handle.close();
    }
    _heights.removeWhere((k, _) => !queue._items.contains(k));
  }

  void _reportHeight(_Notice item, double h) {
    final prev = _heights[item];
    if (prev != null && (prev - h).abs() < 0.5) return;
    _heights[item] = h;
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _layoutRev++);
      });
    }
  }

  double _targetYFor(
    int index,
    List<_Notice> visible,
    double areaHeight,
    bool alignTop,
  ) {
    var offset = 0.0;
    if (alignTop) {
      for (var i = 0; i < index; i++) {
        if (!visible[i].closing) {
          offset += (_heights[visible[i]] ?? 56.0) + widget.stackSpacing;
        }
      }
      return offset;
    }
    // Bottom-aligned: older items sit higher so closing a newer item shifts them down.
    for (var i = visible.length - 1; i > index; i--) {
      if (!visible[i].closing) {
        offset += (_heights[visible[i]] ?? 56.0) + widget.stackSpacing;
      }
    }
    final selfH = _heights[visible[index]] ?? 56.0;
    return math.max(0.0, areaHeight - offset - selfH);
  }

  @override
  void dispose() {
    queue.removeListener(sync);
    local.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact =
        AetherTheme.layoutOf(context).sizeClass ==
        AetherWindowSizeClass.compact;
    final effectiveTop = widget.alignTop || (widget.adaptToMobile && compact);
    final effectiveCenter =
        widget.alignCenter || (widget.adaptToMobile && compact);
    final align = effectiveTop
        ? (effectiveCenter
              ? Alignment.topCenter
              : (widget.alignRight ? Alignment.topRight : Alignment.topLeft))
        : (effectiveCenter
              ? Alignment.bottomCenter
              : (widget.alignRight
                    ? Alignment.bottomRight
                    : Alignment.bottomLeft));
    return AetherOverlayAnchor(
      layer: AetherOverlayLayer.toast,
      passive: true,
      controller: handle,
      builder: (ctx, _, _, _) {
        final extra =
            widget.extraMargin?.resolve(Directionality.of(ctx)) ??
            EdgeInsets.zero;
        return Padding(
          padding: MediaQuery.viewInsetsOf(ctx),
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(widget.margin) + extra,
              child: Align(
                alignment: align,
                child: Material(
                  type: MaterialType.transparency,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: widget.maxWidth),
                    child: LayoutBuilder(
                      builder: (_, constraints) {
                        final areaH = constraints.hasBoundedHeight
                            ? constraints.maxHeight
                            : 600.0;
                        return ListenableBuilder(
                          listenable: queue,
                          builder: (_, _) {
                            final visible = queue._items
                                .take(queue.maxVisible)
                                .toList();
                            if (visible.isEmpty) return const SizedBox.shrink();
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                for (final (i, item) in visible.indexed)
                                  _ToastSlot(
                                    key: ObjectKey(item),
                                    item: item,
                                    queue: queue,
                                    targetY: _targetYFor(
                                      i,
                                      visible,
                                      areaH,
                                      effectiveTop,
                                    ),
                                    enterDirection: effectiveTop ? -1 : 1,
                                    layoutRev: _layoutRev,
                                    onHeight: (h) => _reportHeight(item, h),
                                  ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

class _ToastSlot extends StatefulWidget {
  const _ToastSlot({
    super.key,
    required this.item,
    required this.queue,
    required this.targetY,
    required this.enterDirection,
    required this.layoutRev,
    required this.onHeight,
  });
  final _Notice item;
  final AetherToastQueue queue;
  final double targetY;
  final int enterDirection, layoutRev;
  final ValueChanged<double> onHeight;
  @override
  State<_ToastSlot> createState() => _ToastState();
}

class _ToastState extends State<_ToastSlot>
    with ControlSpringsMixin<_ToastSlot> {
  late final slide = spring(0.0);
  late final _ySpring = spring(widget.targetY)
    ..updateSpec(
      AetherSpringSpec.withStiffnessAndDampingRatio(
        stiffness: 520,
        dampingRatio: 0.78,
      ),
    );
  final _motionSync = ToastMotionSync();
  final _measureKey = GlobalKey();
  bool queued = false;
  bool _yInit = false;

  void close() => widget.queue._dismiss(widget.item);

  void finish() {
    if (!widget.item.closing ||
        slide.target != 0 ||
        slide.isAnimating ||
        queued) {
      return;
    }
    queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.queue._remove(widget.item);
    });
  }

  void _measure() {
    final box = _measureKey.currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      widget.onHeight(box.size.height);
    }
  }

  @override
  void initState() {
    super.initState();
    slide.addListener(finish);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measure();
    });
  }

  @override
  void didUpdateWidget(_ToastSlot old) {
    super.didUpdateWidget(old);
    if (old.item.revision != widget.item.revision ||
        old.layoutRev != widget.layoutRev) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _measure();
      });
    }
  }

  @override
  void dispose() {
    _motionSync.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.item;
    slide.drive(AetherMotionTokens.toast, !n.closing);
    if (!_yInit) {
      _yInit = true;
      _ySpring.snapTo(widget.targetY);
    } else if (reduced) {
      _ySpring.snapTo(widget.targetY);
    } else {
      _ySpring.animateTo(widget.targetY);
    }
    finish();

    final banner = KeyedSubtree(
      key: _measureKey,
      child: buildQueuedToastBanner(
        message: n.message,
        title: n.title,
        tone: n.tone,
        duration: n.duration,
        enterDirection: widget.enterDirection,
        motionSync: _motionSync,
        resetToken: n.revision,
        onClose: close,
        onSwipeDismiss: close,
        action: n.actionLabel == null
            ? null
            : AetherButton(
                label: n.actionLabel!,
                size: AetherControlSize.small,
                onPressed: () {
                  close();
                  n.onAction?.call();
                },
              ),
      ),
    );

    return ListenableBuilder(
      listenable: Listenable.merge([slide, _ySpring]),
      child: banner,
      builder: (_, child) {
        final openVal = reduced ? (n.closing ? 0.0 : 1.0) : slide.value;
        final openClamped = openVal.clamp(0.0, 1.0);
        final visualY = (1.0 - openVal) * (widget.enterDirection * 14.0);
        final visualScale = 0.94 + 0.06 * openVal;
        final opacity =
            (n.closing
                    ? math.pow(openClamped, 1.6).toDouble()
                    : math.min(1.0, openClamped * 1.25))
                .clamp(0.0, 1.0);
        final y = reduced ? widget.targetY : _ySpring.value;
        return Positioned(
          left: 0,
          right: 0,
          top: y,
          child: IgnorePointer(
            ignoring: n.closing,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Opacity(
                  opacity: opacity,
                  child: Transform.translate(
                    offset: Offset(0, visualY),
                    child: Transform.scale(scale: visualScale, child: child),
                  ),
                ),
                if (n.repeatCount > 1)
                  Positioned(
                    top: -6,
                    right: -4,
                    child: IgnorePointer(
                      child: ListenableBuilder(
                        listenable: _motionSync.notifier,
                        builder: (_, badge) => Opacity(
                          opacity: opacity,
                          child: Transform.translate(
                            offset: Offset(
                              _motionSync.swipeX,
                              visualY + _motionSync.hoverY,
                            ),
                            child: Transform.scale(
                              scale: visualScale,
                              child: badge,
                            ),
                          ),
                        ),
                        child: AetherBadge(
                          count: n.repeatCount,
                          tone: n.tone.asTone,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
