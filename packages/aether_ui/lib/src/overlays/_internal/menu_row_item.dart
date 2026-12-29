import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import '../../core/motion_effects.dart';
import 'overlay_primitives.dart';

class OverlayMenuRowItem extends StatefulWidget {
  const OverlayMenuRowItem({
    super.key,
    required this.item,
    required this.combo,
    required this.onHover,
    required this.onHoverEvent,
    required this.onExit,
    required this.onTap,
  });

  final AetherMenuItem item;
  final bool combo;
  final VoidCallback onHover, onExit, onTap;
  final ValueChanged<PointerHoverEvent> onHoverEvent;

  @override
  State<OverlayMenuRowItem> createState() => _MenuRowState();
}

class _MenuRowState extends State<OverlayMenuRowItem> {
  final _pressScale = AetherTimedScalar(1.0);
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
    if (!widget.combo) {
      _pressScale.reduceMotion = AetherTheme.motionOf(context).reduceMotion;
      _pressScale.animateTo(
        value ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pressScale.reduceMotion = AetherTheme.motionOf(context).reduceMotion;
  }

  @override
  void dispose() {
    _pressScale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.item;
    final colors = AetherTheme.colorsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    final t = Theme.of(context).textTheme;
    final selectedCombo = widget.combo && r.checked == true;
    final fg = !r.enabled
        ? colors.outline
        : r.destructive
        ? colors.danger
        : selectedCombo
        ? colors.onPrimaryContainer
        : colors.onSurface;
    final stateColor = r.destructive
        ? colors.danger
        : selectedCombo
        ? colors.onPrimaryContainer
        : colors.onSurface;
    final radius = BorderRadius.circular(shapes.sm);
    final rowContent = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: widget.combo
            ? 10
            : AetherTheme.metricsOf(context).menuPaddingH,
      ),
      child: Row(
        children: [
          if (!widget.combo)
            SizedBox(
              width: 26,
              child: Align(
                alignment: Alignment.centerLeft,
                child: r.iconWidget != null
                    ? _buildMenuIconWidget(
                        r.iconWidget!,
                        size: 17,
                        color: fg,
                        disabled: !r.enabled,
                      )
                    : r.icon == null
                    ? null
                    : AetherIcon(r.icon!, size: 17, color: fg),
              ),
            ),
          Expanded(
            child: Text(
              r.label,
              overflow: TextOverflow.ellipsis,
              style: (selectedCombo ? t.labelLarge : t.bodyMedium)?.copyWith(
                color: fg,
              ),
            ),
          ),
          if (r.shortcut != null &&
              !AetherTheme.modalityOf(context).hoverSuppressed)
            Text(
              r.shortcut!,
              style: t.labelSmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          if (r.checked != null)
            widget.combo
                ? (r.checked!
                      ? AetherIcon(
                          AetherIcons.check,
                          size: 16,
                          color: colors.onPrimaryContainer,
                        )
                      : const SizedBox.shrink())
                : _Check(
                    r.checked!,
                    r.checked! && r.enabled && !r.destructive
                        ? colors.primary
                        : fg,
                  ),
          if (r.submenu.isNotEmpty)
            AetherIcon(AetherIcons.chevronRight, size: 16, color: fg),
        ],
      ),
    );
    return Semantics(
      button: true,
      enabled: r.enabled,
      checked: r.checked,
      child: MouseRegion(
        cursor: r.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: r.enabled ? (_) => widget.onHover() : null,
        onHover: r.enabled ? widget.onHoverEvent : null,
        onExit: (_) => widget.onExit(),
        child: Listener(
          onPointerDown: r.enabled ? (_) => _setPressed(true) : null,
          onPointerUp: (_) => _setPressed(false),
          onPointerCancel: (_) => _setPressed(false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: r.enabled ? widget.onTap : null,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: selectedCombo
                    ? colors.primaryContainer
                    : Colors.transparent,
                borderRadius: radius,
              ),
              child: OverlayTimedStateLayer(
                pressed: r.enabled && _pressed,
                color: stateColor,
                borderRadius: radius,
                child: widget.combo
                    ? rowContent
                    : ListenableBuilder(
                        listenable: _pressScale,
                        child: rowContent,
                        builder: (_, child) => Transform.scale(
                          scale: _pressScale.value,
                          child: child,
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

Widget _buildMenuIconWidget(
  Widget child, {
  required double size,
  required Color color,
  required bool disabled,
}) {
  final themed = IconTheme.merge(
    data: IconThemeData(size: size, color: color, opacity: 1.0),
    child: SizedBox.square(
      dimension: size,
      child: Center(child: child),
    ),
  );
  return disabled ? Opacity(opacity: 0.38, child: themed) : themed;
}

class _Check extends StatefulWidget {
  const _Check(this.checked, this.color);
  final bool checked;
  final Color color;
  @override
  State<_Check> createState() => _CheckState();
}

class _CheckState extends State<_Check> {
  late final scale = AetherSpringController(
    value: widget.checked ? 1.0 : 0.0,
    spec: overlaySpringSpec(1000, .66),
  );

  @override
  void didUpdateWidget(_Check old) {
    super.didUpdateWidget(old);
    if (old.checked != widget.checked) {
      scale.animateTo(widget.checked ? 1.0 : 0.0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    scale.reduceMotion = AetherTheme.motionOf(context).reduceMotion;
  }

  @override
  void dispose() {
    scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: scale,
      child: AetherIcon(AetherIcons.check, size: 18, color: widget.color),
      builder: (_, child) {
        final v = scale.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.45 + 0.55 * v, child: child),
        );
      },
    );
  }
}
