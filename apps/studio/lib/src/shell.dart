part of '../main.dart';

typedef I = AetherIcons;
const small = AetherControlSize.small;
const alignments = <String, (I, String)>{
  'left': (I.alignHorizontalLeft, '左对齐'),
  'centerX': (I.alignHorizontalCenter, '水平居中'),
  'right': (I.alignHorizontalRight, '右对齐'),
  'top': (I.alignVerticalTop, '顶对齐'),
  'centerY': (I.alignVerticalCenter, '垂直居中'),
  'bottom': (I.alignVerticalBottom, '底对齐'),
  'center': (I.myLocation, '水平和垂直居中'),
  'spaceX': (I.horizontalDistribute, '水平等距'),
  'spaceY': (I.verticalDistribute, '垂直等距'),
};

extension _Shell on _StudioState {
  Widget tool(
    I icon,
    String title,
    VoidCallback? tap, {
    bool selected = false,
  }) => AetherIconButton(
    icon: icon,
    semanticLabel: title,
    tooltip: title,
    onPressed: tap,
    variant: selected
        ? AetherIconButtonVariant.tonal
        : AetherIconButtonVariant.standard,
    tone: selected ? AetherTone.primary : AetherTone.neutral,
    size: small,
    flat: true,
    circular: false,
    magneticHover: false,
  );
  Widget button(
    String label,
    VoidCallback? action, {
    I? icon,
    bool primary = false,
  }) => AetherButton(
    label: label,
    leadingIcon: icon,
    onPressed: action,
    pill: false,
    size: small,
    variant: primary ? AetherButtonVariant.filled : AetherButtonVariant.tonal,
    magneticHover: false,
  );
  Widget split() => Container(
    width: 1,
    height: 18,
    margin: const EdgeInsets.symmetric(horizontal: 7),
    color: c.outlineVariant,
  );
  Widget line() => Divider(
    height: 1,
    thickness: 1,
    color: c.outlineVariant.withValues(alpha: .55),
  );
  Widget strip(List<Widget> items) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(children: items),
  );
  Widget player() => Stack(
    children: [
      Positioned.fill(
        child: ColoredBox(
          color: c.surfaceContainerLowest,
          child: DesignPlayer(
            design: e.current.doc,
            initialPage: e.current.pageId,
            responsive: responsive,
            onAction: (id) {
              final l = e.current.doc.pages
                  .expand((p) => p.layers)
                  .firstWhere((l) => l.id == id);
              if (l.type == 'button' && l.s('target') == '') {
                tell('已触发 · ${l.name}');
              }
            },
          ),
        ),
      ),
      Positioned(
        right: 12,
        top: 12,
        child: button('退出预览  Esc', () => play(false), icon: I.fullscreenExit),
      ),
    ],
  );
  Widget shell() {
    final w = MediaQuery.sizeOf(context).width;
    final compact = w < 1080;
    final showRight = right && w >= 605;
    final showLeft = left && (!showRight || w >= 850);
    return ColoredBox(
      color: c.surface,
      child: Column(
        children: [
          Container(
            height: 54,
            color: c.surfaceContainerLow,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                tool(I.menu, '文件菜单', fileMenu),
                const SizedBox(width: 6),
                if (w >= 680) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      color: c.primary,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: AetherIcon(I.layers, color: c.onPrimary, size: 18),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Text(
                    compact ? 'Studio' : 'Aether Studio',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  split(),
                ],
                Expanded(
                  child: Text(
                    '${dirty ? '• ' : ''}$title',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.onSurfaceVariant, fontSize: 13),
                  ),
                ),
                if (w > 940)
                  tool(I.history, '版本历史', reviewing ? null : history),
                if (w > 770)
                  tool(
                    I.save,
                    '保存  Ctrl+S',
                    reviewing ? null : () => unawaited(save()),
                  ),
                if (w > 660)
                  tool(I.download, '导出', reviewing ? null : exportMenu),
                if (w > 480) split(),
                if (w > 320)
                  button(
                    bridge.active ? '协作中' : 'AI 协作',
                    aiDialog,
                    icon: I.autoAwesome,
                  ),
                const SizedBox(width: 8),
                if (w > 425)
                  button(
                    '预览',
                    reviewing ? null : () => play(true),
                    icon: I.playArrow,
                    primary: true,
                  ),
              ],
            ),
          ),
          line(),
          if (reviewing)
            reviewBar()
          else
            SizedBox(
              height: 46,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: strip([
                        tool(
                          I.dockToLeft,
                          '显示组件库',
                          () => update(() {
                            left = !left;
                            if (w < 850 && left) right = false;
                          }),
                          selected: showLeft,
                        ),
                        split(),
                        tool(
                          I.undo,
                          '撤销  Ctrl+Z',
                          e.canUndo ? () => guard(() => e.undo()) : null,
                        ),
                        tool(
                          I.redo,
                          '重做  Ctrl+Y',
                          e.canRedo ? () => guard(e.redo) : null,
                        ),
                        split(),
                        tool(
                          I.touchApp,
                          '选择',
                          () => update(() => hand = false),
                          selected: !hand,
                        ),
                        tool(
                          I.openWith,
                          '平移 · 按住空格拖动',
                          () => update(() => hand = true),
                          selected: hand,
                        ),
                        tool(I.formatSize, '插入文本', () => insert('text')),
                        tool(I.image, '导入图片', () => unawaited(pickImage())),
                        tool(
                          I.formatPaint,
                          '格式刷 · 先取样，再选目标应用',
                          paintFormat,
                          selected: brush != null,
                        ),
                        split(),
                        if (w >= 1120 && e.selected.length > 1)
                          SizedBox(width: 158, child: alignTarget()),
                        if (w >= 1120 && e.selected.length > 1)
                          const SizedBox(width: 8),
                        for (final item in alignments.entries)
                          tool(
                            item.value.$1,
                            item.value.$2,
                            canAlign(item.key) ? () => align(item.key) : null,
                          ),
                        split(),
                        tool(
                          I.gridView,
                          '网格 · 8 dp',
                          () => update(() => grid = !grid),
                          selected: grid,
                        ),
                        tool(
                          I.centerFocusStrong,
                          '智能吸附 · Alt 暂停',
                          () => update(() => snap = !snap),
                          selected: snap,
                        ),
                        tool(I.checkCircle, '检查布局', validation),
                      ]),
                    ),
                    if (w > 470) ...[
                      tool(
                        I.zoomOut,
                        '缩小',
                        () => art.currentState?.scaleBy(.8),
                      ),
                      ValueListenableBuilder<double>(
                        valueListenable: zoom,
                        builder: (_, s, _) => SizedBox(
                          width: 54,
                          child: Center(
                            child: Text(
                              '${(s * 100).round()}%',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ),
                      tool(
                        I.zoomIn,
                        '放大',
                        () => art.currentState?.scaleBy(1.25),
                      ),
                    ],
                    tool(
                      I.fitScreen,
                      '适应画布  Ctrl+0',
                      () => art.currentState?.reset(),
                    ),
                    if (w >= 605)
                      tool(
                        I.dockToRight,
                        '显示属性',
                        () => update(() {
                          right = !right;
                          if (w < 850 && right) left = false;
                        }),
                        selected: showRight,
                      ),
                  ],
                ),
              ),
            ),
          line(),
          Expanded(
            child: Row(
              children: [
                if (showLeft)
                  SizedBox(
                    width: compact ? 196 : 222,
                    child: AbsorbPointer(
                      absorbing: reviewing,
                      child: library(),
                    ),
                  ),
                if (showLeft)
                  VerticalDivider(width: 1, color: c.outlineVariant),
                Expanded(
                  child: Artboard(
                    key: art,
                    onBounds:(r)=>liveBounds.value=r,
                    editor: e,
                    captureKey: captureKey,
                    submit: submit,
                    insert: insert,
                    edit: editLayer,
                    menu: (p) =>
                        canvasMenu(p, at: art.currentState?.contextPoint),
                    referenceId: alignmentRef == 'key' ? referenceId : null,
                    grid: grid && !reviewing,
                    snap: snap,
                    hand: hand,
                    onZoom: (s) {
                      if (mounted && zoom.value != s) zoom.value = s;
                    },
                  ),
                ),
                if (showRight)
                  VerticalDivider(width: 1, color: c.outlineVariant),
                if (showRight)
                  SizedBox(
                    width: compact ? 246 : 276,
                    child: AbsorbPointer(
                      absorbing: reviewing,
                      child: inspector(),
                    ),
                  ),
              ],
            ),
          ),
          line(),
          AbsorbPointer(absorbing: reviewing, child: pageBar(w)),
        ],
      ),
    );
  }

  List<String> differences() {
    final a = e.current.doc.pages;
    final b = e.pending!.doc.pages;
    final notes = <String>[];
    for (final p in b) {
      final original = a.where((v) => v.id == p.id).firstOrNull;
      if (original == null) {
        notes.add('新页面 · ${p.name}（${p.layers.length} 层）');
        continue;
      }
      final old = {for (final l in original.layers) l.id: l};
      final order = original.layers.map((l) => l.id).toList();
      final after = p.layers.map((l) => l.id).toList();
      for (final l in p.layers) {
        final prev = old.remove(l.id);
        if (prev == null) {
          notes.add('新增 · ${l.name}');
          continue;
        }
        final changes = [
          for (final k in l.p.keys)
            if (l.p[k] != prev.p[k]) chinese[k] ?? k,
          if (prev.group != l.group) '组合',
        ];
        if (changes.isNotEmpty) {
          notes.add('修改 · ${l.name}（${changes.join("、")}）');
        }
      }
      for (final l in old.values) {
        notes.add('删除 · ${l.name}');
      }
      if (order.length == after.length && order.join(',') != after.join(',')) {
        notes.add('图层顺序变动');
      }
    }
    for (final p in a) {
      if (!b.any((v) => v.id == p.id)) notes.add('删除页面 · ${p.name}');
    }
    return notes;
  }

  Widget reviewBar() => Container(
    color: c.primaryContainer,
    height: 48,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      children: [
        AetherIcon(I.autoAwesome, color: c.onPrimaryContainer),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'AI 提案 · ${e.pending!.label}',
            style: TextStyle(color: c.onPrimaryContainer),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Flexible(
          flex: 2,
          child: strip([
            button(
              '变更清单',
              () => unawaited(popup('变更清单', Text(differences().join('\n')))),
            ),
            const SizedBox(width: 8),
            button(
              e.before ? '查看修改后' : '查看原稿',
              () => e.previewBefore(!e.before),
            ),
            const SizedBox(width: 8),
            button('放弃', () => e.decide(false)),
            const SizedBox(width: 8),
            button('接受', () => e.decide(true), icon: I.check, primary: true),
          ]),
        ),
      ],
    ),
  );
  Widget pageBar(double width) => SizedBox(
    height: 44,
    child: Row(
      children: [
        const SizedBox(width: 10),
        tool(I.add, '新增页面', () => pageAction('add')),
        Expanded(
          child: ListView.builder(
            controller: tabs,
            scrollDirection: Axis.horizontal,
            itemCount: e.visible.doc.pages.length,
            itemBuilder: (_, index) {
              final p = e.visible.doc.pages[index];
              final selected = e.page.id == p.id;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Material(
                  color: selected ? c.primaryContainer : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => guard(() => e.switchPage(p.id)),
                    onSecondaryTapDown: (d) {
                      guard(() => e.switchPage(p.id));
                      pageMenu(d.globalPosition);
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(width: 12),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 158),
                          child: Text(
                            p.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: selected
                                  ? c.onPrimaryContainer
                                  : c.onSurfaceVariant,
                            ),
                          ),
                        ),
                        if (selected)
                          tool(I.expandMore, '页面选项', () => pageMenu(null))
                        else
                          const SizedBox(width: 12),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (width > 950)
          SizedBox(
            width: 210,
            child: Text(
              notice,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(color: c.onSurfaceVariant, fontSize: 11),
            ),
          ),
        if (width > 590)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              '${e.page.layers.length} 层   /   已选 ${e.selected.length}',
              style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
            ),
          ),
      ],
    ),
  );
  Future<void> menu(Map<String, VoidCallback> actions, [Offset? pos]) async {
    final point = pos ?? const Offset(14, 54);
    final size = MediaQuery.sizeOf(context);
    final picked = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        point & const Size(1, 1),
        Offset.zero & size,
      ),
      items: [
        for (final title in actions.keys)
          PopupMenuItem(
            value: title,
            height: 36,
            child: Text(title, style: const TextStyle(fontSize: 13)),
          ),
      ],
    );
    if (picked != null && mounted) guard(actions[picked]!);
  }

  void fileMenu() {
    if (reviewing) return;
    unawaited(
      menu({
        '新建设计      Ctrl+N': () => unawaited(replace('new')),
        '打开文件      Ctrl+O': () => unawaited(replace('open')),
        '保存             Ctrl+S': () => unawaited(save()),
        '另存为          Ctrl+Shift+S': () => unawaited(save('aether', true)),
        '导出…': exportMenu,
        '示例 · 设备工作站': () => unawaited(replace('example')),
        '示例 · WOD 关节监测': () => unawaited(replace('telemetry')),
        '版本历史': history,
        '浅色 / 深色工作区': widget.toggle,
        '快捷键': shortcuts,
      }),
    );
  }

  void exportMenu() => unawaited(
    menu({
      '当前页面 · PNG': () => unawaited(save('png')),
      '设计文档 · JSON': () => unawaited(save('json')),
      'Flutter 页面 · Dart': () => unawaited(save('dart')),
    }, Offset(MediaQuery.sizeOf(context).width - 320, 54)),
  );
  void canvasMenu(Offset pos, {Offset? at}) {
    unawaited(
      menu({
        if (e.selected.isNotEmpty) ...{
          '复制       Ctrl+C': copy,
          '创建副本  Ctrl+D': duplicate,
          '剪切       Ctrl+X': () {
            copy();
            run('delete');
          },
          if (e.selected.length > 1) '组合       Ctrl+G': () => run('group'),
          if (e.selected.any((l) => l.group != ''))
            '取消组合': () => run('ungroup'),
          '置于顶层': () => run('order', {'direction': 'front'}),
          '置于底层': () => run('order', {'direction': 'back'}),
          '锁定 / 解锁': () => patch({'locked': !e.selected.first.locked}),
          '交给 Codex · 仅选区': () {
            e.restrictAI = true;
            e.signal();
            aiDialog();
          },
          '删除       Delete': () => run('delete'),
        },
        if (clipboard.isNotEmpty) ...{
          if (at != null) '粘贴到这里': () => paste(at: at),
          '粘贴       Ctrl+V': () => paste(),
          '原位粘贴   Ctrl+Shift+V': () => paste(inPlace: true),
        },
        if (e.selected.isNotEmpty)
          '缩放到选区   Ctrl+1': () => art.currentState?.zoomToSelection(),
        '适应画布': () => art.currentState?.reset(),
      }, pos),
    );
  }

  void pageMenu(Offset? pos) {
    final idx = e.current.doc.pages.indexOf(e.page);
    unawaited(
      menu({
        '重命名': () => unawaited(
          prompt('页面名称', e.page.name, (s) => pageAction('rename', {'name': s})),
        ),
        '复制页面': () => pageAction('duplicate'),
        if (idx > 0) '向左移': () => pageAction('move', {'index': idx - 1}),
        if (idx < e.current.doc.pages.length - 1)
          '向右移': () => pageAction('move', {'index': idx + 1}),
        if (e.current.doc.pages.length > 1) '删除页面': () => pageAction('delete'),
      }, pos ?? Offset(110, MediaQuery.sizeOf(context).height - 40)),
    );
  }

  Future<void> popup(String title, Widget body, {double width = 450}) async {
    final theme = AetherTheme.of(context);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AetherTheme(
        data: theme,
        child: AetherOverlayHost(
          child: AlertDialog(
            title: Text(title),
            content: SizedBox(
              width: width,
              child: SingleChildScrollView(child: body),
            ),
            actions: [button('完成', () => Navigator.pop(ctx), primary: true)],
          ),
        ),
      ),
    );
  }

  Future<void> prompt(
    String title,
    String initial,
    ValueChanged<String> apply,
  ) async {
    final theme = AetherTheme.of(context);
    var value = initial;
    final version = e.token;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AetherTheme(
        data: theme,
        child: AetherOverlayHost(
          child: AlertDialog(
            title: Text(title),
            content: SizedBox(
              width: 360,
              child: AetherTextField(
                initialValue: initial,
                autofocus: true,
                onChanged: (v) => value = v,
                onSubmitted: (v) => Navigator.pop(ctx, v),
              ),
            ),
            actions: [
              button('取消', () => Navigator.pop(ctx)),
              button('确定', () => Navigator.pop(ctx, value), primary: true),
            ],
          ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (e.token != version) {
      tell('画布已更新，请重新编辑');
      return;
    }
    apply(result);
  }

  void editLayer(Layer l) {
    if (l.type == 'image') {
      unawaited(pickImage(l));
      return;
    }
    final key = l.p.containsKey('text') ? 'text' : 'name';
    unawaited(
      prompt(
        key == 'text' ? '修改文字' : '图层名称',
        l.s(key),
        (s) => patch({key: s}, l),
      ),
    );
  }

  void validation() {
    final issues = e.issues();
    unawaited(
      popup(
        '布局检查 · ${issues.length}',
        Text(issues.isEmpty ? '未发现越界或重叠。' : issues.join('\n')),
      ),
    );
  }

  void shortcuts() => unawaited(
    popup(
      '快捷键',
      const Text(
        '拖入或点击添加 · 双击改文字\nShift 多选 · Ctrl 拖动复制\n方向键微调 · Shift 加速 10 倍\nCtrl+C / X / V 复制、剪切、粘贴\nCtrl+D 重复上次复制位移 · Ctrl+G 组合\nCtrl+Shift+V 原位粘贴 · Ctrl+L 锁定\nCtrl+[ / ] 调整图层 · 同时按 Shift 置底或置顶\nTab 循环选中 · F2 改文字 · Ctrl+B 加粗\nShift 限制移动方向 / 等比缩放 · Esc 取消拖动\nCtrl+1 缩放到选区 · Ctrl+± 缩放\nCtrl+Shift+G 取消组合\nCtrl+Z / Y 撤销与重做\n滚轮缩放 · 空格拖动画布\nAlt 暂停吸附 · Ctrl+0 适应画布\nF5 交互预览 · Esc 返回\nCtrl+S 保存 · Ctrl+Shift+S 另存为',
      ),
    ),
  );
  void history() {
    final frames = [e.current, ...e.past.reversed];
    final snapshotsFuture = listSavedFrames();
    unawaited(
      popup(
        '版本历史',
        Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: button('保存当前快照', () {
                Navigator.of(context, rootNavigator: true).pop();
                unawaited(
                  snapshotAsync(e.current.doc, '手动').then(
                    (_) => tell('已保存本地快照'),
                    onError: (Object err) => tell('$err'),
                  ),
                );
              }, icon: I.save),
            ),
            FutureBuilder<List<File>>(
              future: snapshotsFuture,
              builder: (ctx, snap) {
                final files = snap.data ?? const <File>[];
                if (files.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    heading('本地快照 · 最近 10 项'),
                    for (final file in files.take(10))
                      ListTile(
                        title: Text(
                          file.uri.pathSegments.last,
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: button('恢复', () {
                          Navigator.of(context, rootNavigator: true).pop();
                          unawaited(recoverSnapshot(file));
                        }),
                      ),
                  ],
                );
              },
            ),
            heading('本次会话'),
            for (final f in frames)
              ListTile(
                leading: AetherIcon(f.ai ? I.autoAwesome : I.person),
                title: Text(f.label),
                subtitle: Text(f.time.toLocal().toString().split('.').first),
                trailing: f == e.current
                    ? const Text('当前')
                    : button('恢复', () {
                        Navigator.of(context, rootNavigator: true).pop();
                        guard(() => e.restore(f));
                      }),
              ),
          ],
        ),
      ),
    );
  }

  void aiDialog() {
    unawaited(
      popup(
        'AI 协作',
        StatefulBuilder(
          builder: (ctx, refresh) {
            Widget toggle(String name, bool v, ValueChanged<bool> change) =>
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(child: Text(name)),
                      AetherSwitch(
                        value: v,
                        onChanged: (b) {
                          change(b);
                          e.signal();
                          refresh(() {});
                        },
                      ),
                    ],
                  ),
                );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bridge.active ? '本机连接已开启 · 进程 $pid' : '连接关闭 · 只在本机监听',
                  style: TextStyle(
                    color: c.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                SelectableText(
                  '数据目录  ${widget.home.path}',
                  style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
                ),
                if (bridge.active &&
                    bridge.descriptor.parent.absolute.path !=
                        widget.home.absolute.path)
                  SelectableText(
                    '协作目录  ${bridge.descriptor.parent.path}',
                    style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
                  ),
                if (widget.home.path != widget.roots.first.path)
                  const Text('当前使用备用目录，请及时将设计另存为 .aether 文件。'),
                const SizedBox(height: 12),
                const Text(
                  '开启后，本机的 Codex 或 CLI 可读取全部页面、预览画布并提交编辑。选区限制只约束写入。关闭应用后自动断开。',
                ),
                const SizedBox(height: 14),
                button(
                  bridge.active ? '关闭协作' : '启用本机协作',
                  () async {
                    try {
                      if (bridge.active) {
                        await bridge.stop();
                      } else {
                        await bridge.start();
                      }
                      if (mounted) {
                        e.signal();
                        if (ctx.mounted) refresh(() {});
                      }
                    } catch (err) {
                      if (mounted) tell('连接失败 $err');
                    }
                  },
                  icon: I.link,
                  primary: true,
                ),
                const SizedBox(height: 10),
                if (!reviewing) ...[
                  toggle('应用前由我审阅', e.reviewAI, (b) => e.reviewAI = b),
                  if (!e.reviewAI) const Text('直接编辑已启用。每批修改可一次撤销。'),
                  toggle('只允许修改当前选区', e.restrictAI, (b) => e.restrictAI = b),
                  if (bridge.active)
                    button('复制 Codex 提示', () async {
                      final hint =
                          '请使用 aether_studio 读取 Studio 实例 $pid 的当前选区和画布，${e.restrictAI ? '只调整选中组件，' : ''}我希望你帮我：';
                      await Clipboard.setData(ClipboardData(text: hint));
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        tell('已复制，可粘贴到 Codex 后补充需求');
                      }
                    }, icon: I.contentCopy),
                  Text('当前选择 ${e.selected.length} 个组件。切换选择后，旧请求会失效。'),
                ] else
                  const Text('请在画布上方审阅当前修改。'),
              ],
            );
          },
        ),
      ),
    );
  }
}
