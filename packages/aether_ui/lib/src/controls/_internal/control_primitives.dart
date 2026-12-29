import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../../surface_lab.dart';

void controlFeedback([AetherHapticStyle style = AetherHapticStyle.selection]) =>
    unawaited(AetherHaptics.shared.trigger(style));

extension ControlSpringDrive on AetherSpringController {
  void drive(AetherSpringPair pair, bool enter, [double? goal]) {
    updateSpec(enter ? pair.enter : pair.exit);
    animateTo(goal ?? (enter ? 1 : 0));
  }
}

/// A detent is a resting place, not a pointer dead zone. After a pause,
/// remember the grab offset so that a tiny reversal doesn't jump the handle.
class ControlMovingDetent {
  final latch = AetherDetent();
  int? captured;
  Timer? _idle;
  double? _anchor;
  double _bias = 0;

  void reset() {
    _idle?.cancel();
    _anchor = null;
    captured = null;
    latch.reset();
  }

  double track(
    double raw,
    double strength,
    int last,
    void Function(double) settle, {
    bool Function(int)? enabled,
  }) {
    _idle?.cancel();
    final stop = latch.capture(raw, strength);
    captured = stop;
    if (stop == null ||
        raw < 0 ||
        raw > last ||
        !(enabled?.call(stop) ?? true)) {
      _anchor = null;
      return raw;
    }
    final anchor = _anchor;
    final offset = anchor == null
        ? 0.0
        : _bias * (1 - (raw - anchor).abs() / .30).clamp(0.0, 1.0);
    _idle = Timer(const Duration(milliseconds: 90), () {
      _anchor = raw;
      _bias = raw - stop;
      settle(stop.toDouble());
    });
    return raw - offset;
  }
}

/// Owns the lifetime and accessibility policy of a control's paint channels.
mixin ControlSpringsMixin<W extends StatefulWidget> on State<W> {
  final _channels = <AetherSpringController>[];
  bool reduced = false;
  AetherSpringController spring([double value = 0]) {
    final s = AetherSpringController(value: value)..reduceMotion = reduced;
    _channels.add(s);
    return s;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = AetherTheme.motionOf(context).reduceMotion;
    for (final s in _channels) {
      s.reduceMotion = reduced;
    }
  }

  @override
  void dispose() {
    for (final s in _channels) {
      s.dispose();
    }
    super.dispose();
  }
}

class ControlPaint extends CustomPainter {
  ControlPaint(List<Listenable> channels, this.draw)
    : super(repaint: Listenable.merge(channels));
  final void Function(Canvas, Size) draw;
  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);
  @override
  bool shouldRepaint(ControlPaint old) => true;
  @override
  bool? hitTest(Offset position) => false;
}

void drawControlShadow(Canvas canvas, RRect box, List<BoxShadow> layers) {
  for (final shadow in layers) {
    canvas.drawRRect(
      box.shift(shadow.offset).inflate(shadow.spreadRadius),
      shadow.toPaint(),
    );
  }
}

void drawControlStroke(Canvas canvas, RRect box, Color color, double width) {
  canvas.drawRRect(
    box.deflate(width / 2),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color,
  );
}

class ControlBusySpinner extends StatelessWidget {
  const ControlBusySpinner(this.size, this.color, {super.key});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ControlLoop(
      period: 1350,
      builder: (clock) => RotationTransition(
        turns: clock,
        child: CircularProgressIndicator(
          strokeWidth: 1.5,
          color: color,
          value: .7,
        ),
      ),
    ),
  );
}

/// Only input transitions rebuild the subtree. Spring samples go directly to paint.
class ControlAction extends StatefulWidget {
  const ControlAction({
    super.key,
    required this.activate,
    required this.builder,
    this.shapeHit = false,
    this.excludeFromSemantics = false,
    this.onDelete,
    this.focusNode,
    this.canRequestFocus = true,
    this.haptic = AetherHapticStyle.light,
    this.dragStart,
    this.dragUpdate,
    this.dragEnd,
    this.dragCancel,
  });
  final VoidCallback? activate, onDelete, dragCancel;
  final GestureDragStartCallback? dragStart;
  final GestureDragUpdateCallback? dragUpdate;
  final GestureDragEndCallback? dragEnd;
  final bool shapeHit, excludeFromSemantics, canRequestFocus;
  final FocusNode? focusNode;
  final AetherHapticStyle haptic;
  final Widget Function(bool hover, bool pressed, bool focused) builder;
  @override
  State<ControlAction> createState() => _ActionState();
}

class _ActionState extends State<ControlAction> {
  bool _hover = false, _pressed = false, _focus = false;
  bool _externalCanRequestFocus = true;
  bool? _lastWrittenCanRequestFocus;
  final _owned = FocusNode();
  FocusNode get node => widget.focusNode ?? _owned;
  void _press(bool down) {
    if (_pressed != down) setState(() => _pressed = down);
  }

  void _invoke() {
    if (widget.activate != null) {
      controlFeedback(widget.haptic);
      widget.activate!();
    }
  }

  @override
  void initState() {
    super.initState();
    _externalCanRequestFocus = widget.focusNode?.canRequestFocus ?? true;
  }

  @override
  void didUpdateWidget(ControlAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode != oldWidget.focusNode) {
      _externalCanRequestFocus = widget.focusNode?.canRequestFocus ?? true;
      _lastWrittenCanRequestFocus = null;
    }
  }

  @override
  void dispose() {
    _owned.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.activate != null;
    final suppressed = AetherTheme.modalityOf(context).hoverSuppressed;
    if (suppressed) _hover = false;
    if (!enabled) _pressed = false;
    if (widget.focusNode != null &&
        _lastWrittenCanRequestFocus != null &&
        widget.focusNode!.canRequestFocus != _lastWrittenCanRequestFocus) {
      _externalCanRequestFocus = widget.focusNode!.canRequestFocus;
    }
    final allowFocus =
        widget.canRequestFocus &&
        _externalCanRequestFocus &&
        (enabled || widget.onDelete != null);
    _lastWrittenCanRequestFocus = allowFocus;
    final behavior = widget.shapeHit
        ? HitTestBehavior.deferToChild
        : HitTestBehavior.opaque;
    return Focus(
      focusNode: node,
      canRequestFocus: allowFocus,
      onFocusChange: (v) {
        if (mounted) {
          setState(() {
            _focus = v;
            if (!v) _pressed = false;
          });
        }
      },
      onKeyEvent: (node, event) {
        if (!node.hasPrimaryFocus) return KeyEventResult.ignored;
        final key = event.logicalKey;
        if (widget.onDelete != null &&
            (key == LogicalKeyboardKey.delete ||
                key == LogicalKeyboardKey.backspace)) {
          if (event is KeyDownEvent) {
            controlFeedback();
            widget.onDelete!();
          }
          return KeyEventResult.handled;
        }
        if (!enabled) return KeyEventResult.ignored;
        if (key != LogicalKeyboardKey.enter &&
            key != LogicalKeyboardKey.space &&
            key != LogicalKeyboardKey.numpadEnter) {
          return KeyEventResult.ignored;
        }
        if (event is KeyDownEvent) _press(true);
        if (event is KeyUpEvent && _pressed) {
          _press(false);
          _invoke();
        }
        return KeyEventResult.handled;
      },
      child: MouseRegion(
        hitTestBehavior: behavior,
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) {
          if (!suppressed) setState(() => _hover = true);
        },
        onHover: (_) {
          if (!suppressed && !_hover) setState(() => _hover = true);
        },
        onExit: (_) => setState(() => _hover = false),
        child: Listener(
          behavior: behavior,
          onPointerDown: enabled
              ? (e) {
                  if (e.buttons == kPrimaryButton) {
                    if (allowFocus) node.requestFocus();
                    _press(true);
                  }
                }
              : null,
          onPointerUp: (_) => _press(false),
          onPointerCancel: (_) => _press(false),
          child: GestureDetector(
            excludeFromSemantics: widget.excludeFromSemantics,
            behavior: behavior,
            onTap: enabled ? _invoke : null,
            onTapCancel: widget.dragStart == null ? () => _press(false) : null,
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: enabled ? widget.dragStart : null,
            onHorizontalDragUpdate: enabled ? widget.dragUpdate : null,
            onHorizontalDragEnd: enabled ? widget.dragEnd : null,
            onHorizontalDragCancel: enabled ? widget.dragCancel : null,
            child: widget.builder(enabled && _hover, _pressed, _focus),
          ),
        ),
      ),
    );
  }
}

int controlKeyDirection(LogicalKeyboardKey key) {
  if (key == LogicalKeyboardKey.arrowLeft ||
      key == LogicalKeyboardKey.arrowDown) {
    return -1;
  }
  if (key == LogicalKeyboardKey.arrowRight ||
      key == LogicalKeyboardKey.arrowUp) {
    return 1;
  }
  return 0;
}

class ControlLoop extends StatefulWidget {
  const ControlLoop({
    super.key,
    required this.builder,
    this.running = true,
    this.spring,
    this.period = 41400,
  });
  final Widget Function(Animation<double>) builder;
  final bool running;
  final AetherSpringController? spring;
  final int period;
  @override
  State<ControlLoop> createState() => _LoopState();
}

class _LoopState extends State<ControlLoop>
    with SingleTickerProviderStateMixin {
  // A long common period keeps independent wave and sweep clocks in sync.
  late final clock = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.period),
  );
  bool visible = false, reduced = false;
  void sync() {
    if (visible) {
      widget.spring?.resume();
    } else {
      widget.spring?.pause();
    }
    if (visible && widget.running && !reduced) {
      if (!clock.isAnimating) unawaited(clock.repeat());
    } else {
      clock.stop();
      if (reduced) clock.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = AetherTheme.motionOf(context).reduceMotion;
    sync();
  }

  @override
  void didUpdateWidget(ControlLoop old) {
    super.didUpdateWidget(old);
    if (old.period != widget.period) {
      clock.stop();
      clock.duration = Duration(milliseconds: widget.period);
    }
    sync();
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AetherViewportActivity(
    margin: 0,
    onChanged: (v) {
      visible = v;
      sync();
    },
    child: widget.builder(clock),
  );
}

Widget buildControlCustomIcon(
  Widget child, {
  required double size,
  required Color color,
  required bool disabled,
}) {
  final resolvedColor = disabled && color.a < 1.0
      ? color.withValues(alpha: 1.0)
      : color;
  final disabledAlpha = color.a < 1.0 ? color.a : 0.38;
  final themed = IconTheme.merge(
    data: IconThemeData(size: size, color: resolvedColor, opacity: 1.0),
    child: SizedBox.square(
      dimension: size,
      child: Center(child: child),
    ),
  );
  return disabled ? Opacity(opacity: disabledAlpha, child: themed) : themed;
}

void controlScaleCanvas(
  AetherSpringController s,
  bool press,
  bool hover,
  AetherSpringPair pair, [
  AetherSpringPair? hoverPair,
]) {
  final spec = press
      ? pair.enter
      : s.target < 0
      ? pair.exit
      : hover
      ? (hoverPair ?? AetherMotionTokens.buttonHover).enter
      : pair.exit;
  s
    ..updateSpec(spec)
    ..animateTo(
      press
          ? -1
          : hover
          ? 1
          : 0,
    );
}

Widget buildLabeledControl(
  BuildContext context,
  Widget indicator,
  AetherControlSize size,
  String? label,
  String? description,
  bool enabled, {
  bool invalid = false,
}) {
  if (label == null && description == null) return indicator;
  final c = AetherTheme.colorsOf(context);
  return Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    crossAxisAlignment: description == null
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start,
    children: [
      indicator,
      Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            if (label != null)
              AetherText(
                label,
                role: size.body,
                color: enabled ? c.onSurface : c.onSurfaceVariant,
              ),
            if (description != null)
              AetherText(
                description,
                role: AetherTypeRole.bodySmall,
                color: !enabled
                    ? c.outline
                    : invalid
                    ? c.danger
                    : c.onSurfaceVariant,
              ),
          ],
        ),
      ),
    ],
  );
}
