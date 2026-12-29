import 'dart:convert';
import 'dart:math' as math;

import 'package:aether_ui/aether_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'layout.dart';
import 'model.dart';

/// The editor, PNG capture and exported screens use this same component registry.
class DesignSurface extends StatefulWidget {
  const DesignSurface({
    super.key,
    required this.design,
    required this.page,
    this.interactive = false,
    this.onAction,
    this.onNavigate,
    this.overrides = const {},
    this.copyPreview = false,
    this.viewport,
    this.preloadedImages = const {},
  });
  final Design design;
  final Sheet page;
  final bool interactive;
  final ValueChanged<String>? onAction, onNavigate;
  final Map<String, Rect> overrides;
  final bool copyPreview;
  final Size? viewport;
  final Map<String, ImageProvider> preloadedImages;
  @override
  State<DesignSurface> createState() => _DesignSurfaceState();
}

/// On a pointer move only rectangles change. Reuse the immutable widget
/// subtrees and the theme until a document revision changes the layers.
class _DesignSurfaceState extends State<DesignSurface> {
  late AetherThemeData theme;
  late List<Widget> children;
  void rebuild() {
    final design = widget.design;
    theme = AetherThemeData(
      seedColor: colorOf(design.seed),
      brightness: design.dark ? Brightness.dark : Brightness.light,
    );
    children = [for (final l in widget.page.layers) content(l)];
  }

  @override
  void initState() {
    super.initState();
    rebuild();
  }

  @override
  void didUpdateWidget(DesignSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page ||
        oldWidget.design != widget.design ||
        oldWidget.interactive != widget.interactive ||
        oldWidget.preloadedImages != widget.preloadedImages) {
      rebuild();
    }
  }

  Widget content(Layer l) => ClipRect(
    child: ExcludeFocus(
      excluding: !widget.interactive,
      child: IgnorePointer(
        ignoring: !widget.interactive,
        child: Opacity(
          opacity: l.n('opacity'),
          child: Component(
            layer: l,
            imageProvider: widget.preloadedImages[l.id],
            interactive: widget.interactive,
            onTap: () {
              if (l.p.containsKey('target') && l.s('target') != '') {
                widget.onNavigate?.call(l.s('target'));
              }
              widget.onAction?.call(l.id);
            },
          ),
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final size = widget.viewport ?? page.size;
    final overrides = widget.overrides;
    final copyPreview = widget.copyPreview;
    final delta = Size(size.width - page.width, size.height - page.height);
    final responsive = page.flows.isNotEmpty && size != page.size
        ? responsiveRects(page, size)
        : const <String, Rect>{};
    return SizedBox.fromSize(
      size: size,
      child: Theme(
        data: theme.toThemeData(),
        child: AetherTheme(
          data: theme,
          child: AetherOverlayHost(
            child: Material(
              color: page.background == ''
                  ? theme.colors.surface
                  : colorOf(page.background),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  for (final (index, l) in page.layers.indexed)
                    if (!l.hidden)
                      Positioned.fromRect(
                        key: ValueKey(l.id),
                        rect:
                            (copyPreview ? null : overrides[l.id]) ??
                            responsive[l.id] ??
                            anchored(l, delta),
                        child: children[index],
                      ),
                  if (copyPreview)
                    for (final l in page.layers)
                      if (!l.hidden && overrides.containsKey(l.id))
                        Positioned.fromRect(
                          rect: overrides[l.id]!,
                          key: ValueKey('ghost-${l.id}'),
                          child: content(l),
                        ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Component extends StatefulWidget {
  const Component({
    super.key,
    required this.layer,
    this.onTap,
    this.interactive = false,
    this.imageProvider,
  });
  final Layer layer;
  final bool interactive;
  final VoidCallback? onTap;
  final ImageProvider? imageProvider;
  @override
  State<Component> createState() => _ComponentState();
}

class _ComponentState extends State<Component> {
  Object? simulated;
  ImageProvider? _image;
  String? _encoded;
  AetherSortFilterModel<List<String>>? _tableModel;
  String? _tableRowsKey;
  AetherTreeModel<String>? _treeModel;
  String? _treeItemsKey;
  @override
  void didUpdateWidget(Component oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.interactive || oldWidget.layer.id != widget.layer.id) {
      simulated = null;
    }
  }

  @override
  void dispose() {
    _tableModel?.dispose();
    _treeModel?.dispose();
    super.dispose();
  }

  AetherSortFilterModel<List<String>> _ensureTableModel(String rowsText) {
    if (_tableModel == null || _tableRowsKey != rowsText) {
      _tableRowsKey = rowsText;
      final parsed = [
        for (final line in rowsText.split('\n'))
          if (line.trim().isNotEmpty)
            [for (final cell in line.split('|')) cell.trim()],
      ];
      if (_tableModel == null) {
        _tableModel = AetherSortFilterModel<List<String>>(
          rows: parsed,
          rowId: (row) => identityHashCode(row),
          searchText: (row) => row.join(' '),
        );
      } else {
        _tableModel!.rows = parsed;
      }
    }
    return _tableModel!;
  }

  AetherTreeModel<String> _ensureTreeModel(String itemsText) {
    if (_treeModel == null || _treeItemsKey != itemsText) {
      _treeItemsKey = itemsText;
      _treeModel?.dispose();
      final roots = <AetherTreeNode<String>>[];
      final childrenById = <String, List<AetherTreeNode<String>>>{};
      final parsed = <(int depth, String id, String label)>[];
      var seq = 0;
      for (final line in itemsText.split('\n')) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        final leading = line.length - line.trimLeft().length;
        parsed.add((leading ~/ 2, 'node_${seq++}', trimmed));
      }
      final parentStack = <(int depth, String id)>[];
      final parentOf = <String, String?>{};
      for (final (depth, id, _) in parsed) {
        while (parentStack.isNotEmpty && parentStack.last.$1 >= depth) {
          parentStack.removeLast();
        }
        parentOf[id] = parentStack.isEmpty ? null : parentStack.last.$2;
        parentStack.add((depth, id));
      }
      final labelById = {for (final (_, id, text) in parsed) id: text};
      final childIds = <String?, List<String>>{};
      for (final (_, id, _) in parsed) {
        (childIds[parentOf[id]] ??= []).add(id);
      }
      AetherTreeNode<String> buildNode(String id) {
        final kids = [
          for (final cid in childIds[id] ?? const <String>[]) buildNode(cid),
        ];
        childrenById[id] = kids;
        return AetherTreeNode<String>(
          id: id,
          value: labelById[id]!,
          children: kids,
        );
      }

      for (final rootId in childIds[null] ?? const <String>[]) {
        roots.add(buildNode(rootId));
      }
      final model = AetherTreeModel<String>(roots);
      for (final entry in childrenById.entries) {
        if (entry.value.isNotEmpty) model.expand(entry.key);
      }
      _treeModel = model;
    }
    return _treeModel!;
  }

  List<AetherIcons> _parseIcons(String raw) => [
    for (final name in raw.split('|'))
      if (name.trim().isNotEmpty) AetherIcons.values.byName(name.trim()),
  ];

  void setValue(Object? v) {
    if (!widget.interactive) return;
    setState(() => simulated = v);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.layer;
    final p = l.p;
    final label = p['text'] as String? ?? '';
    final enabled = p['enabled'] != false;
    final tone = AetherTone.values.byName(p['tone'] as String? ?? 'primary');
    final palette = AetherTheme.colorsOf(context);
    final color = p['color'] is String && p['color'] != ''
        ? colorOf(l.s('color'))
        : null;
    final icon = p['icon'] is String && p['icon'] != ''
        ? AetherIcons.values.byName(l.s('icon'))
        : null;
    final value = simulated ?? p['value'] ?? p['checked'] ?? p['index'];
    switch (l.type) {
      case 'text':
        final align = TextAlign.values.byName(l.s('align'));
        return Align(
          alignment: align == TextAlign.left
              ? Alignment.centerLeft
              : align == TextAlign.right
              ? Alignment.centerRight
              : Alignment.center,
          child: Text(
            label,
            textAlign: align,
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              color: color ?? palette.onSurface,
              fontSize: l.n('font'),
              fontWeight: l.flag('bold') ? FontWeight.w700 : FontWeight.w400,
              height: l.n('lineHeight'),
              letterSpacing: l.n('tracking'),
              fontStyle: l.flag('italic') ? FontStyle.italic : FontStyle.normal,
              decoration: l.flag('underline')
                  ? TextDecoration.underline
                  : TextDecoration.none,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 16,
          ),
        );
      case 'ellipse':
        final stroke = l.flag('border') ? l.n('strokeWidth') : 0.0;
        return ClipOval(
          child: ColoredBox(
            color: stroke == 0
                ? color!
                : l.s('stroke').isEmpty
                ? palette.outlineVariant
                : colorOf(l.s('stroke')),
            child: Padding(
              padding: EdgeInsets.all(stroke),
              child: ClipOval(child: ColoredBox(color: color!)),
            ),
          ),
        );
      case 'panel':
        return DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(l.n('radius')),
            border: l.flag('border')
                ? Border.all(
                    color: l.s('stroke').isEmpty
                        ? palette.outlineVariant
                        : colorOf(l.s('stroke')),
                    width: l.n('strokeWidth'),
                  )
                : null,
          ),
        );
      case 'card':
        return AetherCard(
          variant: AetherCardVariant.values.byName(l.s('variant')),
          borderRadius: BorderRadius.circular(l.n('radius')),
          padding: EdgeInsets.zero,
          child: const SizedBox.expand(),
        );
      case 'icon':
        return LayoutBuilder(
          builder: (_, b) => Center(
            child: AetherIcon(
              icon!,
              size: b.biggest.shortestSide,
              color: color ?? palette.primary,
            ),
          ),
        );
      case 'image':
        if (widget.imageProvider == null && _encoded != l.s('asset')) {
          _encoded = l.s('asset');
          _image = null;
          if (_encoded!.isNotEmpty) {
            try {
              _image = MemoryImage(base64Decode(_encoded!));
            } on FormatException {
              _image = null;
            }
          }
        }
        final placeholder = ColoredBox(
          color: palette.surfaceContainerHigh,
          child: Center(
            child: AetherIcon(
              AetherIcons.image,
              color: palette.onSurfaceVariant,
              size: 30,
            ),
          ),
        );
        final image = widget.imageProvider ?? _image;
        return image == null
            ? placeholder
            : Image(
                image: image,
                fit: BoxFit.values.byName(l.s('fit')),
                errorBuilder: (_, _, _) => placeholder,
              );
      case 'divider':
        return Center(
          child: AetherDivider(axis: Axis.values.byName(l.s('axis'))),
        );
      case 'ring':
        return LayoutBuilder(
          builder: (_, b) {
            final size = b.biggest.shortestSide;
            return Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AetherBusyIndicator(
                    size: size,
                    value: number(value),
                    running: false,
                    morphing: false,
                    strokeWidth: math.min(size / 4, l.n('thickness')),
                    color: color ?? palette.primary,
                    showTrack: true,
                  ),
                  if (l.flag('percentage'))
                    Text(
                      '${(number(value) * 100).round()}%',
                      style: TextStyle(
                        color: color ?? palette.onSurface,
                        fontSize: size * .18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            );
          },
        );
      case 'skeleton':
        return LayoutBuilder(
          builder: (_, b) => AetherSkeleton(
            width: b.maxWidth,
            height: b.maxHeight,
            active: widget.interactive && l.flag('active'),
          ),
        );
      case 'progress':
        return Center(
          child: AetherProgressBar(
            value: number(value),
            height: l.n('thickness'),
            tone: tone,
            showStopIndicator: false,
          ),
        );
      case 'topBar':
        final variant = AetherTopAppBarVariant.values.byName(l.s('variant'));
        final subtitle = l.s('subtitle');
        final actionIcons = _parseIcons(l.s('actions'));
        final minH = switch (variant) {
          AetherTopAppBarVariant.medium => 124.0,
          AetherTopAppBarVariant.large => 140.0,
          _ => 60.0,
        };
        return LayoutBuilder(
          builder: (_, b) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: math.max(320.0, b.maxWidth),
              height: math.max(minH, b.maxHeight),
              child: Align(
                alignment: Alignment.topCenter,
                child: AetherTopAppBar(
                  title: label,
                  subtitle: subtitle.isEmpty ? null : subtitle,
                  variant: variant,
                  scrolledUnder: l.flag('scrolledUnder'),
                  leading: icon == null
                      ? null
                      : AetherIconButton(
                          icon: icon,
                          semanticLabel: icon.name,
                          onPressed: widget.onTap,
                        ),
                  actions: [
                    for (final a in actionIcons)
                      AetherIconButton(
                        icon: a,
                        semanticLabel: a.name,
                        onPressed: widget.onTap,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      case 'navRail':
        final labels = label.split('|');
        final customIcons = _parseIcons(l.s('icons'));
        const fallbackIcons = [
          AetherIcons.dashboard,
          AetherIcons.monitoring,
          AetherIcons.settings,
          AetherIcons.folder,
          AetherIcons.notifications,
          AetherIcons.person,
          AetherIcons.layers,
          AetherIcons.widgets,
        ];
        final items = [
          for (final (i, text) in labels.indexed)
            AetherNavigationItem(
              text.trim(),
              i < customIcons.length
                  ? customIcons[i]
                  : fallbackIcons[i % fallbackIcons.length],
            ),
        ];
        final expanded = l.flag('expanded');
        final brandTitle = l.s('title');
        return LayoutBuilder(
          builder: (_, b) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: math.max(expanded ? 220.0 : 84.0, b.maxWidth),
              height: math.max(items.length * 64.0 + 96.0, b.maxHeight),
              child: Align(
                alignment: Alignment.topLeft,
                child: AetherNavigationRail(
                  items: items,
                  selectedIndex: (value! as int).clamp(0, items.length - 1),
                  expanded: expanded,
                  title: brandTitle.isEmpty ? null : brandTitle,
                  tone: tone,
                  enabled: enabled,
                  onChanged: setValue,
                ),
              ),
            ),
          ),
        );
      case 'dataTable':
        final columnsRaw = l.s('columns');
        final colLabels = columnsRaw.split('|').map((v) => v.trim()).toList();
        final tableModel = _ensureTableModel(l.s('rows'));
        final selectionMode = AetherSelectionMode.values.byName(
          l.s('selectionMode'),
        );
        return LayoutBuilder(
          builder: (_, b) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: math.max(colLabels.length * 120.0 + 48.0, b.maxWidth),
              height: math.max(160.0, b.maxHeight),
              child: AetherDataTable<List<String>>(
                key: ValueKey(columnsRaw),
                model: tableModel,
                selectionMode: selectionMode,
                rowHeight: l.n('rowHeight'),
                loading: l.flag('loading'),
                columns: [
                  for (final (i, title) in colLabels.indexed)
                    AetherDataColumn<List<String>>(
                      id: 'col_$i',
                      label: title,
                      width: 140,
                      cell: (row) => Text(
                        i < row.length ? row[i] : '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      case 'treeView':
        final treeModel = _ensureTreeModel(l.s('items'));
        return LayoutBuilder(
          builder: (_, b) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: math.max(200.0, b.maxWidth),
              height: math.max(120.0, b.maxHeight),
              child: AetherTreeView<String>(
                model: treeModel,
                multiSelect: l.flag('multiSelect'),
                rowHeight: l.n('rowHeight'),
                enabled: enabled,
                label: (text) =>
                    Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ),
        );
      case 'emptyState':
        final actionText = l.s('actionText');
        return LayoutBuilder(
          builder: (_, b) => FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: math.max(280.0, b.maxWidth),
              height: math.max(200.0, b.maxHeight),
              child: Center(
                child: AetherEmptyState(
                  title: label,
                  description: l.s('subtitle'),
                  illustration: icon == null
                      ? null
                      : AetherIcon(
                          icon,
                          size: 40,
                          color: palette.onSurfaceVariant,
                        ),
                  primaryAction: actionText.isEmpty
                      ? null
                      : AetherButton(
                          label: actionText,
                          onPressed: widget.onTap,
                        ),
                ),
              ),
            ),
          ),
        );
    }
    final control = switch (l.type) {
      'iconButton' => AetherIconButton(
        icon: icon,
        semanticLabel: l.name,
        tone: tone,
        circular: l.flag('circular'),
        variant: AetherIconButtonVariant.values.byName(l.s('variant')),
        onPressed: enabled ? widget.onTap : null,
      ),
      'fab' => AetherFab(
        icon: icon!,
        tone: tone,
        onPressed: enabled ? widget.onTap : null,
      ),
      'combo' => AetherComboBox<int>(
        items: List.generate(label.split('|').length, (i) => i),
        labelFor: (i) => label.split('|')[i],
        value: value! as int,
        enabled: enabled,
        searchable: l.flag('searchable'),
        searchHintText: '搜索',
        onChanged: setValue,
      ),
      'number' => AetherSpinBox(
        value: (simulated ?? p['amount'])! as int,
        from: -99999,
        to: 99999,
        onChanged: enabled ? setValue : null,
      ),
      'textarea' => AetherTextArea(
        hintText: label,
        enabled: enabled,
        minLines: 2,
        maxLines: 3,
        showCounter: false,
      ),
      'alert' => AetherInlineAlert(
        message: label,
        compact: true,
        tone: AetherFeedbackTone.values.byName(l.s('status')),
      ),
      'button' => AetherButton(
        label: label,
        variant: AetherButtonVariant.values.byName(l.s('variant')),
        tone: tone,
        pill: l.flag('pill'),
        leadingIcon: icon,
        onPressed: enabled ? widget.onTap : null,
      ),
      'switch' => AetherSwitch(
        label: label.isEmpty ? null : label,
        tone: tone,
        value: value == true,
        onChanged: enabled ? setValue : null,
      ),
      'check' => AetherCheckBox(
        label: label.isEmpty ? null : label,
        tone: tone,
        value: value == true,
        onChanged: enabled ? setValue : null,
      ),
      'slider' => AetherSlider(
        value: number(value),
        tone: tone,
        onChanged: enabled ? setValue : null,
      ),
      'tag' => AetherTag(
        label: label,
        dot: l.flag('dot'),
        tone: tone,
        onPressed: widget.onTap,
      ),
      'badge' => AetherBadge(label: label, tone: tone),
      'input' => AetherTextField(hintText: label, enabled: enabled),
      'segments' => AetherSegmentedControl<int>(
        segments: [
          for (final (i, v) in label.split('|').indexed)
            AetherSegment(value: i, label: v),
        ],
        value: value! as int,
        onChanged: setValue,
      ),
      'tabBar' => AetherTabBar(
        tabs: [
          for (final v in label.split('|'))
            AetherTabButton(v.trim(), enabled: enabled),
        ],
        selectedIndex: (value! as int).clamp(0, label.split('|').length - 1),
        pillStyle: l.flag('pill'),
        showBottomDivider: l.flag('border'),
        tone: tone,
        onChanged: setValue,
      ),
      'breadcrumb' => AetherBreadcrumbBar(
        items: [for (final v in label.split('|')) v.trim()],
        enabled: enabled,
        onChanged: setValue,
      ),
      'listItem' => AetherListItem(
        title: label,
        subtitle: l.s('subtitle').isEmpty ? null : l.s('subtitle'),
        leadingIcon: icon,
        trailingText: l.s('trailingText').isEmpty ? null : l.s('trailingText'),
        selected: l.flag('selected'),
        showDivider: l.flag('border'),
        tone: tone,
        enabled: enabled,
        onPressed: enabled ? widget.onTap : null,
      ),
      'settingRow' => AetherSettingRow(
        title: label,
        subtitle: l.s('subtitle').isEmpty ? null : l.s('subtitle'),
        icon: icon,
        tone: tone,
        enabled: enabled,
        onPressed: enabled ? widget.onTap : null,
      ),
      'floatingBar' => AetherFloatingBar(
        pill: l.flag('pill'),
        showBorder: l.flag('border'),
        children: [
          for (final ic in _parseIcons(l.s('icons')))
            AetherIconButton(
              icon: ic,
              semanticLabel: ic.name,
              onPressed: enabled ? widget.onTap : null,
            ),
        ],
      ),
      'radio' => AetherRadioButton<bool>(
        value: true,
        groupValue: value == true ? true : null,
        label: label.isEmpty ? null : label,
        tone: tone,
        enabled: enabled,
        onChanged: enabled ? (_) => setValue(true) : null,
      ),
      'rangeSlider' => AetherRangeSlider(
        values: simulated is RangeValues
            ? simulated! as RangeValues
            : RangeValues(l.n('start'), l.n('end')),
        tone: tone,
        onChanged: enabled ? setValue : null,
      ),
      _ => const SizedBox.shrink(),
    };
    // Render small boxes at an accessible intrinsic size, then scale as one unit.
    return LayoutBuilder(
      builder: (_, b) {
        final minWidth = switch (l.type) {
          'segments' => label.split('|').length * 86.0,
          'tabBar' => label.split('|').length * 96.0,
          'breadcrumb' => 200.0,
          'floatingBar' => _parseIcons(l.s('icons')).length * 44.0 + 24.0,
          'listItem' || 'settingRow' => 220.0,
          'button' => icon == null ? 84.0 : 118.0,
          'input' || 'combo' || 'number' => 155.0,
          'fab' => 56.0,
          'iconButton' => 40.0,
          'alert' || 'textarea' => 240.0,
          'slider' || 'rangeSlider' => 120.0,
          _ => 80.0,
        };
        final w = math.max(minWidth, b.maxWidth);
        final h = math.max(switch (l.type) {
          'input' || 'combo' || 'number' => 56.0,
          'fab' => 56.0,
          'listItem' || 'settingRow' => 76.0,
          'tabBar' || 'floatingBar' => 48.0,
          'alert' => 64.0,
          'textarea' => 112.0,
          _ => 44.0,
        }, b.maxHeight);
        final centered = {
          'badge',
          'tag',
          'switch',
          'check',
          'radio',
          'fab',
          'iconButton',
          'floatingBar',
        }.contains(l.type);
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: w,
            height: h,
            child: centered
                ? Center(child: control)
                : l.type == 'button' || l.type == 'alert'
                ? control
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [control],
                  ),
          ),
        );
      },
    );
  }
}

/// Navigation and simulated controls are kept separate from the saved design.
class DesignPlayer extends StatefulWidget {
  const DesignPlayer({
    super.key,
    required this.design,
    this.initialPage,
    this.onAction,
    this.responsive = false,
  });
  final Design design;
  final String? initialPage;
  final ValueChanged<String>? onAction;
  final bool responsive;
  @override
  State<DesignPlayer> createState() => _PlayerState();
}

class _PlayerState extends State<DesignPlayer> {
  String? active;
  @override
  Widget build(BuildContext context) {
    final doc = widget.design;
    final p = doc.pages.firstWhere(
      (v) => v.id == (active ?? widget.initialPage),
      orElse: () => doc.pages.first,
    );
    return LayoutBuilder(
      builder: (_, b) {
        final fluid = widget.responsive && b.biggest.isFinite;
        final surface = DesignSurface(
          key: ValueKey(p.id),
          page: p,
          design: doc,
          interactive: true,
          onAction: widget.onAction,
          onNavigate: (v) => setState(() => active = v),
          viewport: fluid ? b.biggest : null,
        );
        return fluid
            ? surface
            : Center(
                child: FittedBox(fit: BoxFit.contain, child: surface),
              );
      },
    );
  }
}
