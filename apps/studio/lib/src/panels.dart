part of '../main.dart';

const chinese = {
  'opacity': '不透明度',
  'stroke': '描边颜色',
  'strokeWidth': '描边宽度',
  'tracking': '字间距',
  'lineHeight': '行高倍数',
  'italic': '斜体',
  'underline': '下划线',
  'percentage': '显示百分比',
  'amount': '数值',
  'status': '提示类别',
  'info': '信息',
  'active': '预览时动效',
  'circular': '圆形',
  'standard': '标准',
  'searchable': '支持搜索',
  'text': '文字',
  'font': '字号',
  'color': '颜色',
  'align': '文字对齐',
  'index': '选中序号 (0 起)',
  'radius': '圆角',
  'border': '描边',
  'axis': '方向',
  'tone': '色调',
  'thickness': '厚度',
  'icon': '图标',
  'variant': '样式',
  'enabled': '启用',
  'checked': '选中',
  'pill': '胶囊',
  'bold': '加粗',
  'dot': '状态点',
  'fit': '缩放',
  'anchorX': '水平锚点',
  'anchorY': '垂直锚点',
  'target': '点击跳转',
  'asset': '图片',
  'value': '进度 (0–1)',
  'start': '起点',
  'end': '末端',
  'center': '居中',
  'stretch': '拉伸',
  'right': '居右',
  'left': '居左',
  'success': '成功',
  'danger': '危险',
  'warning': '警告',
  'primary': '主色',
  'secondary': '辅助',
  'neutral': '中性',
  'horizontal': '水平',
  'vertical': '垂直',
  'filled': '填充',
  'tonal': '柔色',
  'textOnly': '文本',
  'elevated': '浮起',
  'outlined': '描边',
  'contain': '适应',
  'cover': '覆盖',
  'fill': '填满',
  'locked': '完全锁定',
  'aiLocked': '禁止 AI 修改',
  'lockBounds': '锁定位置与尺寸',
  'lockStyle': '锁定外观',
  'none': '关闭',
  'subtle': '克制',
  'expressive': '表现力',
  'compact': '紧凑',
  'touch': '触控',
  'off': '关闭',
  'solid': '常亮',
  'orbit': '环绕',
  'shimmer': '扫光',
  'pendulum': '摆动',
  'aurora': '极光',
  'breathe': '呼吸',
  'pulse': '脉冲',
  'progress': '进度',
  'tonalSpot': '默认色盘',
  'fidelity': '保真',
  'monochrome': '单色',
  'vibrant': '鲜艳',
  'content': '内容',
  'rainbow': '彩虹',
  'fruitSalad': '果盘',
};

const quickColorTokens = [
  'token:surface',
  'token:surfaceContainerHigh',
  'token:onSurface',
  'token:onSurfaceVariant',
  'token:primary',
  'token:primaryContainer',
  'token:secondary',
  'token:warning',
  'token:danger',
  'token:success',
  'token:outlineVariant',
];
String fmt(Object? v) => v is double
    ? v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')
    : v.toString();

class PropertyField extends StatefulWidget {
  const PropertyField(
    this.value,
    this.commit, {
    super.key,
    this.hint,
    this.enabled = true,
  });
  final String value;
  final String? hint;
  final bool enabled;
  final ValueChanged<String> commit;
  @override
  State<PropertyField> createState() => _FieldState();
}

class _FieldState extends State<PropertyField> {
  late final controller = TextEditingController(text: widget.value);
  final focus = FocusNode();
  bool changed = false;
  @override
  void initState() {
    super.initState();
    focus.addListener(commit);
  }

  void commit() {
    if (!focus.hasFocus && changed) {
      changed = false;
      final value = controller.text;
      if (value != widget.value) widget.commit(value);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !focus.hasFocus) controller.text = widget.value;
      });
    }
  }

  @override
  void didUpdateWidget(PropertyField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      controller.text = widget.value;
      changed = false;
    }
  }

  @override
  void dispose() {
    focus.removeListener(commit);
    focus.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AetherTextField(
    controller: controller,
    enabled: widget.enabled,
    hintText: widget.hint,
    size: small,
    focusNode: focus,
    onChanged: (_) => changed = true,
    onSubmitted: (_) {
      focus.unfocus();
      commit();
    },
  );
}

extension _Panels on _StudioState {
  Widget heading(String label) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 10),
    child: Text(
      label,
      style: TextStyle(
        color: c.onSurfaceVariant,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
  Widget library() {
    final found = catalog.entries.where(
      (item) =>
          filter.isEmpty ||
          item.key.contains(filter.toLowerCase()) ||
          item.value.title.contains(filter),
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: AetherSegmentedControl<int>(
            size: small,
            segments: const [
              AetherSegment(value: 0, label: '组件'),
              AetherSegment(value: 2, label: '组合块'),
              AetherSegment(value: 1, label: '图层'),
            ],
            value: tab,
            onChanged: (v) => update(() => tab = v),
          ),
        ),
        if (tab == 2) ...[
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              children: [
                button(
                  '打开关节示例',
                  () => unawaited(replace('telemetry')),
                  icon: I.dashboard,
                ),
                if (e.visible.doc.components.isNotEmpty) ...[
                  heading('文档组件 · 点击插入实例'),
                  for (final def in e.visible.doc.components.values)
                    componentLibraryTile(def),
                ],
                heading('预置组件 · 拖入画布'),
                for (final b in StudioBlock.values) blockPreview(b),
              ],
            ),
          ),
        ] else if (tab == 0) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: AetherTextField(
              controller: search,
              size: small,
              hintText: '搜索组件',
              leadingIcon: I.search,
              clearable: true,
              onChanged: (v) => update(() => filter = v.trim()),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              children: [
                for (final (group, types) in const [
                  (
                    '基础',
                    [
                      'text',
                      'panel',
                      'icon',
                      'image',
                      'divider',
                      'card',
                      'ellipse',
                      'iconButton',
                    ],
                  ),
                  (
                    '交互',
                    [
                      'button',
                      'switch',
                      'check',
                      'slider',
                      'input',
                      'segments',
                      'combo',
                      'number',
                      'fab',
                      'textarea',
                    ],
                  ),
                  (
                    '状态',
                    ['progress', 'ring', 'badge', 'tag', 'alert', 'skeleton'],
                  ),
                ])
                  if (found.any((e) => types.contains(e.key))) ...[
                    heading(group),
                    LayoutBuilder(
                      builder: (_, b) => Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final item in found)
                            if (types.contains(item.key))
                              SizedBox(
                                width: (b.maxWidth - 6) / 2,
                                height: 62,
                                child: tile(item),
                              ),
                        ],
                      ),
                    ),
                  ],
                if (found.isEmpty) heading('没有匹配项'),
              ],
            ),
          ),
        ] else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: AetherTextField(
              controller: layerFilter,
              size: small,
              leadingIcon: I.search,
              clearable: true,
              hintText: '搜索图层',
              onChanged: (_) => update(() => layerRangeAnchor = null),
            ),
          ),
          Expanded(child: layersList()),
          if (e.selected.isNotEmpty)
            strip([
              tool(
                I.arrowUpward,
                '上移一层',
                () => run('order', {'direction': 'up'}),
              ),
              tool(
                I.arrowDownward,
                '下移一层',
                () => run('order', {'direction': 'down'}),
              ),
              tool(I.contentCopy, '复制图层', duplicate),
              tool(I.delete, '删除图层', () => run('delete')),
            ]),
        ],
      ],
    );
  }

  Widget layersList() {
    final query = layerFilter.text.trim().toLowerCase();
    final layers = e.page.layers.reversed
        .where(
          (l) =>
              query.isEmpty ||
              l.name.toLowerCase().contains(query) ||
              l.type.toLowerCase().contains(query) ||
              catalog[l.type]!.title.toLowerCase().contains(query) ||
              (l.p.containsKey('text') &&
                  l.s('text').toLowerCase().contains(query)),
        )
        .toList();
    if (layers.isEmpty) {
      return Center(
        child: Text(
          query.isEmpty ? '暂无图层' : '没有匹配的图层',
          style: TextStyle(color: c.onSurfaceVariant, fontSize: 12),
        ),
      );
    }
    final all = e.page.layers.reversed.toList();
    final indexById = {for (var i = 0; i < all.length; i++) all[i].id: i};
    final groups = <String, List<Layer>>{};
    for (final l in all) {
      if (l.group.isNotEmpty) (groups[l.group] ??= []).add(l);
    }
    // Only combine contiguous groups into a tree entry. Noncontiguous
    // group members remain in their true paint order instead of suggesting
    // that unrelated layers are above/below them.
    final contiguous = <String>{};
    for (final entry in groups.entries) {
      final members = entry.value;
      if (members.length > 1 &&
          indexById[members.last.id]! - indexById[members.first.id]! ==
              members.length - 1) {
        contiguous.add(entry.key);
      }
    }
    final rows =
        <
          ({
            String key,
            Layer layer,
            List<Layer> members,
            bool header,
            bool child,
          })
        >[];
    for (final l in layers) {
      final group = l.group;
      if (query.isEmpty && contiguous.contains(group)) {
        final members = groups[group]!;
        if (l.id == members.first.id) {
          rows.add((
            key: 'layer-group-$group',
            layer: l,
            members: members,
            header: true,
            child: false,
          ));
        }
        if (collapsedLayerGroups.contains((e.page.id, group))) continue;
        rows.add((
          key: 'layer-${l.id}',
          layer: l,
          members: [l],
          header: false,
          child: true,
        ));
      } else {
        rows.add((
          key: 'layer-${l.id}',
          layer: l,
          members: [l],
          header: false,
          child: false,
        ));
      }
    }
    final lockedGroups = <String>{
      for (final l in all)
        if (l.locked && l.group.isNotEmpty) l.group,
    };
    void selectRow(int index, bool range, bool additive) => guard(() {
      final row = rows[index];
      final prev = e.current.selection;
      final ids = row.members.map((l) => l.id).toSet();
      final anchor = layerRangeAnchor;
      final from = anchor?.$1 == e.page.id
          ? rows.indexWhere((r) => r.key == anchor!.$2)
          : -1;
      final validAnchor =
          from >= 0 && rows[from].members.any((l) => prev.contains(l.id));
      if (range && validAnchor) {
        final low = from < index ? from : index;
        final high = from > index ? from : index;
        e.select({
          if (additive) ...prev,
          for (final r in rows.sublist(low, high + 1))
            ...r.members.map((l) => l.id),
        }, individual: true);
      } else {
        e.select(
          additive
              ? (prev.containsAll(ids)
                    ? prev.difference(ids)
                    : {...prev, ...ids})
              : ids,
          individual: true,
        );
        layerRangeAnchor = (e.page.id, row.key);
      }
    });
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      itemCount: rows.length,
      onReorderStart: (_) => layerDragToken = e.token,
      onReorderItem: (oldIndex, newIndex) {
        if (layerDragToken != e.token ||
            reviewing ||
            e.busy ||
            query.isNotEmpty) {
          return;
        }
        if (newIndex == oldIndex) return;
        final l = rows[oldIndex].layer;
        final below = newIndex > oldIndex;
        final target = rows[newIndex].layer;
        if (l.group.isNotEmpty && l.group == target.group) return;
        final ids = e.current.expanded([l.id]);
        final targetIds = e.current.expanded([target.id]);
        final stack = e.page.layers.map((l) => l.id).toList();
        final moving = stack.where(ids.contains).toList();
        final remaining = stack.where((id) => !ids.contains(id)).toList();
        final insertion = below
            ? remaining.indexWhere(targetIds.contains)
            : remaining.lastIndexWhere(targetIds.contains) + 1;
        remaining.insertAll(insertion, moving);
        if (listEquals(stack, remaining)) return;
        run('order', {
          'ids': ids.toList(),
          'direction': below ? 'below' : 'above',
          'targetId': target.id,
        }, '拖动图层排序');
      },
      itemBuilder: (_, index) {
        final row = rows[index];
        final l = row.layer;
        final ids = row.members.map((l) => l.id).toSet();
        final selected = e.visible.selection.containsAll(ids);
        final partiallySelected =
            !selected && ids.any(e.visible.selection.contains);
        final canDrag =
            query.isEmpty &&
            !row.child &&
            !reviewing &&
            !e.busy &&
            !l.locked &&
            !lockedGroups.contains(l.group);
        final collapsed = collapsedLayerGroups.contains((e.page.id, l.group));
        // Capture modifiers at pointer-down, not at the delayed tap callback
        // (double-click recognition can outlive the pressed modifier).
        bool? rangeAtPress, additiveAtPress;
        return Material(
          key: ValueKey(row.key),
          color: selected
              ? c.primaryContainer
              : partiallySelected
              ? c.primaryContainer.withValues(alpha: 0.4)
              : Colors.transparent,
          child: Listener(
            onPointerDown: (_) {
              final keyboard = HardwareKeyboard.instance;
              rangeAtPress = keyboard.isShiftPressed;
              additiveAtPress =
                  keyboard.isControlPressed || keyboard.isMetaPressed;
            },
            child: InkWell(
              onTap: () {
                final keyboard = HardwareKeyboard.instance;
                selectRow(
                  index,
                  rangeAtPress ?? keyboard.isShiftPressed,
                  additiveAtPress ??
                      (keyboard.isControlPressed || keyboard.isMetaPressed),
                );
              },
              onDoubleTap: row.header
                  ? () => update(() {
                      final key = (e.page.id, l.group);
                      if (!collapsedLayerGroups.remove(key)) {
                        collapsedLayerGroups.add(key);
                      }
                    })
                  : l.locked
                  ? null
                  : () => unawaited(
                      prompt('图层名称', l.name, (s) => patch({'name': s}, l)),
                    ),
              onSecondaryTapDown: (d) {
                guard(() {
                  if (!e.current.selection.containsAll(ids)) {
                    e.select(ids, individual: true);
                  }
                });
                canvasMenu(d.globalPosition);
              },
              child: Padding(
                padding: EdgeInsets.fromLTRB(row.child ? 30 : 12, 4, 4, 4),
                child: Row(
                  children: [
                    if (canDrag)
                      ReorderableDragStartListener(
                        key: ValueKey(
                          row.header
                              ? 'reorder-group-${l.group}'
                              : 'reorder-${l.id}',
                        ),
                        index: index,
                        child: MouseRegion(
                          cursor: SystemMouseCursors.grab,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 2,
                              vertical: 6,
                            ),
                            child: AetherIcon(
                              I.dragIndicator,
                              size: 16,
                              color: c.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    if (row.header)
                      KeyedSubtree(
                        key: ValueKey('collapse-${l.group}'),
                        child: tool(
                          collapsed ? I.chevronRight : I.expandMore,
                          collapsed ? '展开组合' : '折叠组合',
                          () => update(() {
                            final key = (e.page.id, l.group);
                            if (!collapsedLayerGroups.remove(key)) {
                              collapsedLayerGroups.add(key);
                            }
                          }),
                        ),
                      ),
                    AetherIcon(
                      row.header || (!row.child && l.group.isNotEmpty)
                          ? I.layers
                          : catalog[l.type]!.icon,
                      size: 16,
                      color: c.onSurfaceVariant,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        row.header
                            ? (e.page.flows.containsKey(l.group)
                                  ? '自动布局'
                                  : '组合')
                            : l.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: !row.header && l.hidden
                              ? c.outline
                              : c.onSurface,
                          fontSize: 12,
                          fontWeight: row.header ? FontWeight.w600 : null,
                        ),
                      ),
                    ),
                    if (row.header) ...[
                      Text(
                        '${row.members.length}',
                        style: TextStyle(
                          fontSize: 11,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (lockedGroups.contains(l.group))
                        AetherIcon(I.lock, color: c.onSurfaceVariant, size: 14),
                    ] else ...[
                      if (l.flag('aiLocked'))
                        AetherIcon(I.shield, color: c.primary, size: 13),
                      tool(
                        l.hidden ? I.visibilityOff : I.visibility,
                        l.hidden ? '显示' : '隐藏',
                        l.locked ? null : () => patch({'hidden': !l.hidden}, l),
                      ),
                      tool(
                        l.locked ? I.lock : I.lockOpen,
                        l.locked ? '解锁' : '锁定',
                        () => patch({'locked': !l.locked}, l),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget componentLibraryTile(ComponentDef def) {
    final count = e.visible.doc.pages
        .expand((p) => p.layers)
        .where((l) => l.type == 'instance' && l.s('componentId') == def.id)
        .length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('component-lib-${def.id}'),
          onTap: () {
            final offset = (e.page.layers.length % 8) * 12.0;
            final wanted = e.page.size.center(Offset(offset, offset));
            final x = (wanted.dx - def.width / 2)
                .clamp(0.0, math.max(0.0, e.page.width - def.width))
                .round();
            final y = (wanted.dy - def.height / 2)
                .clamp(0.0, math.max(0.0, e.page.height - def.height))
                .round();
            run('component', {
              'action': 'insert',
              'componentId': def.id,
              'x': x,
              'y': y,
            }, '插入组件实例');
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                AetherIcon(I.layers, size: 16, color: c.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        def.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${def.layers.length} 插槽 · $count 实例',
                        style: TextStyle(
                          fontSize: 10,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                AetherIcon(I.add, size: 16, color: c.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget blockPreview(StudioBlock b) {
    final layers = blockLayers(b, dark: e.visible.doc.dark);
    final size = bounds(layers).size;
    final page = Sheet(
      b.title,
      width: size.width + 24,
      height: size.height + 24,
      layers: layers,
    );
    for (final l in layers) {
      l.p.addAll(geometry(l.rect.shift(const Offset(12, 12))));
    }
    final type = 'block:${b.name}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Draggable<String>(
        data: type,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: Material(
          borderRadius: BorderRadius.circular(8),
          color: c.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(b.title),
          ),
        ),
        child: Material(
          color: c.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey(type),
            onTap: () => insert(type),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 78,
                  width: double.infinity,
                  child: IgnorePointer(
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: DesignSurface(design: e.visible.doc, page: page),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          b.title,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      AetherIcon(I.add, size: 16, color: c.primary),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget tile(MapEntry<String, Spec> item) {
    final s = item.value;
    return Draggable<String>(
      data: item.key,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        elevation: 8,
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(s.title, style: TextStyle(color: c.onPrimaryContainer)),
        ),
      ),
      child: Material(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: ValueKey('insert-${item.key}'),
          borderRadius: BorderRadius.circular(10),
          onTap: () =>
              item.key == 'image' ? unawaited(pickImage()) : insert(item.key),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AetherIcon(s.icon, size: 21, color: c.primary),
              const SizedBox(height: 5),
              Text(s.title, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  Widget setting(String label, Widget child) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        SizedBox(
          width: 82,
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
          ),
        ),
        Expanded(child: child),
      ],
    ),
  );
  Widget toggleRow(String label, bool value, ValueChanged<bool>? change) =>
      SizedBox(
        height: 38,
        child: Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
            AetherSwitch(value: value, onChanged: change, size: small),
          ],
        ),
      );
  Widget batchToggle(String label, bool? value, ValueChanged<bool>? change) =>
      SizedBox(
        height: 38,
        child: Row(
          children: [
            Expanded(
              child: Text(
                value == null ? '$label · 混合' : label,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            AetherCheckBox(
              key: ValueKey('batch-$label'),
              value: value,
              tristate: true,
              onChanged: change == null ? null : (_) => change(value != true),
              size: small,
            ),
          ],
        ),
      );
  Widget option(
    String label,
    String? value,
    List<String> items,
    ValueChanged<String> change, {
    Map<String, String>? labels,
    bool enabled = true,
  }) {
    String display(String item) =>
        labels?[item] ?? chinese[item] ?? (item == '' ? '无' : item);
    return setting(
      label,
      AetherComboBox<String>(
        key: ValueKey('option-$label'),
        enabled: enabled,
        items: items,
        value: value,
        placeholder: value == null ? '多种值' : '选择',
        size: small,
        searchable: items.length > 8,
        searchHintText: '输入关键词',
        leadingIcon: label == '图标' && value != null && value.isNotEmpty
            ? I.values.byName(value)
            : null,
        labelFor: display,
        onChanged: (item) {
          if (item != null) change(item);
        },
      ),
    );
  }

  AetherColorPalette get designPalette {
    final doc = e.visible.doc;
    return AetherThemeData(
      seedColor: colorOf(doc.seed),
      brightness: doc.dark ? Brightness.dark : Brightness.light,
      variant: DynamicSchemeVariant.values.byName(doc.variant),
      contrastLevel: doc.contrastLevel,
      density: AetherDensity.values.byName(doc.density),
    ).colors;
  }

  Widget well(String value, ValueChanged<String> set) {
    final resolved = value.isEmpty
        ? c.primary
        : resolveColor(value, designPalette);
    return AetherColorWell(
      value: resolved,
      showHex: false,
      alphaEnabled: false,
      size: small,
      onChanged: (_) {},
      onCommit: (color) => set(
        '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
      ),
    );
  }

  Widget tokenPicker(
    String? value,
    ValueChanged<String> change, {
    String keyPrefix = 'color',
    bool clearable = false,
  }) {
    final palette = designPalette;
    final currentToken = value != null && isColorToken(value) ? value : null;
    final tokenItems = [
      if (clearable) '',
      for (final role in colorTokenRoles) '$colorTokenPrefix$role',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final token in quickColorTokens)
              Tooltip(
                message: token,
                child: InkWell(
                  key: ValueKey('$keyPrefix-$token'),
                  onTap: () => change(token),
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: resolveColor(token, palette),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        width: value == token ? 2 : 1,
                        color: value == token ? c.primary : c.outlineVariant,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        AetherComboBox<String>(
          key: ValueKey('token-picker-$keyPrefix'),
          items: tokenItems,
          value: currentToken,
          placeholder: '语义令牌 (token:<role>)',
          size: small,
          searchable: true,
          searchHintText: '搜索语义令牌',
          labelFor: (item) =>
              item.isEmpty ? '跟随默认' : item.substring(colorTokenPrefix.length),
          onChanged: (item) {
            if (item != null) change(item);
          },
        ),
      ],
    );
  }

  Widget swatches(
    String? value,
    ValueChanged<String> change, {
    bool clearable = false,
    bool allowTokens = false,
    String keyPrefix = 'color',
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 6,
          children: [
            for (final hex in [
              if (clearable) '',
              '#FFFFFF',
              '#17243C',
              '#315EE8',
              '#7055D9',
              '#099573',
              '#F89737',
              '#DC4659',
              '#EFF2F8',
            ])
              Tooltip(
                message: hex == '' ? '跟随主题' : hex,
                child: InkWell(
                  onTap: () => change(hex),
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: hex == '' ? null : colorOf(hex),
                      shape: BoxShape.circle,
                      border: Border.all(
                        width: value == hex ? 2 : 1,
                        color: value == hex ? c.primary : c.outlineVariant,
                      ),
                    ),
                    child: hex == ''
                        ? const AetherIcon(I.close, size: 13)
                        : null,
                  ),
                ),
              ),
          ],
        ),
        if (allowTokens) ...[
          const SizedBox(height: 8),
          tokenPicker(
            value,
            change,
            keyPrefix: keyPrefix,
            clearable: clearable,
          ),
        ],
      ],
    );
  }

  Widget pair(
    String k1,
    String k2,
    num first,
    num second,
    void Function(String, double) change, {
    bool enabled = true,
  }) {
    Widget cell(String k, num n) => Expanded(
      child: Row(
        children: [
          SizedBox(
            width: 19,
            child: Text(
              k,
              style: TextStyle(color: c.onSurfaceVariant, fontSize: 12),
            ),
          ),
          Expanded(
            child: PropertyField(
              fmt(n),
              (v) => guard(() => change(k, AetherNumericParser.parse(v))),
              key: ValueKey(k),
              enabled: enabled,
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [cell(k1, first), const SizedBox(width: 9), cell(k2, second)],
      ),
    );
  }

  Widget boundsFields(
    Rect initial,
    void Function(String, double) change, {
    bool positionEditable = true,
  }) {
    return ValueListenableBuilder<Rect?>(
      valueListenable: liveBounds,
      builder: (_, live, _) {
        final r = live ?? initial;
        return Column(
          children: [
            pair('X', 'Y', r.left, r.top, change, enabled: positionEditable),
            pair('W', 'H', r.width, r.height, change),
          ],
        );
      },
    );
  }

  Widget inspector() {
    final page = e.page;
    final layers = e.selected;
    final l = layers.length == 1 ? layers.first : null;
    final ids = layers.map((layer) => layer.id).toList();
    final sortedIds = [...ids]..sort();
    // Text controllers and sliders must not be recycled for a different batch.
    void setProtection(String key, bool value) {
      if (e.current.pageId != page.id ||
          !setEquals(ids.toSet(), e.current.selection)) {
        return;
      }
      run('patch', {
        'ids': ids,
        'props': {key: value},
      }, '修改保护');
    }

    return ListView(
      key: ValueKey('${page.id}:${sortedIds.join(',')}'),
      controller: paneScroll,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 30),
      children: [
        Row(
          children: [
            AetherIcon(
              l == null ? I.tune : catalog[l.type]!.icon,
              color: c.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l == null
                    ? (layers.isEmpty
                          ? '画布设置'
                          : '$unitCount 对象 · ${layers.length} 层')
                    : catalog[l.type]!.title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (layers.isNotEmpty) ...[
              tool(I.contentCopy, '复制', duplicate),
              tool(I.delete, '删除', () => run('delete')),
            ],
          ],
        ),
        const SizedBox(height: 12),
        line(),
        if (layers.isEmpty) ...[
          heading('当前页面'),
          PropertyField(page.name, (v) => pageAction('rename', {'name': v})),
          heading('画布尺寸'),
          pair(
            'W',
            'H',
            page.width,
            page.height,
            (k, v) => run('resizePage', {k == 'W' ? 'width' : 'height': v}),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (final size in const [
                (1920, 1080),
                (1280, 720),
                (390, 844),
                (1366, 768),
              ])
                button(
                  '${size.$1}×${size.$2}',
                  () =>
                      run('resizePage', {'width': size.$1, 'height': size.$2}),
                ),
            ],
          ),
          Row(
            children: [
              Expanded(child: heading('背景色')),
              well(
                page.background,
                (v) => run('resizePage', {'background': v}),
              ),
            ],
          ),
          PropertyField(
            page.background,
            (v) => run('resizePage', {'background': v}),
            hint: '跟随主题或 token:<role>',
          ),
          const SizedBox(height: 10),
          swatches(
            page.background,
            (v) => run('resizePage', {'background': v}),
            clearable: true,
            allowTokens: true,
            keyPrefix: 'page-bg',
          ),
          const SizedBox(height: 16),
          line(),
          Row(
            children: [
              Expanded(child: heading('Aether UI 主题')),
              well(e.visible.doc.seed, (v) => run('theme', {'seed': v})),
            ],
          ),
          PropertyField(e.visible.doc.seed, (v) => run('theme', {'seed': v})),
          const SizedBox(height: 10),
          swatches(e.visible.doc.seed, (v) => run('theme', {'seed': v})),
          toggleRow(
            '深色设计',
            e.visible.doc.dark,
            (v) => run('theme', {'dark': v}),
          ),
          option('配色方案', e.visible.doc.variant, [
            for (final v in DynamicSchemeVariant.values) v.name,
          ], (v) => run('theme', {'variant': v})),
          setting(
            '对比度',
            Text(
              e.visible.doc.contrastLevel.toStringAsFixed(2),
              style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
            ),
          ),
          _Fraction(
            key: const ValueKey('theme-contrast'),
            value: e.visible.doc.contrastLevel,
            onChange: (v) => run('theme', {'contrastLevel': v}),
          ),
          setting(
            '控件密度',
            AetherSegmentedControl<String>(
              key: const ValueKey('theme-density'),
              size: small,
              value: e.visible.doc.density,
              segments: [
                for (final d in AetherDensity.values)
                  AetherSegment(
                    value: d.name,
                    label: chinese[d.name] ?? d.name,
                  ),
              ],
              onChanged: (v) => run('theme', {'density': v}),
            ),
          ),
          option('光学材质', e.visible.doc.surfacePreset, [
            'none',
            for (final p in AetherSurfacePreset.values) p.name,
          ], (v) => run('theme', {'surfacePreset': v})),
          option('底部背光', e.visible.doc.backlightMode, [
            for (final m in AetherBacklightMode.values) m.name,
          ], (v) => run('theme', {'backlightMode': v})),
          if (e.visible.doc.backlightMode != 'off') ...[
            option('背光色调', e.visible.doc.backlightTone, [
              for (final t in AetherTone.values) t.name,
            ], (v) => run('theme', {'backlightTone': v})),
            setting(
              '背光强度',
              Text(
                e.visible.doc.backlightIntensity.toStringAsFixed(2),
                style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
              ),
            ),
            _Fraction(
              key: const ValueKey('theme-backlight-intensity'),
              value: e.visible.doc.backlightIntensity,
              onChange: (v) => run('theme', {'backlightIntensity': v}),
            ),
          ],
          toggleRow(
            '预览按锚点适配窗口',
            responsive,
            (v) => update(() => responsive = v),
          ),
          const SizedBox(height: 12),
          line(),
          heading('操作提示'),
          Text(
            '点击或拖入组件，双击改文字。\n滚轮缩放，空格拖动画布。',
            style: TextStyle(
              fontSize: 12,
              color: c.onSurfaceVariant,
              height: 1.65,
            ),
          ),
          const SizedBox(height: 12),
          button('查看快捷键', shortcuts, icon: I.keyboard),
        ] else ...[
          if (l != null) ...[
            heading('图层名称'),
            PropertyField(l.name, (v) => patch({'name': v}, l)),
            heading('位置与尺寸'),
            boundsFields(
              l.rect,
              (k, v) => patch({k.toLowerCase(): v}, l),
              positionEditable: !page.flows.containsKey(l.group),
            ),
            if (page.flows[l.group] case final FlowLayout flow) ...[
              Text(
                '自动布局 · 第 ${flow.members.indexOf(l.id) + 1}/${flow.members.length} 项',
                style: TextStyle(fontSize: 11, color: c.onSurfaceVariant),
              ),
              Row(
                children: [
                  Expanded(
                    child: button(
                      '成员前移',
                      canReorderFlow(page, flow) &&
                              flow.members.indexOf(l.id) > 0
                          ? () => moveFlowChild(l.id, -1)
                          : null,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: button(
                      '成员后移',
                      canReorderFlow(page, flow) &&
                              flow.members.indexOf(l.id) <
                                  flow.members.length - 1
                          ? () => moveFlowChild(l.id, 1)
                          : null,
                    ),
                  ),
                ],
              ),
              Text(
                '拖动子项或按布局方向键调整顺序。Alt+单击选中组内子项。',
                style: TextStyle(fontSize: 11, color: c.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 10),
            line(),
            if (l.type == 'instance')
              ...instanceInspector(l)
            else ...[
              heading('组件属性'),
              for (final key in catalog[l.type]!.props.keys)
                if (!{'stroke', 'strokeWidth'}.contains(key) ||
                    l.flag('border'))
                  property(l, key),
              const SizedBox(height: 6),
              button(
                '创建可复用组件',
                l.locked
                    ? null
                    : () => run('component', {
                        'action': 'create',
                        'ids': [l.id],
                        'name': l.name,
                      }, '创建组件'),
                icon: I.layers,
              ),
            ],
            property(l, 'opacity'),
            const SizedBox(height: 10),
            line(),
            heading('尺寸适配'),
            for (final key in ['anchorX', 'anchorY']) property(l, key),
          ] else ...[
            groupInspector(),
            const SizedBox(height: 8),
            button(
              '创建可复用组件',
              layers.any((layer) => layer.locked)
                  ? null
                  : () => run('component', {
                      'action': 'create',
                      'ids': ids,
                    }, '创建组件'),
              icon: I.layers,
            ),
            for (final k in [
              'color',
              'tone',
              'font',
              'align',
              'variant',
              'border',
              'stroke',
              'strokeWidth',
              'radius',
              'pill',
              'bold',
              'enabled',
              'opacity',
              'italic',
              'underline',
              'tracking',
              'lineHeight',
              'anchorX',
              'anchorY',
            ])
              if (layers.every((i) => i.p.containsKey(k)))
                property(layers.first, k, multi: true),
          ],
          const SizedBox(height: 12),
          line(),
          heading('保护'),
          for (final key in protections)
            if (layers.length > 1)
              batchToggle(
                chinese[key]!,
                layers.every((l) => l.flag(key))
                    ? true
                    : layers.every((l) => !l.flag(key))
                    ? false
                    : null,
                key != 'locked' && layers.any((l) => l.locked)
                    ? null
                    : (v) => setProtection(key, v),
              )
            else
              toggleRow(
                chinese[key]!,
                layers.single.flag(key),
                key != 'locked' && layers.single.locked
                    ? null
                    : (v) => setProtection(key, v),
              ),
          const SizedBox(height: 12),
          button('取消选择', () => guard(() => e.select({}))),
        ],
      ],
    );
  }

  Widget property(Layer l, String key, {bool multi = false}) {
    final label = chinese[key] ?? key;
    final value = l.p[key];
    final targets = multi ? e.selected : [l];
    final targetIds = targets.map((l) => l.id).toList();
    final pageId = e.page.id;
    final mixed = multi && targets.any((other) => other.p[key] != value);
    void set(Object? v) {
      if (e.current.pageId != pageId ||
          !setEquals(targetIds.toSet(), e.current.selection)) {
        return;
      }
      // Explicit IDs prevent a pending field commit or picker from modifying
      // whichever unrelated layers happen to be selected when it closes.
      run('patch', {
        'ids': targetIds,
        'props': {key: v},
      }, '修改属性');
    }

    if (key == 'asset') {
      return button('选择图片', () => unawaited(pickImage(l)), icon: I.image);
    }
    if (key == 'target') {
      return option(
        label,
        l.s(key),
        ['', ...e.visible.doc.pages.map((p) => p.id)],
        set,
        labels: {for (final p in e.visible.doc.pages) p.id: p.name},
      );
    }
    final items = choices(key, l.type);
    if (items.isNotEmpty) {
      final common = items
          .where(
            (item) => targets.every(
              (other) => choices(key, other.type).contains(item),
            ),
          )
          .toList();
      if (common.isEmpty) return const SizedBox.shrink();
      return option(
        label,
        mixed || !common.contains(l.s(key)) ? null : l.s(key),
        common,
        set,
      );
    }
    if (value is bool) {
      return multi
          ? batchToggle(
              label,
              mixed ? null : value,
              targets.any((l) => l.locked) ? null : set,
            )
          : toggleRow(label, value, l.locked ? null : set);
    }
    final field = PropertyField(
      mixed ? '' : fmt(value),
      (v) => guard(() {
        if (value is num) {
          final result = AetherNumericParser.parse(v);
          set(result == result.roundToDouble() ? result.toInt() : result);
        } else {
          set(v);
        }
      }),
      key: ValueKey('prop-$key'),
      hint: mixed
          ? '多种值'
          : key == 'color'
          ? '#RRGGBB'
          : null,
    );
    if (key == 'text') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          field,
          if (l.type == 'segments' || l.type == 'combo')
            const Text('用 | 分隔 2–8 个选项', style: TextStyle(fontSize: 11)),
        ],
      );
    }
    if (key == 'value' || key == 'opacity') {
      return Column(
        children: [
          setting(key == 'opacity' ? '不透明度' : '数值 0–1', field),
          if (!mixed)
            _Fraction(value: l.n(key), onChange: set)
          else
            Text(
              '输入数值以统一属性',
              style: TextStyle(fontSize: 11, color: c.onSurfaceVariant),
            ),
        ],
      );
    }
    if (key == 'color' || key == 'stroke') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          setting(
            label,
            Row(
              children: [
                Expanded(child: field),
                const SizedBox(width: 6),
                Tooltip(
                  message: mixed ? '多种颜色 · 选择新颜色统一' : '选择颜色',
                  child: well(mixed ? '' : value! as String, set),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          swatches(
            mixed ? null : value as String,
            set,
            clearable:
                key == 'stroke' ||
                targets.every((l) => !{'panel', 'ellipse'}.contains(l.type)),
            allowTokens: true,
            keyPrefix: key,
          ),
          const SizedBox(height: 6),
        ],
      );
    }
    return setting(label, field);
  }

  List<Widget> instanceInspector(Layer inst) {
    final compId = inst.s('componentId');
    final def = e.visible.doc.components[compId];
    if (def == null) {
      return [
        heading('组件实例'),
        Text(
          '未绑定组件定义',
          style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
        ),
      ];
    }
    final overrides = asMap(inst.p['overrides']);
    void setSlotOverride(String slotId, String key, Object? value) {
      run('override', {
        'action': 'set',
        'ids': [inst.id],
        'slotId': slotId,
        'props': {key: value},
      }, '覆盖插槽属性');
    }

    void resetSlotOverride(String? slotId) {
      run('override', {
        'action': 'reset',
        'ids': [inst.id],
        'slotId': ?slotId,
      }, '重置插槽覆盖');
    }

    return [
      heading('组件定义 · ${def.name}'),
      PropertyField(
        def.name,
        (v) => run('component', {
          'action': 'rename',
          'componentId': def.id,
          'name': v,
        }, '重命名组件'),
        key: ValueKey('comp-name-${def.id}'),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: button(
              '分离实例',
              inst.locked
                  ? null
                  : () => run('detach', {
                      'ids': [inst.id],
                    }, '分离实例'),
              icon: I.layers,
            ),
          ),
          if (overrides.isNotEmpty) ...[
            const SizedBox(width: 6),
            Expanded(
              child: button(
                '重置覆盖',
                inst.locked ? null : () => resetSlotOverride(null),
              ),
            ),
          ],
        ],
      ),
      heading('插槽覆盖 (${def.layers.length})'),
      for (final slot in def.layers) ...[
        Builder(
          builder: (_) {
            final slotPatch = overrides[slot.id] is Json
                ? asMap(overrides[slot.id])
                : const <String, Object?>{};
            final hasOverride = slotPatch.isNotEmpty;
            final currentText =
                (slotPatch['text'] ?? slot.p['text']) as String?;
            final currentColor =
                (slotPatch['color'] ?? slot.p['color']) as String?;
            final currentIcon =
                (slotPatch['icon'] ?? slot.p['icon']) as String?;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: c.surfaceContainerLow,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: hasOverride ? c.primary : c.outlineVariant,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${slot.name} (${catalog[slot.type]?.title ?? slot.type})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (hasOverride)
                        InkWell(
                          key: ValueKey('reset-slot-${slot.id}'),
                          onTap: inst.locked
                              ? null
                              : () => resetSlotOverride(slot.id),
                          child: Text(
                            '重置',
                            style: TextStyle(fontSize: 11, color: c.primary),
                          ),
                        ),
                    ],
                  ),
                  if (currentText != null) ...[
                    const SizedBox(height: 4),
                    PropertyField(
                      currentText,
                      (v) => setSlotOverride(slot.id, 'text', v),
                      key: ValueKey('override-${inst.id}-${slot.id}-text'),
                      enabled: !inst.locked,
                    ),
                  ],
                  if (currentColor != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: PropertyField(
                            currentColor,
                            (v) => setSlotOverride(slot.id, 'color', v),
                            key: ValueKey(
                              'override-${inst.id}-${slot.id}-color',
                            ),
                            hint: '#RRGGBB 或 token:<role>',
                            enabled: !inst.locked,
                          ),
                        ),
                        const SizedBox(width: 6),
                        well(
                          currentColor,
                          (v) => setSlotOverride(slot.id, 'color', v),
                        ),
                      ],
                    ),
                  ],
                  if (currentIcon != null) ...[
                    const SizedBox(height: 4),
                    option(
                      '图标',
                      currentIcon,
                      choices('icon', slot.type),
                      (v) => setSlotOverride(slot.id, 'icon', v),
                      enabled: !inst.locked,
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    ];
  }
}

class _Fraction extends StatefulWidget {
  const _Fraction({super.key, required this.value, required this.onChange});
  final double value;
  final ValueChanged<double> onChange;
  @override
  State<_Fraction> createState() => _FractionState();
}

class _FractionState extends State<_Fraction> {
  bool dragging = false;
  double? temp;
  void finish() {
    final value = temp;
    setState(() {
      temp = null;
      dragging = false;
    });
    if (value != null) widget.onChange(value);
  }

  @override
  Widget build(BuildContext context) => AetherSlider(
    value: temp ?? widget.value,
    divisions: 100,
    decimals: 2,
    onChangeStart: (_) => dragging = true,
    onChanged: (v) {
      if (dragging) {
        setState(() => temp = v);
      } else {
        widget.onChange(v);
      }
    },
    onChangeEnd: (_) => finish(),
  );
}
