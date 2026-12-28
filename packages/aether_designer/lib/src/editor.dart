import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';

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
    if (setEquals(values, current.selection)) return;
    current.selection = values;
    signal();
  }

  void switchPage(String id) {
    _idle();
    if (!current.doc.pages.any((p) => p.id == id)) invalid('页面不存在');
    current.pageId = id;
    current.selection = {};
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

  void _commit(Frame next) {
    past.add(current);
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

  void apply(
    List<Json> commands, {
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
    for (final cmd in commands) {
      _execute(f, cmd, ai);
    }
    f.doc.check();
    if (ai && reviewAI) {
      pending = f;
      before = false;
      signal();
    } else {
      _commit(f);
    }
  }

  void _execute(Frame f, Json cmd, bool ai) {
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
                !sharedKeys.contains(k) &&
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
      l.check();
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
          if (action == 'duplicate') next.name = '${p.name} 副本';
          if (cmd['name'] != null) next.name = caption(cmd['name']);
          pages.insert(pages.indexOf(p) + 1, next);
          f.pageId = next.id;
          f.selection = {};
        case 'rename':
          p.name = caption(cmd['name']);
        case 'move':
          final index = number(cmd['index']).toInt().clamp(0, pages.length - 1);
          pages.remove(p);
          pages.insert(index, p);
        case 'delete':
          if (pages.length == 1) invalid('至少保留一页');
          if (layers.any((l) => l.locked)) invalid('请先解锁本页图层');
          pages.remove(p);
          for (final other in pages) {
            for (final l in other.layers) {
              if (l.p['target'] == p.id) patch(l, {'target': ''});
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
    if (op == 'group' || op == 'ungroup' || op == 'delete' || op == 'order') {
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
        final remap = <String, String>{};
        f.selection = {};
        for (final l in src) {
          final n = l.clone(fresh: true);
          if (n.group != '') n.group = remap.putIfAbsent(n.group, uid);
          n.p['x'] = n.n('x') + 16;
          n.p['y'] = n.n('y') + 16;
          layers.add(n);
          f.selection.add(n.id);
        }
      case 'delete':
        layers.removeWhere((l) => ids.contains(l.id));
        f.selection.removeAll(ids);
      case 'group':
      case 'ungroup':
        if (op == 'group' && nodes.length < 2) invalid('至少选择两项');
        final group = op == 'group' ? uid() : '';
        for (final l in nodes) {
          l.group = group;
        }
      case 'order':
        final dir = str(cmd['direction']);
        if (!['front', 'back', 'up', 'down'].contains(dir)) invalid('层级方向无效');
        final first = layers.indexOf(nodes.first);
        layers.removeWhere(nodes.contains);
        final index = switch (dir) {
          'front' => layers.length,
          'back' => 0,
          'up' => first + 1,
          _ => first - 1,
        };
        layers.insertAll(index.clamp(0, layers.length), nodes);
      case 'align':
        final mode = str(cmd['mode']);
        // Treat each group as a rigid unit when aligning or distributing it.
        final grouped = <String, List<Layer>>{};
        for (final l in nodes) {
          final id = l.group.isEmpty ? 'layer:${l.id}' : 'group:${l.group}';
          (grouped[id] ??= []).add(l);
        }
        final units = grouped.values
            .map((members) => (rect: bounds(members), members: members))
            .toList();
        final box = units.length == 1 ? Offset.zero & p.size : bounds(nodes);
        void shift(List<Layer> members, Offset by) {
          for (final l in members) {
            patch(l, {'x': l.rect.left + by.dx, 'y': l.rect.top + by.dy});
          }
        }
        if (mode == 'spaceX' || mode == 'spaceY') {
          if (units.length < 3) invalid('等距排列需要至少三个独立对象');
          final horizontal = mode == 'spaceX';
          double start(Rect r) => horizontal ? r.left : r.top;
          double extent(Rect r) => horizontal ? r.width : r.height;
          units.sort((a, b) => start(a.rect).compareTo(start(b.rect)));
          final span = units.fold(0.0, (sum, n) => sum + extent(n.rect));
          final gap = (extent(box) - span) / (units.length - 1);
          double pos = start(box);
          for (final u in units) {
            final delta = pos - start(u.rect);
            shift(u.members, horizontal ? Offset(delta, 0) : Offset(0, delta));
            pos += extent(u.rect) + gap;
          }
        } else {
          for (final u in units) {
            final r = u.rect;
            shift(u.members, switch (mode) {
              'left' => Offset(box.left - r.left, 0),
              'centerX' => Offset(box.center.dx - r.center.dx, 0),
              'right' => Offset(box.right - r.right, 0),
              'top' => Offset(0, box.top - r.top),
              'centerY' => Offset(0, box.center.dy - r.center.dy),
              'bottom' => Offset(0, box.bottom - r.bottom),
              _ => invalid('未知对齐方式'),
            });
          }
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
