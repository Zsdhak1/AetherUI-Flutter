import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';

enum AetherSidePanelEdge { left, right }

/// Exposes live spring progress (`0..1`) and current width of an
/// [AetherSidePanel] so adjacent canvases can translate on the GPU without
/// triggering layout during open/close animations.
class AetherSidePanelController extends ChangeNotifier
    implements ValueListenable<double> {
  AetherSidePanelController({
    double initialValue = 0,
    double initialWidth = 300,
  }) : _value = initialValue,
       _width = initialWidth;

  double _value;
  double _width;
  bool _animating = false;
  bool _disposed = false;
  bool _notifyQueued = false;

  @override
  double get value => _value;
  double get width => _width;
  bool get isAnimating => _animating;

  void _sync(
    double value,
    double width,
    bool animating, {
    bool deferNotify = false,
  }) {
    if (_disposed) return;
    if (_value == value && _width == width && _animating == animating) return;
    _value = value;
    _width = width;
    _animating = animating;
    if (!deferNotify) {
      notifyListeners();
    } else if (!_notifyQueued) {
      _notifyQueued = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _notifyQueued = false;
        if (!_disposed) notifyListeners();
      });
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Non-modal inspector / side panel that slides in and out with
/// [AetherMotionTokens.sheetSmooth] without dimming or blocking the canvas.
class AetherSidePanel extends StatefulWidget {
  const AetherSidePanel({
    super.key,
    required this.open,
    required this.child,
    this.width = 300,
    this.edge = AetherSidePanelEdge.right,
    this.floating = false,
    this.margin = const EdgeInsets.all(12),
    this.elevation = 2,
    this.maintainState = false,
    this.surfaceColor,
    this.controller,
    this.resizable = false,
    this.minWidth = 220,
    this.maxWidth = 480,
    this.onWidthChanged,
    this.minContentHeight = 60,
    this.slideOnly = false,
  }) : assert(width > 0 && minWidth > 0 && maxWidth >= minWidth),
       assert(minContentHeight >= 0);
  final bool open, floating, maintainState, resizable, slideOnly;
  final Widget child;
  final double width, minWidth, maxWidth, minContentHeight;
  final AetherSidePanelEdge edge;
  final EdgeInsetsGeometry margin;
  final int elevation;
  final Color? surfaceColor;
  final AetherSidePanelController? controller;
  final ValueChanged<double>? onWidthChanged;

  @override
  State<AetherSidePanel> createState() => _SidePanelState();
}

class _SidePanelState extends State<AetherSidePanel> {
  late final _spring = AetherSpringController(
    value: widget.open ? 1.0 : 0.0,
    spec: AetherMotionTokens.sheetSmooth,
  );
  late double _currentWidth = widget.resizable
      ? widget.width.clamp(widget.minWidth, widget.maxWidth)
      : widget.width;
  bool _resizeHover = false;
  bool _resizing = false;
  bool _deferSync = false;

  void _syncController({bool deferNotify = false}) {
    widget.controller?._sync(
      _spring.value,
      _currentWidth,
      _spring.isAnimating,
      deferNotify: deferNotify || _deferSync,
    );
  }

  @override
  void initState() {
    super.initState();
    _deferSync = true;
    try {
      _spring.addListener(_onTick);
      _syncController(deferNotify: true);
    } finally {
      _deferSync = false;
    }
  }

  void _onTick() {
    _syncController();
    if (!_deferSync && !_spring.isAnimating && mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _deferSync = true;
    try {
      _spring.reduceMotion = AetherTheme.motionOf(context).reduceMotion;
    } finally {
      _deferSync = false;
    }
  }

  @override
  void didUpdateWidget(AetherSidePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _deferSync = true;
    try {
      if (widget.width != oldWidget.width ||
          widget.resizable != oldWidget.resizable ||
          widget.minWidth != oldWidget.minWidth ||
          widget.maxWidth != oldWidget.maxWidth) {
        _currentWidth = widget.resizable
            ? widget.width.clamp(widget.minWidth, widget.maxWidth)
            : widget.width;
        _syncController(deferNotify: true);
      }
      if (widget.controller != oldWidget.controller) {
        _syncController(deferNotify: true);
      }
      if (widget.open != oldWidget.open) {
        _spring.animateTo(widget.open ? 1.0 : 0.0);
      }
    } finally {
      _deferSync = false;
    }
  }

  @override
  void dispose() {
    _spring
      ..removeListener(_onTick)
      ..dispose();
    super.dispose();
  }

  Widget _withResizeHandle(
    BuildContext context,
    Widget content,
    bool right,
    AetherColorPalette c,
  ) {
    if (!widget.resizable || !widget.open) return content;
    final sign = right ? -1.0 : 1.0;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        content,
        Positioned(
          left: right ? 0 : null,
          right: right ? null : 0,
          top: 0,
          bottom: 0,
          width: 8,
          child: MouseRegion(
            cursor: SystemMouseCursors.resizeColumn,
            onEnter: (_) => setState(() => _resizeHover = true),
            onExit: (_) => setState(() => _resizeHover = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onDoubleTap: () {
                final reset = widget.width.clamp(
                  widget.minWidth,
                  widget.maxWidth,
                );
                if (reset != _currentWidth) {
                  setState(() => _currentWidth = reset);
                  _syncController();
                  widget.onWidthChanged?.call(reset);
                }
              },
              onHorizontalDragStart: (_) => setState(() => _resizing = true),
              onHorizontalDragEnd: (_) => setState(() => _resizing = false),
              onHorizontalDragCancel: () => setState(() => _resizing = false),
              onHorizontalDragUpdate: (d) {
                final next = (_currentWidth + sign * d.delta.dx).clamp(
                  widget.minWidth,
                  widget.maxWidth,
                );
                if (next != _currentWidth) {
                  setState(() => _currentWidth = next);
                  _syncController();
                  widget.onWidthChanged?.call(next);
                }
              },
              child: Align(
                alignment: right ? Alignment.centerLeft : Alignment.centerRight,
                child: AnimatedContainer(
                  duration: AetherTheme.motionOf(context).reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 120),
                  width: 2,
                  color: _resizeHover || _resizing
                      ? c.primary
                      : Colors.transparent,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    final line = AetherTheme.layoutOf(context).hairline;
    final dark = c.scheme.brightness == Brightness.dark;
    final right = widget.edge == AetherSidePanelEdge.right;
    final lab = AetherSurfaceLab.maybeOf(context);
    final settledClosed =
        !widget.open && !_spring.isAnimating && _spring.value <= 0.001;
    final guardedChild = LayoutBuilder(
      builder: (_, box) => box.maxHeight < widget.minContentHeight
          ? const SizedBox.shrink()
          : widget.child,
    );
    if (settledClosed) {
      if (!widget.maintainState) return const SizedBox.shrink();
      return Offstage(
        offstage: true,
        child: ExcludeFocus(
          child: ExcludeSemantics(
            child: SizedBox(width: _currentWidth, child: guardedChild),
          ),
        ),
      );
    }

    final sign = right ? 1.0 : -1.0;

    if (widget.floating) {
      final radius = BorderRadius.circular(shapes.lg);
      final fill =
          widget.surfaceColor ??
          (dark ? c.surfaceContainerHigh : c.surfaceContainerLowest);
      final margin = widget.margin.resolve(Directionality.of(context));
      final slideDistance =
          _currentWidth + (right ? margin.right : margin.left);
      final panelBody = SizedBox(
        width: _currentWidth,
        child: RepaintBoundary(
          child: AetherSurfaceBox(
            lab: lab,
            borderRadius: radius,
            fill: fill,
            borderColor: c.outlineVariant,
            borderWidth: line,
            elevation: widget.elevation,
            height: 1.5,
            child: ClipRRect(
              borderRadius: radius,
              child: _withResizeHandle(context, guardedChild, right, c),
            ),
          ),
        ),
      );
      final interactive = !widget.open
          ? IgnorePointer(
              child: ExcludeFocus(child: ExcludeSemantics(child: panelBody)),
            )
          : panelBody;
      return Padding(
        padding: margin,
        child: ListenableBuilder(
          listenable: _spring,
          child: interactive,
          builder: (_, child) => Opacity(
            opacity: (_spring.value / 0.25).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(sign * slideDistance * (1 - _spring.value), 0),
              child: child,
            ),
          ),
        ),
      );
    }

    final fill = widget.surfaceColor ?? c.surfaceContainerLow;
    final dockedBody = RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          border: Border(
            left: right
                ? BorderSide(color: c.outlineVariant, width: line)
                : BorderSide.none,
            right: right
                ? BorderSide.none
                : BorderSide(color: c.outlineVariant, width: line),
          ),
        ),
        child: _withResizeHandle(context, guardedChild, right, c),
      ),
    );
    final gated = !widget.open
        ? IgnorePointer(
            child: ExcludeFocus(child: ExcludeSemantics(child: dockedBody)),
          )
        : dockedBody;
    if (widget.slideOnly) {
      return SizedBox(
        width: _currentWidth,
        child: ClipRect(
          child: ListenableBuilder(
            listenable: _spring,
            child: gated,
            builder: (_, child) => Transform.translate(
              offset: Offset(sign * _currentWidth * (1 - _spring.value), 0),
              child: child,
            ),
          ),
        ),
      );
    }
    return ListenableBuilder(
      listenable: _spring,
      child: gated,
      builder: (_, child) {
        final t = _spring.value.clamp(0.0, 1.0);
        return SizedBox(
          width: _currentWidth * t,
          child: ClipRect(
            child: OverflowBox(
              alignment: right ? Alignment.centerLeft : Alignment.centerRight,
              minWidth: _currentWidth,
              maxWidth: _currentWidth,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Zero-relayout GPU-composited workbench split that slides [panel] over
/// [canvas] using [Transform.translate] so complex canvases never relayout
/// during panel open/close spring animations.
class AetherWorkspaceSplit extends StatefulWidget {
  const AetherWorkspaceSplit({
    super.key,
    required this.canvas,
    required this.panel,
    required this.panelOpen,
    this.panelWidth = 300,
    this.edge = AetherSidePanelEdge.right,
    this.floating = false,
    this.resizable = false,
    this.minPanelWidth = 220,
    this.maxPanelWidth = 480,
    this.onPanelWidthChanged,
    this.controller,
    this.canvasShiftFactor = 0.0,
    this.margin = const EdgeInsets.all(12),
    this.elevation = 2,
    this.maintainState = false,
    this.minContentHeight = 60,
    this.surfaceColor,
  }) : assert(canvasShiftFactor >= 0 && canvasShiftFactor <= 1);

  final Widget canvas, panel;
  final bool panelOpen, floating, resizable, maintainState;
  final double panelWidth,
      minPanelWidth,
      maxPanelWidth,
      canvasShiftFactor,
      minContentHeight;
  final AetherSidePanelEdge edge;
  final ValueChanged<double>? onPanelWidthChanged;
  final AetherSidePanelController? controller;
  final EdgeInsetsGeometry margin;
  final int elevation;
  final Color? surfaceColor;

  @override
  State<AetherWorkspaceSplit> createState() => _WorkspaceSplitState();
}

class _WorkspaceSplitState extends State<AetherWorkspaceSplit> {
  late final _local = AetherSidePanelController(
    initialValue: widget.panelOpen ? 1.0 : 0.0,
    initialWidth: widget.resizable
        ? widget.panelWidth.clamp(widget.minPanelWidth, widget.maxPanelWidth)
        : widget.panelWidth,
  );
  AetherSidePanelController get _ctrl => widget.controller ?? _local;

  @override
  void dispose() {
    _local.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final right = widget.edge == AetherSidePanelEdge.right;
    final canvasBoundary = RepaintBoundary(child: widget.canvas);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.canvasShiftFactor > 0)
          ListenableBuilder(
            listenable: _ctrl,
            child: canvasBoundary,
            builder: (_, child) => Transform.translate(
              offset: Offset(
                (right ? -1 : 1) *
                    _ctrl.width *
                    _ctrl.value *
                    widget.canvasShiftFactor,
                0,
              ),
              child: child,
            ),
          )
        else
          canvasBoundary,
        Align(
          alignment: right ? Alignment.centerRight : Alignment.centerLeft,
          child: AetherSidePanel(
            open: widget.panelOpen,
            width: widget.panelWidth,
            edge: widget.edge,
            floating: widget.floating,
            slideOnly: !widget.floating,
            resizable: widget.resizable,
            minWidth: widget.minPanelWidth,
            maxWidth: widget.maxPanelWidth,
            onWidthChanged: widget.onPanelWidthChanged,
            controller: _ctrl,
            margin: widget.margin,
            elevation: widget.elevation,
            maintainState: widget.maintainState,
            minContentHeight: widget.minContentHeight,
            surfaceColor: widget.surfaceColor,
            child: widget.panel,
          ),
        ),
      ],
    );
  }
}
