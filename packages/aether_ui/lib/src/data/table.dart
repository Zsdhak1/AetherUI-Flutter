import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../interaction/cell_hover.dart';
import '_internal/table_cells.dart';

enum AetherSortDirection { none, ascending, descending }

enum AetherSelectionMode { single, multi, checkbox }

class AetherSortFilterModel<T> extends ChangeNotifier {
  AetherSortFilterModel({
    required this._rows,
    required this.rowId,
    this.searchText,
  }) {
    _index();
  }
  final Object Function(T) rowId;
  final String Function(T)? searchText;
  List<T> _rows;
  List<int>? _view;
  int _sourceRevision = 0;
  Set<Object>? _idCache;
  final _sort =
      <String, ({Comparator<T> compare, AetherSortDirection direction})>{};
  String _query = '';
  bool Function(T)? _predicate;
  int get length => _view?.length ?? _rows.length;
  int sourceIndex(int i) => _view?[i] ?? i;
  T operator [](int i) => _rows[sourceIndex(i)];
  Object idAt(int i) => rowId(this[i]);
  bool _containsSourceId(Object id) =>
      (_idCache ??= {for (final r in _rows) rowId(r)}).contains(id);
  AetherSortDirection direction(String column) =>
      _sort[column]?.direction ?? AetherSortDirection.none;

  /// Supply unique immutable IDs. Replace the source through this setter.
  set rows(List<T> value) {
    _rows = value;
    _sourceRevision++;
    _idCache = null;
    _index();
  }

  set query(String value) {
    _query = value.trim().toLowerCase();
    _index();
  }

  set predicate(bool Function(T)? value) {
    _predicate = value;
    _index();
  }

  void sort(
    String column,
    Comparator<T> compare,
    AetherSortDirection direction, {
    bool additive = false,
  }) {
    if (!additive) _sort.clear();
    if (direction == AetherSortDirection.none) {
      _sort.remove(column);
    } else {
      _sort[column] = (compare: compare, direction: direction);
    }
    _index();
  }

  void _index() {
    if (_query.isEmpty && _predicate == null && _sort.isEmpty) {
      _view = null;
    } else {
      final indices = <int>[
        for (var i = 0; i < _rows.length; i++)
          if ((_predicate?.call(_rows[i]) ?? true) &&
              (_query.isEmpty ||
                  (searchText?.call(_rows[i]) ?? _rows[i].toString())
                      .toLowerCase()
                      .contains(_query)))
            i,
      ];
      if (_sort.isNotEmpty) {
        indices.sort((a, b) {
          for (final key in _sort.values) {
            final c = key.compare(_rows[a], _rows[b]);
            if (c != 0) {
              return key.direction == AetherSortDirection.ascending ? c : -c;
            }
          }
          return a.compareTo(b);
        });
      }
      _view = indices;
    }
    notifyListeners();
  }
}

class AetherDataColumn<T> {
  const AetherDataColumn({
    required this.id,
    required this.label,
    required this.cell,
    this.compare,
    this.width = 160,
    this.numeric = false,
  }) : assert(width >= 72);
  final String id, label;
  final Widget Function(T) cell;
  final Comparator<T>? compare;
  final double width;
  final bool numeric;
}

class AetherDataTable<T> extends StatefulWidget {
  const AetherDataTable({
    super.key,
    required this.model,
    required this.columns,
    this.selectionMode = AetherSelectionMode.single,
    this.onSelectionChanged,
    this.rowHeight = 40,
    this.onReorder,
    this.onResize,
    this.loading = false,
    this.showSelectedIndicator = true,
    this.focusNode,
  });
  final AetherSortFilterModel<T> model;
  final List<AetherDataColumn<T>> columns;
  final AetherSelectionMode selectionMode;
  final ValueChanged<Set<Object>>? onSelectionChanged;
  final ValueChanged<List<String>>? onReorder;
  final void Function(String, double)? onResize;
  final double rowHeight;
  final bool loading, showSelectedIndicator;
  final FocusNode? focusNode;
  @override
  State<AetherDataTable<T>> createState() => _Table<T>();
}

class _Table<T> extends State<AetherDataTable<T>> {
  final vertical = ScrollController(), horizontal = ScrollController();
  final _localFocus = FocusNode();
  FocusNode get _focus => widget.focusNode ?? _localFocus;
  final widths = <String, double>{}, selected = <Object>{};
  late final order = widget.columns.map((c) => c.id).toList();
  int _lastSourceRevision = 0;
  bool _scrolledDown = false, _focused = false;
  String? _draggingColId;
  Object? _currentRowId;

  @override
  void initState() {
    super.initState();
    _lastSourceRevision = widget.model._sourceRevision;
    widget.model.addListener(_onModelChanged);
    vertical.addListener(_onScrollChanged);
  }

  void _onScrollChanged() {
    if (!vertical.hasClients) return;
    final next = vertical.offset > 2;
    if (next != _scrolledDown) setState(() => _scrolledDown = next);
  }

  void _onModelChanged() {
    final rev = widget.model._sourceRevision;
    if (rev == _lastSourceRevision) return;
    _lastSourceRevision = rev;
    if (_currentRowId != null &&
        !widget.model._containsSourceId(_currentRowId!)) {
      _currentRowId = null;
    }
    if (selected.isEmpty) return;
    final before = selected.length;
    selected.removeWhere((id) => !widget.model._containsSourceId(id));
    if (selected.length != before) {
      widget.onSelectionChanged?.call(Set.unmodifiable(selected));
    }
  }

  @override
  void didUpdateWidget(AetherDataTable<T> old) {
    super.didUpdateWidget(old);
    final ids = widget.columns.map((c) => c.id).toSet();
    order.removeWhere((id) => !ids.contains(id));
    order.addAll(ids.difference(order.toSet()));
    if (old.model != widget.model) {
      old.model.removeListener(_onModelChanged);
      widget.model.addListener(_onModelChanged);
      _lastSourceRevision = widget.model._sourceRevision;
    }
    if (old.model != widget.model ||
        old.selectionMode != widget.selectionMode) {
      selected.clear();
      _currentRowId = null;
    }
  }

  @override
  void dispose() {
    widget.model.removeListener(_onModelChanged);
    vertical.removeListener(_onScrollChanged);
    vertical.dispose();
    horizontal.dispose();
    _localFocus.dispose();
    super.dispose();
  }

  void select(Object id) {
    _focus.requestFocus();
    setState(() {
      _currentRowId = id;
      if (widget.selectionMode == AetherSelectionMode.single) selected.clear();
      if (!selected.add(id)) selected.remove(id);
    });
    widget.onSelectionChanged?.call(Set.unmodifiable(selected));
  }

  void _toggleSelectAll() {
    _focus.requestFocus();
    final count = widget.model.length;
    if (count <= 0) return;
    final visibleIds = <Object>[
      for (var i = 0; i < count; i++) widget.model.idAt(i),
    ];
    final allSelected = visibleIds.every(selected.contains);
    setState(() {
      if (allSelected) {
        selected.removeAll(visibleIds);
      } else {
        selected.addAll(visibleIds);
      }
    });
    widget.onSelectionChanged?.call(Set.unmodifiable(selected));
  }

  void _ensureVisible(int rowIndex) {
    if (!vertical.hasClients) return;
    final top = rowIndex * widget.rowHeight;
    final bottom = top + widget.rowHeight;
    final viewH = vertical.position.viewportDimension;
    if (top < vertical.offset) {
      vertical.jumpTo(top);
    } else if (bottom - viewH > vertical.offset) {
      vertical.jumpTo(
        math.min(vertical.position.maxScrollExtent, bottom - viewH),
      );
    }
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final count = widget.model.length;
    if (count <= 0) return KeyEventResult.ignored;
    final k = event.logicalKey;
    int currentIdx = _currentRowId == null
        ? -1
        : [for (var i = 0; i < count; i++) widget.model.idAt(i)]
              .indexOf(_currentRowId!);
    final pageStep = vertical.hasClients
        ? math.max(
            1,
            (vertical.position.viewportDimension / widget.rowHeight).floor(),
          )
        : 6;
    int? nextIdx;
    if (k == LogicalKeyboardKey.arrowDown) {
      nextIdx = (currentIdx + 1).clamp(0, count - 1);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      nextIdx = (currentIdx <= 0 ? 0 : currentIdx - 1).clamp(0, count - 1);
    } else if (k == LogicalKeyboardKey.home) {
      nextIdx = 0;
    } else if (k == LogicalKeyboardKey.end) {
      nextIdx = count - 1;
    } else if (k == LogicalKeyboardKey.pageDown) {
      nextIdx = ((currentIdx < 0 ? 0 : currentIdx) + pageStep).clamp(
        0,
        count - 1,
      );
    } else if (k == LogicalKeyboardKey.pageUp) {
      nextIdx = ((currentIdx < 0 ? 0 : currentIdx) - pageStep).clamp(
        0,
        count - 1,
      );
    } else if ((k == LogicalKeyboardKey.space ||
            k == LogicalKeyboardKey.enter ||
            k == LogicalKeyboardKey.numpadEnter) &&
        currentIdx >= 0 &&
        currentIdx < count) {
      final id = widget.model.idAt(currentIdx);
      if (widget.selectionMode != AetherSelectionMode.single &&
          k == LogicalKeyboardKey.space) {
        select(id);
      } else if (widget.selectionMode == AetherSelectionMode.single) {
        setState(() {
          selected
            ..clear()
            ..add(id);
        });
        widget.onSelectionChanged?.call(Set.unmodifiable(selected));
      }
      return KeyEventResult.handled;
    } else {
      return KeyEventResult.ignored;
    }
    final nextId = widget.model.idAt(nextIdx);
    setState(() {
      _currentRowId = nextId;
      if (widget.selectionMode == AetherSelectionMode.single) {
        selected
          ..clear()
          ..add(nextId);
      }
    });
    if (widget.selectionMode == AetherSelectionMode.single) {
      widget.onSelectionChanged?.call(Set.unmodifiable(selected));
    }
    _ensureVisible(nextIdx);
    return KeyEventResult.handled;
  }

  double width(AetherDataColumn<T> c) => widths[c.id] ?? c.width;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) {
      final theme = AetherTheme.of(context);
      final colors = theme.colors;
      final shapes = theme.shapes;
      final reduce = theme.motion.reduceMotion;
      final dark = theme.brightness == Brightness.dark;
      final checks = widget.selectionMode == AetherSelectionMode.checkbox;
      final byId = {for (final c in widget.columns) c.id: c};
      final columns = [for (final id in order) byId[id]!];
      final total = columns.fold<double>(
        checks ? 44 : 0,
        (sum, c) => sum + width(c),
      );
      final count = widget.model.length;
      var visibleSelected = 0;
      if (checks && selected.isNotEmpty) {
        for (var i = 0; i < count; i++) {
          if (selected.contains(widget.model.idAt(i))) visibleSelected++;
        }
      }
      final allSelected = checks && count > 0 && visibleSelected == count;
      final someSelected = checks && visibleSelected > 0 && !allSelected;
      final tableRadius = BorderRadius.circular(shapes.md);
      final hairline = AetherTheme.layoutOf(context).hairline;
      return Focus(
        focusNode: _focus,
        onFocusChange: (v) => setState(() => _focused = v),
        onKeyEvent: _onKeyEvent,
        child: AetherFocusRing(
          focused: _focused,
          borderRadius: tableRadius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: dark
                  ? colors.surfaceContainerLow
                  : colors.surfaceContainerLowest,
              borderRadius: tableRadius,
              border: theme.contrastLevel >= 0.8
                  ? Border.all(color: colors.outlineVariant, width: hairline)
                  : null,
            ),
            child: ClipRRect(
              borderRadius: tableRadius,
              child: LayoutBuilder(
                builder: (context, box) => Scrollbar(
                  controller: horizontal,
                  notificationPredicate: (n) =>
                      n.metrics.axis == Axis.horizontal,
                  child: SingleChildScrollView(
                    controller: horizontal,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: math.max(total, box.maxWidth),
                      child: Column(
                        children: [
                          ColoredBox(
                            color: colors.surfaceContainerHigh,
                            child: Stack(
                              children: [
                                SizedBox(
                                  height: 42,
                                  child: Row(
                                    children: [
                                      if (checks)
                                        TableSelectAllCell(
                                          allSelected: allSelected,
                                          someSelected: someSelected,
                                          onTap: _toggleSelectAll,
                                        ),
                                      for (
                                        var ci = 0;
                                        ci < columns.length;
                                        ci++
                                      )
                                        TableHeaderCell<T>(
                                          column: columns[ci],
                                          width: width(columns[ci]),
                                          direction: widget.model.direction(
                                            columns[ci].id,
                                          ),
                                          order: order,
                                          isDragging:
                                              _draggingColId == columns[ci].id,
                                          draggingFromId: _draggingColId,
                                          showResize: ci < columns.length - 1,
                                          onSort: columns[ci].compare == null
                                              ? null
                                              : () {
                                                  final c = columns[ci];
                                                  final dir = widget.model
                                                      .direction(c.id);
                                                  widget.model.sort(
                                                    c.id,
                                                    c.compare!,
                                                    AetherSortDirection
                                                        .values[(dir.index +
                                                            1) %
                                                        3],
                                                    additive: HardwareKeyboard
                                                        .instance
                                                        .isShiftPressed,
                                                  );
                                                },
                                          onDragChanged: (id) {
                                            if (_draggingColId != id) {
                                              setState(
                                                () => _draggingColId = id,
                                              );
                                            }
                                          },
                                          onReorderTo: (fromId, toId) {
                                            setState(() {
                                              final i = order.indexOf(toId);
                                              order.remove(fromId);
                                              order.insert(i, fromId);
                                              _draggingColId = null;
                                            });
                                            widget.onReorder?.call(
                                              List.unmodifiable(order),
                                            );
                                          },
                                          onResizeDelta: (dx) {
                                            final c = columns[ci];
                                            setState(
                                              () => widths[c.id] = math.max(
                                                72,
                                                width(c) + dx,
                                              ),
                                            );
                                            widget.onResize?.call(
                                              c.id,
                                              width(c),
                                            );
                                          },
                                          onResizeReset: () {
                                            final c = columns[ci];
                                            setState(() => widths.remove(c.id));
                                            widget.onResize?.call(
                                              c.id,
                                              c.width,
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  height: hairline,
                                  child: ColoredBox(
                                    color: colors.outlineVariant,
                                  ),
                                ),
                                if (widget.loading)
                                  const Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    height: 2,
                                    child: AetherProgressBar(
                                      showStopIndicator: false,
                                      height: 2,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Stack(
                              children: [
                                CellHover(
                                  count: count,
                                  stride: widget.rowHeight,
                                  scroll: vertical,
                                  inset: 0,
                                  borderRadius: BorderRadius.zero,
                                  leaveDelay: const Duration(milliseconds: 24),
                                  hideOnSelected: true,
                                  lightAlpha: 0.06,
                                  darkAlpha: 0.08,
                                  selected: (i) =>
                                      i >= 0 &&
                                      i < widget.model.length &&
                                      selected.contains(widget.model.idAt(i)),
                                  child: ListView.builder(
                                    controller: vertical,
                                    itemExtent: widget.rowHeight,
                                    itemCount: count,
                                    itemBuilder: (context, i) {
                                      final item = widget.model[i],
                                          id = widget.model.idAt(i),
                                          active = selected.contains(id);
                                      return TableRowItem<T>(
                                        key: ValueKey(id),
                                        item: item,
                                        active: active,
                                        checks: checks,
                                        showSelectedIndicator:
                                            widget.showSelectedIndicator,
                                        rowHeight: widget.rowHeight,
                                        columns: columns,
                                        widthOf: width,
                                        onTap: () => select(id),
                                      );
                                    },
                                  ),
                                ),
                                Positioned(
                                  top: 0,
                                  left: 0,
                                  right: 0,
                                  height: 6,
                                  child: IgnorePointer(
                                    child: AnimatedOpacity(
                                      opacity: _scrolledDown && count > 0
                                          ? 1.0
                                          : 0.0,
                                      duration: reduce
                                          ? Duration.zero
                                          : const Duration(milliseconds: 140),
                                      curve: Curves.easeOutCubic,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              dark
                                                  ? const Color(0x40000000)
                                                  : const Color(0x18000000),
                                              const Color(0x00000000),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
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
}
