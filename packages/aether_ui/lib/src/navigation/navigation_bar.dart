import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '_internal/nav_primitives.dart';
import '_internal/nav_strip.dart';

enum AetherNavigationBarVariant { docked, floating }

class AetherNavigationBar extends StatelessWidget {
  const AetherNavigationBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
    this.variant = AetherNavigationBarVariant.docked,
    this.tone = AetherTone.primary,
    this.hapticEnabled = true,
    this.dragToSwitch = true,
    this.onReselected,
    this.enabled = true,
  });
  final List<AetherNavigationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final ValueChanged<int>? onReselected;
  final AetherNavigationBarVariant variant;
  final AetherTone tone;
  final bool hapticEnabled, dragToSwitch, enabled;

  @override
  Widget build(BuildContext context) {
    final floating = variant == AetherNavigationBarVariant.floating;
    final c = AetherTheme.colorsOf(context);
    final color = floating ? c.surfaceContainerHigh : c.surfaceContainer;
    final reduceTransparency = AetherTheme.accessibilityOf(context)
        .reduceTransparency;
    final dark = c.scheme.brightness == Brightness.dark;
    final fill = floating && !reduceTransparency
        ? color.withValues(alpha: dark ? 0.94 : 0.96)
        : color;
    final lab = floating ? AetherSurfaceLab.maybeOf(context) : null;
    final barRadius = BorderRadius.circular(floating ? 36 : 0);
    final selectedFg = navOnContainer(c, tone, dockedPrimary: !floating);
    final strip = LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth / math.max(1, items.length);
        return NavStrip(
          floating ? NavStripKind.floating : NavStripKind.docked,
          [
            for (var i = 0; i < items.length; i++)
              Rect.fromLTWH(i * w, 0, w, 72),
          ],
          selectedIndex,
          onChanged,
          (i, selected, hovered, _) {
            final itemEnabled = enabled && items[i].enabled;
            return Column(
              children: [
                const SizedBox(height: 10),
                SizedBox(
                  height: 32,
                  child: Center(
                    child: items[i].glyph(
                      context,
                      selected,
                      hovered: hovered,
                      itemEnabled: itemEnabled,
                      selectedColor: selectedFg,
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    items[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: !itemEnabled
                          ? c.outline
                          : selected
                          ? (floating ? selectedFg : c.onSurface)
                          : c.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            );
          },
          enabled: enabled,
          itemEnabled: [for (final it in items) it.enabled],
          tone: tone,
          hapticEnabled: hapticEnabled,
          dragToSwitch: dragToSwitch,
          onReselected: onReselected,
          floatingRadius: floating ? 36 : null,
        );
      },
    );
    return ColoredBox(
      color: floating ? const Color(0x00000000) : color,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          floating ? 12 : 0,
          0,
          floating ? 12 : 0,
          MediaQuery.paddingOf(context).bottom + (floating ? 12 : 0),
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: floating
                  ? math.max(96, items.length * 96.0)
                  : double.infinity,
            ),
            child: SizedBox(
              height: 72,
              child: AetherSurfaceBox(
                lab: lab,
                borderRadius: barRadius,
                fill: fill,
                elevation: floating ? 2 : 0,
                height: 1.5,
                child: floating
                    ? strip
                    : Stack(
                        children: [
                          strip,
                          const Positioned(
                            left: 0,
                            right: 0,
                            top: 0,
                            child: AetherDivider(),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
