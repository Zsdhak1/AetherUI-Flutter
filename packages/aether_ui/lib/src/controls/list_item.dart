import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../core/motion_effects.dart';
import '_internal/control_primitives.dart';

class AetherListItem extends StatefulWidget {
  const AetherListItem({
    super.key,
    required this.title,
    this.overline,
    this.subtitle,
    this.leading,
    this.leadingIcon,
    this.leadingIconFilled = false,
    this.leadingBadge = false,
    this.trailing,
    this.trailingIcon,
    this.trailingText,
    this.badgeCount = 0,
    this.badgeTone = AetherTone.danger,
    this.onPressed,
    this.selected = false,
    this.showSelectedIndicator = false,
    this.showDivider = false,
    this.tone = AetherTone.neutral,
    this.enabled = true,
    this.sharedHover = false,
    this.stateInset = EdgeInsets.zero,
  });
  final String title;
  final String? overline, subtitle, trailingText;
  final Widget? leading, trailing;
  final AetherIconName? leadingIcon, trailingIcon;
  final bool leadingIconFilled,
      leadingBadge,
      selected,
      showSelectedIndicator,
      showDivider,
      enabled,
      sharedHover;
  final int badgeCount;
  final AetherTone badgeTone, tone;
  final VoidCallback? onPressed;
  final EdgeInsets stateInset;

  @override
  State<AetherListItem> createState() => _ListItemState();
}

class _ListItemState extends State<AetherListItem>
    with ControlSpringsMixin<AetherListItem> {
  late final _press = spring(1.0);
  late final _indicator = spring(
    widget.showSelectedIndicator && widget.selected ? 1.0 : 0.0,
  );
  final _chevronX = AetherTimedScalar(0.0);
  final _stateOpacity = AetherTimedScalar(0.0);
  final _selectedBg = AetherTimedColor(Colors.transparent);
  final _badgeBg = AetherTimedColor(Colors.transparent);
  bool _primed = false;

  static final _pressPair = (
    enter: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 680,
      dampingRatio: 0.62,
    ),
    exit: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 680,
      dampingRatio: 0.62,
    ),
  );
  static final _indicatorPair = (
    enter: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 580,
      dampingRatio: 0.56,
    ),
    exit: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 580,
      dampingRatio: 0.56,
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _chevronX.reduceMotion = reduced;
    _stateOpacity.reduceMotion = reduced;
    _selectedBg.reduceMotion = reduced;
    _badgeBg.reduceMotion = reduced;
  }

  @override
  void dispose() {
    _chevronX.dispose();
    _stateOpacity.dispose();
    _selectedBg.dispose();
    _badgeBg.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final m = AetherTheme.metricsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    final r = BorderRadius.circular(shapes.sm);
    final effectiveEnabled = widget.enabled && widget.onPressed != null;
    final toneGroup = widget.tone == AetherTone.neutral
        ? AetherColorGroup(
            c.primary,
            c.onPrimary,
            c.primaryContainer,
            c.onPrimaryContainer,
          )
        : widget.tone.resolve(c);
    final toneAccent = toneGroup.base;
    final selectedBgTarget = widget.selected
        ? toneGroup.container
        : Colors.transparent;
    final badgeBgTarget = !widget.enabled
        ? c.surfaceContainerHighest
        : widget.selected
        ? toneGroup.onContainer.withValues(alpha: 0.14)
        : widget.tone != AetherTone.neutral
        ? toneGroup.container
        : c.surfaceContainerHighest;
    final badgeFg = !widget.enabled
        ? c.outline
        : widget.selected
        ? toneGroup.onContainer
        : widget.tone != AetherTone.neutral
        ? toneGroup.onContainer
        : c.onSurfaceVariant;
    final titleColor = !widget.enabled
        ? c.outline
        : widget.selected
        ? toneGroup.onContainer
        : widget.tone == AetherTone.danger
        ? c.danger
        : widget.tone == AetherTone.primary
        ? c.primary
        : c.onSurface;
    final iconColor = !widget.enabled
        ? c.outline
        : widget.selected
        ? toneGroup.onContainer
        : widget.tone != AetherTone.neutral
        ? toneAccent
        : c.onSurfaceVariant;
    final secondaryFg = !widget.enabled
        ? c.outline
        : widget.selected
        ? toneGroup.onContainer
        : c.onSurfaceVariant;
    final stateColor = widget.selected
        ? toneGroup.onContainer
        : widget.tone == AetherTone.neutral
        ? c.onSurface
        : toneAccent;
    final isChevron =
        widget.trailingIcon == AetherIcons.chevronRight ||
        (widget.trailing is AetherIcon &&
            (widget.trailing! as AetherIcon).name == AetherIcons.chevronRight);
    final hasSubOrOver = widget.subtitle != null || widget.overline != null;
    final badgeDim = hasSubOrOver ? 34.0 : 28.0;

    return Semantics(
      selected: widget.selected,
      button: effectiveEnabled,
      enabled: widget.enabled,
      child: ControlAction(
        activate: effectiveEnabled ? widget.onPressed : null,
        builder: (hover, pressed, focused) {
          final showState = !widget.sharedHover && effectiveEnabled;
          final stateTarget = !showState
              ? 0.0
              : (pressed ? 0.12 : (hover || widget.selected ? 0.08 : 0.0));
          final chevTarget = (effectiveEnabled && hover && isChevron)
              ? 2.5
              : 0.0;
          _press.drive(
            _pressPair,
            effectiveEnabled && pressed,
            effectiveEnabled && pressed ? 0.988 : 1.0,
          );
          _indicator.drive(
            _indicatorPair,
            widget.showSelectedIndicator && widget.selected,
          );
          if (!_primed) {
            _primed = true;
            _selectedBg.snapTo(selectedBgTarget);
            _badgeBg.snapTo(badgeBgTarget);
            _stateOpacity.snapTo(stateTarget);
            _chevronX.snapTo(chevTarget);
          } else {
            _selectedBg.animateTo(
              selectedBgTarget,
              duration: const Duration(milliseconds: 140),
            );
            _badgeBg.animateTo(
              badgeBgTarget,
              duration: const Duration(milliseconds: 140),
            );
            _stateOpacity.animateTo(
              stateTarget,
              duration: Duration(milliseconds: pressed ? 60 : 120),
            );
            _chevronX.animateTo(
              chevTarget,
              duration: const Duration(milliseconds: 140),
            );
          }

          final trailingWidget = widget.trailing != null
              ? (isChevron
                    ? ListenableBuilder(
                        listenable: _chevronX,
                        child: widget.trailing,
                        builder: (_, child) => Transform.translate(
                          offset: Offset(_chevronX.value, 0),
                          child: child,
                        ),
                      )
                    : widget.trailing)
              : widget.trailingIcon != null
              ? ListenableBuilder(
                  listenable: _chevronX,
                  builder: (_, child) => Transform.translate(
                    offset: Offset(_chevronX.value, 0),
                    child: child,
                  ),
                  child: AetherIcon(
                    widget.trailingIcon,
                    size: 16,
                    color: secondaryFg,
                  ),
                )
              : null;

          return Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: widget.stateInset,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      _press,
                      _selectedBg,
                      _stateOpacity,
                      _indicator,
                    ]),
                    builder: (_, _) => Transform.scale(
                      scale: _press.value,
                      child: AetherFocusRing(
                        focused: focused,
                        color: widget.tone == AetherTone.danger
                            ? c.danger
                            : toneAccent,
                        borderRadius: r,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: _selectedBg.value,
                            borderRadius: r,
                          ),
                          child: Stack(
                            children: [
                              if (_stateOpacity.value > 0.002)
                                Positioned.fill(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: stateColor.withValues(
                                        alpha:
                                            stateColor.a * _stateOpacity.value,
                                      ),
                                      borderRadius: r,
                                    ),
                                  ),
                                ),
                              if (widget.showSelectedIndicator &&
                                  _indicator.value > 0.02)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 3),
                                    child: Opacity(
                                      opacity: _indicator.value.clamp(0.0, 1.0),
                                      child: Transform.scale(
                                        scale: _indicator.value,
                                        child: Container(
                                          width: 3,
                                          height: 18,
                                          decoration: BoxDecoration(
                                            color: toneAccent,
                                            borderRadius: BorderRadius.circular(
                                              1.5,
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
                ),
              ),
              ListenableBuilder(
                listenable: _press,
                builder: (_, child) =>
                    Transform.scale(scale: _press.value, child: child),
                child: Container(
                  constraints: BoxConstraints(minHeight: m.controlHeight + 8),
                  padding: EdgeInsets.symmetric(
                    horizontal: m.formPaddingH,
                    vertical: 9,
                  ),
                  child: Row(
                    spacing: 10,
                    children: [
                      ?widget.leading,
                      if (widget.leadingIcon != null)
                        widget.leadingBadge
                            ? ListenableBuilder(
                                listenable: _badgeBg,
                                builder: (_, child) => Container(
                                  width: badgeDim,
                                  height: badgeDim,
                                  decoration: BoxDecoration(
                                    color: _badgeBg.value,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  alignment: Alignment.center,
                                  child: child,
                                ),
                                child: AetherIcon(
                                  widget.leadingIcon,
                                  filled: widget.leadingIconFilled,
                                  size: 18,
                                  color: badgeFg,
                                ),
                              )
                            : AetherIcon(
                                widget.leadingIcon,
                                filled: widget.leadingIconFilled,
                                size: m.iconSizeButton,
                                color: iconColor,
                              ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.overline != null)
                              AetherText(
                                widget.overline!,
                                role: AetherTypeRole.labelSmall,
                                color:
                                    widget.tone != AetherTone.neutral &&
                                        !widget.selected &&
                                        widget.enabled
                                    ? toneAccent
                                    : secondaryFg,
                              ),
                            AetherText(
                              widget.title,
                              emphasized: widget.selected,
                              color: titleColor,
                            ),
                            if (widget.subtitle != null)
                              AetherText(
                                widget.subtitle!,
                                role: AetherTypeRole.bodySmall,
                                color: secondaryFg,
                              ),
                          ],
                        ),
                      ),
                      if (widget.trailingText != null)
                        AetherText(
                          widget.trailingText!,
                          role: AetherTypeRole.labelMedium,
                          color: secondaryFg,
                        ),
                      if (widget.badgeCount > 0)
                        AetherBadge(
                          count: widget.badgeCount,
                          tone: widget.badgeTone,
                          bordered: false,
                        ),
                      ?trailingWidget,
                    ],
                  ),
                ),
              ),
              if (widget.showDivider && !widget.selected)
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AetherDivider(insetStart: 12, insetEnd: 12),
                ),
            ],
          );
        },
      ),
    );
  }
}

class AetherSettingRow extends StatelessWidget {
  const AetherSettingRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconFilled = false,
    this.trailing,
    this.onPressed,
    this.enabled = true,
    this.tone = AetherTone.neutral,
  });
  final String title;
  final String? subtitle;
  final AetherIconName? icon;
  final bool iconFilled, enabled;
  final AetherTone tone;
  final Widget? trailing;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) {
    final inGroup = context.findAncestorStateOfType<_GroupState>() != null;
    final showChevron = enabled && onPressed != null && trailing == null;
    return AetherListItem(
      title: title,
      subtitle: subtitle,
      leading: icon == null ? null : AetherIcon(icon, filled: iconFilled),
      trailing: trailing,
      trailingIcon: showChevron ? AetherIcons.chevronRight : null,
      onPressed: onPressed,
      enabled: enabled,
      tone: tone,
      sharedHover: inGroup,
      stateInset: inGroup
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    );
  }
}

class AetherSettingGroup extends StatefulWidget {
  const AetherSettingGroup({super.key, required this.children});
  final List<AetherSettingRow> children;
  @override
  State<AetherSettingGroup> createState() => _GroupState();
}

class _GroupState extends State<AetherSettingGroup> {
  final indicator = AetherHoverIndicatorController(
    geometrySpec: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 680,
      dampingRatio: 0.72,
    ),
    opacitySpec: AetherSpringSpec.withStiffnessAndDampingRatio(
      stiffness: 1400,
      dampingRatio: 0.90,
    ),
  );
  final stack = GlobalKey();
  @override
  void dispose() {
    indicator.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    indicator.hoverSuppressed = AetherTheme.modalityOf(context).hoverSuppressed;
    final shapes = AetherTheme.shapesOf(context);
    Widget row(int i) => Builder(
      builder: (ctx) {
        void enter(PointerEvent e) {
          if (!widget.children[i].enabled) {
            indicator.pointerEnter();
            indicator.emptySpace();
            return;
          }
          final box = ctx.findRenderObject()! as RenderBox;
          final raw =
              box.localToGlobal(
                Offset.zero,
                ancestor: stack.currentContext!.findRenderObject(),
              ) &
              box.size;
          final inset = Rect.fromLTRB(
            raw.left,
            raw.top + 2,
            raw.right,
            math.max(raw.top + 2, raw.bottom - 2),
          );
          indicator.pointerEnter();
          indicator.hover(i, inset);
        }

        return MouseRegion(
          onEnter: enter,
          onHover: enter,
          child: widget.children[i],
        );
      },
    );
    return AetherCard(
      padding: const EdgeInsets.all(4),
      child: MouseRegion(
        onExit: (_) => indicator.pointerExit(),
        child: Stack(
          key: stack,
          children: [
            Positioned.fill(
              child: AetherHoverIndicatorLayer(
                controller: indicator,
                borderRadius: BorderRadius.circular(shapes.sm),
                lightAlpha: 11 / 255,
                darkAlpha: 20 / 255,
              ),
            ),
            Column(
              children: [
                for (int i = 0; i < widget.children.length; i++) ...[
                  if (i > 0) const AetherDivider(insetStart: 12, insetEnd: 12),
                  row(i),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
