import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../overlay_host.dart';
import 'menu_row_item.dart';
import 'overlay_primitives.dart';
import 'popup_positioning.dart';

Widget buildOverlayMenu(
  BuildContext context,
  Rect rect,
  Size size,
  AetherOverlayController c,
  List<AetherMenuEntry> items,
  double width,
  VoidCallback closeAll, {
  bool side = false,
  bool preferAbove = false,
  bool morphEnabled = true,
  bool mobileSheet = false,
}) {
  final m = AetherTheme.metricsOf(context);
  return placeOverlayPopup(
    context,
    rect,
    size,
    c,
    OverlayMenuRows(
      items,
      c,
      closeAll,
      side: side,
      morphEnabled: morphEnabled,
      mobileSheet: mobileSheet,
    ),
    width: width,
    preferAbove: preferAbove,
    height: math.min(
      440,
      mobileSheet
          ? _maxMenuHeight(items, m)
          : 12 + items.fold<double>(0, (h, e) => h + menuRowStride(e, m)),
    ),
    side: side,
    morphEnabled: morphEnabled,
    adaptiveStart: !side && !mobileSheet,
    overlap: side ? 4 : 0,
    mobileSheet: mobileSheet,
  );
}

double _maxMenuHeight(
  List<AetherMenuEntry> list,
  AetherMetrics m, {
  bool includeHeader = false,
}) {
  final headerH = includeHeader ? math.max(36.0, m.menuItemHeight + 4) + 1 : 0;
  var best =
      12 + headerH + list.fold<double>(0, (h, e) => h + menuRowStride(e, m));
  for (final e in list) {
    if (e is AetherMenuItem && e.submenu.isNotEmpty) {
      best = math.max(best, _maxMenuHeight(e.submenu, m, includeHeader: true));
    }
  }
  return best;
}

double menuRowStride(AetherMenuEntry item, AetherMetrics metrics) =>
    switch (item) {
      AetherMenuSeparator() => 11,
      AetherMenuSectionHeader() => 28,
      _ => metrics.menuItemHeight + 2,
    };

class OverlayMenuRows extends StatefulWidget {
  const OverlayMenuRows(
    this.items,
    this.controller,
    this.closeAll, {
    super.key,
    this.combo = false,
    this.side = false,
    this.morphEnabled = true,
    this.mobileSheet = false,
    this.header,
    this.initial = -1,
    this.filter = '',
  });
  final List<AetherMenuEntry> items;
  final AetherOverlayController controller;
  final VoidCallback closeAll;
  final bool combo, side, morphEnabled, mobileSheet;
  final int initial;
  final String filter;
  final Widget? header;
  @override
  State<OverlayMenuRows> createState() => _RowsState();
}

class _RowsState extends State<OverlayMenuRows> {
  late final indicator = AetherHoverIndicatorController(
    geometrySpec: overlaySpringSpec(1600, .85),
    leaveDelay: widget.combo ? const Duration(milliseconds: 32) : Duration.zero,
  );
  final scroll = ScrollController();
  final sub = <int, AetherOverlayController>{};
  final _stack = <int>[];
  ({List<AetherMenuEntry> items, String? title}) _resolveStack() {
    var list = widget.items;
    String? title;
    for (var depth = 0; depth < _stack.length; depth++) {
      final idx = _stack[depth];
      if (idx < 0 || idx >= list.length) {
        _stack.removeRange(depth, _stack.length);
        break;
      }
      final entry = list[idx];
      if (entry is! AetherMenuItem || entry.submenu.isEmpty) {
        _stack.removeRange(depth, _stack.length);
        break;
      }
      title = entry.label;
      list = entry.submenu;
    }
    return (items: list, title: title);
  }

  List<AetherMenuEntry> get _currentItems => _resolveStack().items;
  Timer? _submenuTimer;
  int _pendingSubmenu = -1;
  int _hoveredRowIndex = -1;
  bool get _keyboardHighlightActive => indicator.keyboardHighlightActive;
  late int cursor = widget.initial;
  final rects = <Rect>[];

  @override
  void didUpdateWidget(OverlayMenuRows old) {
    super.didUpdateWidget(old);
    if (old.filter != widget.filter ||
        (old.mobileSheet && !widget.mobileSheet && _stack.isNotEmpty)) {
      _cancelSubmenuTimer();
      _stack.clear();
      cursor = widget.initial;
      _hoveredRowIndex = -1;
      indicator
        ..clearKeyboardHighlight()
        ..pointerExit();
      if (scroll.hasClients) scroll.jumpTo(0);
    }
  }

  void _popSubmenu() {
    if (_stack.isEmpty) return;
    _stack.removeLast();
    cursor = -1;
    _hoveredRowIndex = -1;
    indicator
      ..clearKeyboardHighlight()
      ..pointerExit();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {});
  }

  void _cancelSubmenuTimer() {
    _submenuTimer?.cancel();
    _submenuTimer = null;
    _pendingSubmenu = -1;
  }

  @override
  void dispose() {
    _cancelSubmenuTimer();
    scroll.dispose();
    indicator.dispose();
    super.dispose();
  }

  AetherMenuItem? item(int i) =>
      i >= 0 &&
          i < _currentItems.length &&
          _currentItems[i] is AetherMenuItem &&
          (_currentItems[i] as AetherMenuItem).enabled
      ? _currentItems[i] as AetherMenuItem
      : null;

  AetherHoverTone tone(int i) => item(i)!.destructive
      ? AetherHoverTone.destructive
      : AetherHoverTone.standard;

  void hover(int i) {
    if (indicator.hoverSuppressed) return;
    _hoveredRowIndex = i;
    indicator
      ..pointerEnter()
      ..hover(i, rects[i], tone: tone(i));
    if (!widget.combo && !widget.mobileSheet) {
      for (final entry in sub.entries) {
        if (entry.key != i && entry.value.isOpen) {
          entry.value.close();
        }
      }
      final row = item(i);
      if (row != null && row.submenu.isNotEmpty) {
        if (_pendingSubmenu != i && !(sub[i]?.isOpen ?? false)) {
          _cancelSubmenuTimer();
          _pendingSubmenu = i;
          _submenuTimer = Timer(const Duration(milliseconds: 120), () {
            if (!mounted ||
                _hoveredRowIndex != i ||
                overlayAnchorOf(widget.controller)?.isClosing != false) {
              return;
            }
            sub[i]?.open();
          });
        }
      } else {
        _cancelSubmenuTimer();
      }
    }
  }

  void invokeRow(int i) {
    if (overlayAnchorOf(widget.controller)?.closing != false) return;
    _cancelSubmenuTimer();
    final row = item(i);
    if (row == null) return;
    if (row.submenu.isNotEmpty) {
      if (widget.mobileSheet) {
        _stack.add(i);
        cursor = -1;
        _hoveredRowIndex = -1;
        indicator
          ..clearKeyboardHighlight()
          ..pointerExit();
        if (scroll.hasClients) scroll.jumpTo(0);
        setState(() {});
      } else {
        sub[i]?.open();
      }
      return;
    }
    if (!row.keepOpen) widget.closeAll();
    row.onPressed?.call();
  }

  KeyEventResult keyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      if (widget.mobileSheet && _stack.isNotEmpty) {
        _popSubmenu();
        return KeyEventResult.handled;
      }
      if (widget.side) {
        widget.controller.close();
        return KeyEventResult.handled;
      }
    }
    final down = key == LogicalKeyboardKey.arrowDown;
    if (down || key == LogicalKeyboardKey.arrowUp) {
      final n = _currentItems.length;
      if (n == 0) return KeyEventResult.handled;
      var next = cursor < 0 && !down ? 0 : cursor;
      for (var j = 0; j < n; j++) {
        next = (next + (down ? 1 : -1)) % n;
        if (item(next) == null) continue;
        _hoveredRowIndex = -1;
        cursor = next;
        final r = rects[next];
        indicator.setKeyboardHighlight(next, r, tone: tone(next));
        if (scroll.hasClients) {
          final p = scroll.position;
          if (r.top < p.pixels) {
            scroll.jumpTo(r.top);
          } else if (r.bottom > p.pixels + p.viewportDimension) {
            scroll.jumpTo(r.bottom - p.viewportDimension);
          }
        }
        break;
      }
      return KeyEventResult.handled;
    }
    final index = _keyboardHighlightActive ? cursor : _hoveredRowIndex;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space && widget.header == null ||
        key == LogicalKeyboardKey.arrowRight &&
            item(index)?.submenu.isNotEmpty == true) {
      invokeRow(index < 0 ? cursor : index);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final m = AetherTheme.metricsOf(context);
    final colors = AetherTheme.colorsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    final resolved = _resolveStack();
    final items = resolved.items;
    final backTitle = resolved.title;
    final body = Focus(
      autofocus: true,
      onKeyEvent: keyEvent,
      child: Padding(
        padding: EdgeInsets.all(widget.combo ? 5 : 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.mobileSheet)
              SizedBox(
                height: 16,
                width: double.infinity,
                child: Center(
                  child: Container(
                    width: 34,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            if (widget.mobileSheet && backTitle != null) ...[
              Semantics(
                button: true,
                label: 'Back',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _popSubmenu,
                  child: SizedBox(
                    height: math.max(36, m.menuItemHeight + 4),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: m.menuPaddingH),
                      child: Row(
                        spacing: 8,
                        children: [
                          AetherIcon(
                            AetherIcons.arrowBack,
                            size: 18,
                            color: colors.onSurface,
                          ),
                          Expanded(
                            child: Text(
                              backTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(color: colors.onSurface),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const AetherDivider(),
            ],
            ?widget.header,
            Flexible(
              child: SingleChildScrollView(
                controller: scroll,
                child: LayoutBuilder(
                  builder: (_, constraints) {
                    rects.clear();
                    double y = 0;
                    for (final entry in items) {
                      final h = menuRowStride(entry, m);
                      rects.add(
                        Rect.fromLTWH(0, y, constraints.maxWidth, h - 2),
                      );
                      y += h;
                    }
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: AetherHoverIndicatorLayer(
                            controller: indicator,
                            borderRadius: BorderRadius.circular(shapes.sm),
                            alpha: 0.08,
                            dangerAlpha: 0.10,
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (items.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(12),
                                child: Text('No matches'),
                              ),
                            for (var i = 0; i < items.length; i++)
                              SizedBox(
                                height: rects[i].height + 2,
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: row(i),
                                ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return widget.mobileSheet ? SafeArea(top: false, child: body) : body;
  }

  Widget row(int i) {
    final e = _currentItems[i],
        colors = AetherTheme.colorsOf(context),
        t = Theme.of(context).textTheme;
    if (e is AetherMenuSeparator) {
      return const Center(child: AetherDivider(insetStart: 8, insetEnd: 8));
    }
    if (e is AetherMenuSectionHeader) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            e.label,
            style: t.labelSmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ),
      );
    }
    final r = e as AetherMenuItem;
    final tile = OverlayMenuRowItem(
      item: r,
      combo: widget.combo,
      onHover: () => hover(i),
      onHoverEvent: (event) {
        final input = AetherTheme.inputOf(context);
        // Hover dispatch precedes the enclosing input listener on the first
        // mouse event after a touch. Resolve modality before accepting this row.
        input.handlePointer(event);
        indicator.hoverSuppressed = input.hoverSuppressed;
        hover(i);
      },
      onExit: () {
        if (_hoveredRowIndex == i) {
          _hoveredRowIndex = -1;
          if (_pendingSubmenu == i) _cancelSubmenuTimer();
          indicator.pointerExit();
        }
      },
      onTap: () => invokeRow(i),
    );
    if (r.submenu.isEmpty || widget.mobileSheet) return tile;
    final handle = sub.putIfAbsent(i, AetherOverlayController.new);
    return AetherOverlayAnchor(
      layer: AetherOverlayLayer.menu,
      kind: AetherPopupKind.menu,
      morphEnabled: widget.morphEnabled,
      closeTimeout: widget.morphEnabled
          ? const Duration(milliseconds: 185)
          : Duration.zero,
      controller: handle,
      builder: (context, rect, size, c) => buildOverlayMenu(
        context,
        rect,
        size,
        c,
        r.submenu,
        212,
        () {
          c.close();
          widget.closeAll();
        },
        side: true,
        morphEnabled: widget.morphEnabled,
      ),
      child: tile,
    );
  }
}
