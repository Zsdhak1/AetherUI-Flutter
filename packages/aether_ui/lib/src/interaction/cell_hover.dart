import 'package:flutter/widgets.dart';

import 'hover_indicator.dart';

/// One viewport-local indicator, independent of recycled children.
class CellHover extends StatefulWidget {
  /// Creates an [CellHover].
  const CellHover({
    super.key,
    required this.child,
    required this.count,
    required this.stride,
    this.columns = 1,
    this.scroll,
    this.enabled,
    this.selected,
    this.tone,
    this.inset = 2,
    this.controller,
    this.leaveDelay = Duration.zero,
    this.hideOnSelected = false,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    this.alpha = 0.08,
    this.lightAlpha,
    this.darkAlpha,
    this.showFill = true,
  });

  /// The child widget below this widget in the tree.
  final Widget child;

  /// The count configuration.
  final int count, columns;

  /// The stride configuration.
  final double stride, inset, alpha;

  /// The light alpha configuration.
  final double? lightAlpha, darkAlpha;

  /// The scroll configuration.
  final ScrollController? scroll;

  /// Callback invoked for tone.
  final AetherHoverTone Function(int)? tone;

  /// Callback invoked for enabled.
  final bool Function(int)? enabled;

  /// Callback invoked for selected.
  final bool Function(int)? selected;

  /// Optional controller managing this widget.
  final AetherHoverIndicatorController? controller;

  /// The leave delay configuration.
  final Duration leaveDelay;

  /// Whether hide on selected is enabled.
  final bool hideOnSelected, showFill;

  /// Corner radius geometry.
  final BorderRadius borderRadius;
  @override
  State<CellHover> createState() => _Cells();
}

class _Cells extends State<CellHover> {
  AetherHoverIndicatorController? _owned;
  AetherHoverIndicatorController get hover =>
      widget.controller ??
      (_owned ??= AetherHoverIndicatorController(
        leaveDelay: widget.leaveDelay,
        hideOnSelected: widget.hideOnSelected,
      ));
  Offset? pointer;
  @override
  void initState() {
    super.initState();
    widget.scroll?.addListener(update);
  }

  @override
  void didUpdateWidget(CellHover old) {
    super.didUpdateWidget(old);
    if (old.scroll != widget.scroll) {
      old.scroll?.removeListener(update);
      widget.scroll?.addListener(update);
    }
    if (old.controller != widget.controller && widget.controller != null) {
      _owned?.dispose();
      _owned = null;
    }
    if (pointer != null) _afterLayout();
  }

  void _afterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) update();
    });
  }

  @override
  void dispose() {
    widget.scroll?.removeListener(update);
    _owned?.dispose();
    super.dispose();
  }

  void update() {
    final p = pointer;
    if (p == null) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null ||
        !box.hasSize ||
        box.size.isEmpty ||
        widget.columns <= 0 ||
        widget.stride <= 0) {
      return;
    }
    hover.pointerEnter();
    final width = box.size.width / widget.columns;
    if (width <= 0) return;
    final scroll = widget.scroll;
    final dy =
        scroll != null &&
            scroll.positions.length == 1 &&
            scroll.position.hasPixels
        ? scroll.offset
        : 0.0;
    final row = ((p.dy + dy) / widget.stride).floor();
    final col = (p.dx / width).floor();
    if (row < 0 || col < 0 || col >= widget.columns) {
      hover.emptySpace();
      return;
    }
    final i = row * widget.columns + col;
    if (i < 0 || i >= widget.count || widget.enabled?.call(i) == false) {
      hover.emptySpace();
      return;
    }
    hover.hover(
      i,
      Rect.fromLTWH(
        col * width,
        row * widget.stride - dy,
        width,
        widget.stride,
      ).deflate(widget.inset),
      tone: widget.tone?.call(i) ?? AetherHoverTone.standard,
      selected: widget.selected?.call(i) ?? false,
    );
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (e) {
      pointer = e.localPosition;
      update();
    },
    onHover: (e) {
      pointer = e.localPosition;
      // The theme switches from touch to mouse on this same event.
      if (hover.hoverSuppressed) {
        _afterLayout();
      } else {
        update();
      }
    },
    onExit: (_) {
      pointer = null;
      hover.pointerExit();
    },
    child: ClipRect(
      child: Stack(
        children: [
          Positioned.fill(
            child: AetherHoverIndicatorLayer(
              controller: hover,
              borderRadius: widget.borderRadius,
              alpha: widget.showFill ? widget.alpha : 0.0,
              lightAlpha: widget.showFill ? widget.lightAlpha : 0.0,
              darkAlpha: widget.showFill ? widget.darkAlpha : 0.0,
            ),
          ),
          widget.child,
        ],
      ),
    ),
  );
}
