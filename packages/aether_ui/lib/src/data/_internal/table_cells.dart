import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../core/motion_effects.dart';

class _TimedRowStateLayer extends StatefulWidget {
  const _TimedRowStateLayer({
    required this.pressed,
    this.hovered = false,
    this.selected = false,
    required this.color,
    this.child,
  });
  final bool pressed, hovered, selected;
  final Color color;
  final Widget? child;
  @override
  State<_TimedRowStateLayer> createState() => _TimedRowStateLayerState();
}

class _TimedRowStateLayerState extends State<_TimedRowStateLayer> {
  final _opacity = AetherTimedScalar(0.0);
  bool _primed = false;

  void _sync() {
    final target = widget.pressed
        ? 0.12
        : (widget.hovered || widget.selected)
        ? 0.08
        : 0.0;
    if (!_primed) {
      _primed = true;
      _opacity.snapTo(target);
      return;
    }
    _opacity.animateTo(
      target,
      duration: Duration(milliseconds: widget.pressed ? 60 : 120),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _opacity.reduceMotion = AetherTheme.motionOf(context).reduceMotion;
    _sync();
  }

  @override
  void didUpdateWidget(_TimedRowStateLayer old) {
    super.didUpdateWidget(old);
    if (old.pressed != widget.pressed ||
        old.hovered != widget.hovered ||
        old.selected != widget.selected) {
      _sync();
    }
  }

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _TimedRowLayerPainter(_opacity, widget.color),
    child: widget.child,
  );
}

class _TimedRowLayerPainter extends CustomPainter {
  _TimedRowLayerPainter(this.opacity, this.color) : super(repaint: opacity);
  final AetherTimedScalar opacity;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final a = opacity.value.clamp(0.0, 0.16);
    if (a <= 0.0005 || color.a <= 0) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = color.withValues(alpha: color.a * a),
    );
  }

  @override
  bool shouldRepaint(_TimedRowLayerPainter old) =>
      old.color != color || old.opacity != opacity;
  @override
  bool? hitTest(Offset position) => false;
}

class TableSelectAllCell extends StatefulWidget {
  const TableSelectAllCell({
    super.key,
    required this.allSelected,
    required this.someSelected,
    required this.onTap,
  });
  final bool allSelected, someSelected;
  final VoidCallback onTap;
  @override
  State<TableSelectAllCell> createState() => TableSelectAllCellState();
}

class TableSelectAllCellState extends State<TableSelectAllCell> {
  bool _hovered = false, _pressed = false;
  @override
  Widget build(BuildContext context) {
    final colors = AetherTheme.colorsOf(context);
    final active = widget.allSelected || widget.someSelected;
    return SizedBox(
      width: 44,
      height: double.infinity,
      child: Semantics(
        button: true,
        checked: widget.allSelected
            ? true
            : (widget.someSelected ? null : false),
        label: widget.allSelected ? 'Deselect all' : 'Select all',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() {
            _hovered = false;
            _pressed = false;
          }),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onTap,
            child: _TimedRowStateLayer(
              hovered: _hovered,
              pressed: _pressed,
              color: colors.onSurface,
              child: Center(
                child: AetherIcon(
                  widget.allSelected
                      ? AetherIcons.checkBox
                      : (widget.someSelected
                            ? AetherIcons.indeterminateCheckBox
                            : AetherIcons.checkBoxOutlineBlank),
                  size: 16,
                  color: active ? colors.primary : colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TableHeaderCell<T> extends StatefulWidget {
  const TableHeaderCell({
    super.key,
    required this.column,
    required this.width,
    required this.direction,
    required this.order,
    required this.isDragging,
    required this.draggingFromId,
    required this.showResize,
    required this.onSort,
    required this.onDragChanged,
    required this.onReorderTo,
    required this.onResizeDelta,
    required this.onResizeReset,
  });
  final AetherDataColumn<T> column;
  final double width;
  final AetherSortDirection direction;
  final List<String> order;
  final bool isDragging, showResize;
  final String? draggingFromId;
  final VoidCallback? onSort;
  final ValueChanged<String?> onDragChanged;
  final void Function(String fromId, String toId) onReorderTo;
  final ValueChanged<double> onResizeDelta;
  final VoidCallback onResizeReset;
  @override
  State<TableHeaderCell<T>> createState() => TableHeaderCellState<T>();
}

class TableHeaderCellState<T> extends State<TableHeaderCell<T>> {
  bool _hovered = false, _pressed = false;
  @override
  Widget build(BuildContext context) {
    final c = widget.column;
    final colors = AetherTheme.colorsOf(context);
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    final isSorted = widget.direction != AetherSortDirection.none;
    final sortable = widget.onSort != null;
    final fromIdx = widget.draggingFromId == null
        ? -1
        : widget.order.indexOf(widget.draggingFromId!);
    final myIdx = widget.order.indexOf(c.id);
    final dropAfter = fromIdx >= 0 && myIdx > fromIdx;
    return SizedBox(
      width: widget.width,
      height: double.infinity,
      child: Opacity(
        opacity: widget.isDragging ? 0.55 : 1.0,
        child: Row(
          children: [
            Expanded(
              child: DragTarget<String>(
                onWillAcceptWithDetails: (d) =>
                    widget.order.contains(d.data) && d.data != c.id,
                onAcceptWithDetails: (d) => widget.onReorderTo(d.data, c.id),
                builder: (context, active, _) => Stack(
                  fit: StackFit.expand,
                  children: [
                    Draggable<String>(
                      data: c.id,
                      axis: Axis.horizontal,
                      onDragStarted: () => widget.onDragChanged(c.id),
                      onDragEnd: (_) => widget.onDragChanged(null),
                      onDraggableCanceled: (_, _) => widget.onDragChanged(null),
                      feedback: Material(
                        elevation: 3,
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Text(c.label),
                        ),
                      ),
                      child: MouseRegion(
                        cursor: widget.isDragging
                            ? SystemMouseCursors.grabbing
                            : (sortable
                                  ? SystemMouseCursors.click
                                  : SystemMouseCursors.basic),
                        onEnter: (_) => setState(() => _hovered = true),
                        onExit: (_) => setState(() {
                          _hovered = false;
                          _pressed = false;
                        }),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: sortable
                              ? (_) => setState(() => _pressed = true)
                              : null,
                          onTapUp: sortable
                              ? (_) => setState(() => _pressed = false)
                              : null,
                          onTapCancel: sortable
                              ? () => setState(() => _pressed = false)
                              : null,
                          onTap: widget.onSort,
                          child: _TimedRowStateLayer(
                            hovered: sortable && _hovered,
                            pressed: sortable && _pressed,
                            color: colors.onSurface,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      c.label,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: isSorted
                                            ? colors.primary
                                            : colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  if (sortable)
                                    AnimatedOpacity(
                                      opacity: isSorted
                                          ? 1.0
                                          : (_hovered ? 0.42 : 0.0),
                                      duration: reduce
                                          ? Duration.zero
                                          : const Duration(milliseconds: 120),
                                      curve: Curves.easeOutCubic,
                                      child: AnimatedRotation(
                                        turns:
                                            isSorted &&
                                                widget.direction ==
                                                    AetherSortDirection
                                                        .descending
                                            ? 0.5
                                            : 0.0,
                                        duration: reduce
                                            ? Duration.zero
                                            : const Duration(milliseconds: 160),
                                        curve: Curves.easeOutCubic,
                                        child: AetherIcon(
                                          AetherIcons.arrowUpward,
                                          size: 14,
                                          color: isSorted
                                              ? colors.primary
                                              : colors.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (active.isNotEmpty)
                      Positioned(
                        top: 4,
                        bottom: 4,
                        left: dropAfter ? null : 0,
                        right: dropAfter ? 0 : null,
                        width: 2,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primary,
                              borderRadius: BorderRadius.circular(1),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (widget.showResize)
              _ResizeHandle(
                onDelta: widget.onResizeDelta,
                onDoubleTap: widget.onResizeReset,
              ),
          ],
        ),
      ),
    );
  }
}

class _ResizeHandle extends StatefulWidget {
  const _ResizeHandle({required this.onDelta, required this.onDoubleTap});
  final ValueChanged<double> onDelta;
  final VoidCallback onDoubleTap;
  @override
  State<_ResizeHandle> createState() => _ResizeHandleState();
}

class _ResizeHandleState extends State<_ResizeHandle> {
  bool _hovered = false, _pressed = false;
  @override
  Widget build(BuildContext context) {
    final colors = AetherTheme.colorsOf(context);
    final hairline = AetherTheme.layoutOf(context).hairline;
    final active = _hovered || _pressed;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: widget.onDoubleTap,
        onHorizontalDragStart: (_) => setState(() => _pressed = true),
        onHorizontalDragUpdate: (d) => widget.onDelta(d.delta.dx),
        onHorizontalDragEnd: (_) => setState(() => _pressed = false),
        onHorizontalDragCancel: () => setState(() => _pressed = false),
        child: SizedBox(
          width: 10,
          child: Opacity(
            opacity: active ? 1.0 : 0.7,
            child: VerticalDivider(
              width: 10,
              thickness: active ? 2 : hairline,
              indent: active ? 4 : 7,
              endIndent: active ? 4 : 7,
              color: active ? colors.primary : colors.outlineVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class TableRowItem<T> extends StatefulWidget {
  const TableRowItem({
    super.key,
    required this.item,
    required this.active,
    required this.checks,
    required this.showSelectedIndicator,
    required this.rowHeight,
    required this.columns,
    required this.widthOf,
    required this.onTap,
  });
  final T item;
  final bool active, checks, showSelectedIndicator;
  final double rowHeight;
  final List<AetherDataColumn<T>> columns;
  final double Function(AetherDataColumn<T>) widthOf;
  final VoidCallback onTap;
  @override
  State<TableRowItem<T>> createState() => TableRowItemState<T>();
}

class TableRowItemState<T> extends State<TableRowItem<T>> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) {
    final colors = AetherTheme.colorsOf(context);
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    final active = widget.active;
    return Semantics(
      selected: active,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedOpacity(
                opacity: active ? 1.0 : 0.0,
                duration: reduce
                    ? Duration.zero
                    : const Duration(milliseconds: 110),
                curve: Curves.easeOutCubic,
                child: ColoredBox(color: colors.primaryContainer),
              ),
              _TimedRowStateLayer(
                pressed: _pressed,
                selected: active,
                color: active ? colors.onPrimaryContainer : colors.onSurface,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: colors.outlineVariant,
                        width: .5,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (widget.checks)
                        SizedBox(
                          width: 44,
                          child: AetherCheckBox(
                            size: AetherControlSize.small,
                            value: active,
                            onChanged: (_) => widget.onTap(),
                          ),
                        ),
                      for (final c in widget.columns)
                        SizedBox(
                          width: widget.widthOf(c),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: DefaultTextStyle.merge(
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: c.numeric
                                  ? TextAlign.end
                                  : TextAlign.start,
                              style: c.numeric
                                  ? const TextStyle(
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    )
                                  : null,
                              child: c.cell(widget.item),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (widget.showSelectedIndicator && active)
                Positioned(
                  left: 0,
                  top: (widget.rowHeight * 0.18).roundToDouble(),
                  width: 3,
                  height: math.max(
                    10,
                    (widget.rowHeight * 0.64).roundToDouble(),
                  ),
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
