import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../core/motion_effects.dart';

class AetherScrollBar extends StatefulWidget {
  const AetherScrollBar({
    super.key,
    required this.controller,
    required this.child,
    this.axis = Axis.vertical,
    this.alwaysVisible = false,
    this.showTrackOnHover = true,
    this.tone = AetherTone.primary,
    this.policy = AetherScrollBarPolicy.asNeeded,
    this.crossAxisActive,
    this.cornerInset = 0.0,
    this.onActiveChanged,
  });
  final ScrollController controller;
  final Widget child;
  final Axis axis;
  final bool alwaysVisible, showTrackOnHover;
  final AetherTone tone;
  final AetherScrollBarPolicy policy;
  final ValueListenable<bool>? crossAxisActive;
  final double cornerInset;
  final ValueChanged<bool>? onActiveChanged;
  @override
  State<AetherScrollBar> createState() => _ScrollState();
}

class _ScrollState extends State<AetherScrollBar> {
  final _trackOpacity = AetherTimedScalar(0.0);
  final _thumbThickness = AetherTimedScalar(5.0);
  final _thumbOpacity = AetherTimedScalar(0.0);
  final _thumbColor = AetherTimedColor(Colors.transparent);
  Timer? _hideTimer;
  bool _scrollActive = false;
  bool _hovered = false;
  bool _pressed = false;
  bool _primed = false;
  bool _dark = true;
  bool _reduced = false;
  AetherColorPalette? _colors;
  double _dragStartOffset = 0;
  double _dragStartPointer = 0;

  bool get _isVertical => widget.axis == Axis.vertical;
  bool get _crossActive => widget.crossAxisActive?.value ?? false;

  bool get _scrollable {
    final c = widget.controller;
    return c.positions.length == 1 &&
        c.position.hasContentDimensions &&
        c.position.hasPixels &&
        c.position.maxScrollExtent > 0.5;
  }

  void _setScrollActive(bool v) {
    if (_scrollActive == v) return;
    _scrollActive = v;
    widget.onActiveChanged?.call(v || _hovered || _pressed);
  }

  void _reveal() {
    _hideTimer?.cancel();
    _setScrollActive(true);
    _sync(context);
    if (!_hovered && !_pressed) {
      _hideTimer = Timer(const Duration(milliseconds: 750), () {
        if (!mounted) return;
        _setScrollActive(false);
        _sync(context);
      });
    }
  }

  void _onCrossChanged() {
    if (!mounted) return;
    _sync(context);
  }

  void _sync(BuildContext context, {bool snap = false}) {
    if (!mounted) return;
    final c = _colors;
    if (c == null) return;
    final accent = widget.tone == AetherTone.neutral
        ? c.onSurface
        : widget.tone.resolve(c).base;
    final scrollable = _scrollable;
    final shouldShow =
        scrollable &&
        widget.policy != AetherScrollBarPolicy.alwaysOff &&
        (widget.alwaysVisible ||
            widget.policy == AetherScrollBarPolicy.alwaysOn ||
            _scrollActive ||
            _crossActive ||
            _hovered ||
            _pressed);
    final trackTarget =
        (widget.showTrackOnHover && scrollable && (_hovered || _pressed))
        ? (_dark ? 0.10 : 0.07)
        : 0.0;
    final thickTarget = _pressed ? 8.0 : (_hovered ? 7.0 : 5.0);
    final thumbOpTarget = shouldShow
        ? (_pressed ? 0.92 : (_hovered ? 0.72 : 0.46))
        : 0.0;
    final thumbColTarget = _pressed
        ? accent
        : (_hovered ? c.onSurfaceVariant : c.outline);

    if (snap || !_primed) {
      _primed = true;
      _trackOpacity.snapTo(trackTarget);
      _thumbThickness.snapTo(thickTarget);
      _thumbOpacity.snapTo(thumbOpTarget);
      _thumbColor.snapTo(thumbColTarget);
      return;
    }
    _trackOpacity.animateTo(
      trackTarget,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOutCubic,
    );
    _thumbThickness.animateTo(
      thickTarget,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
    );
    _thumbOpacity.animateTo(
      thumbOpTarget,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
    );
    _thumbColor.animateTo(
      thumbColTarget,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void initState() {
    super.initState();
    widget.crossAxisActive?.addListener(_onCrossChanged);
    widget.controller.addListener(_onControllerTick);
  }

  void _onControllerTick() {
    if (mounted) _sync(context);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final c = AetherTheme.colorsOf(context);
    _colors = c;
    _dark = c.scheme.brightness == Brightness.dark;
    _reduced = AetherTheme.motionOf(context).reduceMotion;
    _trackOpacity.reduceMotion = _reduced;
    _thumbThickness.reduceMotion = _reduced;
    _thumbOpacity.reduceMotion = _reduced;
    _thumbColor.reduceMotion = _reduced;
    _sync(context, snap: !_primed);
  }

  @override
  void didUpdateWidget(AetherScrollBar old) {
    super.didUpdateWidget(old);
    if (old.crossAxisActive != widget.crossAxisActive) {
      old.crossAxisActive?.removeListener(_onCrossChanged);
      widget.crossAxisActive?.addListener(_onCrossChanged);
    }
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onControllerTick);
      widget.controller.addListener(_onControllerTick);
    }
    _sync(context);
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    widget.crossAxisActive?.removeListener(_onCrossChanged);
    widget.controller.removeListener(_onControllerTick);
    _trackOpacity.dispose();
    _thumbThickness.dispose();
    _thumbOpacity.dispose();
    _thumbColor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final hideBar = widget.policy == AetherScrollBarPolicy.alwaysOff;
    final merged = Listenable.merge([
      widget.controller,
      _trackOpacity,
      _thumbThickness,
      _thumbOpacity,
      _thumbColor,
    ]);

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.axis == widget.axis) {
          final targetCtrl = n.context == null
              ? null
              : Scrollable.maybeOf(n.context!)?.widget.controller;
          if (targetCtrl == widget.controller ||
              (targetCtrl == null && n.depth == 0)) {
            _reveal();
          }
        }
        return false;
      },
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          ScrollConfiguration(
            behavior: ScrollConfiguration.of(context)
                .copyWith(scrollbars: false),
            child: widget.child,
          ),
          if (!hideBar)
            Positioned(
              left: _isVertical ? (isRtl ? 0 : null) : 0,
              right: _isVertical ? (isRtl ? null : 0) : widget.cornerInset,
              top: _isVertical ? 0 : null,
              bottom: _isVertical ? widget.cornerInset : 0,
              width: _isVertical ? 12 : null,
              height: _isVertical ? null : 12,
              child: LayoutBuilder(
                builder: (context, box) {
                  final trackSpan = math.max(
                    0.0,
                    (_isVertical ? box.maxHeight : box.maxWidth) - 4.0,
                  );
                  return MouseRegion(
                    cursor: _scrollable
                        ? SystemMouseCursors.click
                        : MouseCursor.defer,
                    onEnter: (_) {
                      _hovered = true;
                      widget.onActiveChanged?.call(true);
                      _reveal();
                    },
                    onExit: (_) {
                      _hovered = false;
                      if (!_pressed) {
                        widget.onActiveChanged?.call(_scrollActive);
                        _reveal();
                      }
                    },
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTapDown: (d) {
                        if (!_scrollable) return;
                        final pos = widget.controller.position;
                        final max = pos.maxScrollExtent;
                        final total = max + pos.viewportDimension;
                        final frac = (pos.viewportDimension / total).clamp(
                          0.12,
                          1.0,
                        );
                        final thumbLen = trackSpan * frac;
                        final avail = math.max(1.0, trackSpan - thumbLen);
                        final thumbStart =
                            avail * (pos.pixels / max).clamp(0.0, 1.0);
                        final local =
                            (_isVertical
                                ? d.localPosition.dy
                                : d.localPosition.dx) -
                            2.0;
                        // Avoid jumping when grabbing the thumb directly to drag.
                        if (local >= thumbStart &&
                            local <= thumbStart + thumbLen) {
                          return;
                        }
                        final target = ((local - thumbLen / 2) / avail).clamp(
                          0.0,
                          1.0,
                        );
                        widget.controller.jumpTo(target * max);
                      },
                      onVerticalDragStart: _isVertical
                          ? (d) {
                              if (!_scrollable) return;
                              _pressed = true;
                              _dragStartOffset = widget.controller.offset;
                              _dragStartPointer = d.localPosition.dy;
                              _sync(context);
                            }
                          : null,
                      onVerticalDragUpdate: _isVertical
                          ? (d) {
                              if (!_scrollable) return;
                              final pos = widget.controller.position;
                              final max = pos.maxScrollExtent;
                              final total = max + pos.viewportDimension;
                              final frac = (pos.viewportDimension / total)
                                  .clamp(0.12, 1.0);
                              final avail = math.max(
                                1.0,
                                trackSpan - trackSpan * frac,
                              );
                              final delta =
                                  (d.localPosition.dy - _dragStartPointer) /
                                  avail *
                                  max;
                              widget.controller.jumpTo(
                                (_dragStartOffset + delta).clamp(0.0, max),
                              );
                            }
                          : null,
                      onVerticalDragEnd: _isVertical
                          ? (_) {
                              _pressed = false;
                              _reveal();
                            }
                          : null,
                      onVerticalDragCancel: _isVertical
                          ? () {
                              _pressed = false;
                              _reveal();
                            }
                          : null,
                      onHorizontalDragStart: !_isVertical
                          ? (d) {
                              if (!_scrollable) return;
                              _pressed = true;
                              _dragStartOffset = widget.controller.offset;
                              _dragStartPointer = d.localPosition.dx;
                              _sync(context);
                            }
                          : null,
                      onHorizontalDragUpdate: !_isVertical
                          ? (d) {
                              if (!_scrollable) return;
                              final pos = widget.controller.position;
                              final max = pos.maxScrollExtent;
                              final total = max + pos.viewportDimension;
                              final frac = (pos.viewportDimension / total)
                                  .clamp(0.12, 1.0);
                              final avail = math.max(
                                1.0,
                                trackSpan - trackSpan * frac,
                              );
                              final delta =
                                  (d.localPosition.dx - _dragStartPointer) /
                                  avail *
                                  max;
                              widget.controller.jumpTo(
                                (_dragStartOffset + delta).clamp(0.0, max),
                              );
                            }
                          : null,
                      onHorizontalDragEnd: !_isVertical
                          ? (_) {
                              _pressed = false;
                              _reveal();
                            }
                          : null,
                      onHorizontalDragCancel: !_isVertical
                          ? () {
                              _pressed = false;
                              _reveal();
                            }
                          : null,
                      child: ListenableBuilder(
                        listenable: merged,
                        builder: (_, _) {
                          final scrollable = _scrollable;
                          double thumbPos = 0.0, thumbLen = 0.0;
                          if (scrollable && trackSpan > 0) {
                            final pos = widget.controller.position;
                            final max = pos.maxScrollExtent;
                            final total = max + pos.viewportDimension;
                            final frac = (pos.viewportDimension / total).clamp(
                              0.12,
                              1.0,
                            );
                            thumbLen = trackSpan * frac;
                            final avail = math.max(0.0, trackSpan - thumbLen);
                            thumbPos =
                                avail * (pos.pixels / max).clamp(0.0, 1.0);
                          }
                          final thick = _thumbThickness.value;
                          return CustomPaint(
                            size: Size.infinite,
                            painter: _ScrollBarPainter(
                              vertical: _isVertical,
                              rtl: isRtl,
                              trackOpacity: _trackOpacity.value,
                              trackColor: c.onSurface,
                              thumbOpacity: _thumbOpacity.value,
                              thumbColor: _thumbColor.value,
                              thumbPos: thumbPos + 2.0,
                              thumbLen: thumbLen,
                              thumbThickness: thick,
                              scrollable: scrollable,
                            ),
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _ScrollBarPainter extends CustomPainter {
  _ScrollBarPainter({
    required this.vertical,
    required this.rtl,
    required this.trackOpacity,
    required this.trackColor,
    required this.thumbOpacity,
    required this.thumbColor,
    required this.thumbPos,
    required this.thumbLen,
    required this.thumbThickness,
    required this.scrollable,
  });
  final bool vertical, rtl, scrollable;
  final double trackOpacity, thumbOpacity, thumbPos, thumbLen, thumbThickness;
  final Color trackColor, thumbColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (trackOpacity > 0.002) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
        Paint()
          ..color = trackColor.withValues(alpha: trackColor.a * trackOpacity),
      );
    }
    if (!scrollable || thumbOpacity <= 0.002 || thumbLen <= 0.5) return;
    final Rect thumbRect;
    if (vertical) {
      final x = rtl ? 2.0 : (size.width - 2.0 - thumbThickness);
      thumbRect = Rect.fromLTWH(x, thumbPos, thumbThickness, thumbLen);
    } else {
      final y = size.height - 2.0 - thumbThickness;
      thumbRect = Rect.fromLTWH(thumbPos, y, thumbLen, thumbThickness);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(thumbRect, Radius.circular(thumbThickness * 0.5)),
      Paint()
        ..color = thumbColor.withValues(alpha: thumbColor.a * thumbOpacity),
    );
  }

  @override
  bool shouldRepaint(_ScrollBarPainter old) =>
      old.vertical != vertical ||
      old.rtl != rtl ||
      old.trackOpacity != trackOpacity ||
      old.trackColor != trackColor ||
      old.thumbOpacity != thumbOpacity ||
      old.thumbColor != thumbColor ||
      old.thumbPos != thumbPos ||
      old.thumbLen != thumbLen ||
      old.thumbThickness != thumbThickness ||
      old.scrollable != scrollable;
}
