import 'package:material_ui/material_ui.dart';

import '../core/motion_effects.dart';
import '../motion/controller.dart';
import '../theme/theme.dart';
import '../tokens/motion.dart';
import 'window.dart';

class AetherTitleBar extends StatefulWidget {
  const AetherTitleBar({
    super.key,
    this.leading,
    this.center,
    this.trailing,
    this.height = 38,
    this.active = true,
    this.maximized = false,
    this.maximizeHovered = false,
    this.maximizePressed = false,
    this.leadingInteractive = true,
    this.onMinimize,
    this.onToggleMaximize,
    this.onClose,
    this.onStartDrag,
    this.onHitRegionsChanged,
  });
  final Widget? leading, center, trailing;
  final double height;
  final bool active, maximized, maximizeHovered, maximizePressed;
  final bool leadingInteractive;
  final VoidCallback? onMinimize, onToggleMaximize, onClose, onStartDrag;
  final AetherHitRegionsCallback? onHitRegionsChanged;
  @override
  State<AetherTitleBar> createState() => _TitleBarState();
}

class _TitleBarState extends State<AetherTitleBar> with WidgetsBindingObserver {
  final _barKey = GlobalKey();
  final slots = List.generate(6, (_) => GlobalKey());
  Offset? origin;
  int? pointer;
  bool reportPending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(AetherTitleBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leadingInteractive != widget.leadingInteractive ||
        oldWidget.height != widget.height ||
        oldWidget.onHitRegionsChanged != widget.onHitRegionsChanged) {
      scheduleReport();
    }
  }

  @override
  void didChangeMetrics() => scheduleReport();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void scheduleReport() {
    if (reportPending || widget.onHitRegionsChanged == null) return;
    reportPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      reportPending = false;
      report();
    });
  }

  void report() {
    if (!mounted || widget.onHitRegionsChanged == null) return;
    final dpr = View.of(context).devicePixelRatio;
    final rects = <Rect>[];
    Rect max = Rect.zero;
    final barBox = _barKey.currentContext?.findRenderObject() as RenderBox?;
    final reportedHeight = barBox != null && barBox.hasSize
        ? MatrixUtils.transformRect(
            barBox.getTransformTo(null),
            Offset.zero & barBox.size,
          ).bottom
        : widget.height;
    for (var i = 0; i < slots.length; i++) {
      if (i == 0 && !widget.leadingInteractive) continue;
      final key = slots[i];
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      if (i == 4) max = rect;
      rects.add(rect);
    }
    widget.onHitRegionsChanged!(reportedHeight, max, rects, dpr);
  }

  @override
  Widget build(BuildContext context) {
    final items = [widget.leading, widget.center, widget.trailing];
    return SizedBox(
      key: _barKey,
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          scheduleReport();
          return Stack(
            fit: StackFit.expand,
            children: [
              Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) {
                  if (e.buttons == 1) {
                    origin = e.position;
                    pointer = e.pointer;
                  }
                },
                onPointerMove: (e) {
                  if (e.pointer == pointer &&
                      origin != null &&
                      (e.position - origin!).distance >= 4) {
                    origin = null;
                    widget.onStartDrag?.call();
                  }
                },
                onPointerCancel: (_) => origin = null,
                onPointerUp: (_) => origin = null,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onDoubleTap: widget.onToggleMaximize,
                ),
              ),
              Opacity(
                opacity: widget.active ? 1.0 : 0.65,
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          for (var i = 0; i < 3; i++)
                            Expanded(
                              child: Align(
                                alignment: [
                                  Alignment.centerLeft,
                                  Alignment.center,
                                  Alignment.centerRight,
                                ][i],
                                child: items[i] == null
                                    ? null
                                    : (i == 0 && !widget.leadingInteractive)
                                    ? IgnorePointer(child: items[i])
                                    : NotificationListener<
                                        SizeChangedLayoutNotification
                                      >(
                                        onNotification: (_) {
                                          scheduleReport();
                                          return false;
                                        },
                                        child: SizeChangedLayoutNotifier(
                                          key: slots[i],
                                          child: Listener(
                                            behavior: HitTestBehavior.opaque,
                                            child: items[i],
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    // Keep all three buttons reachable even in very narrow previews.
                    SizedBox(
                      width: (constraints.maxWidth).clamp(0, 138).toDouble(),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, label, action) in [
                            (3, 'Minimize', widget.onMinimize),
                            (
                              4,
                              widget.maximized ? 'Restore' : 'Maximize',
                              widget.onToggleMaximize,
                            ),
                            (5, 'Close', widget.onClose),
                          ])
                            Expanded(
                              child: _Caption(
                                key: slots[i],
                                label: label,
                                action: action,
                                externalHover: i == 4 && widget.maximizeHovered,
                                externalPressed:
                                    i == 4 && widget.maximizePressed,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Caption extends StatefulWidget {
  const _Caption({
    super.key,
    required this.label,
    required this.action,
    this.externalHover = false,
    this.externalPressed = false,
  });
  final String label;
  final VoidCallback? action;
  final bool externalHover, externalPressed;
  @override
  State<_Caption> createState() => _CaptionState();
}

class _CaptionState extends State<_Caption> {
  final scale = AetherSpringController(value: 1);
  final bgOpacity = AetherTimedScalar(0);
  bool hover = false, pressed = false, focused = false;
  bool get _isHovered => hover || widget.externalHover;
  bool get _isPressed => pressed || widget.externalPressed;
  bool get _isClose => widget.label == 'Close';

  double _targetBgOpacity() {
    final active = _isHovered || _isPressed || focused;
    if (_isClose) return _isPressed ? 0.85 : (active ? 1.0 : 0.0);
    return _isPressed ? 0.12 : (active ? 0.08 : 0.0);
  }

  void _syncBg() {
    final target = _targetBgOpacity();
    final dur = _isClose
        ? const Duration(milliseconds: 110)
        : Duration(milliseconds: _isPressed ? 60 : 120);
    bgOpacity.animateTo(target, duration: dur, curve: Curves.easeOutCubic);
  }

  @override
  void initState() {
    super.initState();
    if (_isHovered || _isPressed) bgOpacity.snapTo(_targetBgOpacity());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = AetherTheme.motionOf(context).reduceMotion;
    scale.reduceMotion = reduced;
    bgOpacity.reduceMotion = reduced;
  }

  @override
  void didUpdateWidget(_Caption oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasHovered = hover || oldWidget.externalHover;
    final wasPressed = pressed || oldWidget.externalPressed;
    final nowPressed = _isPressed;
    if (wasPressed != nowPressed) {
      _animateScale(nowPressed);
    }
    if (wasHovered != _isHovered || wasPressed != nowPressed) {
      _syncBg();
    }
  }

  @override
  void dispose() {
    scale.dispose();
    bgOpacity.dispose();
    super.dispose();
  }

  void _animateScale(bool down) {
    final pair = AetherMotionTokens.titleBarPress;
    scale.updateSpec(down ? pair.enter : pair.exit);
    scale.animateTo(down ? 0.88 : 1);
  }

  void press(bool down) {
    if (pressed == down) return;
    final wasPressed = _isPressed;
    setState(() => pressed = down);
    if (wasPressed != _isPressed) {
      _animateScale(_isPressed);
      _syncBg();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final active = _isHovered || _isPressed || focused;
    final red = _isClose && active;
    final bgBase = _isClose ? const Color(0xffc42b1c) : c.onSurface;
    final glyphColor = red
        ? Colors.white
        : (active ? c.onSurface : c.onSurfaceVariant);
    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: widget.action != null
            ? SystemMouseCursors.click
            : MouseCursor.defer,
        onEnter: (_) {
          setState(() => hover = true);
          _syncBg();
        },
        onExit: (_) {
          setState(() => hover = false);
          _syncBg();
        },
        child: FocusableActionDetector(
          onShowFocusHighlight: (v) {
            setState(() => focused = v);
            _syncBg();
          },
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.action?.call();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.action,
            onTapDown: (_) => press(true),
            onTapCancel: () => press(false),
            onTapUp: (_) => press(false),
            child: ListenableBuilder(
              listenable: bgOpacity,
              builder: (_, child) => ColoredBox(
                color: bgBase.withValues(alpha: bgOpacity.value),
                child: child,
              ),
              child: Center(
                child: ListenableBuilder(
                  listenable: scale,
                  builder: (_, child) =>
                      Transform.scale(scale: scale.value, child: child),
                  child: CustomPaint(
                    size: const Size.square(10),
                    painter: _Glyph(widget.label, glyphColor),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Glyph extends CustomPainter {
  _Glyph(this.label, this.color);
  final String label;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    switch (label) {
      case 'Minimize':
        canvas.drawLine(const Offset(0, 5.5), const Offset(10, 5.5), p);
      case 'Maximize':
        canvas.drawRect(const Rect.fromLTRB(.5, .5, 9.5, 9.5), p);
      case 'Restore':
        canvas.drawRect(const Rect.fromLTRB(.5, 2.5, 7.5, 9.5), p);
        canvas.drawPath(
          Path()
            ..moveTo(2.5, 2.5)
            ..lineTo(2.5, .5)
            ..lineTo(9.5, .5)
            ..lineTo(9.5, 7.5)
            ..lineTo(7.5, 7.5),
          p,
        );
      case 'Close':
        canvas.drawLine(const Offset(.5, .5), const Offset(9.5, 9.5), p);
        canvas.drawLine(const Offset(.5, 9.5), const Offset(9.5, .5), p);
    }
  }

  @override
  bool shouldRepaint(_Glyph old) => old.label != label || old.color != color;
}
