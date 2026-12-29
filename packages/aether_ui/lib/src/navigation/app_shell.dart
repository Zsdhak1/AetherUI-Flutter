import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../aether_ui.dart';

class AetherResponsiveGrid extends StatelessWidget {
  const AetherResponsiveGrid({
    super.key,
    required this.children,
    this.maxContentWidth,
    this.gutter,
    this.columns,
  }) : assert(columns == null || columns > 0),
       assert(gutter == null || gutter >= 0);
  final List<Widget> children;
  final double? maxContentWidth, gutter;
  final int? columns;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final layout = AetherLayoutMetrics(width: box.maxWidth);
      final width = math.min(
        box.maxWidth,
        maxContentWidth ?? layout.maxContentWidth,
      );
      final n = columns ?? layout.contentColumns;
      final spacing =
          gutter ??
          layout.gutter *
              [.75, 1.0, 1.25][AetherTheme.metricsOf(context).density.index];
      return Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: SizedBox(
          width: width,
          child: Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: [
              for (final child in children)
                SizedBox(
                  width: math.max(0, (width - spacing * (n - 1)) / n),
                  child: child,
                ),
            ],
          ),
        ),
      );
    },
  );
}

class AetherAppShell extends StatefulWidget {
  const AetherAppShell({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
    required this.body,
    this.topBar,
    this.statusBar,
    this.drawer,
    this.drawerController,
    this.inspector,
    this.inspectorWidth = 280,
    this.minInspectorWidth = 180,
    this.maxInspectorWidth = 420,
    this.inspectorVisible,
    this.onInspectorVisibleChanged,
    this.showInspectorToggle = false,
    this.inspectorTitle,
    this.inspectorSubtitle,
    this.inspectorClosable = true,
    this.railExpanded = false,
    this.onRailExpandedChanged,
    this.autoCollapseRailOnMedium = false,
    this.railCollapsible = false,
    this.railTitle,
    this.railSubtitle,
    this.railBrandIcon,
    this.railHeader,
    this.railFooter,
    this.tone = AetherTone.primary,
    this.barVariant = AetherNavigationBarVariant.docked,
  });
  final List<AetherNavigationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final ValueChanged<bool>? onRailExpandedChanged, onInspectorVisibleChanged;
  final Widget body;
  final Widget? topBar, statusBar, drawer, inspector, railHeader, railFooter;
  final AetherOverlayController? drawerController;
  final double inspectorWidth, minInspectorWidth, maxInspectorWidth;
  final bool? inspectorVisible;
  final bool railExpanded,
      autoCollapseRailOnMedium,
      railCollapsible,
      showInspectorToggle,
      inspectorClosable;
  final String? inspectorTitle, inspectorSubtitle, railTitle, railSubtitle;
  final AetherIconName? railBrandIcon;
  final AetherTone tone;
  final AetherNavigationBarVariant barVariant;

  @override
  State<AetherAppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AetherAppShell> {
  late bool _localRailExpanded = widget.railExpanded;
  late bool _localInspectorVisible =
      widget.inspectorVisible ?? widget.inspector != null;
  AetherWindowSizeClass? _lastSizeClass;

  bool get _effectiveInspectorVisible =>
      widget.inspector != null &&
      (widget.inspectorVisible ?? _localInspectorVisible);

  void _setInspectorVisible(bool next) {
    setState(() => _localInspectorVisible = next);
    widget.onInspectorVisibleChanged?.call(next);
  }

  void _setRailExpanded(bool next) {
    setState(() => _localRailExpanded = next);
    widget.onRailExpandedChanged?.call(next);
  }

  @override
  void didUpdateWidget(AetherAppShell old) {
    super.didUpdateWidget(old);
    if (old.railExpanded != widget.railExpanded) {
      _localRailExpanded = widget.railExpanded;
    }
    if (old.inspectorVisible != widget.inspectorVisible &&
        widget.inspectorVisible != null) {
      _localInspectorVisible = widget.inspectorVisible!;
    } else if (old.inspector == null &&
        widget.inspector != null &&
        widget.inspectorVisible == null) {
      _localInspectorVisible = true;
    }
  }

  Widget _buildInspectorPane(BuildContext context, AetherColorPalette c) {
    final hasHeader =
        (widget.inspectorTitle?.isNotEmpty ?? false) ||
        (widget.inspectorSubtitle?.isNotEmpty ?? false);
    if (!hasHeader && !widget.showInspectorToggle) {
      return widget.inspector!;
    }
    return ColoredBox(
      color: c.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasHeader || widget.inspectorClosable) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.inspectorTitle?.isNotEmpty ?? false)
                          Text(
                            widget.inspectorTitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(color: c.onSurface),
                          ),
                        if (widget.inspectorSubtitle?.isNotEmpty ?? false)
                          Text(
                            widget.inspectorSubtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: c.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                  if (widget.inspectorClosable)
                    AetherIconButton(
                      icon: AetherIcons.close,
                      semanticLabel: 'Close inspector',
                      size: AetherControlSize.small,
                      variant: AetherIconButtonVariant.standard,
                      onPressed: () => _setInspectorVisible(false),
                    ),
                ],
              ),
            ),
            const AetherDivider(),
          ],
          Expanded(child: widget.inspector!),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final dark = c.scheme.brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, box) {
        final layout = AetherLayoutMetrics(width: box.maxWidth);
        final sizeClass = layout.sizeClass;
        if (_lastSizeClass != sizeClass) {
          final prev = _lastSizeClass;
          _lastSizeClass = sizeClass;
          if (widget.autoCollapseRailOnMedium &&
              sizeClass == AetherWindowSizeClass.medium &&
              prev != null &&
              _localRailExpanded) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _localRailExpanded) _setRailExpanded(false);
            });
          }
        }
        final compact = sizeClass == AetherWindowSizeClass.compact;
        final showInspector = _effectiveInspectorVisible;
        final railWidth = _localRailExpanded
            ? AetherTheme.metricsOf(context).railExpandedWidth
            : AetherTheme.metricsOf(context).railCollapsedWidth;
        final availBodyW = math.max(
          240.0,
          box.maxWidth - (compact ? 0.0 : railWidth),
        );
        final maxInspAllowed = math.max(
          widget.minInspectorWidth,
          math.min(widget.maxInspectorWidth, box.maxWidth * 0.45),
        );
        final initialInspW = widget.inspectorWidth
            .clamp(widget.minInspectorWidth, maxInspAllowed)
            .toDouble();
        final inspectorPane = widget.inspector == null
            ? null
            : _buildInspectorPane(context, c);

        final toggleButton = widget.showInspectorToggle
            ? AetherTooltip(
                message: showInspector ? 'Hide inspector' : 'Show inspector',
                placement: AetherTooltipPlacement.bottom,
                child: AetherIconButton(
                  icon: AetherIcons.viewSidebar,
                  semanticLabel: showInspector
                      ? 'Hide inspector'
                      : 'Show inspector',
                  size: AetherControlSize.small,
                  variant: showInspector
                      ? AetherIconButtonVariant.tonal
                      : AetherIconButtonVariant.standard,
                  onPressed: () => _setInspectorVisible(!showInspector),
                ),
              )
            : null;

        final topArea = widget.topBar == null && toggleButton == null
            ? null
            : Row(
                children: [
                  if (widget.topBar != null) Expanded(child: widget.topBar!),
                  if (toggleButton != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: toggleButton,
                    ),
                ],
              );

        final overlayInspector =
            layout.sizeClass.index < AetherWindowSizeClass.expanded.index;
        final upperInspW = math.min(widget.maxInspectorWidth, box.maxWidth);
        final lowerInspW = math.min(
          upperInspW,
          math.min(200.0, math.max(120.0, box.maxWidth - 48)),
        );
        final bodyArea = overlayInspector
            ? Stack(
                fit: StackFit.expand,
                children: [
                  widget.body,
                  if (showInspector && inspectorPane != null) ...[
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _setInspectorVisible(false),
                      child: ColoredBox(
                        color: c.scrim.withValues(alpha: dark ? 0.46 : 0.32),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        width: math
                            .max(lowerInspW, box.maxWidth * 0.85)
                            .clamp(lowerInspW, upperInspW)
                            .toDouble(),
                        child: inspectorPane,
                      ),
                    ),
                  ],
                ],
              )
            : (inspectorPane == null
                  ? widget.body
                  : AetherSplitView(
                      tone: widget.tone,
                      panes: [
                        AetherSplitPane(
                          ratio: math.max(1.0, availBodyW - initialInspW),
                          minExtent: 240,
                          child: widget.body,
                        ),
                        AetherSplitPane(
                          ratio: initialInspW,
                          minExtent: widget.minInspectorWidth,
                          maxExtent: widget.maxInspectorWidth,
                          visible: showInspector,
                          child: inspectorPane,
                        ),
                      ],
                    ));

        final content = Column(
          children: [
            ?topArea,
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!compact)
                    AetherNavigationRail(
                      items: widget.items,
                      selectedIndex: widget.selectedIndex,
                      onChanged: widget.onChanged,
                      expanded: _localRailExpanded,
                      collapsible: widget.railCollapsible,
                      onExpandedChanged: _setRailExpanded,
                      title: widget.railTitle,
                      subtitle: widget.railSubtitle,
                      brandIcon: widget.railBrandIcon,
                      tone: widget.tone,
                      header: widget.railHeader,
                      footer: widget.railFooter,
                    ),
                  Expanded(child: bodyArea),
                ],
              ),
            ),
            ?widget.statusBar,
            if (compact)
              AetherNavigationBar(
                items: widget.items,
                selectedIndex: widget.selectedIndex,
                onChanged: widget.onChanged,
                tone: widget.tone,
                variant: widget.barVariant,
              ),
          ],
        );
        return widget.drawer == null
            ? content
            : AetherDrawer(
                controller: widget.drawerController,
                drawer: widget.drawer!,
                child: content,
              );
      },
    );
  }
}
