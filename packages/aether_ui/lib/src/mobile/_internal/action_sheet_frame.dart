import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import 'action_sheet_rows.dart';
import 'mobile_primitives.dart';
import 'sheet_route.dart';

class MobileActionSheetFrame extends StatefulWidget {
  const MobileActionSheetFrame({
    super.key,
    required this.progressListenable,
    required this.progressValue,
    required this.onClose,
    required this.config,
    this.scrimFactor,
  });

  final Listenable progressListenable;
  final double Function() progressValue;
  final void Function([Object? result]) onClose;
  final ActionSheetConfig config;
  final ValueNotifier<double>? scrimFactor;

  @override
  State<MobileActionSheetFrame> createState() => _MobileActionSheetFrameState();
}

class _MobileActionSheetFrameState extends State<MobileActionSheetFrame> {
  final position = mobileSpring();
  late final _hover = AetherHoverIndicatorController(
    geometrySpec: mobileSpec(1400, 0.86),
    opacitySpec: mobileSpec(1400, 0.90),
  );
  final _cardKey = GlobalKey();
  final _rowsFocus = FocusNode();
  double start = 0, dy = 0, _rowsWidth = 0;
  bool _handlePressed = false,
      _pressedInRows = false,
      _rowDragged = false,
      _cancelHovered = false,
      _cancelPressed = false;
  Offset? _rowDownPos;
  int _activeIndex = -1;
  Stopwatch? clock;

  @override
  void initState() {
    super.initState();
    position.addListener(_syncScrim);
    widget.scrimFactor?.value = 1.0;
  }

  void _syncScrim() {
    final s = widget.scrimFactor;
    if (s == null) return;
    final cardH = _cardKey.currentContext?.size?.height ?? 240.0;
    final next = (1.0 - position.value / math.max(160.0, cardH)).clamp(
      0.0,
      1.0,
    );
    if ((s.value - next).abs() <= 1e-6) return;
    s.value = next;
  }

  @override
  void dispose() {
    position.removeListener(_syncScrim);
    position.dispose();
    _hover.dispose();
    _rowsFocus.dispose();
    super.dispose();
  }

  void begin() {
    clock = GestureBinding.instance.samplingClock.stopwatch()..start();
    start = position.value;
    dy = 0;
  }

  void drag(double delta) {
    if (clock == null) begin();
    dy += delta;
    final y = start + dy;
    final clamped = y < 0
        ? -32 * (1 - math.exp(y / 140))
        : (!widget.config.dismissible ? math.min(40.0, y * 0.25) : y);
    position.snapTo(clamped);
  }

  void release({bool cancel = false}) {
    if (_handlePressed) setState(() => _handlePressed = false);
    if (clock == null) return;
    final ms = clock!.elapsedMilliseconds;
    clock = null;
    final down = position.value;
    final dismiss =
        widget.config.dismissible && (down >= 64 || down >= 24 && ms <= 220);
    if (!cancel && dismiss) {
      mobileTick(AetherHapticStyle.light);
      widget.onClose();
      return;
    }
    position.animateTo(0);
  }

  double _rowHeightAt(ActionSheetConfig a, int i) =>
      a.items[i].subtitle != null ? 58.0 : 50.0;

  double _rowYAt(ActionSheetConfig a, int i) {
    var sum = 0.0;
    for (var j = 0; j < i && j < a.items.length; j++) {
      sum += _rowHeightAt(a, j);
    }
    return sum;
  }

  int _indexAtY(ActionSheetConfig a, double py) {
    if (py < 0) return -1;
    var sum = 0.0;
    for (var i = 0; i < a.items.length; i++) {
      final h = _rowHeightAt(a, i);
      if (py >= sum && py < sum + h) {
        return a.items[i].disabled ? -1 : i;
      }
      sum += h;
    }
    return -1;
  }

  Rect _pillRect(ActionSheetConfig a, int i) => Rect.fromLTWH(
    6,
    _rowYAt(a, i) + 3,
    math.max(0.0, _rowsWidth - 12),
    math.max(36.0, _rowHeightAt(a, i) - 6),
  );

  void _triggerActionItem(ActionSheetConfig a, int i) {
    if (i < 0 || i >= a.items.length || a.items[i].disabled) return;
    final item = a.items[i];
    mobileTick(
      item.destructive
          ? AetherHapticStyle.warning
          : AetherHapticStyle.selection,
    );
    widget.onClose(item.value);
    item.onPressed?.call();
  }

  void _syncActiveIndex(
    ActionSheetConfig a,
    int hit, {
    bool keyboard = false,
    bool scrubHaptic = false,
  }) {
    if (hit == _activeIndex) return;
    _activeIndex = hit;
    if (hit < 0) {
      if (keyboard) {
        _hover.clearKeyboardHighlight();
      } else {
        _hover.emptySpace();
      }
      return;
    }
    final item = a.items[hit];
    final tone = item.destructive
        ? AetherHoverTone.destructive
        : AetherHoverTone.standard;
    final rect = _pillRect(a, hit);
    if (keyboard) {
      _hover.setKeyboardHighlight(
        hit,
        rect,
        radius: BorderRadius.circular(12),
        tone: tone,
      );
    } else {
      _hover.pointerEnter();
      _hover.hover(hit, rect, radius: BorderRadius.circular(12), tone: tone);
    }
    if (scrubHaptic) mobileTick(AetherHapticStyle.light);
  }

  int _stepEnabled(ActionSheetConfig a, int delta) {
    final cnt = a.items.length;
    if (cnt <= 0) return -1;
    var idx = _activeIndex;
    if (idx < 0 || idx >= cnt) idx = delta > 0 ? -1 : cnt;
    for (var step = 0; step < cnt; step++) {
      idx = (idx + delta + cnt) % cnt;
      if (!a.items[idx].disabled) return idx;
    }
    return -1;
  }

  Widget _buildActionRows(ActionSheetConfig a, AetherColorPalette colors) {
    final anyIcon = a.items.any((e) => e.icon != null);
    final hairline = AetherTheme.layoutOf(context).hairline;
    return LayoutBuilder(
      builder: (context, constraints) {
        _rowsWidth = constraints.maxWidth;
        return MouseRegion(
          cursor: _activeIndex >= 0
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          onEnter: (e) {
            final input = AetherTheme.inputOf(context);
            input.handlePointer(e);
            _hover.hoverSuppressed = input.hoverSuppressed;
            _hover.pointerEnter();
          },
          onHover: (e) {
            final input = AetherTheme.inputOf(context);
            input.handlePointer(e);
            _hover.hoverSuppressed = input.hoverSuppressed;
            if (!_pressedInRows) {
              final hit = _indexAtY(a, e.localPosition.dy);
              _syncActiveIndex(a, hit);
              setState(() {});
            }
          },
          onExit: (_) {
            if (!_pressedInRows) {
              _activeIndex = -1;
              _hover.pointerExit();
              setState(() {});
            }
          },
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              _rowDownPos = e.position;
              _rowDragged = false;
              _pressedInRows = true;
              _hover.setPressed(true);
              final hit = _indexAtY(a, e.localPosition.dy);
              _syncActiveIndex(a, hit);
              setState(() {});
            },
            onPointerMove: (e) {
              if (!_pressedInRows) return;
              if (_rowDownPos != null &&
                  (e.position - _rowDownPos!).distance > kTouchSlop) {
                if (!_rowDragged) {
                  _rowDragged = true;
                  _hover.setPressed(false);
                  _activeIndex = -1;
                  _hover.emptySpace();
                  setState(() {});
                }
                return;
              }
              final hit = _indexAtY(a, e.localPosition.dy);
              _syncActiveIndex(a, hit, scrubHaptic: true);
              setState(() {});
            },
            onPointerUp: (e) {
              final dragged = _rowDragged;
              _rowDownPos = null;
              _rowDragged = false;
              final hit = _indexAtY(a, e.localPosition.dy);
              _pressedInRows = false;
              _hover.setPressed(false);
              _activeIndex = -1;
              _hover.emptySpace();
              setState(() {});
              if (!dragged && hit >= 0) _triggerActionItem(a, hit);
            },
            onPointerCancel: (_) {
              _rowDownPos = null;
              _rowDragged = false;
              _pressedInRows = false;
              _hover.setPressed(false);
              _activeIndex = -1;
              _hover.emptySpace();
              setState(() {});
            },
            child: Stack(
              children: [
                Positioned.fill(
                  child: AetherHoverIndicatorLayer(
                    controller: _hover,
                    borderRadius: BorderRadius.circular(12),
                    lightAlpha: 0.048,
                    darkAlpha: 0.064,
                    pressLightAlpha: 0.09,
                    pressDarkAlpha: 0.12,
                    dangerAlpha: 0.11,
                    opacityPressDuration: const Duration(milliseconds: 110),
                    opacityEnterDuration: const Duration(milliseconds: 110),
                  ),
                ),
                MobileActionSheetItemList(
                  config: a,
                  colors: colors,
                  anyIcon: anyIcon,
                  hairline: hairline,
                  rowHeightAt: (i) => _rowHeightAt(a, i),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionSheet(
    BuildContext context,
    ActionSheetConfig a,
    AetherColorPalette colors,
  ) {
    final theme = AetherTheme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final reduce = theme.motion.reduceMotion;
    final reduceTransparency = theme.accessibility.reduceTransparency;
    final hairline = AetherTheme.layoutOf(context).hairline;
    final cardRadius = BorderRadius.circular(theme.shapes.lgIncreased);
    final cardFill = colors.surfaceContainerHigh.withValues(
      alpha: reduceTransparency ? 1.0 : (dark ? 0.96 : 0.98),
    );
    final cardBorder = theme.contrastLevel >= 0.8
        ? Border.all(color: colors.outlineVariant, width: hairline)
        : null;
    final progress = widget.progressListenable;
    return Focus(
      focusNode: _rowsFocus,
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        final k = event.logicalKey;
        if (k == LogicalKeyboardKey.arrowUp) {
          final next = _stepEnabled(a, -1);
          if (next >= 0) _syncActiveIndex(a, next, keyboard: true);
          return KeyEventResult.handled;
        }
        if (k == LogicalKeyboardKey.arrowDown) {
          final next = _stepEnabled(a, 1);
          if (next >= 0) _syncActiveIndex(a, next, keyboard: true);
          return KeyEventResult.handled;
        }
        if ((k == LogicalKeyboardKey.enter ||
                k == LogicalKeyboardKey.numpadEnter ||
                k == LogicalKeyboardKey.space) &&
            _activeIndex >= 0) {
          _triggerActionItem(a, _activeIndex);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onVerticalDragDown: (_) => begin(),
        onVerticalDragUpdate: (d) => drag(d.delta.dy),
        onVerticalDragEnd: (_) => release(),
        onVerticalDragCancel: () {
          if (dy != 0) {
            release(cancel: true);
          } else {
            clock = null;
          }
        },
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: ListenableBuilder(
              listenable: Listenable.merge([progress, position]),
              builder: (_, child) {
                final p = widget.progressValue().clamp(0.0, 1.0);
                final revealOpacity = math.min(1.0, p * 2.2);
                return Opacity(
                  opacity: revealOpacity,
                  child: FractionalTranslation(
                    translation: Offset(0, 1 - p),
                    child: Transform.translate(
                      offset: Offset(0, position.value),
                      child: Transform.scale(
                        alignment: Alignment.bottomCenter,
                        scale: 0.965 + 0.035 * p,
                        child: child,
                      ),
                    ),
                  ),
                );
              },
              child: Column(
                key: _cardKey,
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Flexible(
                    child: AetherElevationShadow(
                      elevation: 2,
                      borderRadius: cardRadius,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: cardFill,
                          borderRadius: cardRadius,
                          border: cardBorder,
                        ),
                        child: ClipRRect(
                          borderRadius: cardRadius,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              MouseRegion(
                                cursor: SystemMouseCursors.resizeUpDown,
                                child: SizedBox(
                                  height: 18,
                                  width: double.infinity,
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: Container(
                                      margin: const EdgeInsets.only(top: 8),
                                      width: 34,
                                      height: 4,
                                      decoration: BoxDecoration(
                                        color: colors.outlineVariant,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (a.title != null || a.message != null) ...[
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    4,
                                    16,
                                    10,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    spacing: 4,
                                    children: [
                                      if (a.title != null)
                                        Text(
                                          a.title!,
                                          textAlign: TextAlign.center,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                color: colors.onSurface,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      if (a.message != null)
                                        Text(
                                          a.message!,
                                          textAlign: TextAlign.center,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                    ],
                                  ),
                                ),
                                const AetherDivider(),
                              ],
                              Flexible(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  physics: const ClampingScrollPhysics(),
                                  child: _buildActionRows(a, colors),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (a.showCancel)
                    AnimatedScale(
                      scale: _cancelPressed ? 0.985 : 1.0,
                      duration: reduce
                          ? Duration.zero
                          : const Duration(milliseconds: 75),
                      curve: Curves.easeOutCubic,
                      child: AetherElevationShadow(
                        elevation: 2,
                        borderRadius: cardRadius,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: cardFill,
                            borderRadius: cardRadius,
                            border: cardBorder,
                          ),
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            onEnter: (_) =>
                                setState(() => _cancelHovered = true),
                            onExit: (_) => setState(() {
                              _cancelHovered = false;
                              _cancelPressed = false;
                            }),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapDown: (_) =>
                                  setState(() => _cancelPressed = true),
                              onTapUp: (_) =>
                                  setState(() => _cancelPressed = false),
                              onTapCancel: () =>
                                  setState(() => _cancelPressed = false),
                              onTap: () {
                                mobileTick(AetherHapticStyle.light);
                                widget.onClose();
                                a.onCancel?.call();
                              },
                              child: MobileTimedStateLayer(
                                hovered: _cancelHovered,
                                pressed: _cancelPressed,
                                color: colors.primary,
                                borderRadius: cardRadius,
                                child: SizedBox(
                                  height: 50,
                                  width: double.infinity,
                                  child: Center(
                                    child: Text(
                                      a.cancelLabel,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            color: colors.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AetherTheme.colorsOf(context);
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    position.reduceMotion = reduce;
    _hover.reduceMotion = reduce;
    return Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: _buildActionSheet(context, widget.config, colors),
        ),
      ),
    );
  }
}
