import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '../core/motion_effects.dart';
import '_internal/control_primitives.dart';
import '_internal/segmented_control_parts.dart';

class AetherSegment<T> {
  const AetherSegment({
    required this.value,
    required this.label,
    this.icon,
    this.enabled = true,
  });
  final T value;
  final String label;
  final bool enabled;
  final AetherIconName? icon;
}

class AetherSegmentedControl<T> extends StatefulWidget {
  const AetherSegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.size = AetherControlSize.standard,
    this.focusNode,
    this.dynamicLift,
    this.expand = true,
  });
  final List<AetherSegment<T>> segments;
  final T value;
  final ValueChanged<T>? onChanged;
  final AetherControlSize size;
  final FocusNode? focusNode;

  /// Vary shadow depth and surface illumination as the selection is lifted
  /// and dragged. When null, follows [AetherPerformanceProfile.dynamicLiftEnabled].
  final bool? dynamicLift;

  /// Expand to fill available width when true; size tightly to segment
  /// contents when false.
  final bool expand;
  @override
  State<AetherSegmentedControl<T>> createState() => _SegmentState<T>();
}

class _SegmentState<T> extends State<AetherSegmentedControl<T>>
    with ControlSpringsMixin<AetherSegmentedControl<T>> {
  final hover = AetherHoverIndicatorController(hideOnSelected: true);
  final mag = AetherMagneticController(
    maxOffsetX: 2.2,
    maxOffsetY: 1.2,
    pressedRetention: .45,
  );
  final owned = FocusNode();
  final detent = ControlMovingDetent();
  int? mouseDrag;
  bool _tapCancelled = false, _dragCancelled = false;
  FocusNode get node => widget.focusNode ?? owned;
  int get selected =>
      widget.segments.indexWhere((s) => s.value == widget.value);
  bool get enabled =>
      widget.onChanged != null && widget.segments.any((s) => s.enabled);
  late final position = spring(selected.toDouble()), lift = spring();
  late final dragDepth = spring();
  final _tintOpacity = AetherTimedScalar(0);
  final _glowOpacity = AetherTimedScalar(0);
  final _topSpecularOpacity = AetherTimedScalar(.85);
  final _capsuleBorderColor = AetherTimedColor(Colors.transparent);
  final List<AetherTimedScalar> _dividerOpacities = [];
  late final flexY = spring();
  int pressed = -1, preview = -1, _hoveredSeg = -1;
  double start = 0, startY = 0;
  double _lastCellWidth = 1.0;
  Offset? pointer;
  Offset _lastGlowLocal = Offset.zero;
  bool _colorsPrimed = false;
  bool _dynamicLift = true;
  bool get dragging => hover.dragging;
  AetherDepth? feel;
  AetherSpringPair get follow =>
      feel?.follow ?? AetherMotionTokens.segmentedFollow;
  AetherSpringPair get grip => feel?.grip ?? AetherMotionTokens.grabLift;
  double get cell =>
      math.max(1.0, (context.size!.width - 6) / widget.segments.length);
  int index(double x) =>
      ((x - 3) / cell).floor().clamp(0, widget.segments.length - 1);

  void _syncDividerCount() {
    final target = math.max(0, widget.segments.length - 1);
    while (_dividerOpacities.length > target) {
      _dividerOpacities.removeLast().dispose();
    }
    while (_dividerOpacities.length < target) {
      final idx = _dividerOpacities.length;
      final hidden =
          (position.value - idx).abs() < .72 ||
          (position.value - (idx + 1)).abs() < .72;
      _dividerOpacities.add(
        AetherTimedScalar(hidden ? 0.0 : .75)..reduceMotion = reduced,
      );
    }
  }

  void _updateDividers({bool snap = false}) {
    final hoverRect = hover.rect;
    final showHover = hover.primed && !dragging && hoverRect != null;
    final hoverPos = showHover
        ? ((hoverRect.center.dx - 3) / math.max(1.0, _lastCellWidth)) - .5
        : -99.0;
    for (var i = 0; i < _dividerOpacities.length; i++) {
      final hidden =
          (position.value - i).abs() < .72 ||
          (position.value - (i + 1)).abs() < .72 ||
          (showHover &&
              ((hoverPos - i).abs() < .65 || (hoverPos - (i + 1)).abs() < .65));
      final target = hidden ? 0.0 : .75;
      if (snap) {
        _dividerOpacities[i].snapTo(target);
      } else {
        _dividerOpacities[i].animateTo(
          target,
          duration: const Duration(milliseconds: 120),
        );
      }
    }
  }

  void _setHoveredSeg(int idx) {
    if (_hoveredSeg == idx) return;
    if (mounted) {
      setState(() => _hoveredSeg = idx);
    } else {
      _hoveredSeg = idx;
    }
  }

  @override
  void initState() {
    super.initState();
    assert(selected >= 0, 'Provide at least one segment and a matching value');
    position.addListener(_updateDividers);
    hover.addListener(_updateDividers);
    _syncDividerCount();
    _updateDividers(snap: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final suppressed = AetherTheme.modalityOf(context).hoverSuppressed;
    final nextLift =
        widget.dynamicLift ??
        AetherTheme.performanceOf(context).dynamicLiftEnabled;
    if (_dynamicLift && (!enabled || !nextLift)) {
      dragDepth.snapTo(0);
    }
    _dynamicLift = nextLift;
    final depth = AetherSurfaceLab.maybeOf(context)?.feel;
    if (feel != null && (reduced || depth == null)) {
      detent.reset();
      flexY.snapTo(0);
    }
    feel = reduced ? null : depth;
    mag.configure(
      reduceMotion: reduced,
      hoverSuppressed: suppressed,
      depth: feel,
    );
    hover
      ..hoverSuppressed = suppressed
      ..reduceMotion = reduced;
    _tintOpacity.reduceMotion = reduced;
    _glowOpacity.reduceMotion = reduced;
    _topSpecularOpacity.reduceMotion = reduced;
    _capsuleBorderColor.reduceMotion = reduced;
    for (final d in _dividerOpacities) {
      d.reduceMotion = reduced;
    }
    if (suppressed) {
      pointer = null;
      _glowOpacity.snapTo(0);
      _hoveredSeg = -1;
    }
  }

  @override
  void didUpdateWidget(AetherSegmentedControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    assert(selected >= 0, 'Provide at least one segment and a matching value');
    if (oldWidget.segments.length != widget.segments.length) {
      _syncDividerCount();
      _updateDividers(snap: true);
      _release();
    } else if (!enabled) {
      _release();
    }
    final nextLift =
        widget.dynamicLift ??
        AetherTheme.performanceOf(context).dynamicLiftEnabled;
    if (_dynamicLift && (!enabled || !nextLift)) {
      dragDepth.snapTo(0);
    }
    _dynamicLift = nextLift;
    if (!dragging) {
      position.drive(follow, false, selected.toDouble());
    }
    if (pointer != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _highlight();
      });
    }
  }

  @override
  void dispose() {
    position.removeListener(_updateDividers);
    hover.removeListener(_updateDividers);
    for (final d in _dividerOpacities) {
      d.dispose();
    }
    _tintOpacity.dispose();
    _glowOpacity.dispose();
    _topSpecularOpacity.dispose();
    _capsuleBorderColor.dispose();
    detent.reset();
    owned.dispose();
    hover.dispose();
    mag.dispose();
    super.dispose();
  }

  void _syncVisualStates() {
    final grabbed = enabled && (dragging || pressed == selected);
    final hoveredSelected =
        enabled &&
        !dragging &&
        !hover.hoverSuppressed &&
        pointer != null &&
        _hoveredSeg == selected;
    final dark =
        AetherTheme.colorsOf(context).scheme.brightness == Brightness.dark;
    final tintTarget = !enabled
        ? 0.0
        : dark
        ? (grabbed ? .12 : (dragging || hoveredSelected ? .08 : .04))
        : 0.0;
    final glowTarget = hoveredSelected && !grabbed ? (dark ? .16 : .18) : 0.0;
    final specularTarget = grabbed ? 1.0 : .85;
    final borderTarget = !enabled
        ? AetherTheme.colorsOf(context).outlineVariant
        : dark
        ? (grabbed
              ? const Color(0x60FFFFFF)
              : (hoveredSelected
                    ? const Color(0x52FFFFFF)
                    : const Color(0x3AFFFFFF)))
        : (grabbed
              ? const Color(0x2C000000)
              : (hoveredSelected
                    ? const Color(0x24000000)
                    : const Color(0x18000000)));
    if (!_colorsPrimed) {
      _colorsPrimed = true;
      _tintOpacity.snapTo(tintTarget);
      _glowOpacity.snapTo(glowTarget);
      _topSpecularOpacity.snapTo(specularTarget);
      _capsuleBorderColor.snapTo(borderTarget);
    } else {
      _tintOpacity.animateTo(
        tintTarget,
        duration: const Duration(milliseconds: 120),
      );
      _glowOpacity.animateTo(
        glowTarget,
        duration: const Duration(milliseconds: 140),
      );
      _topSpecularOpacity.animateTo(
        specularTarget,
        duration: const Duration(milliseconds: 100),
      );
      _capsuleBorderColor.animateTo(
        borderTarget,
        duration: const Duration(milliseconds: 120),
      );
    }
  }

  void _highlight() {
    final p = pointer;
    if (p == null || !enabled || dragging || !context.size!.contains(p)) {
      hover.pointerExit();
      hover.setPressed(false);
      mag.exit();
      _setHoveredSeg(-1);
      _syncVisualStates();
      return;
    }
    final i = index(p.dx);
    final rect = Rect.fromLTWH(3 + i * cell, 3, cell, context.size!.height - 6);
    _lastCellWidth = cell;
    hover
      ..pointerEnter()
      ..hover(i, rect, selected: i == selected || !widget.segments[i].enabled)
      ..setPressed(pressed == i && i != selected && !dragging);
    _setHoveredSeg(i);
    if (i == selected) {
      _lastGlowLocal = p - rect.topLeft;
      mag.track(_lastGlowLocal, rect.size);
    } else {
      mag.exit();
    }
    _syncVisualStates();
  }

  void _hover(PointerEvent e) {
    if (!hover.hoverSuppressed) {
      pointer = e.localPosition;
      _highlight();
    }
  }

  void _commit(int i) {
    if (i < 0 ||
        i >= widget.segments.length ||
        !enabled ||
        !widget.segments[i].enabled ||
        i == selected) {
      return;
    }
    controlFeedback();
    widget.onChanged!(widget.segments[i].value);
  }

  void _release() {
    detent.reset();
    mouseDrag = null;
    _tapCancelled = false;
    _dragCancelled = false;
    pressed = preview = -1;
    hover.setDragging(false);
    hover.setPressed(false);
    mag.pressed = false;
    lift.drive(grip, false);
    if (feel != null) flexY.drive(follow, false);
    if (_dynamicLift) dragDepth.drive(AetherMotionTokens.grabLift, false);
    position.drive(follow, false, selected.toDouble());
    _syncVisualStates();
  }

  void _end({bool cancel = false}) {
    if (pressed < 0) return;
    final i = dragging ? preview : pressed;
    setState(_release);
    if (!cancel) _commit(i);
    _highlight();
  }

  void _down(PointerDownEvent e) {
    if (e.buttons != kPrimaryButton) return;
    detent.reset();
    _tapCancelled = false;
    _dragCancelled = false;
    mouseDrag = feel != null && e.kind == PointerDeviceKind.mouse
        ? e.pointer
        : null;
    node.requestFocus();
    start = e.localPosition.dx;
    startY = e.localPosition.dy;
    final nextPressed = index(start);
    setState(() {
      pressed = nextPressed;
      if (pressed == selected) {
        lift.drive(grip, true);
        mag.pressed = true;
      } else {
        hover.setPressed(widget.segments[pressed].enabled);
      }
    });
    _syncVisualStates();
  }

  void _drag(Offset point) {
    if (pressed < 0) return;
    final dx = point.dx - start, dy = point.dy - startY;
    if (!dragging &&
        (feel == null ? dx.abs() <= 5 : dx.abs() < 1 && dy.abs() < 1)) {
      return;
    }
    if (!dragging) {
      hover.setDragging(true);
      hover.setPressed(false);
      if (_dynamicLift) {
        dragDepth.drive(AetherMotionTokens.grabLift, true);
      }
      mag.exit();
      lift.drive(grip, true);
      _syncVisualStates();
    }
    final raw = pressed + dx / cell;
    if (feel case final tuning?) {
      // Bounded vertical give; selection and hit tests remain horizontal.
      flexY.drive(follow, true, tuning.stretch(dy, 28));
    }
    final boundary = raw.clamp(0.0, widget.segments.length - 1.0);
    final over = raw - boundary;
    final goal = boundary + .22 * over / (1 + .45 * over.abs());
    var nearest = -1;
    for (var i = 0; i < widget.segments.length; i++) {
      if (widget.segments[i].enabled &&
          (nearest < 0 || (goal - i).abs() < (goal - nearest).abs())) {
        nearest = i;
      }
    }
    var target = goal;
    if (feel case final tuning?) {
      final moving = detent.track(
        raw,
        tuning.detent,
        widget.segments.length - 1,
        (stop) => position.drive(follow, false, stop),
        enabled: (i) => widget.segments[i].enabled,
      );
      target = over == 0
          ? tuning.engage(moving)
          : boundary + tuning.stretch(over * cell, cell * .42) / cell;
    }
    position.drive(follow, true, target);
    if (nearest != preview) setState(() => preview = nearest);
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (!enabled || event is KeyUpEvent) return KeyEventResult.ignored;
    final target = resolveSegmentedKeyIndex(
      event.logicalKey,
      selected,
      widget.segments,
    );
    if (target == null) return KeyEventResult.ignored;
    if (target >= 0) _commit(target);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context), m = AetherTheme.metricsOf(context);
    final dark = c.scheme.brightness == Brightness.dark;
    final elevation = AetherTheme.elevationOf(context);
    final shadow = elevation.shadows(enabled ? 1 : 0, color: c.shadow);
    final lab = AetherSurfaceLab.maybeOf(context);
    double amount() => lab?.handleLift(lift.value) ?? lift.value;
    Offset tug() => feel == null ? Offset.zero : Offset(0, flexY.value);
    final decorative = AetherTheme.performanceOf(context)
        .decorativeMotionEnabled;
    final depth = _dynamicLift && enabled && lab == null;
    final raised = depth ? elevation.shadows(2, color: c.shadow) : shadow;
    final moving = depth ? elevation.shadows(3, color: c.shadow) : shadow;
    final tint =
        depth && !AetherTheme.accessibilityOf(context).reduceTransparency;
    final active = preview >= 0 ? preview : selected;
    final line = AetherTheme.layoutOf(context).hairline;
    final high = AetherTheme.of(context).contrastLevel >= .8;
    final trackHeight = widget.size.height(m);
    _syncVisualStates();

    Widget buildTrack(double width) {
      final cellW = math.max(1.0, (width - 6) / widget.segments.length);
      _lastCellWidth = cellW;
      return SegmentedTrackSurface<T>(
        width: width,
        trackHeight: trackHeight,
        cellWidth: cellW,
        line: line,
        dark: dark,
        enabled: enabled,
        high: high,
        depth: depth,
        tint: tint,
        decorative: decorative,
        reduced: reduced,
        hasFeel: feel != null,
        colors: c,
        shadow: shadow,
        raised: raised,
        moving: moving,
        lab: lab,
        focusNode: node,
        hover: hover,
        position: position,
        lift: lift,
        mag: mag,
        flexY: flexY,
        dragDepth: dragDepth,
        tintOpacity: _tintOpacity,
        glowOpacity: _glowOpacity,
        topSpecularOpacity: _topSpecularOpacity,
        capsuleBorderColor: _capsuleBorderColor,
        dividerOpacities: _dividerOpacities,
        lastGlowLocal: () => _lastGlowLocal,
        segmentCount: widget.segments.length,
        amount: amount,
        tug: tug,
        onKeyEvent: _key,
        onHover: _hover,
        onExit: (_) {
          pointer = null;
          _highlight();
        },
        onPointerDown: enabled ? _down : null,
        onPointerUp: (e) {
          if (e.pointer == mouseDrag) _end();
        },
        onPointerCancel: (_) => _end(cancel: true),
        onPointerMove: (e) {
          if (e.kind == PointerDeviceKind.mouse) pointer = e.localPosition;
          if (e.pointer == mouseDrag) _drag(e.localPosition);
        },
        onTapUp: enabled ? (_) => _end() : null,
        onTapCancel: enabled
            ? () {
                _tapCancelled = true;
                if (_dragCancelled && !dragging) _end(cancel: true);
              }
            : null,
        onDragUpdate: enabled
            ? (d) {
                if (mouseDrag == null) _drag(d.localPosition);
              }
            : null,
        onDragEnd: enabled ? (_) => _end() : null,
        onDragCancel: enabled
            ? () {
                _dragCancelled = true;
                if (_tapCancelled && !dragging) _end(cancel: true);
              }
            : null,
        itemsRow: SegmentedItemRow<T>(
          segments: widget.segments,
          selected: selected,
          active: active,
          hoveredSeg: _hoveredSeg,
          pressed: pressed,
          enabled: enabled,
          dragging: dragging,
          reduced: reduced,
          size: widget.size,
          colors: c,
          mag: mag,
          lift: lift,
          lab: lab,
          amount: amount,
          onCommit: _commit,
        ),
      );
    }

    if (widget.expand) {
      return LayoutBuilder(
        builder: (_, constraints) =>
            buildTrack(constraints.constrainWidth(220)),
      );
    }
    final intrinsic = segmentedIntrinsicWidth(
      context,
      m,
      widget.size,
      widget.segments,
    );
    return LayoutBuilder(
      builder: (_, constraints) => buildTrack(
        constraints.hasBoundedWidth
            ? math.min(intrinsic, constraints.maxWidth)
            : intrinsic,
      ),
    );
  }
}
