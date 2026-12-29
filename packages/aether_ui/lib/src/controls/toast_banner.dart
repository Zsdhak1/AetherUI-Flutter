import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '../core/motion_effects.dart';
import '_internal/control_primitives.dart';
import '_internal/toast_painter.dart';

class AetherToastBanner extends StatefulWidget {
  const AetherToastBanner({
    super.key,
    required this.message,
    this.title,
    this.tone = AetherFeedbackTone.info,
    this.action,
    this.onClose,
    this.onDismissed,
    this.open = true,
    this.enterDirection = -1,
    this.duration = Duration.zero,
    this.pauseOnHover = true,
    this.showProgressBar = true,
    this.swipeToDismiss = true,
    this.elevated = true,
    this.compact = false,
  }) : _managedByQueue = false,
       _motionSync = null,
       _resetToken = 0,
       _onSwipeDismiss = null;

  const AetherToastBanner._queued({
    required this.message,
    this.title,
    this.tone = AetherFeedbackTone.info,
    this.action,
    this.onClose,
    this.enterDirection = 1,
    this.duration = Duration.zero,
    required ToastMotionSync this._motionSync,
    required this._resetToken,
    required VoidCallback this._onSwipeDismiss,
  }) : open = true,
       pauseOnHover = true,
       showProgressBar = true,
       swipeToDismiss = true,
       elevated = true,
       compact = false,
       onDismissed = null,
       _managedByQueue = true;

  final String message;
  final String? title;
  final AetherFeedbackTone tone;
  final Widget? action;
  final VoidCallback? onClose, onDismissed, _onSwipeDismiss;
  final bool open,
      pauseOnHover,
      showProgressBar,
      swipeToDismiss,
      elevated,
      compact,
      _managedByQueue;
  final int enterDirection, _resetToken;
  final Duration duration;
  final ToastMotionSync? _motionSync;

  @override
  State<AetherToastBanner> createState() => _ToastBannerState();
}

class _ToastBannerState extends State<AetherToastBanner>
    with
        SingleTickerProviderStateMixin,
        ControlSpringsMixin<AetherToastBanner> {
  late final _openSpring = spring(widget._managedByQueue ? 1.0 : 0.0)
    ..addListener(_checkDismissed);
  late final _iconSpring = spring(0.55)
    ..updateSpec(
      AetherSpringSpec.withStiffnessAndDampingRatio(
        stiffness: 680,
        dampingRatio: 0.54,
      ),
    );
  late final _swipeSpring = spring(0.0)
    ..updateSpec(
      AetherSpringSpec.withStiffnessAndDampingRatio(
        stiffness: 700,
        dampingRatio: 0.68,
      ),
    )
    ..addListener(_emitSync);
  late final _hoverY = AetherTimedScalar(0.0)..addListener(_emitSync);
  late final _sheenOpacity = AetherTimedScalar(0.0);
  late final _borderOpacity = AetherTimedScalar(0.34);
  late final _countdownOpacity = AetherTimedScalar(0.72);
  late final _countdownTicker = createTicker(_onCountdownTick);
  final _progress = ValueNotifier<double>(1.0);

  bool _internallyDismissed = false;
  bool _dismissedEmitted = false;
  bool _hovered = false;
  bool _dragging = false;
  bool _swipeDismissing = false;
  bool _init = false;
  double _dragRawX = 0.0;
  double _swipeVelX = 0.0;
  double _lastDragX = 0.0;
  DateTime? _lastDragTime;
  Offset _pointerPos = Offset.zero;
  final _pointerNotifier = ValueNotifier<Offset>(Offset.zero);
  double _width = 320.0;
  double _elapsedMs = 0.0;
  Duration? _lastTickElapsed;

  bool get _effectiveOpen => widget.open && !_internallyDismissed;
  bool get _timerPaused => (widget.pauseOnHover && _hovered) || _dragging;
  double get _dragMappedX =>
      _dragRawX >= 0.0 ? _dragRawX : -26.0 * (1.0 - math.exp(_dragRawX / 55.0));

  double get _swipeX => _dragging
      ? _dragMappedX
      : (reduced ? (_swipeDismissing ? 120.0 : 0.0) : _swipeSpring.value);

  double get _swipeFade {
    final sx = _swipeX;
    if (sx <= 0.0) return 1.0;
    return math.max(0.15, 1.0 - (sx / math.max(180.0, _width * 0.55)) * 0.85);
  }

  double get _swipeRotationDeg {
    final sx = _swipeX;
    return sx > 0.0 ? math.min(2.6, sx * 0.011) : math.max(-0.8, sx * 0.015);
  }

  @override
  void initState() {
    super.initState();
  }

  void _emitSync() {
    final sync = widget._motionSync;
    if (sync == null) return;
    sync
      ..swipeX = _swipeX
      ..hoverY = _hoverY.value
      ..swipeFade = _swipeFade
      ..swipeRotationDeg = _swipeRotationDeg
      ..emit();
  }

  void _onCountdownTick(Duration elapsed) {
    final totalMs = widget.duration.inMicroseconds / 1000.0;
    if (totalMs <= 0 || _timerPaused || !_effectiveOpen) {
      _lastTickElapsed = null;
      return;
    }
    if (_lastTickElapsed != null) {
      _elapsedMs += (elapsed - _lastTickElapsed!).inMicroseconds / 1000.0;
    }
    _lastTickElapsed = elapsed;
    final rem = (1.0 - _elapsedMs / totalMs).clamp(0.0, 1.0);
    _progress.value = rem;
    if (_elapsedMs >= totalMs) {
      _countdownTicker.stop();
      _lastTickElapsed = null;
      _dismiss();
    }
  }

  void _syncCountdownTicker() {
    final active =
        widget.duration > Duration.zero && _effectiveOpen && !_timerPaused;
    if (active) {
      if (!_countdownTicker.isActive) {
        _lastTickElapsed = null;
        unawaited(_countdownTicker.start());
      }
    } else {
      _countdownTicker.stop();
      _lastTickElapsed = null;
    }
    _countdownOpacity.animateTo(
      _timerPaused ? 0.95 : 0.72,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
    );
  }

  void _dismiss() {
    if (_internallyDismissed) return;
    if (widget._managedByQueue) {
      _internallyDismissed = true;
      _syncCountdownTicker();
      widget.onClose?.call();
      return;
    }
    setState(() => _internallyDismissed = true);
    _syncOpen();
    _syncCountdownTicker();
    widget.onClose?.call();
  }

  void _checkDismissed() {
    if (!widget._managedByQueue &&
        !_effectiveOpen &&
        !_dismissedEmitted &&
        _openSpring.value <= 0.008) {
      _dismissedEmitted = true;
      widget.onDismissed?.call();
    }
  }

  void _syncOpen() {
    if (widget._managedByQueue) return;
    final open = _effectiveOpen;
    _openSpring.drive(AetherMotionTokens.toast, open);
    if (!open && reduced && !_dismissedEmitted) {
      _dismissedEmitted = true;
      widget.onDismissed?.call();
    }
  }

  void _syncHoverVisuals(bool dark) {
    final targetHoverY = (_hovered && !_dragging && _effectiveOpen)
        ? (widget.elevated ? -1.5 : -0.5)
        : 0.0;
    _hoverY.animateTo(
      targetHoverY,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOutCubic,
    );
    final targetSheen = (_hovered && !reduced)
        ? (dark
              ? (widget.elevated ? 0.14 : 0.09)
              : (widget.elevated ? 0.10 : 0.06))
        : 0.0;
    _sheenOpacity.animateTo(
      targetSheen,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
    );
    _borderOpacity.animateTo(
      _hovered ? 0.56 : 0.34,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hoverY.reduceMotion = reduced;
    _sheenOpacity.reduceMotion = reduced;
    _borderOpacity.reduceMotion = reduced;
    _countdownOpacity.reduceMotion = reduced;
    if (reduced) {
      _iconSpring.snapTo(_effectiveOpen ? 1.0 : 0.55);
      _swipeSpring.snapTo(0.0);
    }
    if (!_init) {
      _init = true;
      if (!widget._managedByQueue) {
        if (widget.open) {
          _openSpring.drive(AetherMotionTokens.toast, true);
        } else {
          _openSpring.snapTo(0.0);
        }
      }
      if (!reduced && _effectiveOpen) {
        _iconSpring
          ..snapTo(0.55)
          ..animateTo(1.0);
      } else {
        _iconSpring.snapTo(_effectiveOpen ? 1.0 : 0.55);
      }
    }
    _syncCountdownTicker();
  }

  @override
  void didUpdateWidget(AetherToastBanner old) {
    super.didUpdateWidget(old);
    if (widget._resetToken != old._resetToken) {
      _elapsedMs = 0.0;
      _lastTickElapsed = null;
      _progress.value = 1.0;
      if (!reduced) {
        _iconSpring
          ..snapTo(0.55)
          ..animateTo(1.0);
      }
    }
    if (widget.open && !old.open) {
      _internallyDismissed = false;
      _dismissedEmitted = false;
      _swipeDismissing = false;
      _dragging = false;
      _dragRawX = 0.0;
      _elapsedMs = 0.0;
      _lastTickElapsed = null;
      _progress.value = 1.0;
      _swipeSpring.snapTo(0.0);
      if (!reduced) {
        _iconSpring
          ..snapTo(0.55)
          ..animateTo(1.0);
      }
    }
    _syncOpen();
    _syncCountdownTicker();
  }

  @override
  void dispose() {
    _countdownTicker.dispose();
    _progress.dispose();
    _pointerNotifier.dispose();
    _hoverY.dispose();
    _sheenOpacity.dispose();
    _borderOpacity.dispose();
    _countdownOpacity.dispose();
    super.dispose();
  }

  void _onDragStart(DragStartDetails d) {
    if (!_effectiveOpen || !widget.swipeToDismiss) return;
    _dragRawX = 0.0;
    _lastDragX = d.localPosition.dx;
    _lastDragTime = DateTime.now();
    _swipeVelX = 0.0;
    setState(() => _dragging = true);
    _syncCountdownTicker();
    _emitSync();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    if (!_dragging) return;
    final now = DateTime.now();
    final dt = math.max(1, now.difference(_lastDragTime ?? now).inMilliseconds);
    final vx = (d.localPosition.dx - _lastDragX) * 1000.0 / dt;
    _swipeVelX = _swipeVelX * 0.4 + vx * 0.6;
    _lastDragX = d.localPosition.dx;
    _lastDragTime = now;
    _dragRawX += d.delta.dx;
    _swipeSpring.snapTo(_dragMappedX);
    _emitSync();
  }

  void _onDragEnd([Object? _]) {
    if (!_dragging) return;
    final rawDx = _dragRawX;
    final vx = _swipeVelX;
    final threshold = math.min(100.0, _width * 0.28);
    final dismiss = rawDx > threshold || (rawDx > 36.0 && vx > 450.0);
    setState(() {
      _dragging = false;
      if (dismiss) {
        _swipeDismissing = true;
      } else {
        _dragRawX = 0.0;
      }
    });
    if (dismiss) {
      _swipeSpring.animateTo(math.max(240.0, _width * 0.55));
      if (widget._managedByQueue) {
        widget._onSwipeDismiss?.call();
      } else {
        _dismiss();
      }
    } else {
      _swipeSpring.animateTo(0.0);
    }
    _syncCountdownTicker();
    _emitSync();
  }

  void _onDragCancel() {
    if (!_dragging) return;
    setState(() {
      _dragging = false;
      _dragRawX = 0.0;
    });
    _swipeSpring.animateTo(0.0);
    _syncCountdownTicker();
    _emitSync();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final dark = c.scheme.brightness == Brightness.dark;
    final ink = widget.tone.resolve(c.semantic);
    final line = AetherTheme.layoutOf(context).hairline;
    final radius = BorderRadius.circular(12);
    final lab = AetherSurfaceLab.maybeOf(context);
    final decorative = AetherTheme.performanceOf(context)
        .decorativeMotionEnabled;
    _syncHoverVisuals(dark);
    final elevation = widget.elevated ? (_hovered ? 3 : 2) : (_hovered ? 1 : 0);
    final wellSize = widget.compact ? 26.0 : 32.0;

    final card = LayoutBuilder(
      builder: (ctx, constraints) {
        if (constraints.hasBoundedWidth) {
          _width = constraints.maxWidth;
        }
        return Semantics(
          liveRegion: true,
          child: AetherSurfaceBox(
            lab: lab,
            borderRadius: radius,
            fill: ink.container,
            elevation: elevation,
            castShadow: widget.elevated || _hovered,
            height: widget.elevated ? 1.5 : 1.0,
            child: CustomPaint(
              foregroundPainter: ToastOverlayPainter(
                listenable: Listenable.merge([
                  _sheenOpacity,
                  _borderOpacity,
                  _countdownOpacity,
                  _progress,
                  _pointerNotifier,
                ]),
                borderRadius: radius,
                accentColor: ink.base,
                lineWidth: line,
                pointerPos: () => _pointerPos,
                sheenOpacity: _sheenOpacity,
                borderOpacity: _borderOpacity,
                showCountdown:
                    widget.duration > Duration.zero && widget.showProgressBar,
                countdownFraction: _progress,
                countdownOpacity: _countdownOpacity,
                decorative: decorative,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  widget.compact ? 8 : 11,
                  10,
                  widget.compact ? 8 : 11,
                ),
                child: Row(
                  spacing: 11,
                  children: [
                    ListenableBuilder(
                      listenable: _iconSpring,
                      builder: (_, child) => Transform.scale(
                        scale: reduced ? 1.0 : _iconSpring.value,
                        child: child,
                      ),
                      child: Container(
                        width: wellSize,
                        height: wellSize,
                        decoration: BoxDecoration(
                          color: ink.base.withValues(alpha: dark ? 0.18 : 0.14),
                          borderRadius: BorderRadius.circular(
                            widget.compact ? 8 : 10,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: AetherIcon(
                          widget.tone.icon,
                          filled: true,
                          color: ink.base,
                          size: widget.compact ? 16 : 18,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 2,
                        children: [
                          if (widget.title != null && widget.title!.isNotEmpty)
                            AetherText(
                              widget.title!,
                              emphasized: true,
                              color: ink.onContainer,
                            ),
                          AetherText(
                            widget.message,
                            color: ink.onContainer,
                            role: widget.title == null
                                ? AetherTypeRole.bodyMedium
                                : AetherTypeRole.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    ?widget.action,
                    if (widget.onClose != null)
                      AetherIconButton(
                        icon: AetherIcons.close,
                        semanticLabel: 'Close',
                        size: AetherControlSize.small,
                        onPressed: _dismiss,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    final interactive = MouseRegion(
      cursor: _dragging ? SystemMouseCursors.grabbing : MouseCursor.defer,
      onEnter: (e) {
        _pointerPos = e.localPosition;
        _pointerNotifier.value = e.localPosition;
        setState(() => _hovered = true);
        _syncHoverVisuals(dark);
        _syncCountdownTicker();
      },
      onHover: (e) {
        _pointerPos = e.localPosition;
        _pointerNotifier.value = e.localPosition;
        if (!_hovered) {
          setState(() => _hovered = true);
          _syncHoverVisuals(dark);
          _syncCountdownTicker();
        }
      },
      onExit: (_) {
        setState(() => _hovered = false);
        _syncHoverVisuals(dark);
        _syncCountdownTicker();
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: widget.swipeToDismiss && _effectiveOpen
            ? _onDragStart
            : null,
        onHorizontalDragUpdate: widget.swipeToDismiss && _effectiveOpen
            ? _onDragUpdate
            : null,
        onHorizontalDragEnd: widget.swipeToDismiss && _effectiveOpen
            ? _onDragEnd
            : null,
        onHorizontalDragCancel: widget.swipeToDismiss && _effectiveOpen
            ? _onDragCancel
            : null,
        child: card,
      ),
    );

    final channels = widget._managedByQueue
        ? Listenable.merge([_swipeSpring, _hoverY])
        : Listenable.merge([_openSpring, _swipeSpring, _hoverY]);

    return ToastBannerTransform(
      listenable: channels,
      managedByQueue: widget._managedByQueue,
      reduced: reduced,
      effectiveOpen: _effectiveOpen,
      enterDirection: widget.enterDirection,
      openSpringValue: () => _openSpring.value,
      hoverYValue: () => _hoverY.value,
      swipeX: () => _swipeX,
      swipeFade: () => _swipeFade,
      swipeRotationDeg: () => _swipeRotationDeg,
      child: interactive,
    );
  }
}

AetherToastBanner buildQueuedToastBanner({
  required String message,
  String? title,
  AetherFeedbackTone tone = AetherFeedbackTone.info,
  Widget? action,
  VoidCallback? onClose,
  int enterDirection = 1,
  Duration duration = Duration.zero,
  required ToastMotionSync motionSync,
  required int resetToken,
  required VoidCallback onSwipeDismiss,
}) => AetherToastBanner._queued(
  message: message,
  title: title,
  tone: tone,
  action: action,
  onClose: onClose,
  enterDirection: enterDirection,
  duration: duration,
  motionSync: motionSync,
  resetToken: resetToken,
  onSwipeDismiss: onSwipeDismiss,
);
