import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'window.dart';

bool _rectNear(Rect a, Rect b) =>
    (a.left - b.left).abs() < .25 &&
    (a.top - b.top).abs() < .25 &&
    (a.right - b.right).abs() < .25 &&
    (a.bottom - b.bottom).abs() < .25;

class _InteractiveEntry {
  _InteractiveEntry(this.context, {required this.maximizeButton});
  final BuildContext context;
  bool maximizeButton;
}

/// Declarative window hit-region collector for frameless/immersive desktop
/// layouts (e.g. floating toolbars without a full opaque title bar).
/// Automatically accounts for [Transform.scale], real view DPR, animations
/// via [repaints], and route transitions via [ModalRoute.isCurrent].
class AetherWindowHitScope extends StatefulWidget {
  const AetherWindowHitScope({
    super.key,
    required this.child,
    required this.onHitRegionsChanged,
    this.titleBarHeight = 0,
    this.repaints,
    this.enabled = true,
  }) : assert(titleBarHeight >= 0);

  final Widget child;
  final AetherHitRegionsCallback onHitRegionsChanged;
  final double titleBarHeight;
  final Listenable? repaints;
  final bool enabled;

  static AetherWindowHitScopeState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<AetherWindowHitScopeState>();

  @override
  State<AetherWindowHitScope> createState() => AetherWindowHitScopeState();
}

class AetherWindowHitScopeState extends State<AetherWindowHitScope>
    with WidgetsBindingObserver {
  static final _activeScopes = <AetherWindowHitScopeState>[];
  final _interactive = <_InteractiveEntry>{};
  final _dragAreas = <BuildContext>{};
  bool _pending = false;
  bool _routeCurrent = true;
  bool _hadRegions = false;
  double? _lastHeight;
  Rect? _lastMax;
  List<Rect>? _lastRects;
  double? _lastDpr;

  void _syncStack(bool isActive) {
    if (isActive) {
      if (!_activeScopes.contains(this)) {
        _activeScopes.add(this);
      }
    } else {
      _activeScopes.remove(this);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.repaints?.addListener(markNeedsReport);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncRoute();
  }

  @override
  void didUpdateWidget(AetherWindowHitScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repaints != widget.repaints) {
      oldWidget.repaints?.removeListener(markNeedsReport);
      widget.repaints?.addListener(markNeedsReport);
    }
    if (oldWidget.enabled != widget.enabled ||
        oldWidget.titleBarHeight != widget.titleBarHeight ||
        oldWidget.onHitRegionsChanged != widget.onHitRegionsChanged) {
      _lastRects = null;
      _syncStack(widget.enabled && _routeCurrent);
      markNeedsReport();
    }
  }

  @override
  void didChangeMetrics() => markNeedsReport();

  @override
  void dispose() {
    _activeScopes.remove(this);
    if (_activeScopes.isNotEmpty) {
      final top = _activeScopes.last;
      top._lastRects = null;
      top.markNeedsReport();
    } else if (_lastRects != null) {
      widget.onHitRegionsChanged(0, Rect.zero, const [], _lastDpr ?? 1.0);
    }
    WidgetsBinding.instance.removeObserver(this);
    widget.repaints?.removeListener(markNeedsReport);
    _interactive.clear();
    _dragAreas.clear();
    super.dispose();
  }

  void _syncRoute() {
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (current != _routeCurrent) {
      _routeCurrent = current;
      _lastRects = null;
    }
    _syncStack(widget.enabled && current);
    markNeedsReport();
  }

  void _registerInteractive(_InteractiveEntry entry) {
    _interactive.add(entry);
    markNeedsReport();
  }

  void _unregisterInteractive(_InteractiveEntry entry) {
    if (_interactive.remove(entry)) markNeedsReport();
  }

  void _registerDragArea(BuildContext ctx) {
    _dragAreas.add(ctx);
    markNeedsReport();
  }

  void _unregisterDragArea(BuildContext ctx) {
    if (_dragAreas.remove(ctx)) markNeedsReport();
  }

  /// Request a post-frame recomputation of window hit regions.
  void markNeedsReport() {
    if (_pending || !mounted) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      _report();
    });
  }

  bool _same(double height, Rect max, List<Rect> rects, double dpr) {
    final prev = _lastRects;
    if (prev == null ||
        _lastHeight == null ||
        _lastMax == null ||
        _lastDpr == null) {
      return false;
    }
    if ((_lastHeight! - height).abs() >= .25 ||
        (_lastDpr! - dpr).abs() >= .001 ||
        !_rectNear(_lastMax!, max) ||
        prev.length != rects.length) {
      return false;
    }
    for (var i = 0; i < rects.length; i++) {
      if (!_rectNear(prev[i], rects[i])) return false;
    }
    return true;
  }

  void _emit(double height, Rect max, List<Rect> rects, double dpr) {
    if (_same(height, max, rects, dpr)) return;
    _lastHeight = height;
    _lastMax = max;
    _lastRects = rects;
    _lastDpr = dpr;
    _hadRegions = height > 0 || rects.isNotEmpty || max != Rect.zero;
    widget.onHitRegionsChanged(height, max, rects, dpr);
  }

  void _report() {
    if (!mounted) return;
    final dpr = View.of(context).devicePixelRatio;
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    _routeCurrent = current;
    final active = widget.enabled && current;
    _syncStack(active);
    if (!active) {
      if (_activeScopes.isEmpty && _hadRegions) {
        _emit(0, Rect.zero, const [], dpr);
      } else {
        _hadRegions = false;
        _lastRects = null;
      }
      return;
    }
    if (_activeScopes.isNotEmpty && _activeScopes.last != this) {
      _hadRegions = false;
      _lastRects = null;
      return;
    }
    double scaleY = 1.0;
    final scopeBox = context.findRenderObject() as RenderBox?;
    if (scopeBox != null && scopeBox.hasSize) {
      final transformed = MatrixUtils.transformRect(
        scopeBox.getTransformTo(null),
        Offset.zero & scopeBox.size,
      );
      if (scopeBox.size.height > 0) {
        scaleY = transformed.height / scopeBox.size.height;
      }
    }
    double effectiveHeight = widget.titleBarHeight * scaleY;
    for (final ctx in _dragAreas) {
      if (!ctx.mounted) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      effectiveHeight = math.max(effectiveHeight, rect.bottom);
    }
    final rects = <Rect>[];
    Rect maxRect = Rect.zero;
    for (final entry in _interactive) {
      if (!entry.context.mounted) continue;
      final box = entry.context.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      if (entry.maximizeButton) maxRect = rect;
      rects.add(rect);
    }
    _emit(effectiveHeight, maxRect, rects, dpr);
  }

  @override
  Widget build(BuildContext context) {
    _syncRoute();
    return widget.child;
  }
}

/// Marks a descendant widget as interactive inside [AetherWindowHitScope] so
/// Win32 caption hit-testing forwards clicks/hovers to Flutter.
class AetherWindowInteractive extends StatefulWidget {
  const AetherWindowInteractive({
    super.key,
    required this.child,
    this.maximizeButton = false,
    this.enabled = true,
    this.repaints,
  });

  const AetherWindowInteractive.maximizeButton({
    super.key,
    required this.child,
    this.enabled = true,
    this.repaints,
  }) : maximizeButton = true;

  final Widget child;
  final bool maximizeButton, enabled;
  final Listenable? repaints;

  @override
  State<AetherWindowInteractive> createState() =>
      _AetherWindowInteractiveState();
}

class _AetherWindowInteractiveState extends State<AetherWindowInteractive> {
  AetherWindowHitScopeState? _scope;
  late final _entry = _InteractiveEntry(
    context,
    maximizeButton: widget.maximizeButton,
  );

  void _notify() => _scope?.markNeedsReport();

  @override
  void initState() {
    super.initState();
    widget.repaints?.addListener(_notify);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = AetherWindowHitScope.maybeOf(context);
    if (next != _scope) {
      _scope?._unregisterInteractive(_entry);
      _scope = next;
    }
    _sync();
  }

  @override
  void didUpdateWidget(AetherWindowInteractive oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repaints != widget.repaints) {
      oldWidget.repaints?.removeListener(_notify);
      widget.repaints?.addListener(_notify);
    }
    _entry.maximizeButton = widget.maximizeButton;
    _sync();
  }

  void _sync() {
    if (widget.enabled) {
      _scope?._registerInteractive(_entry);
    } else {
      _scope?._unregisterInteractive(_entry);
    }
  }

  @override
  void dispose() {
    widget.repaints?.removeListener(_notify);
    _scope?._unregisterInteractive(_entry);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          _scope?.markNeedsReport();
          return false;
        },
        child: SizeChangedLayoutNotifier(child: widget.child),
      );
}

/// Declares an immersive window drag/double-click-maximize region inside
/// [AetherWindowHitScope]. Interactive descendants placed inside [child]
/// continue to receive pointer events normally.
class AetherWindowDragArea extends StatefulWidget {
  const AetherWindowDragArea({
    super.key,
    required this.child,
    this.onStartDrag,
    this.onToggleMaximize,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onStartDrag, onToggleMaximize;
  final bool enabled;

  @override
  State<AetherWindowDragArea> createState() => _AetherWindowDragAreaState();
}

class _AetherWindowDragAreaState extends State<AetherWindowDragArea> {
  AetherWindowHitScopeState? _scope;
  Offset? _origin;
  int? _pointer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = AetherWindowHitScope.maybeOf(context);
    if (next != _scope) {
      _scope?._unregisterDragArea(context);
      _scope = next;
    }
    _sync();
  }

  @override
  void didUpdateWidget(AetherWindowDragArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.enabled) {
      _scope?._registerDragArea(context);
    } else {
      _scope?._unregisterDragArea(context);
    }
  }

  @override
  void dispose() {
    _scope?._unregisterDragArea(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          _scope?.markNeedsReport();
          return false;
        },
        child: SizeChangedLayoutNotifier(
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              if (widget.enabled)
                Positioned.fill(
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) {
                      if (e.buttons == 1) {
                        _origin = e.position;
                        _pointer = e.pointer;
                      }
                    },
                    onPointerMove: (e) {
                      if (e.pointer == _pointer &&
                          _origin != null &&
                          (e.position - _origin!).distance >= 4) {
                        _origin = null;
                        widget.onStartDrag?.call();
                      }
                    },
                    onPointerCancel: (_) => _origin = null,
                    onPointerUp: (_) => _origin = null,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onDoubleTap: widget.onToggleMaximize,
                    ),
                  ),
                ),
              widget.child,
            ],
          ),
        ),
      );
}
