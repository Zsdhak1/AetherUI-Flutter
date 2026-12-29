import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';
import '../../surface_lab.dart';
import '../interaction/magnetic.dart';
import '_internal/control_primitives.dart';

class AetherToggleItem {
  const AetherToggleItem({
    required this.icon,
    required this.semanticLabel,
    required this.selected,
    required this.onChanged,
    this.label,
    this.tooltip,
    this.enabled = true,
  });
  final AetherIconName icon;
  final String semanticLabel;
  final String? label, tooltip;
  final bool selected, enabled;
  final ValueChanged<bool>? onChanged;
}

/// Compact multi-toggle format/style button group with shared hover tracking,
/// hairline chrome and zero drop shadow — built for dense inspector panels
/// and floating toolbars.
class AetherToggleGroup extends StatefulWidget {
  const AetherToggleGroup({
    super.key,
    required this.items,
    this.size = AetherControlSize.small,
    this.expand = false,
  }) : assert(items.length > 0);
  final List<AetherToggleItem> items;
  final AetherControlSize size;
  final bool expand;

  @override
  State<AetherToggleGroup> createState() => _ToggleGroupState();
}

class _ToggleGroupState extends State<AetherToggleGroup> {
  final _hover = AetherHoverIndicatorController(hideOnSelected: true);
  final _keys = <int, GlobalKey>{};
  final _trackKey = GlobalKey();
  int _hoveredIndex = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hover
      ..hoverSuppressed = AetherTheme.modalityOf(context).hoverSuppressed
      ..reduceMotion = AetherTheme.motionOf(context).reduceMotion;
  }

  @override
  void dispose() {
    _hover.dispose();
    super.dispose();
  }

  void _updateHover(int index, bool enter) {
    if (!enter) {
      if (_hoveredIndex == index) {
        _hoveredIndex = -1;
        _hover.pointerExit();
      }
      return;
    }
    final track = _trackKey.currentContext?.findRenderObject();
    final cell = _keys[index]?.currentContext?.findRenderObject();
    if (track is! RenderBox ||
        cell is! RenderBox ||
        !track.hasSize ||
        !cell.hasSize) {
      return;
    }
    _hoveredIndex = index;
    final offset = cell.localToGlobal(Offset.zero, ancestor: track);
    _hover
      ..pointerEnter()
      ..hover(
        index,
        offset & cell.size,
        selected: widget.items[index].selected,
      );
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final m = AetherTheme.metricsOf(context);
    final line = AetherTheme.layoutOf(context).hairline;
    final dark = c.scheme.brightness == Brightness.dark;
    final h = widget.size.height(m);
    final innerH = math.max(18.0, h - 4);
    final trackRadius = BorderRadius.circular(8);
    final itemRadius = BorderRadius.circular(6);
    final iconSize = widget.size.icon(m);
    final bg = dark ? c.surfaceContainerLowest : c.surfaceContainerHigh;
    final lab = AetherSurfaceLab.maybeOf(context);

    final children = <Widget>[
      for (final (i, item) in widget.items.indexed)
        _buildCell(i, item, innerH, iconSize, itemRadius, c, widget.expand),
    ];

    final trackBody = Stack(
      fit: widget.expand ? StackFit.expand : StackFit.passthrough,
      children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: AetherHoverIndicatorLayer(
              controller: _hover,
              borderRadius: itemRadius,
              alpha: dark ? .08 : .065,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(2),
          child: Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            spacing: 2,
            children: children,
          ),
        ),
      ],
    );

    return SizedBox(
      key: _trackKey,
      height: h,
      child: AetherSurfaceBox(
        lab: lab,
        borderRadius: trackRadius,
        fill: bg,
        borderColor: c.outlineVariant,
        borderWidth: line,
        inset: true,
        castShadow: false,
        child: trackBody,
      ),
    );
  }

  Widget _buildCell(
    int index,
    AetherToggleItem item,
    double innerH,
    double iconSize,
    BorderRadius itemRadius,
    AetherColorPalette c,
    bool expand,
  ) {
    final cellKey = _keys.putIfAbsent(index, GlobalKey.new);
    final enabled = item.enabled && item.onChanged != null;
    final fg = !enabled
        ? c.outline
        : item.selected
        ? c.onPrimaryContainer
        : c.onSurfaceVariant;
    final tile = _ToggleCell(
      key: cellKey,
      item: item,
      height: innerH,
      iconSize: iconSize,
      radius: itemRadius,
      fg: fg,
      selectedBg: c.primaryContainer,
      enabled: enabled,
      onHoverChanged: (hover) => _updateHover(index, hover),
    );
    final wrapped = item.tooltip == null
        ? tile
        : AetherTooltip(message: item.tooltip!, child: tile);
    return expand ? Expanded(child: wrapped) : wrapped;
  }
}

class _ToggleCell extends StatefulWidget {
  const _ToggleCell({
    super.key,
    required this.item,
    required this.height,
    required this.iconSize,
    required this.radius,
    required this.fg,
    required this.selectedBg,
    required this.enabled,
    required this.onHoverChanged,
  });
  final AetherToggleItem item;
  final double height, iconSize;
  final BorderRadius radius;
  final Color fg, selectedBg;
  final bool enabled;
  final ValueChanged<bool> onHoverChanged;

  @override
  State<_ToggleCell> createState() => _ToggleCellState();
}

class _ToggleCellState extends State<_ToggleCell>
    with ControlSpringsMixin<_ToggleCell> {
  late final press = spring();
  bool _lastHover = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final hasLabel = item.label != null && item.label!.isNotEmpty;
    return Semantics(
      button: true,
      toggled: item.selected,
      enabled: widget.enabled,
      label: item.semanticLabel,
      child: ControlAction(
        excludeFromSemantics: true,
        activate: widget.enabled ? () => item.onChanged!(!item.selected) : null,
        haptic: AetherHapticStyle.selection,
        builder: (hover, down, focused) {
          if (hover != _lastHover) {
            _lastHover = hover;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) widget.onHoverChanged(hover);
            });
          }
          press.drive(AetherMotionTokens.tagPress, down);
          final lab = widget.enabled ? AetherSurfaceLab.maybeOf(context) : null;
          final cellBody = AetherStateLayer(
            pressed: down,
            hovered: false,
            color: widget.fg,
            borderRadius: widget.radius,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: widget.height,
                minHeight: widget.height,
              ),
              child: SizedBox(
                height: widget.height,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: hasLabel ? 8 : 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 4,
                    children: [
                      AetherIcon(
                        item.icon,
                        filled: item.selected,
                        size: widget.iconSize,
                        color: widget.fg,
                      ),
                      if (hasLabel)
                        Flexible(
                          child: AetherText(
                            item.label!,
                            role: AetherTypeRole.labelMedium,
                            color: widget.fg,
                            maxLines: 1,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
          return MotionTransform(
            motion: press,
            matrix: (s) => centeredMatrix(s, 1 - .04 * press.value),
            child: AetherFocusRing(
              focused: focused,
              borderRadius: widget.radius,
              child: AetherSurfaceBox(
                lab: item.selected ? lab : null,
                borderRadius: widget.radius,
                fill: item.selected ? widget.selectedBg : Colors.transparent,
                paintFill: item.selected,
                height: .65,
                travel: -press.value,
                child: cellBody,
              ),
            ),
          );
        },
      ),
    );
  }
}
