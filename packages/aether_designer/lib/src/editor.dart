import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'layout.dart';
import 'model.dart';

class Frame {
  Frame(
    this.doc,
    this.pageId,
    this.selection, {
    this.label = '初始版本',
    this.ai = false,
  }) : time = DateTime.now();
  final Design doc;
  String pageId;
  Set<String> selection;
  final String label;
  final bool ai;
  final DateTime time;
  Sheet get page => doc.pages.firstWhere((p) => p.id == pageId);
  List<Layer> get selected =>
      page.layers.where((l) => selection.contains(l.id)).toList();
  Set<String> expanded(Iterable<String> ids) {
    final result = ids.toSet();
    final groups = page.layers
        .where((l) => result.contains(l.id) && l.group != '')
        .map((l) => l.group)
        .toSet();
    result.addAll(
      page.layers.where((l) => groups.contains(l.group)).map((l) => l.id),
    );
    return result;
  }
}

class Editor extends ChangeNotifier {
  Editor(Design doc) : current = Frame(doc, doc.pages.first.id, {}) {
    doc.check();
  }
  Frame current;
  final past = <Frame>[], future = <Frame>[];
  Frame? pending;
  bool before = false, restrictAI = false, reviewAI = true;
  int revision = DateTime.now().microsecondsSinceEpoch;
  String get token => revision.toString();
  bool busy = false;
  Frame get visible => before ? current : pending ?? current;
  Sheet get page => visible.page;
  List<Layer> get selected => visible.selected;
  List<Layer> get inSelectionOrder {
    final byId = {for (final l in selected) l.id: l};
    return [
      for (final id in visible.selection)
        if (byId[id] != null) byId[id]!,
    ];
  }

  bool get canUndo => pending == null && past.isNotEmpty;
  bool get canRedo => pending == null && future.isNotEmpty;
  void signal() {
    revision++;
    notifyListeners();
  }

  void _idle() {
    if (busy) invalid('本机正在编辑，请稍后重试');
    if (pending != null) invalid('请先接受或放弃待审修改');
  }

  void select(Iterable<String> ids, {bool individual = false}) {
    _idle();
    final values = individual ? ids.toSet() : current.expanded(ids);
    if (!page.layers.map((l) => l.id).toSet().containsAll(values)) {
      invalid('选区已失效');
    }
    if (listEquals(values.toList(), current.selection.toList())) return;
    current.selection = values;
    signal();
  }

  void switchPage(String id, {Iterable<String> selection = const []}) {
    _idle();
    final target = current.doc.pages.where((p) => p.id == id).firstOrNull;
    if (target == null) invalid('页面不存在');
    final ids = selection.toSet();
    if (!target.layers.map((l) => l.id).toSet().containsAll(ids)) {
      invalid('选区已失效');
    }
    if (id == current.pageId &&
        listEquals(ids.toList(), current.selection.toList())) {
      return;
    }
    current.pageId = id;
    current.selection = ids;
    signal();
  }

  void replace(Design doc) {
    _idle();
    doc.check();
    current = Frame(doc, doc.pages.first.id, {});
    past.clear();
    future.clear();
    signal();
  }

  void undo({bool ai = false, String? expected}) {
    _idle();
    if (ai && (expected != token || !current.ai || restrictAI)) {
      invalid('只能回滚未过期的最近一次 AI 修改，且不能处于选区限制模式');
    }
    if (!canUndo) invalid('没有可撤销的修改');
    if (ai && reviewAI) {
      final prev = past.last;
      pending = Frame(
        prev.doc.clone(),
        prev.pageId,
        {...prev.selection},
        ai: true,
        label: '撤回上一次 AI 修改',
      );
      before = false;
      signal();
      return;
    }
    future.add(current);
    current = past.removeLast();
    signal();
  }

  void redo() {
    _idle();
    if (!canRedo) return;
    past.add(current);
    current = future.removeLast();
    signal();
  }

  void restore(Frame f) {
    _idle();
    _commit(
      Frame(f.doc.clone(), f.pageId, {
        ...f.selection,
      }, label: '恢复 · ${f.label}'),
    );
  }

  void _commit(Frame next, {bool merge = false}) {
    if (!merge) past.add(current);
    future.clear();
    while (past.length > 60) {
      past.removeAt(0);
    }
    current = next;
    signal();
  }

  void previewBefore(bool b) {
    before = b;
    notifyListeners();
  }

  void decide(bool accept) {
    final f = pending ?? invalid('没有待审修改');
    before = false;
    pending = null;
    if (accept) {
      _commit(f);
    } else {
      signal();
    }
  }

  String? _nudgeRevision;
  void nudge(Offset delta, {required bool repeat}) {
    final merge = repeat && _nudgeRevision == token && canUndo && !current.ai;
    _apply(
      [
        {'op': 'move', 'dx': delta.dx, 'dy': delta.dy},
      ],
      label: '微调位置',
      merge: merge,
    );
    _nudgeRevision = token;
  }

  void apply(
    List<Json> commands, {
    String label = '编辑',
    bool ai = false,
    String? expected,
  }) {
    _apply(commands, label: label, ai: ai, expected: expected);
  }

  void _apply(
    List<Json> commands, {
    bool merge = false,
    String label = '编辑',
    bool ai = false,
    String? expected,
  }) {
    _idle();
    if (ai && expected != token) invalid('文档或选区已变化，请重新读取 revision');
    if (commands.isEmpty || commands.length > (ai ? 200 : 500)) {
      invalid('单次操作数量超出范围');
    }
    final f = Frame(
      current.doc.clone(),
      current.pageId,
      {...current.selection},
      label: caption(label),
      ai: ai,
    );
    // Track layers on the cloned frame that still need a local check.
    final dirty = <Layer>{};
    for (final cmd in commands) {
      _execute(f, cmd, ai, dirty);
    }
    _reflow(f, ai);
    f.doc.check(dirty: dirty);
    // Persistent layouts outlive this edit. Always preview their creation,
    // reorder or removal, even when one-off AI edits are allowed directly.
    if (ai && (reviewAI || commands.any((op) => op['op'] == 'flow'))) {
      pending = f;
      before = false;
      signal();
    } else {
      _commit(f, merge: merge);
    }
  }

  void _reflow(Frame f, bool ai) {
    for (final page in f.doc.pages) {
      if (page.flows.isEmpty) continue;
      final previous = current.doc.pages
          .where((p) => p.id == page.id)
          .firstOrNull;
      final old = {
        if (previous != null)
          for (final l in previous.layers) l.id: l.rect,
      };
      final byId = {for (final l in page.layers) l.id: l};
      for (final entry in page.flows.entries) {
        final flow = entry.value;
        if (identical(previous?.flows[entry.key], flow) &&
            flow.members.every((id) => old[id] == byId[id]?.rect)) {
          continue;
        }
        final oldFlow = previous?.flows[entry.key];
        final changed = flow.members
            .where((id) => old[id] != byId[id]?.rect)
            .length;
        // Resizing a child must not shift the group's origin. A whole-group
        // transform, on the other hand, may move the group's origin.
        final origin =
            oldFlow != null &&
                changed < flow.members.length &&
                flow.members.every(old.containsKey)
            ? flow.members
                  .map((id) => old[id]!)
                  .reduce((a, b) => a.expandToInclude(b))
                  .topLeft
            : null;
        final next = flowRects(page, flow, origin: origin);
        for (final item in next.entries) {
          final l = byId[item.key]!;
          if (item.value == l.rect) continue;
          // Reflow is part of the same transaction and must respect every
          // indirectly affected layer's normal edit/AI scope protections.
          if (l.locked ||
              l.flag('lockBounds') ||
              ai &&
                  (l.flag('aiLocked') ||
                      restrictAI && !current.selection.contains(l.id))) {
            invalid('${l.name} 的自动布局位置受保护');
          }
          l.p.addAll(geometry(item.value));
          // This can move a layer that no command targeted directly.
          l.check();
        }
      }
    }
  }

  void _execute(Frame f, Json cmd, bool ai, Set<Layer> dirty) {
    final op = str(cmd['op']);
    final p = f.page, layers = p.layers;
    final limited = ai && restrictAI;
    if (limited &&
        {
          'add',
          'duplicate',
          'paste',
          'page',
          'theme',
          'resizePage',
          'component',
          'detach',
        }.contains(op)) {
      invalid('已限制为仅修改选中图层');
    }
    void patch(Layer l, Json changes) {
      final keys = changes.keys.toSet();
      if (ai &&
          (keys.intersection(protections).isNotEmpty ||
              keys.contains('asset'))) {
        invalid('AI 无权修改保护或图片源');
      }
      if (l.locked && keys.difference({'locked'}).isNotEmpty) {
        invalid('${l.name} 已锁定');
      }
      if (l.flag('lockBounds') && keys.intersection(boundsKeys).isNotEmpty) {
        invalid('${l.name} 位置尺寸已锁定');
      }
      if (l.flag('lockStyle') &&
          keys.any(
            (k) =>
                (!sharedKeys.contains(k) || k == 'opacity') &&
                !{
                  'text',
                  'value',
                  'index',
                  'checked',
                  'enabled',
                  'target',
                }.contains(k),
          )) {
        invalid('${l.name} 外观已锁定');
      }
      l.p.addAll(changes);
      // Subsequent commands in the batch may depend on these values.
      l.check();
      dirty.remove(l);
    }

    if (op == 'page') {
      final pages = f.doc.pages;
      final action = str(cmd['action']);
      if (ai && action != 'duplicate' && action != 'add') {
        invalid('AI 只能新增或复制页面');
      }
      if (ai &&
          action == 'duplicate' &&
          layers.any((l) => l.flag('aiLocked'))) {
        invalid('本页含受保护组件');
      }
      switch (action) {
        case 'add':
        case 'duplicate':
          final next = action == 'add'
              ? Sheet(
                  '页面 ${pages.length + 1}',
                  width: p.width,
                  height: p.height,
                )
              : p.clone(fresh: true);
          if (action == 'duplicate') {
            next.name = '${p.name} 副本';
            dirty.addAll(next.layers);
          }
          if (cmd['name'] != null) next.name = caption(cmd['name']);
          pages.insert(pages.indexOf(p) + 1, next);
          f.pageId = next.id;
          f.selection = {};
        case 'rename':
          p.name = caption(cmd['name']);
        case 'move':
          final index = number(cmd['index']).toInt().clamp(0, pages.length - 1);
          final targetId = cmd['pageId'] == null ? p.id : str(cmd['pageId']);
          final target = pages
              .where((sheet) => sheet.id == targetId)
              .firstOrNull;
          if (target == null) invalid('页面不存在');
          pages.remove(target);
          pages.insert(index, target);
        case 'delete':
          if (pages.length == 1) invalid('至少保留一页');
          if (layers.any((l) => l.locked)) invalid('请先解锁本页图层');
          pages.remove(p);
          for (final other in pages) {
            for (final l in other.layers) {
              if (l.p['target'] == p.id) patch(l, {'target': ''});
              if (l.type == 'instance') {
                final overrides = asMap(l.p['overrides']);
                var changed = false;
                final nextOverrides = <String, Object?>{};
                for (final entry in overrides.entries) {
                  final slotPatch = {...asMap(entry.value)};
                  if (slotPatch['target'] == p.id) {
                    slotPatch['target'] = '';
                    changed = true;
                  }
                  nextOverrides[entry.key] = slotPatch;
                }
                if (changed) {
                  l.p['overrides'] = nextOverrides;
                  dirty.add(l);
                }
              }
            }
          }
          for (final def in f.doc.components.values) {
            for (final slot in def.layers) {
              if (slot.p['target'] == p.id) {
                slot.p['target'] = '';
                dirty.add(slot);
              }
            }
          }
          f.pageId = pages.first.id;
          f.selection = {};
        default:
          invalid('未知页面操作');
      }
      return;
    }
    if (op == 'theme') {
      if (ai) invalid('全局主题由用户管理');
      if (cmd['seed'] != null) f.doc.seed = str(cmd['seed']);
      if (cmd['dark'] != null) f.doc.dark = cmd['dark']! as bool;
      if (cmd['variant'] != null) f.doc.variant = str(cmd['variant']);
      if (cmd['contrastLevel'] != null) {
        f.doc.contrastLevel = number(cmd['contrastLevel']);
      }
      if (cmd['density'] != null) f.doc.density = str(cmd['density']);
      if (cmd['surfacePreset'] != null) {
        f.doc.surfacePreset = str(cmd['surfacePreset']);
      }
      if (cmd['backlightMode'] != null) {
        f.doc.backlightMode = str(cmd['backlightMode']);
      }
      if (cmd['backlightTone'] != null) {
        f.doc.backlightTone = str(cmd['backlightTone']);
      }
      if (cmd['backlightIntensity'] != null) {
        f.doc.backlightIntensity = number(cmd['backlightIntensity']);
      }
      return;
    }
    if (op == 'component') {
      final action = str(cmd['action']);
      void detachInstanceOnSheet(
        Sheet sheet,
        Layer inst, {
        bool preserveGroups = true,
        bool selectDetached = false,
      }) {
        final compId = inst.s('componentId');
        final def = f.doc.components[compId] ?? invalid('引用的组件不存在');
        final resolved = resolveInstanceLayers(f.doc, inst);
        final origin = inst.rect.topLeft;
        final idMap = <String, String>{};
        final groupMap = <String, String>{};
        final detached = <Layer>[];
        for (final slot in resolved) {
          final fresh = slot.clone(fresh: true);
          idMap[slot.id] = fresh.id;
          fresh.p['x'] = fresh.n('x') + origin.dx;
          fresh.p['y'] = fresh.n('y') + origin.dy;
          if (!preserveGroups) {
            fresh.group = '';
          } else if (fresh.group != '') {
            fresh.group = groupMap.putIfAbsent(fresh.group, uid);
          }
          detached.add(fresh);
          dirty.add(fresh);
        }
        if (preserveGroups) {
          for (final entry in def.flows.entries) {
            final newGroup = groupMap[entry.key];
            if (newGroup != null &&
                entry.value.members.every(idMap.containsKey)) {
              sheet.flows[newGroup] = entry.value.remap(idMap);
            }
          }
        }
        final idx = sheet.layers.indexOf(inst);
        sheet.flows.remove(inst.group);
        sheet.layers.removeAt(idx);
        sheet.layers.insertAll(idx, detached);
        if (selectDetached) {
          f.selection.remove(inst.id);
          f.selection.addAll(detached.map((l) => l.id));
        }
      }

      switch (action) {
        case 'create':
          final ids = cmd['ids'] == null
              ? f.selection.toSet()
              : asList(cmd['ids']).map(str).toSet();
          final nodes = layers.where((l) => ids.contains(l.id)).toList();
          if (ids.isEmpty || nodes.length != ids.length) {
            invalid('请选择有效图层');
          }
          for (final l in nodes) {
            if (ai && (l.flag('aiLocked') || l.locked)) {
              invalid('图层受保护或不在允许选区中');
            }
            if (l.locked) invalid('${l.name} 已锁定');
          }
          if (!setEquals(ids, f.expanded(ids))) invalid('请选中整组再操作');
          final box = bounds(nodes);
          final idMap = <String, String>{};
          final groupMap = <String, String>{};
          final slots = <Layer>[];
          for (final l in nodes) {
            final slot = l.clone(fresh: true);
            idMap[l.id] = slot.id;
            slot.p['x'] = slot.n('x') - box.left;
            slot.p['y'] = slot.n('y') - box.top;
            if (slot.group != '') {
              slot.group = groupMap.putIfAbsent(slot.group, uid);
            }
            slots.add(slot);
            dirty.add(slot);
          }
          final compFlows = <String, FlowLayout>{};
          for (final entry in p.flows.entries) {
            final newGroup = groupMap[entry.key];
            if (newGroup != null &&
                entry.value.members.every(idMap.containsKey)) {
              compFlows[newGroup] = entry.value.remap(idMap);
            }
          }
          final name = cmd['name'] != null
              ? caption(cmd['name'])
              : (nodes.length == 1
                    ? nodes.single.name
                    : '组件 ${f.doc.components.length + 1}');
          final def = ComponentDef(
            name,
            id: cmd['componentId'] == null ? null : str(cmd['componentId']),
            width: box.width,
            height: box.height,
            layers: slots,
            flows: compFlows,
          );
          if (f.doc.components.containsKey(def.id)) invalid('组件 ID 重复');
          def.check();
          f.doc.components[def.id] = def;
          if (cmd['replace'] != false) {
            final firstIndex = layers.indexWhere((l) => ids.contains(l.id));
            for (final l in nodes) {
              p.flows.remove(l.group);
            }
            layers.removeWhere((l) => ids.contains(l.id));
            final inst = Layer(
              'instance',
              props: {
                'name': def.name,
                'x': box.left,
                'y': box.top,
                'w': box.width,
                'h': box.height,
                'componentId': def.id,
              },
            );
            layers.insert(firstIndex, inst);
            dirty.add(inst);
            f.selection = {inst.id};
          }
        case 'insert':
          final compId = str(cmd['componentId']);
          if (!f.doc.components.containsKey(compId) &&
              cmd['definition'] != null) {
            final def = ComponentDef.parse(asMap(cmd['definition']));
            if (def.id != compId) invalid('组件 ID 不一致');
            def.check();
            f.doc.components[compId] = def;
            dirty.addAll(def.layers);
          }
          final def = f.doc.components[compId] ?? invalid('引用的组件不存在');
          final inst = Layer(
            'instance',
            props: {
              'name': cmd['name'] == null ? def.name : caption(cmd['name']),
              'x': number(cmd['x'] ?? 0),
              'y': number(cmd['y'] ?? 0),
              'w': number(cmd['w'] ?? def.width),
              'h': number(cmd['h'] ?? def.height),
              'componentId': def.id,
              if (cmd['overrides'] != null)
                'overrides': asMap(cmd['overrides']),
            },
          );
          layers.add(inst);
          dirty.add(inst);
          f.selection = {inst.id};
        case 'rename':
          final compId = str(cmd['componentId']);
          final def = f.doc.components[compId] ?? invalid('引用的组件不存在');
          def.name = caption(cmd['name']);
        case 'update':
          final compId = str(cmd['componentId']);
          final def = f.doc.components[compId] ?? invalid('引用的组件不存在');
          if (cmd['name'] != null) def.name = caption(cmd['name']);
          if (cmd['width'] != null) def.width = number(cmd['width']);
          if (cmd['height'] != null) def.height = number(cmd['height']);
          if (cmd['slotId'] != null) {
            final slotId = str(cmd['slotId']);
            final slot = def.layers.where((s) => s.id == slotId).firstOrNull;
            if (slot == null) invalid('组件插槽不存在');
            final changes = asMap(cmd['props']);
            if (ai &&
                (changes.keys.any(protections.contains) ||
                    changes.containsKey('asset'))) {
              invalid('AI 无权修改保护或图片源');
            }
            slot.p.addAll(changes);
            slot.check();
            dirty.add(slot);
          }
          if (cmd['layers'] != null) {
            def.layers
              ..clear()
              ..addAll(asList(cmd['layers']).map((v) => Layer.parse(asMap(v))));
            dirty.addAll(def.layers);
          }
          if (cmd['flows'] != null) {
            def.flows
              ..clear()
              ..addAll({
                for (final entry in asMap(cmd['flows']).entries)
                  entry.key: FlowLayout.parse(asMap(entry.value)),
              });
          }
          def.check();
        case 'delete':
          final compId = str(cmd['componentId']);
          if (!f.doc.components.containsKey(compId)) invalid('引用的组件不存在');
          final usedInComp = f.doc.components.values.any(
            (c) =>
                c.id != compId &&
                c.layers.any(
                  (s) => s.type == 'instance' && s.s('componentId') == compId,
                ),
          );
          if (usedInComp) invalid('组件仍被其他组件引用');
          final detach = cmd['detach'] == true;
          for (final sheet in f.doc.pages) {
            final refs = sheet.layers
                .where(
                  (l) => l.type == 'instance' && l.s('componentId') == compId,
                )
                .toList();
            if (refs.isEmpty) continue;
            if (!detach) invalid('组件仍被实例引用，请先分离实例');
            for (final inst in refs) {
              if (inst.locked) invalid('${inst.name} 已锁定');
              detachInstanceOnSheet(
                sheet,
                inst,
                selectDetached:
                    sheet.id == p.id && f.selection.contains(inst.id),
              );
            }
          }
          f.doc.components.remove(compId);
        case 'detach':
          final ids = cmd['ids'] == null
              ? f.selection.toSet()
              : asList(cmd['ids']).map(str).toSet();
          final nodes = layers.where((l) => ids.contains(l.id)).toList();
          if (ids.isEmpty ||
              nodes.length != ids.length ||
              nodes.any((l) => l.type != 'instance')) {
            invalid('请选择有效的组件实例');
          }
          for (final inst in nodes) {
            if (inst.locked || (ai && inst.flag('aiLocked'))) {
              invalid('${inst.name} 已锁定');
            }
            detachInstanceOnSheet(p, inst, selectDetached: true);
          }
        default:
          invalid('未知组件操作');
      }
      return;
    }
    if (op == 'resizePage') {
      if (ai) invalid('页面设置由用户管理');
      final w = number(cmd['width'] ?? p.width),
          h = number(cmd['height'] ?? p.height);
      if (w != p.width || h != p.height) {
        for (final l in layers) {
          final r = anchored(l, Size(w - p.width, h - p.height));
          if (r != l.rect) patch(l, geometry(r));
        }
      }
      p.width = w;
      p.height = h;
      if (cmd['background'] != null) p.background = str(cmd['background']);
      return;
    }
    if (op == 'add') {
      final props = asMap(cmd['props'] ?? <String, Object?>{});
      if (ai &&
          props.keys.any((k) => protections.contains(k) || k == 'asset')) {
        invalid('AI 不能设置锁或图片源');
      }
      // The constructor checks the complete initial state.
      final l = Layer(str(cmd['type']), props: props);
      layers.add(l);
      f.selection = {l.id};
      return;
    }
    if (ai && op == 'paste') invalid('不允许读取本地剪贴板');
    // Snapshot targets before a command mutates the frame's selection.
    final ids = cmd['ids'] == null
        ? f.selection.toSet()
        : asList(cmd['ids']).map(str).toSet();
    final nodes = layers.where((l) => ids.contains(l.id)).toList();
    if (op != 'paste' && (ids.isEmpty || nodes.length != ids.length)) {
      invalid('请选择有效图层');
    }
    for (final l in nodes) {
      if (ai &&
          (l.flag('aiLocked') ||
              l.locked ||
              limited && !current.selection.contains(l.id))) {
        invalid('图层受保护或不在允许选区中');
      }
      if (l.locked && op != 'patch') invalid('${l.name} 已锁定');
    }
    if ({'group', 'ungroup', 'delete', 'order', 'flow'}.contains(op)) {
      if (!setEquals(ids, f.expanded(ids))) invalid('请选中整组再操作');
    }
    switch (op) {
      case 'patch':
        for (final l in nodes) {
          patch(l, asMap(cmd['props']));
        }
      case 'move':
        for (final l in nodes) {
          patch(l, {
            'x': l.rect.left + number(cmd['dx'] ?? 0),
            'y': l.rect.top + number(cmd['dy'] ?? 0),
          });
        }
      case 'duplicate':
      case 'paste':
        final src = op == 'paste'
            ? asList(cmd['layers']).map((v) => Layer.parse(asMap(v))).toList()
            : nodes;
        if (src.isEmpty) invalid('没有可粘贴的组件');
        final remap = <String, String>{};
        final copiedIds = <String, String>{};
        final sourceFlows = op == 'paste'
            ? {
                if (cmd['flows'] != null)
                  for (final entry in asMap(cmd['flows']).entries)
                    entry.key: FlowLayout.parse(asMap(entry.value)),
              }
            : {...p.flows};
        final dx = number(cmd['dx'] ?? 16), dy = number(cmd['dy'] ?? 16);
        f.selection = {};
        for (final l in src) {
          final n = l.clone(fresh: true);
          copiedIds[l.id] = n.id;
          if (n.group != '') n.group = remap.putIfAbsent(n.group, uid);
          n.p['x'] = n.n('x') + dx;
          n.p['y'] = n.n('y') + dy;
          if (op == 'paste' &&
              n.p.containsKey('target') &&
              !f.doc.pages.any((p) => p.id == n.s('target'))) {
            n.p['target'] = '';
          }
          layers.add(n);
          dirty.add(n);
          f.selection.add(n.id);
        }
        for (final entry in sourceFlows.entries) {
          if (remap.containsKey(entry.key) &&
              entry.value.members.every(copiedIds.containsKey)) {
            p.flows[remap[entry.key]!] = entry.value.remap(copiedIds);
          }
        }
      case 'delete':
        for (final l in nodes) {
          p.flows.remove(l.group);
        }
        layers.removeWhere((l) => ids.contains(l.id));
        f.selection.removeAll(ids);
      case 'group':
      case 'ungroup':
        if (op == 'ungroup' &&
            nodes.length == 1 &&
            nodes.single.type == 'instance' &&
            nodes.single.group.isEmpty) {
          final inst = nodes.single;
          final resolved = resolveInstanceLayers(f.doc, inst);
          final origin = inst.rect.topLeft;
          final detached = <Layer>[];
          for (final slot in resolved) {
            final fresh = slot.clone(fresh: true);
            fresh.group = '';
            fresh.p['x'] = fresh.n('x') + origin.dx;
            fresh.p['y'] = fresh.n('y') + origin.dy;
            detached.add(fresh);
            dirty.add(fresh);
          }
          final idx = layers.indexOf(inst);
          layers.removeAt(idx);
          layers.insertAll(idx, detached);
          f.selection = detached.map((l) => l.id).toSet();
          break;
        }
        if (op == 'group' && nodes.length < 2) invalid('至少选择两项');
        if (ai && nodes.any((l) => p.flows.containsKey(l.group))) {
          invalid('请先提交解除自动布局的提案');
        }
        final group = op == 'group' ? uid() : '';
        for (final l in nodes) {
          p.flows.remove(l.group);
          l.group = group;
          dirty.add(l);
        }
      case 'detach':
        if (nodes.any((l) => l.type != 'instance')) {
          invalid('请选择有效的组件实例');
        }
        final nextSelection = <String>{};
        for (final inst in nodes) {
          final compId = inst.s('componentId');
          final def = f.doc.components[compId] ?? invalid('引用的组件不存在');
          final resolved = resolveInstanceLayers(f.doc, inst);
          final origin = inst.rect.topLeft;
          final idMap = <String, String>{};
          final groupMap = <String, String>{};
          final detached = <Layer>[];
          for (final slot in resolved) {
            final fresh = slot.clone(fresh: true);
            idMap[slot.id] = fresh.id;
            fresh.p['x'] = fresh.n('x') + origin.dx;
            fresh.p['y'] = fresh.n('y') + origin.dy;
            if (fresh.group != '') {
              fresh.group = groupMap.putIfAbsent(fresh.group, uid);
            }
            detached.add(fresh);
            dirty.add(fresh);
            nextSelection.add(fresh.id);
          }
          for (final entry in def.flows.entries) {
            final newGroup = groupMap[entry.key];
            if (newGroup != null &&
                entry.value.members.every(idMap.containsKey)) {
              p.flows[newGroup] = entry.value.remap(idMap);
            }
          }
          final idx = layers.indexOf(inst);
          p.flows.remove(inst.group);
          layers.removeAt(idx);
          layers.insertAll(idx, detached);
        }
        f.selection = nextSelection;
      case 'override':
        if (nodes.any((l) => l.type != 'instance')) {
          invalid('请选择有效的组件实例');
        }
        final action = str(cmd['action'] ?? 'set');
        if (action == 'set') {
          final slotId = str(cmd['slotId']);
          final changes = asMap(cmd['props']);
          if (ai && changes.containsKey('asset')) {
            invalid('AI 无权修改保护或图片源');
          }
          for (final l in nodes) {
            final currentOverrides = asMap(l.p['overrides']);
            final nextOverrides = <String, Object?>{
              for (final entry in currentOverrides.entries)
                entry.key: {...asMap(entry.value)},
            };
            final slotPatch = {
              if (nextOverrides[slotId] != null)
                ...asMap(nextOverrides[slotId]),
              ...changes,
            };
            nextOverrides[slotId] = slotPatch;
            l.p['overrides'] = nextOverrides;
            l.check();
            dirty.add(l);
          }
        } else if (action == 'reset') {
          for (final l in nodes) {
            if (cmd['slotId'] == null) {
              l.p['overrides'] = <String, Object?>{};
            } else {
              final slotId = str(cmd['slotId']);
              final currentOverrides = asMap(l.p['overrides']);
              final nextOverrides = <String, Object?>{
                for (final entry in currentOverrides.entries)
                  entry.key: {...asMap(entry.value)},
              };
              if (cmd['keys'] != null) {
                final slotPatch = nextOverrides[slotId] is Json
                    ? {...asMap(nextOverrides[slotId])}
                    : <String, Object?>{};
                for (final k in asList(cmd['keys']).map(str)) {
                  slotPatch.remove(k);
                }
                if (slotPatch.isEmpty) {
                  nextOverrides.remove(slotId);
                } else {
                  nextOverrides[slotId] = slotPatch;
                }
              } else {
                nextOverrides.remove(slotId);
              }
              l.p['overrides'] = nextOverrides;
            }
            l.check();
            dirty.add(l);
          }
        } else {
          invalid('未知覆盖操作');
        }
      case 'flow':
        final groupIds = nodes.map((l) => l.group).toSet();
        if (nodes.length < 2 || groupIds.length != 1) {
          invalid('请选择一个完整组合或多个独立图层');
        }
        final action = str(cmd['action']);
        var group = groupIds.single;
        if (action == 'detach') {
          if (group.isEmpty || !p.flows.containsKey(group)) {
            invalid('选区未启用自动布局');
          }
          p.flows.remove(group);
        } else if (action == 'set') {
          if (nodes.any((l) => l.flag('lockBounds'))) invalid('请先解除位置锁定');
          final previous = p.flows[group];
          final axis = str(cmd['axis'] ?? previous?.axis ?? 'row');
          final gap = number(cmd['gap'] ?? previous?.gap ?? 16);
          final cross = str(cmd['cross'] ?? previous?.cross ?? 'start');
          final order = cmd['members'] != null
              ? asList(cmd['members']).map(str).toList()
              : previous?.members ??
                    ([...nodes]..sort((a, b) {
                          final comp = axis == 'row'
                              ? a.rect.left.compareTo(b.rect.left)
                              : a.rect.top.compareTo(b.rect.top);
                          return comp == 0
                              ? layers.indexOf(a).compareTo(layers.indexOf(b))
                              : comp;
                        }))
                        .map((l) => l.id)
                        .toList();
          if (order.length != ids.length ||
              order.toSet().length != ids.length ||
              !ids.containsAll(order)) {
            invalid('自动布局顺序必须包含全部成员');
          }
          if (group.isEmpty) {
            group = uid();
            for (final l in nodes) {
              l.group = group;
              dirty.add(l);
            }
          }
          p.flows[group] = FlowLayout(
            axis: axis,
            gap: gap,
            cross: cross,
            members: order,
          );
        } else {
          invalid('未知自动布局操作');
        }
      case 'order':
        final dir = str(cmd['direction']);
        if (dir == 'above' || dir == 'below') {
          if (ai) invalid('拖动排序仅供本机编辑');
          final targetId = str(cmd['targetId']);
          if (ids.contains(targetId) || !layers.any((l) => l.id == targetId)) {
            invalid('目标图层无效');
          }
          final targetIds = f.expanded([targetId]);
          if (targetIds.any(ids.contains)) invalid('不能在同一组内排序');
          layers.removeWhere((l) => ids.contains(l.id));
          final index = dir == 'above'
              ? layers.lastIndexWhere((l) => targetIds.contains(l.id)) + 1
              : layers.indexWhere((l) => targetIds.contains(l.id));
          layers.insertAll(index, nodes);
        } else if (dir == 'front' || dir == 'back') {
          layers.removeWhere((l) => ids.contains(l.id));
          layers.insertAll(dir == 'front' ? layers.length : 0, nodes);
        } else {
          if (dir != 'up' && dir != 'down') invalid('层级方向无效');
          // Move each selected run by exactly one unselected layer.
          final up = dir == 'up';
          for (var k = 1; k < layers.length; k++) {
            final i = up ? layers.length - 1 - k : k;
            final j = i + (up ? 1 : -1);
            if (ids.contains(layers[i].id) && !ids.contains(layers[j].id)) {
              final tmp = layers[i];
              layers[i] = layers[j];
              layers[j] = tmp;
            }
          }
        }
      case 'align':
        final byId = {for (final l in nodes) l.id: l};
        final destinations = arrange(
          [for (final id in ids) byId[id]!],
          p.size,
          cmd,
          flows: p.flows,
        );
        for (final entry in destinations.entries) {
          final l = byId[entry.key]!;
          if (l.rect != entry.value) patch(l, geometry(entry.value));
        }
      default:
        invalid('未知指令 $op');
    }
  }

  List<String> issues() {
    final items = page.layers.where((l) => !l.hidden).toList();
    final area = Offset.zero & page.size;
    final warnings = <String>[];
    for (final (i, l) in items.indexed) {
      final rect = l.rect;
      if (!area.contains(rect.topLeft) ||
          rect.right > page.width ||
          rect.bottom > page.height) {
        warnings.add('${l.name} 超出画布');
      }
      if ({'panel', 'card', 'divider'}.contains(l.type)) continue;
      if (l.type == 'text' && l.n('font') * 1.1 > rect.height) {
        warnings.add('${l.name} 文字高度不足');
      }
      for (final other in items.take(i)) {
        if ({'panel', 'card', 'divider'}.contains(other.type) ||
            l.group != '' && l.group == other.group) {
          continue;
        }
        if (rect.overlaps(other.rect)) {
          warnings.add('${l.name} 与 ${other.name} 重叠');
        }
        if (warnings.length >= 80) return warnings;
      }
    }
    return warnings;
  }

  String exportDart() {
    // Keep the layout legible and exempt from Dart interpolation.
    final data = const JsonEncoder.withIndent('  ')
        .convert(visible.doc.toJson())
        .replaceAll("'", r'\u0027');
    return """// Generated by Aether Studio. Dependencies: flutter and aether_designer.
import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:aether_designer/aether_designer.dart';

final studioDesign = Design.parse(jsonDecode(r'''
$data
'''));

class StudioPage extends StatelessWidget {
  const StudioPage({super.key, this.onAction, this.responsive = false});
  final bool responsive;
  final ValueChanged<String>? onAction;
  @override
  Widget build(BuildContext context) => DesignPlayer(
    design: studioDesign, initialPage: '${page.id}', onAction: onAction, responsive: responsive,
  );
}
""";
  }
}
