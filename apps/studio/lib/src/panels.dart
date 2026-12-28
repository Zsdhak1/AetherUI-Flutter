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
};
String fmt(Object? v) => v is double
    ? v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')
    : v.toString();

class PropertyField extends StatefulWidget {
  const PropertyField(this.value, this.commit, {super.key, this.hint});
  final String value;
  final String? hint;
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
                heading('拖入画布 · 可取消组合'),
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
              onChanged: (_) => update(() {}),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final l in e.page.layers.reversed)
                  if (layerFilter.text.trim().isEmpty ||
                      l.name.toLowerCase().contains(
                        layerFilter.text.trim().toLowerCase(),
                      ) ||
                      catalog[l.type]!.title.contains(layerFilter.text.trim()))
                    Material(
                      color: e.visible.selection.contains(l.id)
                          ? c.primaryContainer
                          : Colors.transparent,
                      child: InkWell(
                        onTap: () => guard(() {
                          final prev = e.current.selection;
                          e.select(
                            HardwareKeyboard.instance.isShiftPressed
                                ? (prev.contains(l.id)
                                      ? prev.difference({l.id})
                                      : {...prev, l.id})
                                : {l.id},
                            individual: true,
                          );
                        }),
                        onSecondaryTapDown: (d) {
                          guard(() => e.select([l.id]));
                          canvasMenu(d.globalPosition);
                        },
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                          child: Row(
                            children: [
                              AetherIcon(
                                l.group == ''
                                    ? catalog[l.type]!.icon
                                    : I.layers,
                                size: 16,
                                color: c.onSurfaceVariant,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  l.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: l.hidden ? c.outline : c.onSurface,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              if (l.flag('aiLocked'))
                                AetherIcon(
                                  I.shield,
                                  color: c.primary,
                                  size: 13,
                                ),
                              tool(
                                l.hidden ? I.visibilityOff : I.visibility,
                                l.hidden ? '显示' : '隐藏',
                                l.locked
                                    ? null
                                    : () => patch({'hidden': !l.hidden}, l),
                              ),
                              tool(
                                l.locked ? I.lock : I.lockOpen,
                                l.locked ? '解锁' : '锁定',
                                () => patch({'locked': !l.locked}, l),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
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
  Widget option(
    String label,
    String value,
    List<String> items,
    ValueChanged<String> change, {
    Map<String, String>? labels,
  }) {
    String display(String item) =>
        labels?[item] ?? chinese[item] ?? (item == '' ? '无' : item);
    return setting(
      label,
      AetherComboBox<String>(
        key: ValueKey('option-$label'),
        items: items,
        value: value,
        size: small,
        searchable: items.length > 8,
        searchHintText: '输入关键词',
        leadingIcon: label == '图标' && value.isNotEmpty
            ? I.values.byName(value)
            : null,
        labelFor: display,
        onChanged: (item) {
          if (item != null) change(item);
        },
      ),
    );
  }

  Widget well(String value, ValueChanged<String> set) => AetherColorWell(
    value: value.isEmpty ? c.primary : colorOf(value),
    showHex: false,
    alphaEnabled: false,
    size: small,
    onChanged: (_) {},
    onCommit: (color) => set(
      '#' + color.toARGB32().toRadixString(16).substring(2).toUpperCase(),
    ),
  );
  Widget swatches(
    String value,
    ValueChanged<String> change, {
    bool clearable = false,
  }) {
    return Wrap(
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
                child: hex == '' ? const AetherIcon(I.close, size: 13) : null,
              ),
            ),
          ),
      ],
    );
  }

  Widget pair(
    String k1,
    String k2,
    num first,
    num second,
    void Function(String, double) change,
  ) {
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

  Widget boundsFields(Rect initial,void Function(String,double) change){
    return ValueListenableBuilder<Rect?>(valueListenable:liveBounds,builder:(_,live,_){
      final r=live??initial;
      return Column(children:[
        pair('X','Y',r.left,r.top,change),
        pair('W','H',r.width,r.height,change),
      ]);
    });
  }

  Widget inspector() {
    final page = e.page;
    final layers = e.selected;
    final l = layers.length == 1 ? layers.first : null;
    return ListView(
      key: ValueKey(l?.id ?? page.id),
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
                    ? (layers.isEmpty ? '画布设置' : '${unitCount} 对象 · ${layers.length} 层')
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
            hint: '跟随主题',
          ),
          const SizedBox(height: 10),
          swatches(
            page.background,
            (v) => run('resizePage', {'background': v}),
            clearable: true,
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
            boundsFields(l.rect,(k,v)=>patch({k.toLowerCase():v},l)),
            const SizedBox(height: 10),
            line(),
            heading('组件属性'),
            for (final key in catalog[l.type]!.props.keys)
              if (!{'stroke', 'strokeWidth'}.contains(key) || l.flag('border'))
                property(l, key),
            property(l, 'opacity'),
            const SizedBox(height: 10),
            line(),
            heading('尺寸适配'),
            for (final key in ['anchorX', 'anchorY']) property(l, key),
          ] else ...[
            groupInspector(),
            for (final k in [
              'color',
              'tone',
              'font',
              'radius',
              'pill',
              'bold',
              'enabled',
              'opacity',
              'italic',
              'underline',
              'tracking',
              'lineHeight',
            ])
              if (layers.every((i) => i.p.containsKey(k)))
                property(layers.first, k, multi: true),
          ],
          const SizedBox(height: 12),
          line(),
          heading('保护'),
          for (final key in protections)
            toggleRow(
              chinese[key]!,
              layers.every((l) => l.flag(key)),
              (v) => patch({key: v}),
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
    final mixed=multi&&e.selected.any((other)=>other.p[key]!=value);
    void set(Object? v) => patch({key: v}, multi ? null : l);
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
    if (items.isNotEmpty)return option(mixed?'$label · 混合':label,l.s(key),items,set);
    if (value is bool) return toggleRow(mixed?'$label · 混合':label, value, set);
    final field = PropertyField(
      mixed?'':fmt(value),
      (v) => guard(() {
        if (value is num) {
          final result = AetherNumericParser.parse(v);
          set(result == result.roundToDouble() ? result.toInt() : result);
        } else {
          set(v);
        }
      }),
      key: ValueKey('prop-$key'),
      hint: mixed?'多种值':key == 'color' ? '#RRGGBB' : null,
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
          _Fraction(value: l.n(key), onChange: set),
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
                well(value! as String, set),
              ],
            ),
          ),
          const SizedBox(height: 6),
          swatches(
            value as String,
            set,
            clearable:
                key == 'stroke' || !{'panel', 'ellipse'}.contains(l.type),
          ),
          const SizedBox(height: 6),
        ],
      );
    }
    return setting(label, field);
  }
}

class _Fraction extends StatefulWidget {
  const _Fraction({required this.value, required this.onChange});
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
  Widget build(BuildContext context)=>AetherSlider(
    value:temp??widget.value,divisions:100,decimals:2,
    onChangeStart:(_)=>dragging=true,
    onChanged:(v){
     if(dragging){setState(()=>temp=v);}else{widget.onChange(v);}
    },
    onChangeEnd:(_)=>finish(),
  );
}
