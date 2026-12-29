import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../core/motion_effects.dart';
import '_internal/control_primitives.dart';

class AetherExpander extends StatefulWidget {
  const AetherExpander({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.icon,
    this.headerTrailing,
    this.paddingSize = 12,
    this.enabled = true,
    this.initiallyExpanded = false,
    this.expanded,
    this.onChanged,
  });
  final String title;
  final String? subtitle;
  final AetherIconName? icon;
  final Widget? headerTrailing;
  final double paddingSize;
  final Widget child;
  final bool initiallyExpanded, enabled;
  final bool? expanded;
  final ValueChanged<bool>? onChanged;
  @override
  State<AetherExpander> createState() => _ExpanderState();
}

class _ExpanderState extends State<AetherExpander>
    with ControlSpringsMixin<AetherExpander> {
  static final _chevronPair = (
    enter: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 560,
      dampingRatio: 0.60,
    ),
    exit: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 560,
      dampingRatio: 0.60,
    ),
  );
  late bool local = widget.initiallyExpanded;
  bool get open => widget.expanded ?? local;
  late final height = spring(open ? 1 : 0);
  late final chevron = spring(open ? 0.0 : -math.pi / 2);
  final _borderColor = AetherTimedColor(Colors.transparent);
  final _headerBg = AetherTimedColor(Colors.transparent);
  final _iconColor = AetherTimedColor(Colors.transparent);
  bool _hovered = false;
  bool _primed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _borderColor.reduceMotion = reduced;
    _headerBg.reduceMotion = reduced;
    _iconColor.reduceMotion = reduced;
  }

  @override
  void dispose() {
    _borderColor.dispose();
    _headerBg.dispose();
    _iconColor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    final m = AetherTheme.metricsOf(context);
    final dark = c.scheme.brightness == Brightness.dark;
    final highContrast = AetherTheme.of(context).contrastLevel >= 0.8;
    final cardRadius = shapes.md;
    final cardBg = dark ? c.surfaceContainerHigh : c.surfaceContainerLowest;
    final borderTarget = widget.enabled
        ? (_hovered ? c.outline : c.outlineVariant)
        : c.outlineVariant;
    final headerBgTarget = open
        ? (dark ? c.surfaceContainer : c.surfaceContainerLow)
        : Colors.transparent;
    final iconTarget = widget.enabled
        ? (open ? c.primary : c.onSurfaceVariant)
        : c.outline;
    if (!_primed) {
      _primed = true;
      _borderColor.snapTo(borderTarget);
      _headerBg.snapTo(headerBgTarget);
      _iconColor.snapTo(iconTarget);
    } else {
      _borderColor.animateTo(
        borderTarget,
        duration: const Duration(milliseconds: 120),
      );
      _headerBg.animateTo(
        headerBgTarget,
        duration: const Duration(milliseconds: 140),
      );
      _iconColor.animateTo(
        iconTarget,
        duration: const Duration(milliseconds: 140),
      );
    }
    height.drive(AetherMotionTokens.expanderHeight, open);
    chevron.drive(_chevronPair, open, open ? 0.0 : -math.pi / 2);

    return ListenableBuilder(
      listenable: _borderColor,
      builder: (_, child) => DecoratedBox(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(cardRadius),
          border: highContrast
              ? Border.all(
                  color: _borderColor.value,
                  width: AetherTheme.layoutOf(context).hairline,
                )
              : null,
        ),
        child: child,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ControlAction(
            activate: widget.enabled
                ? () {
                    final next = !open;
                    setState(() => local = next);
                    widget.onChanged?.call(next);
                  }
                : null,
            builder: (hover, pressed, focused) {
              if (_hovered != hover) {
                _hovered = hover;
                _borderColor.animateTo(
                  widget.enabled
                      ? (_hovered ? c.outline : c.outlineVariant)
                      : c.outlineVariant,
                  duration: const Duration(milliseconds: 120),
                );
              }
              return ListenableBuilder(
                listenable: Listenable.merge([height, _headerBg, _iconColor]),
                builder: (_, _) {
                  final openFrac = height.value.clamp(0.0, 1.0);
                  final bottomR = openFrac < 0.05 ? cardRadius : 0.0;
                  final headerRadius = BorderRadius.vertical(
                    top: Radius.circular(cardRadius),
                    bottom: Radius.circular(bottomR),
                  );
                  return AetherFocusRing(
                    focused: focused,
                    borderRadius: BorderRadius.circular(cardRadius),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: _headerBg.value,
                        borderRadius: headerRadius,
                      ),
                      child: AetherStateLayer(
                        hovered: widget.enabled && hover,
                        pressed: widget.enabled && pressed,
                        borderRadius: headerRadius,
                        child: Container(
                          constraints: BoxConstraints(
                            minHeight: m.controlHeight + 6,
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: widget.paddingSize,
                            vertical: 7,
                          ),
                          child: Row(
                            spacing: 10,
                            children: [
                              ListenableBuilder(
                                listenable: chevron,
                                builder: (_, child) => Transform.rotate(
                                  angle: chevron.value,
                                  child: child,
                                ),
                                child: AetherIcon(
                                  AetherIcons.expandMore,
                                  size: 18,
                                  color: widget.enabled
                                      ? c.onSurfaceVariant
                                      : c.outline,
                                ),
                              ),
                              if (widget.icon != null)
                                AetherIcon(
                                  widget.icon,
                                  size: m.iconSizeButton,
                                  color: _iconColor.value,
                                ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AetherText(
                                      widget.title,
                                      role: AetherTypeRole.titleSmall,
                                      color: widget.enabled
                                          ? c.onSurface
                                          : c.onSurfaceVariant,
                                    ),
                                    if (widget.subtitle != null)
                                      AetherText(
                                        widget.subtitle!,
                                        role: AetherTypeRole.bodySmall,
                                        color: c.onSurfaceVariant,
                                      ),
                                  ],
                                ),
                              ),
                              ?widget.headerTrailing,
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
          ListenableBuilder(
            listenable: height,
            child: Padding(
              padding: EdgeInsets.all(widget.paddingSize),
              child: widget.child,
            ),
            builder: (_, child) {
              final openFrac = height.value.clamp(0.0, 1.0);
              if (height.value <= 0 && !open) return const SizedBox.shrink();
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: (openFrac * 2.0).clamp(0.0, 1.0),
                    child: const AetherDivider(),
                  ),
                  ClipRect(
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: math.max(0, height.value),
                      child: Opacity(
                        opacity: (openFrac * 1.35).clamp(0.0, 1.0),
                        child: ExcludeFocus(excluding: !open, child: child!),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class AetherAccordion extends StatefulWidget {
  const AetherAccordion({
    super.key,
    required this.children,
    this.multiple = false,
  });
  final List<AetherExpander> children;
  final bool multiple;
  @override
  State<AetherAccordion> createState() => _AccordionState();
}

class _AccordionState extends State<AetherAccordion> {
  final open = <int>{};
  @override
  void initState() {
    super.initState();
    for (final (i, item) in widget.children.indexed) {
      if (item.initiallyExpanded && (widget.multiple || open.isEmpty)) {
        open.add(i);
      }
    }
  }

  @override
  void didUpdateWidget(AetherAccordion old) {
    super.didUpdateWidget(old);
    open.removeWhere((i) => i >= widget.children.length);
    if (!widget.multiple && open.length > 1) open.retainAll([open.first]);
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: 4,
    children: [
      for (final (i, item) in widget.children.indexed)
        AetherExpander(
          key: item.key,
          title: item.title,
          subtitle: item.subtitle,
          icon: item.icon,
          headerTrailing: item.headerTrailing,
          paddingSize: item.paddingSize,
          enabled: item.enabled,
          expanded: open.contains(i),
          onChanged: (v) {
            setState(() {
              if (!widget.multiple) open.clear();
              if (v) {
                open.add(i);
              } else {
                open.remove(i);
              }
            });
            item.onChanged?.call(v);
          },
          child: item.child,
        ),
    ],
  );
}
