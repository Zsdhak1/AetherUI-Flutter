part of '../main.dart';

const layoutNames = {
  'sameWidth': '等宽',
  'sameHeight': '等高',
  'sameSize': '等尺寸',
  'row': '排成行',
  'column': '排成列',
  'grid': '网格排列',
  'centersX': '水平中心等距',
  'centersY': '垂直中心等距',
  'gapX': '水平间距',
  'gapY': '垂直间距',
  'bounds': '调整选区',
  'center': '画布居中',
};
const refs = {'selection': '选区', 'page': '画布', 'key': '基准'};

extension _Arrangement on _StudioState {
  bool canAlign(String mode) {
    if (e.selected.isEmpty ||
        e.selected.any((l) => l.locked || l.flag('lockBounds'))) {
      return false;
    }
    final n = unitCount;
    if (mode.startsWith('space') || mode.startsWith('centers')) {
      return n >= (alignmentRef == 'page' ? 2 : 3);
    }
    if (mode.startsWith('same') ||
        {'row', 'column', 'grid', 'gapX', 'gapY'}.contains(mode)) {
      return n >= 2;
    }
    return true;
  }

  Widget alignTarget() => AetherSegmentedControl<String>(
    key: const ValueKey('align-reference'),
    size: small,
    value: alignmentRef,
    segments: [
      for (final r in refs.entries) AetherSegment(value: r.key, label: r.value),
    ],
    onChanged: (v) => update(() => alignmentRef = v),
  );
  Widget alignButtons() => Wrap(
    spacing: 3,
    runSpacing: 3,
    children: [
      for (final entry in alignments.entries)
        tool(
          entry.value.$1,
          entry.value.$2,
          canAlign(entry.key) ? () => align(entry.key) : null,
        ),
    ],
  );
  Widget actionPair(String a, String b) => Row(
    children: [
      Expanded(
        child: button(layoutNames[a]!, canAlign(a) ? () => align(a) : null),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: button(layoutNames[b]!, canAlign(b) ? () => align(b) : null),
      ),
    ],
  );
  List<Widget> flowInspector() {
    final layers = e.selected;
    if (layers.length < 2 ||
        !setEquals(
          e.visible.expanded(e.visible.selection),
          e.visible.selection,
        )) {
      return const [];
    }
    final groups = layers.map((l) => l.group).toSet();
    if (groups.length != 1) return const [];
    final group = groups.single;
    final flow = e.page.flows[group];
    final ids = layers.map((l) => l.id).toList();
    final pageId = e.page.id;
    final enabled = layers.every((l) => !l.locked && !l.flag('lockBounds'));
    final order = flow?.members ?? const <String>[];
    final index = order.contains(flowMember) ? order.indexOf(flowMember!) : 0;
    final names = {
      for (final (i, id) in order.indexed)
        id: '${i + 1} · ${layers.firstWhere((l) => l.id == id).name}',
    };
    void configure(Json props) {
      if (e.current.pageId != pageId ||
          !setEquals(ids.toSet(), e.current.selection)) {
        return;
      }
      run('flow', {'ids': ids, 'action': 'set', ...props}, '自动布局');
    }

    void moveMember(int delta) {
      final next = index + delta;
      if (next < 0 || next >= order.length) return;
      final updated = [...order];
      final member = updated.removeAt(index);
      updated.insert(next, member);
      flowMember = member;
      configure({'members': updated});
    }

    return [
      heading('自动布局'),
      if (flow == null) ...[
        Row(
          children: [
            Expanded(
              child: button(
                '横向流式',
                enabled
                    ? () => configure({'axis': 'row', 'gap': horizontalGap})
                    : null,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: button(
                '纵向流式',
                enabled
                    ? () => configure({'axis': 'column', 'gap': verticalGap})
                    : null,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            '创建持续生效的布局，调整子项尺寸时自动重排。',
            style: TextStyle(color: c.onSurfaceVariant, fontSize: 11),
          ),
        ),
      ] else ...[
        AetherSegmentedControl<String>(
          key: const ValueKey('flow-axis'),
          size: small,
          value: flow.axis,
          segments: const [
            AetherSegment(value: 'row', label: '横向'),
            AetherSegment(value: 'column', label: '纵向'),
          ],
          onChanged: enabled ? (v) => configure({'axis': v}) : null,
        ),
        setting(
          '固定间距',
          PropertyField(
            fmt(flow.gap),
            (v) =>
                guard(() => configure({'gap': AetherNumericParser.parse(v)})),
            key: const ValueKey('flow-gap'),
            enabled: enabled,
          ),
        ),
        option(
          '交叉轴对齐',
          flow.cross,
          ['start', 'center', 'end'],
          (v) => configure({'cross': v}),
          enabled: enabled,
        ),
        option(
          '排列成员',
          order[index],
          order,
          (v) => update(() => flowMember = v),
          labels: names,
        ),
        Row(
          children: [
            Expanded(
              child: button(
                '前移',
                enabled && index > 0 ? () => moveMember(-1) : null,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: button(
                '后移',
                enabled && index < order.length - 1
                    ? () => moveMember(1)
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        button(
          '解除自动布局',
          layers.any((l) => l.locked)
              ? null
              : () => run('flow', {'action': 'detach', 'ids': ids}),
        ),
      ],
      const SizedBox(height: 10),
      line(),
    ];
  }

  Widget groupInspector() {
    final r = bounds(e.selected);
    final units = layoutUnits(e.inSelectionOrder);
    final keyUnit = units.firstWhere((u) => u.contains(referenceId));
    final labels = {
      for (final (i, u) in units.indexed)
        u.members.first.id:
            '${i + 1} · ${u.members.first.name}${u.members.length > 1 ? " 等${u.members.length}层" : ""}',
    };
    void setGap(bool x, String input) => guard(() {
      final n = AetherNumericParser.parse(input);
      if (n < 0 || n > 4096) invalid('请填写 0 到 4096 的间距');
      update(() {
        if (x) {
          horizontalGap = n;
        } else {
          verticalGap = n;
        }
      });
    });
    final pageId = e.page.id;
    final ids = e.visible.selection.toSet();
    void resize(String k, double value) {
      if (e.current.pageId != pageId || !setEquals(ids, e.current.selection)) {
        return;
      }
      align('bounds', {k.toLowerCase(): value, 'ids': ids.toList()});
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading('对齐参照'),
        if (units.length > 1) ...[
          alignTarget(),
          if (alignmentRef == 'key')
            option(
              '基准对象',
              keyUnit.members.first.id,
              labels.keys.toList(),
              (id) => update(() => keyLayer = id),
              labels: labels,
            ),
        ] else
          Text('整组相对画布对齐', style: TextStyle(color: c.primary, fontSize: 12)),
        const SizedBox(height: 8),
        alignButtons(),
        if (units.length > 1) ...[
          const SizedBox(height: 8),
          actionPair('centersX', 'centersY'),
          heading('匹配尺寸'),
          if (alignmentRef != 'key')
            Text(
              '以 ${keyUnit.members.first.name} 为准',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final mode in ['sameWidth', 'sameHeight', 'sameSize'])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: button(
                      layoutNames[mode]!,
                      canAlign(mode) ? () => align(mode) : null,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          line(),
          heading('快速排列'),
          for (final x in [true, false])
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                children: [
                  SizedBox(
                    width: 39,
                    child: Text(
                      x ? '横距' : '纵距',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  Expanded(
                    child: PropertyField(
                      fmt(x ? horizontalGap : verticalGap),
                      (v) => setGap(x, v),
                      key: ValueKey(x ? 'gapX' : 'gapY'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  button(
                    x ? '横向应用' : '纵向应用',
                    canAlign('gapX') ? () => align(x ? 'gapX' : 'gapY') : null,
                  ),
                ],
              ),
            ),
          actionPair('row', 'column'),
          const SizedBox(height: 8),
          Row(
            children: [
              const SizedBox(
                width: 39,
                child: Text('列数', style: TextStyle(fontSize: 12)),
              ),
              Expanded(
                child: AetherSpinBox(
                  value: columnCount,
                  from: 1,
                  to: units.length,
                  onChanged: (i) => update(() => columns = i),
                ),
              ),
              const SizedBox(width: 6),
              button(
                '排网格',
                canAlign('grid') ? () => align('grid') : null,
                primary: true,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '网格按选择顺序排列，组件组视为一项。',
              style: TextStyle(color: c.onSurfaceVariant, fontSize: 11),
            ),
          ),
          line(),
        ],
        ...flowInspector(),
        heading('选区位置与尺寸'),
        boundsFields(r, resize),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: button(
                '组合',
                units.length > 1 ? () => run('group') : null,
                icon: I.layers,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: button(
                '取消组合',
                e.selected.any((l) => l.group != '')
                    ? () => run('ungroup')
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        line(),
        heading('批量属性'),
      ],
    );
  }
}
