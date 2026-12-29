import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '_internal/control_primitives.dart';

enum AetherFeedbackTone {
  info(AetherIcons.info),
  success(AetherIcons.checkCircle),
  warning(AetherIcons.warning),
  danger(AetherIcons.error);

  const AetherFeedbackTone(this.icon);
  final AetherIconName icon;
  AetherColorGroup resolve(AetherSemanticColors c) => switch (this) {
    info => c.info,
    success => c.success,
    warning => c.warning,
    danger => c.danger,
  };
  AetherTone get asTone => switch (this) {
    info => AetherTone.primary,
    success => AetherTone.success,
    warning => AetherTone.warning,
    danger => AetherTone.danger,
  };
}

class AetherInlineAlert extends StatefulWidget {
  const AetherInlineAlert({
    super.key,
    this.tone = AetherFeedbackTone.info,
    this.title,
    required this.message,
    this.action,
    this.onClose,
    this.open = true,
    this.compact = false,
  });
  final String? title;
  final String message;
  final Widget? action;
  final VoidCallback? onClose;
  final AetherFeedbackTone tone;
  final bool open, compact;
  @override
  State<AetherInlineAlert> createState() => _InlineAlertState();
}

class _InlineAlertState extends State<AetherInlineAlert>
    with ControlSpringsMixin<AetherInlineAlert> {
  bool _internallyClosed = false;
  bool _wasOpen = true;
  bool get _effectiveOpen => widget.open && !_internallyClosed;
  late final _collapse = spring(_effectiveOpen ? 1.0 : 0.0)
    ..updateSpec(
      AetherSpringSpec.withStiffnessAndDampingRatio(
        stiffness: 560,
        dampingRatio: 0.78,
      ),
    );
  late final _iconSpring = spring(_effectiveOpen ? 1.0 : 0.55)
    ..updateSpec(
      AetherSpringSpec.withStiffnessAndDampingRatio(
        stiffness: 820,
        dampingRatio: 0.52,
      ),
    );

  @override
  void initState() {
    super.initState();
    _wasOpen = _effectiveOpen;
  }

  @override
  void didUpdateWidget(AetherInlineAlert old) {
    super.didUpdateWidget(old);
    if (widget.open && !old.open) {
      _internallyClosed = false;
    }
    _syncOpen();
  }

  void _syncOpen() {
    final open = _effectiveOpen;
    _collapse.animateTo(open ? 1.0 : 0.0);
    if (open && !_wasOpen && !reduced) {
      _iconSpring
        ..snapTo(0.55)
        ..animateTo(1.0);
    } else if (!open) {
      _iconSpring.animateTo(0.55);
    }
    _wasOpen = open;
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final ink = widget.tone.resolve(c.semantic);
    final radius = BorderRadius.circular(12);
    final lab = AetherSurfaceLab.maybeOf(context);
    _syncOpen();
    final content = Stack(
      children: [
        Positioned(
          left: 5,
          top: 8,
          bottom: 8,
          width: 3,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: ink.base.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(1.5),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            widget.compact ? 8 : 11,
            10,
            widget.compact ? 8 : 11,
          ),
          child: Row(
            spacing: 10,
            children: [
              ListenableBuilder(
                listenable: _iconSpring,
                builder: (_, child) => Transform.scale(
                  scale: reduced ? 1.0 : math.max(0.0, _iconSpring.value),
                  child: child,
                ),
                child: AetherIcon(
                  widget.tone.icon,
                  filled: true,
                  color: ink.base,
                  size: widget.compact ? 16 : 18,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.title != null)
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
                  onPressed: () {
                    if (!_internallyClosed) {
                      setState(() => _internallyClosed = true);
                      _syncOpen();
                      widget.onClose?.call();
                    }
                  },
                ),
            ],
          ),
        ),
      ],
    );
    final surface = Semantics(
      liveRegion: true,
      child: AetherSurfaceBox(
        lab: lab,
        borderRadius: radius,
        fill: ink.container,
        elevation: 0,
        castShadow: false,
        height: 1.0,
        child: content,
      ),
    );
    return ListenableBuilder(
      listenable: _collapse,
      child: surface,
      builder: (_, child) {
        final v = reduced
            ? (_effectiveOpen ? 1.0 : 0.0)
            : _collapse.value.clamp(0.0, 1.0);
        if (!_effectiveOpen && v <= 0.002) {
          return const SizedBox.shrink();
        }
        return ClipRect(
          child: Align(
            heightFactor: v,
            alignment: Alignment.topCenter,
            child: IgnorePointer(
              ignoring: !_effectiveOpen,
              child: Opacity(opacity: v, child: child),
            ),
          ),
        );
      },
    );
  }
}

class AetherEmptyState extends StatefulWidget {
  const AetherEmptyState({
    super.key,
    required this.title,
    required this.description,
    this.illustration,
    this.primaryAction,
    this.secondaryAction,
    this.visible = true,
  });
  final String title, description;
  final Widget? illustration, primaryAction, secondaryAction;
  final bool visible;
  @override
  State<AetherEmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<AetherEmptyState>
    with ControlSpringsMixin<AetherEmptyState> {
  late final _entrance = spring(0.0)
    ..updateSpec(
      AetherSpringSpec.withStiffnessAndDampingRatio(
        stiffness: 520,
        dampingRatio: 0.72,
      ),
    );
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      if (!widget.visible) {
        _entrance.snapTo(0.0);
      } else if (reduced) {
        _entrance.snapTo(1.0);
      } else {
        _entrance
          ..snapTo(0.0)
          ..animateTo(1.0);
      }
    } else if (reduced) {
      _entrance.snapTo(widget.visible ? 1.0 : 0.0);
    }
  }

  @override
  void didUpdateWidget(AetherEmptyState old) {
    super.didUpdateWidget(old);
    if (widget.visible != old.visible) {
      if (widget.visible) {
        if (reduced) {
          _entrance.snapTo(1.0);
        } else {
          _entrance
            ..snapTo(0.0)
            ..animateTo(1.0);
        }
      } else {
        _entrance.snapTo(0.0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        widget.illustration ??
            AetherIcon(AetherIcons.folderOpen, size: 44, color: c.primary),
        AetherText(
          widget.title,
          role: AetherTypeRole.titleMedium,
          textAlign: TextAlign.center,
        ),
        AetherText(
          widget.description,
          textAlign: TextAlign.center,
          color: c.onSurfaceVariant,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [?widget.secondaryAction, ?widget.primaryAction],
        ),
      ],
    );
    return ClipRect(
      child: ListenableBuilder(
        listenable: _entrance,
        child: content,
        builder: (_, child) {
          final raw = reduced ? (widget.visible ? 1.0 : 0.0) : _entrance.value;
          final clamped = raw.clamp(0.0, 1.0);
          final overshot = raw.clamp(0.0, 1.05);
          return Opacity(
            opacity: clamped,
            child: Transform.translate(
              offset: Offset(0, (1.0 - overshot) * 10.0),
              child: Transform.scale(
                scale: 0.94 + 0.06 * overshot,
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}
