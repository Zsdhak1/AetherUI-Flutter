import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../core/motion_effects.dart';
import '_internal/nav_primitives.dart';
import '_internal/nav_strip.dart';

class AetherNavigationItem {
  const AetherNavigationItem(
    this.label,
    this.icon, {
    this.badge,
    this.section,
    this.tooltip,
    this.shortcut,
    this.enabled = true,
  });
  final String label;
  final AetherIconName icon;
  final Widget? badge;
  final String? section, tooltip, shortcut;
  final bool enabled;

  Widget glyph(
    BuildContext context,
    bool selected, {
    bool hovered = false,
    bool itemEnabled = true,
    Color? selectedColor,
  }) {
    final c = AetherTheme.colorsOf(context);
    final color = !itemEnabled
        ? c.outline
        : selected
        ? (selectedColor ?? c.onSecondaryContainer)
        : (hovered ? c.onSurface : c.onSurfaceVariant);
    final iconWidget = AetherIcon(
      icon,
      filled: selected,
      size: AetherTheme.metricsOf(context).iconSizeNav,
      color: color,
      semanticLabel: label,
    );
    return badge == null
        ? iconWidget
        : AetherBadge.anchor(child: iconWidget, badge: badge!);
  }
}

class AetherNavigationRail extends StatefulWidget {
  const AetherNavigationRail({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
    this.expanded = false,
    this.header,
    this.footer,
    this.title,
    this.subtitle,
    this.brandIcon,
    this.collapsible = false,
    this.onExpandedChanged,
    this.tone = AetherTone.primary,
    this.showActiveAccent = true,
    this.showTooltipsWhenCollapsed = true,
    this.dragToSwitch = true,
    this.enabled = true,
  });
  final List<AetherNavigationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final ValueChanged<bool>? onExpandedChanged;
  final bool expanded,
      collapsible,
      showActiveAccent,
      showTooltipsWhenCollapsed,
      dragToSwitch,
      enabled;
  final Widget? header, footer;
  final String? title, subtitle;
  final AetherIconName? brandIcon;
  final AetherTone tone;
  @override
  State<AetherNavigationRail> createState() => _Rail();
}

class _Rail extends State<AetherNavigationRail> {
  late final progress = AetherTimedScalar(widget.expanded ? 1 : 0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    progress.reduceMotion = AetherTheme.motionOf(context).reduceMotion;
  }

  @override
  void didUpdateWidget(AetherNavigationRail old) {
    super.didUpdateWidget(old);
    if (old.expanded != widget.expanded) {
      progress.animateTo(
        widget.expanded ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    progress.dispose();
    super.dispose();
  }

  Widget _buildDefaultHeader(
    BuildContext context,
    double width,
    double collapsedW,
    double labelOpacity,
    AetherColorPalette c,
    AetherShapeTokens shapes,
  ) {
    final accent = navAccent(c, widget.tone);
    final innerW = math.max(24.0, collapsedW - 20.0);
    final headerW = math.max(24.0, width - 20.0);
    final p = progress.value.clamp(0.0, 1.0);
    final toggleSize = 28.0;
    final toggleX =
        ((innerW - toggleSize) * 0.5) * (1.0 - p) + (headerW - toggleSize) * p;
    final showBrand =
        widget.brandIcon != null && (!widget.collapsible || p > 0.08);
    final showTitle =
        ((widget.title?.isNotEmpty ?? false) ||
            (widget.subtitle?.isNotEmpty ?? false)) &&
        (!widget.collapsible || p > 0.12);
    final toggleLeftLimit = widget.collapsible ? toggleX : headerW;
    final titleX = innerW + 2;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
      child: SizedBox(
        height: 36,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (showBrand)
              Positioned(
                left: ((innerW - 28) * 0.5).roundToDouble(),
                top: 4,
                child: Opacity(
                  opacity: widget.collapsible ? labelOpacity : 1.0,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(shapes.sm),
                    ),
                    alignment: Alignment.center,
                    child: AetherIcon(
                      widget.brandIcon,
                      size: 16,
                      color: widget.tone == AetherTone.neutral
                          ? c.surface
                          : c.onPrimary,
                    ),
                  ),
                ),
              ),
            if (showTitle)
              Positioned(
                left: titleX,
                top: 0,
                bottom: 0,
                width: math.max(0.0, toggleLeftLimit - titleX - 6),
                child: Opacity(
                  opacity: widget.collapsible ? labelOpacity : 1.0,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.title?.isNotEmpty ?? false)
                        Text(
                          widget.title!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      if (widget.subtitle?.isNotEmpty ?? false)
                        Text(
                          widget.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: c.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ),
            if (widget.collapsible)
              Positioned(
                left: toggleX.roundToDouble(),
                top: 4,
                child: AetherTooltip(
                  message: widget.expanded ? 'Collapse rail' : 'Expand rail',
                  placement: AetherTooltipPlacement.end,
                  child: AetherIconButton(
                    icon: AetherIcons.viewSidebar,
                    semanticLabel: widget.expanded
                        ? 'Collapse rail'
                        : 'Expand rail',
                    size: AetherControlSize.small,
                    variant: AetherIconButtonVariant.standard,
                    onPressed: () =>
                        widget.onExpandedChanged?.call(!widget.expanded),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = AetherTheme.metricsOf(context);
    final c = AetherTheme.colorsOf(context);
    final shapes = AetherTheme.shapesOf(context);
    final h = m.controlHeight + 14;
    final hasDefaultHeader =
        widget.header == null &&
        (widget.collapsible ||
            widget.brandIcon != null ||
            (widget.title?.isNotEmpty ?? false) ||
            (widget.subtitle?.isNotEmpty ?? false));
    final selectedFg = navOnContainer(c, widget.tone);
    final sectionHeights = <double>[];
    final itemRectsBase = <({double top, double sectionH})>[];
    double y = 0;
    for (var i = 0; i < widget.items.length; i++) {
      final hasSection = widget.items[i].section?.isNotEmpty ?? false;
      final sh = hasSection ? (i > 0 ? 24.0 : 20.0) : 0.0;
      sectionHeights.add(sh);
      y += sh;
      itemRectsBase.add((top: y, sectionH: sh));
      y += h;
    }
    final totalHeight = y;

    return ListenableBuilder(
      listenable: progress,
      builder: (_, _) {
        final p = progress.value.clamp(0.0, 1.0);
        final labelOpacity = ((p - .22) / .62).clamp(0.0, 1.0);
        final width =
            m.railCollapsedWidth +
            (m.railExpandedWidth - m.railCollapsedWidth) * p;
        return Container(
          width: width,
          color: c.surfaceContainerLow,
          child: Stack(
            children: [
              Column(
                children: [
                  if (widget.header != null)
                    widget.header!
                  else if (hasDefaultHeader)
                    _buildDefaultHeader(
                      context,
                      width,
                      m.railCollapsedWidth,
                      labelOpacity,
                      c,
                      shapes,
                    ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final overflowing =
                            totalHeight > constraints.maxHeight + 1;
                        return SingleChildScrollView(
                          primary: false,
                          child: SizedBox(
                            width: width,
                            height: totalHeight,
                            child: Stack(
                              children: [
                                for (var i = 0; i < widget.items.length; i++)
                                  if (sectionHeights[i] > 0)
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      top:
                                          itemRectsBase[i].top -
                                          sectionHeights[i],
                                      height: sectionHeights[i],
                                      child: Stack(
                                        children: [
                                          if (labelOpacity > 0.02)
                                            Positioned(
                                              left: math.max(
                                                8.0,
                                                ((math.max(
                                                              24.0,
                                                              m.railCollapsedWidth -
                                                                  20.0,
                                                            ) -
                                                            20.0) *
                                                        0.5)
                                                    .roundToDouble(),
                                              ),
                                              right: 8,
                                              bottom: 4,
                                              child: Opacity(
                                                opacity: labelOpacity * 0.85,
                                                child: Text(
                                                  widget.items[i].section!,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        letterSpacing: 0.6,
                                                        color:
                                                            c.onSurfaceVariant,
                                                      ),
                                                ),
                                              ),
                                            ),
                                          if (1.0 - labelOpacity > 0.02)
                                            Center(
                                              child: Opacity(
                                                opacity: 1.0 - labelOpacity,
                                                child: SizedBox(
                                                  width: math.min(
                                                    20,
                                                    width - 12,
                                                  ),
                                                  child: const AetherDivider(),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                Positioned.fill(
                                  child: NavStrip(
                                    NavStripKind.rail,
                                    [
                                      for (
                                        var i = 0;
                                        i < widget.items.length;
                                        i++
                                      )
                                        Rect.fromLTWH(
                                          0,
                                          itemRectsBase[i].top,
                                          width,
                                          h,
                                        ),
                                    ],
                                    widget.selectedIndex,
                                    widget.onChanged,
                                    (i, selected, hovered, _) {
                                      final item = widget.items[i];
                                      final itemEnabled =
                                          widget.enabled && item.enabled;
                                      final row = Row(
                                        children: [
                                          SizedBox(
                                            width: math.min(
                                              width,
                                              m.railCollapsedWidth,
                                            ),
                                            child: Center(
                                              child: item.glyph(
                                                context,
                                                selected,
                                                hovered: hovered,
                                                itemEnabled: itemEnabled,
                                                selectedColor: selectedFg,
                                              ),
                                            ),
                                          ),
                                          if (p > .22)
                                            Expanded(
                                              child: Opacity(
                                                opacity: labelOpacity,
                                                child: Text(
                                                  item.label,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelLarge
                                                      ?.copyWith(
                                                        fontWeight: selected
                                                            ? FontWeight.w600
                                                            : FontWeight.w500,
                                                        color: !itemEnabled
                                                            ? c.outline
                                                            : selected
                                                            ? selectedFg
                                                            : c.onSurface,
                                                      ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      );
                                      final tipText =
                                          item.tooltip ?? item.label;
                                      if (widget.showTooltipsWhenCollapsed &&
                                          !widget.expanded &&
                                          p < 0.1 &&
                                          tipText.isNotEmpty) {
                                        return AetherTooltip(
                                          message: tipText,
                                          shortcut: item.shortcut,
                                          placement: AetherTooltipPlacement.end,
                                          child: row,
                                        );
                                      }
                                      return row;
                                    },
                                    enabled: widget.enabled,
                                    itemEnabled: [
                                      for (final it in widget.items) it.enabled,
                                    ],
                                    tone: widget.tone,
                                    showActiveAccent: widget.showActiveAccent,
                                    dragToSwitch: widget.dragToSwitch,
                                    isOverflowing: overflowing,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  ?widget.footer,
                ],
              ),
              const Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                child: AetherDivider(axis: Axis.vertical),
              ),
            ],
          ),
        );
      },
    );
  }
}
