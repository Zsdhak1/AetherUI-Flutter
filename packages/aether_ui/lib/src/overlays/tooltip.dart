import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '../core/motion_effects.dart';
import '_internal/popup_positioning.dart';
import 'overlay_host.dart';

enum AetherTooltipPlacement { top, bottom, start, end }

class AetherTooltipController {
  _TooltipState? _state;

  void showTemporarily([
    Duration duration = const Duration(milliseconds: 2000),
  ]) {
    _state?.showTemporarily(duration);
  }

  void hide() {
    _state?._hideNow();
  }
}

class AetherTooltip extends StatefulWidget {
  const AetherTooltip({
    super.key,
    required this.child,
    this.message,
    this.richMessage,
    this.content,
    this.shortcut,
    this.preferAbove = true,
    this.placement,
    this.maxWidth = 280,
    this.maxLines = 2,
    this.delay = const Duration(milliseconds: 280),
    this.timeout = const Duration(milliseconds: 5000),
    this.showArrow = true,
    this.controller,
  }) : assert(
         message != null || richMessage != null || content != null,
         'Provide message, richMessage, or content',
       ),
       assert(maxWidth > 0),
       assert(maxLines == null || maxLines > 0);
  final Widget child;
  final String? message;
  final InlineSpan? richMessage;
  final Widget? content;
  final String? shortcut;
  final bool preferAbove, showArrow;
  final AetherTooltipPlacement? placement;
  final double maxWidth;
  final int? maxLines;
  final Duration delay;
  final Duration? timeout;
  final AetherTooltipController? controller;
  @override
  State<AetherTooltip> createState() => _TooltipState();
}

class _TooltipState extends State<AetherTooltip> {
  final handle = AetherOverlayController();
  final _caretState = TooltipCaretState();
  ValueListenable<bool>? _keyboard;
  Timer? timer;
  Timer? _timeoutTimer;
  bool hovered = false,
      focused = false,
      suppressed = false,
      _dismissedByPress = false,
      _focusFromPointer = false,
      _tempVisible = false;

  static const _enterScaleCurve = AetherOutBackCurve(1.1);

  bool get _shouldShow {
    if (_tempVisible) return true;
    if (suppressed) return false;
    final pointerHovered = hovered && !_dismissedByPress;
    final keyboardFocused =
        focused &&
        (_keyboard?.value ?? false) &&
        !_focusFromPointer &&
        !_dismissedByPress;
    return pointerHovered || keyboardFocused;
  }

  void _openWithTimeout() {
    handle.open();
    _timeoutTimer?.cancel();
    final t = widget.timeout;
    if (t != null && t > Duration.zero) {
      _timeoutTimer = Timer(t, () {
        if (!mounted) return;
        _tempVisible = false;
        handle.close();
      });
    }
  }

  void showTemporarily(Duration duration) {
    final ms = math.max(400, duration.inMilliseconds);
    timer?.cancel();
    _timeoutTimer?.cancel();
    _tempVisible = true;
    handle.open();
    _timeoutTimer = Timer(Duration(milliseconds: ms), () {
      if (!mounted) return;
      _tempVisible = false;
      update();
    });
  }

  void _hideNow() {
    timer?.cancel();
    _timeoutTimer?.cancel();
    _tempVisible = false;
    handle.close();
  }

  void update() {
    timer?.cancel();
    if (!_shouldShow) {
      _timeoutTimer?.cancel();
      handle.close();
      return;
    }
    if (handle.isOpen && overlayAnchorOf(handle)?.isClosing != true) return;
    timer = Timer(widget.delay, _openWithTimeout);
  }

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(AetherTooltip old) {
    super.didUpdateWidget(old);
    if (widget.controller != old.controller) {
      if (old.controller?._state == this) old.controller?._state = null;
      widget.controller?._state = this;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextKeyboard = AetherTheme.inputOf(context).keyboardHighlight;
    if (_keyboard != nextKeyboard) {
      _keyboard?.removeListener(update);
      _keyboard = nextKeyboard..addListener(update);
    }
    final next = AetherTheme.modalityOf(context).hoverSuppressed;
    if (next != suppressed) {
      suppressed = next;
      update();
    }
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    _keyboard?.removeListener(update);
    timer?.cancel();
    _timeoutTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final semanticTip = widget.message ?? widget.richMessage?.toPlainText();
    final resolvedPlacement =
        widget.placement ??
        (widget.preferAbove
            ? AetherTooltipPlacement.top
            : AetherTooltipPlacement.bottom);
    return AetherOverlayAnchor(
      controller: handle,
      passive: true,
      layer: AetherOverlayLayer.tooltip,
      transitionDurations: const (
        enter: Duration(milliseconds: 165),
        exit: Duration(milliseconds: 85),
      ),
      transitionCurves: const (enter: Curves.linear, exit: Curves.linear),
      builder: (context, rect, size, c) {
        final owner = overlayAnchorOf(c)!;
        final colors = AetherTheme.colorsOf(context);
        final style = Theme.of(context).textTheme.labelMedium!
            .copyWith(color: colors.inverseOnSurface);
        final padding = MediaQuery.paddingOf(context);
        final safe = padding.copyWith(
          bottom: padding.bottom + MediaQuery.viewInsetsOf(context).bottom,
        );
        final overflow = widget.maxLines == null
            ? TextOverflow.visible
            : TextOverflow.ellipsis;
        final Widget body = widget.content != null
            ? DefaultTextStyle(style: style, child: widget.content!)
            : widget.richMessage != null
            ? Text.rich(
                widget.richMessage!,
                style: style,
                maxLines: widget.maxLines,
                overflow: overflow,
              )
            : Text(
                widget.message!,
                style: style,
                maxLines: widget.maxLines,
                overflow: overflow,
              );
        final tipCard = Builder(
          builder: (ctx) {
            final lab = AetherSurfaceLab.maybeOf(ctx);
            final mono = AetherTheme.typographyOf(ctx).monoBody;
            final tipRadius = BorderRadius.circular(
              AetherTheme.shapesOf(ctx).sm,
            );
            final row = Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Flexible(child: body),
                  if (widget.shortcut != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.inverseOnSurface.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: colors.inverseOnSurface.withValues(alpha: .24),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        widget.shortcut!,
                        style: style.copyWith(
                          fontFamily: mono.fontFamily,
                          fontFamilyFallback: mono.fontFamilyFallback,
                          fontSize: 11,
                          color: colors.inverseOnSurface,
                        ),
                      ),
                    ),
                ],
              ),
            );
            final surface = AetherSurfaceBox(
              lab: lab,
              borderRadius: tipRadius,
              fill: colors.inverseSurface,
              height: 1.1,
              child: row,
            );
            if (!widget.showArrow) return surface;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _TooltipCaretPainter(
                      state: _caretState,
                      color: colors.inverseSurface,
                    ),
                  ),
                ),
                surface,
              ],
            );
          },
        );
        return ListenableBuilder(
          listenable: owner.width,
          child: tipCard,
          builder: (_, child) {
            final raw = owner.width.value.clamp(0.0, 1.0);
            final closing = owner.isClosing;
            final double opacity, scale, travel;
            if (owner.width.reduceMotion) {
              opacity = closing ? 0.0 : 1.0;
              scale = 1.0;
              travel = 0.0;
            } else if (closing) {
              final e = 1.0 - Curves.easeInCubic.transform(1.0 - raw);
              opacity = e;
              scale = 0.95 + 0.05 * e;
              travel = 0.0;
            } else {
              opacity = Curves.easeOutCubic.transform(
                (raw * 165.0 / 120.0).clamp(0.0, 1.0),
              );
              scale = 0.92 + 0.08 * _enterScaleCurve.transform(raw);
              travel = 5.0 * (1.0 - Curves.easeOutCubic.transform(raw));
            }
            return CustomSingleChildLayout(
              delegate: OverlayTooltipPositionDelegate(
                anchor: rect,
                safe: safe,
                maxWidth: widget.maxWidth,
                placement: resolvedPlacement,
                textDirection: Directionality.of(context),
                travel: travel,
                caretState: _caretState,
              ),
              child: Opacity(
                opacity: opacity.clamp(0.0, 1.0),
                child: Transform.scale(scale: scale, child: child),
              ),
            );
          },
        );
      },
      child: Semantics(
        tooltip: semanticTip,
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) {
            _dismissedByPress = true;
            _focusFromPointer = true;
            _tempVisible = false;
            update();
          },
          child: Focus(
            canRequestFocus: false,
            onFocusChange: (v) {
              focused = v;
              if (!v) _focusFromPointer = false;
              update();
            },
            child: MouseRegion(
              onEnter: (_) {
                hovered = true;
                update();
              },
              onExit: (_) {
                hovered = false;
                _dismissedByPress = false;
                update();
              },
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class _TooltipCaretPainter extends CustomPainter {
  const _TooltipCaretPainter({required this.state, required this.color});
  final TooltipCaretState state;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 20 || size.height < 18) return;
    final (double x, double y) = switch (state.edge) {
      AetherTooltipPlacement.end => (
        -3.5,
        (size.height * 0.5 + state.offset - 4.0).roundToDouble(),
      ),
      AetherTooltipPlacement.start => (
        size.width - 4.5,
        (size.height * 0.5 + state.offset - 4.0).roundToDouble(),
      ),
      AetherTooltipPlacement.bottom => (
        (size.width * 0.5 + state.offset - 4.0).roundToDouble(),
        -3.5,
      ),
      AetherTooltipPlacement.top => (
        (size.width * 0.5 + state.offset - 4.0).roundToDouble(),
        size.height - 4.5,
      ),
    };
    canvas.save();
    canvas.translate(x + 4.0, y + 4.0);
    canvas.rotate(math.pi / 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4, -4, 8, 8),
        const Radius.circular(1.5),
      ),
      Paint()..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TooltipCaretPainter old) =>
      color != old.color || state.version != old.state.version;
}
