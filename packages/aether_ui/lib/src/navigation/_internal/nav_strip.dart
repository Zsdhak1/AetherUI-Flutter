import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../../surface_lab.dart';
import 'nav_primitives.dart';
import 'nav_strip_dividers.dart';
import 'nav_strip_indicator.dart';

class NavStrip extends StatefulWidget {
  const NavStrip(
    this.kind,
    this.items,
    this.selected,
    this.change,
    this.builder, {
    super.key,
    this.compact = false,
    this.onDoubleTap,
    this.onReselected,
    this.enabled = true,
    this.itemEnabled,
    this.tone = AetherTone.primary,
    this.showActiveAccent = true,
    this.pillStyle = true,
    this.insetIndicator = true,
    this.dragToSwitch = true,
    this.isOverflowing = false,
    this.hapticEnabled = false,
    this.floatingRadius,
  });
  final NavStripKind kind;
  final List<Rect> items;
  final int selected;
  final ValueChanged<int> change;
  final ValueChanged<int>? onReselected;
  final Widget Function(int index, bool selected, bool hovered, bool pressed)
  builder;
  final bool compact,
      enabled,
      showActiveAccent,
      pillStyle,
      insetIndicator,
      dragToSwitch,
      isOverflowing,
      hapticEnabled;
  final List<bool>? itemEnabled;
  final AetherTone tone;
  final double? floatingRadius;
  final ValueChanged<int>? onDoubleTap;
  @override
  State<NavStrip> createState() => _StripState();
}

class _StripState extends State<NavStrip> {
  late final hover = AetherHoverIndicatorController(
    geometrySpec: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 680,
      dampingRatio: vertical ? 0.76 : 0.72,
    ),
  );
  final node = FocusNode();
  late final magnet = AetherMagneticController(
    maxOffsetX: vertical ? 1.8 : 2,
    maxOffsetY: vertical ? 1.2 : 1,
    pressedRetention: .45,
  );
  late final position = AetherSpringController(
    value: widget.selected.toDouble(),
  );
  final lift = AetherSpringController();
  bool get vertical => widget.kind == NavStripKind.rail;
  bool get tabs => widget.kind == NavStripKind.tabs;
  bool get navBar =>
      widget.kind == NavStripKind.docked ||
      widget.kind == NavStripKind.floating;
  AetherSpringPair get follow => vertical
      ? AetherMotionTokens.railFollow
      : tabs
      ? AetherMotionTokens.tabFollow
      : AetherMotionTokens.navigationBarFollow;
  static final barLift = (
    enter: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 1600,
      dampingRatio: .65,
    ),
    exit: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 950,
      dampingRatio: .65,
    ),
  );
  AetherSpringPair get bloom =>
      vertical || tabs ? AetherMotionTokens.grabLift : barLift;
  double axis(Offset p) => vertical ? p.dy : p.dx;
  double center(int i) => axis(widget.items[i].center);
  bool _isEnabled(int i) =>
      widget.enabled &&
      i >= 0 &&
      i < widget.items.length &&
      (widget.itemEnabled == null ||
          (i < widget.itemEnabled!.length && widget.itemEnabled![i]));

  int _firstEnabled() {
    for (var i = 0; i < widget.items.length; i++) {
      if (_isEnabled(i)) return i;
    }
    return -1;
  }

  int _lastEnabled() {
    for (var i = widget.items.length - 1; i >= 0; i--) {
      if (_isEnabled(i)) return i;
    }
    return -1;
  }

  int _stepEnabled(int delta) {
    for (
      var i = widget.selected + delta;
      i >= 0 && i < widget.items.length;
      i += delta
    ) {
      if (_isEnabled(i)) return i;
    }
    return -1;
  }

  int _nearestEnabled(int idx) {
    if (widget.items.isEmpty) return -1;
    final clamped = idx.clamp(0, widget.items.length - 1);
    if (_isEnabled(clamped)) return clamped;
    for (var d = 1; d < widget.items.length; d++) {
      if (clamped - d >= 0 && _isEnabled(clamped - d)) return clamped - d;
      if (clamped + d < widget.items.length && _isEnabled(clamped + d)) {
        return clamped + d;
      }
    }
    return -1;
  }

  int? pointer;
  double origin = 0;
  int? _originIndex;
  int? preview;
  bool _dragging = false;
  bool _focused = false;
  int _hoveredIndex = -1;
  int _pressedIndex = -1;
  int? _lastTapIndex;
  Offset? _lastTapPos;
  Stopwatch? _tapClock;
  final selectedKey = GlobalKey();
  bool get _grabbedActive =>
      widget.enabled && (_dragging || _pressedIndex == widget.selected);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = AetherTheme.motionOf(context).reduceMotion;
    position.reduceMotion = reduced;
    lift.reduceMotion = reduced;
  }

  void drive(
    AetherSpringController spring,
    AetherSpringSpec spec,
    double target,
  ) {
    spring
      ..updateSpec(spec)
      ..animateTo(target);
  }

  @override
  void didUpdateWidget(NavStrip old) {
    super.didUpdateWidget(old);
    if (old.items.length != widget.items.length ||
        old.selected != widget.selected) {
      reset();
      hover.pointerExit();
      magnet.exit();
      reveal();
    }
  }

  @override
  void initState() {
    super.initState();
    reveal();
  }

  void reveal() {
    if (!tabs && !vertical) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final item = selectedKey.currentContext;
      if (item == null || !mounted) return;
      final scroll = Scrollable.maybeOf(item)?.position;
      if (scroll != null && scroll.maxScrollExtent > 0) {
        scroll.ensureVisible(item.findRenderObject()!, alignment: .5);
      }
    });
  }

  @override
  void dispose() {
    node.dispose();
    magnet.dispose();
    hover.dispose();
    position.dispose();
    lift.dispose();
    super.dispose();
  }

  void _syncHoverPress() {
    final pressOnHover =
        widget.enabled &&
        !_dragging &&
        _pressedIndex >= 0 &&
        _pressedIndex == _hoveredIndex &&
        _pressedIndex != (preview ?? widget.selected) &&
        _isEnabled(_pressedIndex);
    hover.setPressed(pressOnHover);
  }

  void reset() {
    pointer = null;
    _originIndex = null;
    preview = null;
    _dragging = false;
    _pressedIndex = -1;
    hover.setDragging(false);
    hover.setPressed(false);
    drive(lift, bloom.exit, 0);
    drive(position, follow.exit, widget.selected.toDouble());
  }

  double _rubberBandEdge(double rawPos, int edge, double d, double span) {
    if (vertical || tabs) {
      final ref = vertical ? 64.0 : 80.0;
      final over = (d.abs() * span) / ref;
      final band = ref * ((over * 0.22) / (1.0 + over * 0.45));
      return edge + d.sign * (band / math.max(1.0, span));
    }
    return edge + d.sign * .26 * (1 - math.exp(-d.abs() / .45));
  }

  double fractional(double x) {
    if (widget.items.isEmpty) return 0.0;
    final last = widget.items.length - 1;
    if (x < center(0) || x > center(last)) {
      final edge = x < center(0) ? 0 : last;
      final r = widget.items[edge];
      final span = vertical ? r.height : r.width;
      if (span <= 0) return edge.toDouble();
      final d = (x - center(edge)) / span;
      return _rubberBandEdge(edge + d, edge, d, span);
    }
    for (var i = 1; i <= last; i++) {
      if (x <= center(i)) {
        final delta = center(i) - center(i - 1);
        if (delta <= 0) return i.toDouble();
        return i - 1 + (x - center(i - 1)) / delta;
      }
    }
    return last.toDouble();
  }

  void _activate(int index) {
    if (!_isEnabled(index)) return;
    if (widget.hapticEnabled) {
      unawaited(AetherHaptics.shared.trigger(AetherHapticStyle.selection));
    }
    if (index == widget.selected) {
      widget.onReselected?.call(index);
    } else {
      widget.change(index);
    }
  }

  void move(DragUpdateDetails d) {
    if (!widget.enabled ||
        !widget.dragToSwitch ||
        widget.isOverflowing ||
        widget.items.length <= 1) {
      return;
    }
    if (pointer == null) return;
    final delta = axis(d.globalPosition) - origin;
    if (!_dragging && delta.abs() < 5) return;
    _lastTapIndex = null;
    final startIdx = _originIndex ?? widget.selected;
    final value = fractional(center(startIdx) + delta);
    final next = _nearestEnabled(value.round());
    if (!_dragging) {
      _dragging = true;
      hover.setDragging(true);
      hover.setPressed(false);
      drive(lift, bloom.enter, 1);
    }
    if (preview != next && next >= 0) setState(() => preview = next);
    drive(position, follow.enter, value);
  }

  void finish([bool cancel = false]) {
    final next = preview;
    final wasDragging = _dragging;
    setState(reset);
    if (!cancel && wasDragging && next != null && next != widget.selected) {
      _activate(next);
    }
  }

  Rect pill(int i) {
    if (widget.items.isEmpty) return Rect.zero;
    final r = widget.items[i.clamp(0, widget.items.length - 1)];
    return switch (widget.kind) {
      NavStripKind.rail => r.deflate(4),
      NavStripKind.tabs =>
        widget.pillStyle ? r.deflate(widget.compact ? 2 : 4) : r,
      NavStripKind.docked => Rect.fromCenter(
        center: Offset(r.center.dx, 26),
        width: math.min(64, math.max(1, r.width - 4)),
        height: 32,
      ),
      NavStripKind.floating => Rect.fromCenter(
        center: r.center,
        width: math.min(84, math.max(1, r.width - 6)),
        height: r.height - 10,
      ),
    };
  }

  Rect hoverRectFor(int i) {
    final r = widget.items[i];
    if (tabs && !widget.pillStyle) {
      return Rect.fromLTWH(r.left, 2, r.width, math.max(0, r.height - 5));
    }
    return pill(i);
  }

  Widget active(
    Color color,
    Color accent,
    double radius,
    AetherSurfaceLab? lab,
  ) => NavStripActiveIndicator(
    position: position,
    lift: lift,
    magnet: magnet,
    items: widget.items,
    pillFor: pill,
    vertical: vertical,
    tabs: tabs,
    pillStyle: widget.pillStyle,
    insetIndicator: widget.insetIndicator,
    compact: widget.compact,
    enabled: widget.enabled,
    dragging: _dragging,
    grabbedActive: _grabbedActive,
    showActiveAccent: widget.showActiveAccent,
    color: color,
    accent: accent,
    radius: radius,
    lab: lab,
  );

  void _handleTapUp(int i, TapUpDetails details) {
    if (!_isEnabled(i)) return;
    final onDouble = widget.onDoubleTap;
    if (onDouble != null &&
        _lastTapIndex == i &&
        _lastTapPos != null &&
        _tapClock != null &&
        _tapClock!.elapsed <= kDoubleTapTimeout &&
        (_lastTapPos! - details.globalPosition).distance <= kDoubleTapSlop) {
      _lastTapIndex = null;
      _lastTapPos = null;
      _tapClock = null;
      if (i != widget.selected) _activate(i);
      onDouble(i);
      return;
    }
    _lastTapIndex = i;
    _lastTapPos = details.globalPosition;
    _tapClock = GestureBinding.instance.samplingClock.stopwatch()..start();
    _activate(i);
  }

  Widget item(int i) {
    final enabled = _isEnabled(i);
    final current = i == widget.selected;
    final visual = i == (preview ?? widget.selected);
    final hovered = _hoveredIndex == i;
    final pressed = _pressedIndex == i && enabled;
    final canDrag =
        enabled &&
        widget.dragToSwitch &&
        !widget.isOverflowing &&
        widget.items.length > 1;
    return NavStripItemCell(
      index: i,
      enabled: enabled,
      current: current,
      visual: visual,
      hovered: hovered,
      pressed: pressed,
      canDrag: canDrag,
      tabs: tabs,
      vertical: vertical,
      navBar: navBar,
      pillStyle: widget.pillStyle,
      dragging: _dragging,
      tone: widget.tone,
      lift: lift,
      magnet: magnet,
      selectedKey: selectedKey,
      rawChild: widget.builder(i, visual, hovered, pressed),
      onPointerDown: (e) {
        if (!enabled || e.buttons != kPrimaryButton) return;
        node.requestFocus();
        if (pointer == null) {
          pointer = e.pointer;
          origin = axis(e.position);
          _originIndex = i;
          setState(() => _pressedIndex = i);
          _syncHoverPress();
          if (current) drive(lift, bloom.enter, 1);
        }
      },
      onPointerCancel: (e) {
        if (e.pointer == pointer) finish(true);
      },
      onPointerUp: (e) {
        if (e.pointer == pointer && !_dragging) finish(true);
      },
      onTapUp: enabled ? (d) => _handleTapUp(i, d) : null,
      onDragUpdate: move,
      onDragEnd: finish,
      onDragCancel: () => finish(true),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final c = AetherTheme.colorsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    final radius = tabs && widget.compact
        ? shapes.sm
        : vertical || tabs
        ? shapes.md
        : widget.kind == NavStripKind.floating
        ? math.max(12.0, math.min((widget.floatingRadius ?? 36) - 5, 31.0))
        : 16.0;
    final focusRadius = vertical
        ? shapes.sm
        : tabs
        ? shapes.md
        : widget.kind == NavStripKind.floating
        ? (widget.floatingRadius ?? 36)
        : shapes.md;
    final pillFill = navContainer(
      c,
      widget.tone,
      dockedPrimary: widget.kind == NavStripKind.docked,
    );
    final accent = navAccent(c, widget.tone);
    final focusColor = navFocusColor(c, widget.tone);

    final lightAlpha = navBar ? 0.08 : 0.06;
    final darkAlpha = 0.08;
    final pressLightAlpha = navBar ? 0.12 : 0.10;
    final pressDarkAlpha = 0.12;
    final enterScale = vertical ? 0.96 : (tabs ? 0.94 : 1.0);
    final pressScale = vertical ? 0.975 : 0.96;
    final stretchX = tabs ? 0.06 : 0.0;
    final stretchY = vertical ? 0.05 : (tabs ? -0.04 : 0.0);
    final velDivisor = vertical ? 1400.0 : 1800.0;
    final pressDur = Duration(milliseconds: tabs ? 40 : 45);
    final showTabDividers = tabs && widget.pillStyle && widget.items.length > 1;

    return Focus(
      focusNode: node,
      onFocusChange: (v) {
        if (_focused != v) setState(() => _focused = v);
      },
      onKeyEvent: (_, e) {
        if (!widget.enabled || e is KeyUpEvent) return KeyEventResult.ignored;
        final key = e.logicalKey;
        if (key == LogicalKeyboardKey.home) {
          final first = _firstEnabled();
          if (first >= 0) _activate(first);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.end) {
          final last = _lastEnabled();
          if (last >= 0) _activate(last);
          return KeyEventResult.handled;
        }
        final step =
            key ==
                (vertical
                    ? LogicalKeyboardKey.arrowDown
                    : LogicalKeyboardKey.arrowRight)
            ? 1
            : key ==
                  (vertical
                      ? LogicalKeyboardKey.arrowUp
                      : LogicalKeyboardKey.arrowLeft)
            ? -1
            : 0;
        if (step == 0) return KeyEventResult.ignored;
        final next = _stepEnabled(step);
        if (next >= 0) _activate(next);
        return KeyEventResult.handled;
      },
      child: AetherFocusRing(
        focused: _focused,
        color: focusColor,
        borderRadius: BorderRadius.circular(focusRadius),
        gap: -shapes.focusRingWidth,
        width: shapes.focusRingWidth,
        child: NavHoverSurface(
          widget.items,
          [for (var i = 0; i < widget.items.length; i++) item(i)],
          hoverRects: [
            for (var i = 0; i < widget.items.length; i++) hoverRectFor(i),
          ],
          enabledIndices: [
            for (var i = 0; i < widget.items.length; i++) _isEnabled(i),
          ],
          enabled: widget.enabled,
          selected: preview ?? widget.selected,
          controller: hover,
          radius: vertical
              ? shapes.sm
              : tabs
              ? (widget.compact ? shapes.sm : shapes.sm)
              : radius,
          lightAlpha: lightAlpha,
          darkAlpha: darkAlpha,
          pressLightAlpha: pressLightAlpha,
          pressDarkAlpha: pressDarkAlpha,
          enterScale: enterScale,
          pressScale: pressScale,
          velocityStretchX: stretchX,
          velocityStretchY: stretchY,
          velocityDivisor: velDivisor,
          scaleEnterDuration: const Duration(milliseconds: 160),
          scalePressDuration: pressDur,
          opacityEnterDuration: const Duration(milliseconds: 140),
          opacityPressDuration: pressDur,
          onHoveredChanged: (idx) {
            if (_hoveredIndex != idx) {
              setState(() => _hoveredIndex = idx);
              _syncHoverPress();
            }
          },
          background: Stack(
            clipBehavior: Clip.none,
            children: [
              if (showTabDividers)
                Positioned.fill(
                  child: NavTabDividers(
                    items: widget.items,
                    pillRect: pill,
                    position: position,
                    hover: hover,
                  ),
                ),
              active(
                pillFill,
                accent,
                radius,
                AetherSurfaceLab.maybeOf(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
