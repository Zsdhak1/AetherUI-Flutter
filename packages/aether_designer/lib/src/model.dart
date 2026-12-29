import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/surface_lab.dart';

typedef Json = Map<String, Object?>;
typedef Spec = ({
  String title,
  AetherIcons icon,
  double w,
  double h,
  Json props,
});
const catalog = <String, Spec>{
  'text': (
    title: '文本',
    icon: AetherIcons.formatSize,
    w: 200,
    h: 40,
    props: {
      'text': '双击修改文字',
      'font': 22,
      'bold': false,
      'italic': false,
      'underline': false,
      'tracking': 0,
      'lineHeight': 1.18,
      'align': 'left',
      'color': '',
    },
  ),
  'panel': (
    title: '矩形',
    icon: AetherIcons.dashboard,
    w: 260,
    h: 156,
    props: {
      'color': '#E4EAF4',
      'radius': 20,
      'border': false,
      'stroke': '',
      'strokeWidth': 1,
    },
  ),
  'ellipse': (
    title: '椭圆',
    icon: AetherIcons.radioButtonChecked,
    w: 92,
    h: 92,
    props: {
      'color': '#526DE8',
      'border': false,
      'stroke': '',
      'strokeWidth': 1,
    },
  ),
  'iconButton': (
    title: '图标按钮',
    icon: AetherIcons.touchApp,
    w: 48,
    h: 48,
    props: {
      'icon': 'settings',
      'variant': 'tonal',
      'tone': 'primary',
      'enabled': true,
      'circular': true,
      'target': '',
    },
  ),
  'fab': (
    title: '悬浮按钮',
    icon: AetherIcons.addBox,
    w: 64,
    h: 64,
    props: {'icon': 'add', 'tone': 'primary', 'enabled': true, 'target': ''},
  ),
  'combo': (
    title: '下拉选择',
    icon: AetherIcons.arrowDropDown,
    w: 228,
    h: 48,
    props: {
      'text': '手动|辅助|自动',
      'index': 0,
      'enabled': true,
      'searchable': true,
    },
  ),
  'number': (
    title: '数值框',
    icon: AetherIcons.unfoldMore,
    w: 168,
    h: 48,
    props: {'amount': 16, 'enabled': true},
  ),
  'textarea': (
    title: '多行输入',
    icon: AetherIcons.article,
    w: 300,
    h: 132,
    props: {'text': '填写说明', 'enabled': true},
  ),
  'ring': (
    title: '环形进度',
    icon: AetherIcons.history,
    w: 88,
    h: 88,
    props: {'value': .72, 'color': '', 'thickness': 6, 'percentage': true},
  ),
  'alert': (
    title: '行内提示',
    icon: AetherIcons.info,
    w: 330,
    h: 68,
    props: {'text': '连接就绪', 'status': 'success'},
  ),
  'skeleton': (
    title: '骨架占位',
    icon: AetherIcons.viewList,
    w: 200,
    h: 22,
    props: {'active': false},
  ),
  'icon': (
    title: '图标',
    icon: AetherIcons.star,
    w: 44,
    h: 44,
    props: {'icon': 'bolt', 'color': ''},
  ),
  'image': (
    title: '图片',
    icon: AetherIcons.image,
    w: 240,
    h: 160,
    props: {'asset': '', 'fit': 'contain'},
  ),
  'divider': (
    title: '分割线',
    icon: AetherIcons.remove,
    w: 240,
    h: 12,
    props: {'axis': 'horizontal'},
  ),
  'card': (
    title: '卡片',
    icon: AetherIcons.viewList,
    w: 280,
    h: 166,
    props: {'variant': 'filled', 'radius': 18},
  ),
  'button': (
    title: '按钮',
    icon: AetherIcons.touchApp,
    w: 144,
    h: 48,
    props: {
      'text': '确认',
      'tone': 'primary',
      'variant': 'filled',
      'pill': true,
      'icon': '',
      'enabled': true,
      'target': '',
    },
  ),
  'switch': (
    title: '开关',
    icon: AetherIcons.toggleOn,
    w: 148,
    h: 44,
    props: {'text': '开启', 'checked': true, 'tone': 'primary', 'enabled': true},
  ),
  'check': (
    title: '复选框',
    icon: AetherIcons.checkBox,
    w: 152,
    h: 44,
    props: {'text': '已选择', 'checked': true, 'tone': 'primary', 'enabled': true},
  ),
  'slider': (
    title: '滑块',
    icon: AetherIcons.sliders,
    w: 232,
    h: 48,
    props: {'value': .6, 'tone': 'primary', 'enabled': true},
  ),
  'input': (
    title: '输入框',
    icon: AetherIcons.keyboard,
    w: 240,
    h: 52,
    props: {'text': '请输入内容', 'enabled': true},
  ),
  'segments': (
    title: '分段选择',
    icon: AetherIcons.splitscreen,
    w: 288,
    h: 48,
    props: {'text': '概览|详情|记录', 'index': 0},
  ),
  'progress': (
    title: '进度条',
    icon: AetherIcons.densityMedium,
    w: 224,
    h: 20,
    props: {'value': .65, 'tone': 'primary', 'thickness': 8},
  ),
  'badge': (
    title: '徽章',
    icon: AetherIcons.notifications,
    w: 72,
    h: 30,
    props: {'text': '12', 'tone': 'danger'},
  ),
  'tag': (
    title: '标签',
    icon: AetherIcons.tag,
    w: 110,
    h: 40,
    props: {'text': '在线', 'tone': 'success', 'dot': true},
  ),
  'instance': (
    title: '组件实例',
    icon: AetherIcons.layers,
    w: 240,
    h: 140,
    props: {'componentId': '', 'overrides': <String, Object?>{}},
  ),
};

const overrideDeniedKeys = <String>{
  ...boundsKeys,
  ...protections,
  'componentId',
  'overrides',
};

const boundsKeys = {'x', 'y', 'w', 'h', 'anchorX', 'anchorY'};
const _rectKeys = {'x', 'y', 'w', 'h'};
const protections = {'locked', 'aiLocked', 'lockBounds', 'lockStyle'};
const sharedKeys = {'name', 'hidden', 'opacity', ...boundsKeys, ...protections};
const anchors = ['start', 'center', 'end', 'stretch'];
final _iconChoices = List<String>.unmodifiable(
  AetherIcons.values.map((i) => i.name),
);
final _buttonIconChoices = List<String>.unmodifiable(['', ..._iconChoices]);
final _statusChoices = List<String>.unmodifiable(
  AetherFeedbackTone.values.map((t) => t.name),
);
final _iconButtonVariantChoices = List<String>.unmodifiable(
  AetherIconButtonVariant.values.map((v) => v.name),
);
final _cardVariantChoices = List<String>.unmodifiable(
  AetherCardVariant.values.map((i) => i.name),
);
final _buttonVariantChoices = List<String>.unmodifiable(
  AetherButtonVariant.values.map((i) => i.name),
);
final _toneChoices = List<String>.unmodifiable(
  AetherTone.values.map((i) => i.name),
);
const _alignChoices = <String>['left', 'center', 'right'];
const _axisChoices = <String>['horizontal', 'vertical'];
const _fitChoices = <String>['contain', 'cover', 'fill'];
const _emptyChoices = <String>[];

final _iconChoiceSet = Set<String>.unmodifiable(_iconChoices);
final _buttonIconChoiceSet = Set<String>.unmodifiable(_buttonIconChoices);
final _statusChoiceSet = Set<String>.unmodifiable(_statusChoices);
final _iconButtonVariantChoiceSet = Set<String>.unmodifiable(
  _iconButtonVariantChoices,
);
final _cardVariantChoiceSet = Set<String>.unmodifiable(_cardVariantChoices);
final _buttonVariantChoiceSet = Set<String>.unmodifiable(_buttonVariantChoices);
final _toneChoiceSet = Set<String>.unmodifiable(_toneChoices);
const _alignChoiceSet = <String>{..._alignChoices};
const _axisChoiceSet = <String>{..._axisChoices};
const _anchorChoiceSet = <String>{...anchors};
const _fitChoiceSet = <String>{..._fitChoices};
const _emptyChoiceSet = <String>{};

List<String> choices(String key, String type) => switch (key) {
  'icon' => type == 'button' ? _buttonIconChoices : _iconChoices,
  'status' => _statusChoices,
  'variant' when type == 'iconButton' => _iconButtonVariantChoices,
  'variant' => type == 'card' ? _cardVariantChoices : _buttonVariantChoices,
  'tone' => _toneChoices,
  'align' => _alignChoices,
  'axis' => _axisChoices,
  'anchorX' || 'anchorY' => anchors,
  'fit' => _fitChoices,
  _ => _emptyChoices,
};

Set<String> _choiceSet(String key, String type) => switch (key) {
  'icon' => type == 'button' ? _buttonIconChoiceSet : _iconChoiceSet,
  'status' => _statusChoiceSet,
  'variant' when type == 'iconButton' => _iconButtonVariantChoiceSet,
  'variant' => type == 'card' ? _cardVariantChoiceSet : _buttonVariantChoiceSet,
  'tone' => _toneChoiceSet,
  'align' => _alignChoiceSet,
  'axis' => _axisChoiceSet,
  'anchorX' || 'anchorY' => _anchorChoiceSet,
  'fit' => _fitChoiceSet,
  _ => _emptyChoiceSet,
};

Never invalid(String message) => throw FormatException(message);
String uid() => List.generate(
  12,
  (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();
final _random = math.Random.secure();
Json asMap(Object? o) => o is Json ? o : invalid('需要对象');
List<Object?> asList(Object? o) => o is List<Object?> ? o : invalid('需要数组');
String str(Object? o) => o is String ? o : invalid('需要字符串');
double number(Object? o) =>
    o is num && o.isFinite ? o.toDouble() : invalid('需要有限数字');
String caption(Object? o) {
  final name = str(o).trim();
  if (name.isEmpty || name.length > 100) invalid('名称需为 1–100 字');
  return name;
}

final _colorRegExp = RegExp(r'^#[0-9A-Fa-f]{6}$');
final _idRegExp = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
final _base64Table = Uint8List(128)
  ..fillRange(0x41, 0x5B, 1) // A-Z
  ..fillRange(0x61, 0x7B, 1) // a-z
  ..fillRange(0x30, 0x3A, 1) // 0-9
  ..[0x2B] = 1
  ..[0x2F] = 1;

// Match the original [A-Za-z0-9+/]+={0,2} without a length-dependent stack.
// Documents historically allow lengths that are not multiples of four.
bool _isValidBase64(String value) {
  var end = value.length;
  if (value.endsWith('==')) {
    end -= 2;
  } else if (value.endsWith('=')) {
    end--;
  }
  if (end == 0) return false;
  final table = _base64Table;
  for (var i = 0; i < end; i++) {
    final c = value.codeUnitAt(i);
    if (c >= table.length || table[c] == 0) return false;
  }
  return true;
}

const colorTokenPrefix = 'token:';
final colorTokenRoles = List<String>.unmodifiable(
  AetherThemeData().colors.roles.keys,
);
final _colorTokenRoleSet = Set<String>.unmodifiable(colorTokenRoles);
final _variantChoiceSet = Set<String>.unmodifiable(
  DynamicSchemeVariant.values.map((v) => v.name),
);
final _densityChoiceSet = Set<String>.unmodifiable(
  AetherDensity.values.map((d) => d.name),
);
final _surfacePresetChoiceSet = Set<String>.unmodifiable([
  'none',
  ...AetherSurfacePreset.values.map((p) => p.name),
]);
final _backlightModeChoiceSet = Set<String>.unmodifiable(
  AetherBacklightMode.values.map((m) => m.name),
);

bool isHexColor(String v) => _colorRegExp.hasMatch(v);
bool isColorToken(String v) =>
    v.startsWith(colorTokenPrefix) &&
    _colorTokenRoleSet.contains(v.substring(colorTokenPrefix.length));
String? colorTokenRole(String v) =>
    isColorToken(v) ? v.substring(colorTokenPrefix.length) : null;
bool isColor(String v) => isHexColor(v) || isColorToken(v);
Color colorOf(String hex) =>
    Color(0xff000000 | int.parse(hex.substring(1), radix: 16));
Color resolveColor(String value, AetherColorPalette palette) {
  final role = colorTokenRole(value);
  if (role != null) return palette.roles[role]!;
  return colorOf(value);
}

Json _cloneOverrides(Object? raw) {
  final map = asMap(raw);
  return {
    for (final entry in map.entries) entry.key: {...asMap(entry.value)},
  };
}

String _id(Object? o) {
  final id = str(o);
  if (!_idRegExp.hasMatch(id)) invalid('ID 格式不正确');
  return id;
}

class Layer {
  Layer(this.type, {String? id, this.group = '', Json props = const {}})
    : id = id ?? uid() {
    final spec = catalog[type] ?? invalid('不支持的组件 $type');
    p = {
      'name': spec.title,
      'x': 0.0,
      'y': 0.0,
      'w': spec.w,
      'h': spec.h,
      'hidden': false,
      'opacity': 1.0,
      for (final k in protections) k: false,
      'anchorX': 'start',
      'anchorY': 'start',
      ...spec.props,
      ...props,
    };
    if (type == 'instance') {
      p['overrides'] = _cloneOverrides(p['overrides'] ?? <String, Object?>{});
    }
    check();
  }
  Layer._clone(
    this.type,
    this._validatedAsset, {
    required this.id,
    required this.group,
    required Json props,
  }) : p = {
         ...props,
         if (type == 'instance')
           'overrides': _cloneOverrides(
             props['overrides'] ?? <String, Object?>{},
           ),
       };
  final String id, type;
  String group;
  late final Json p;
  String? _validatedAsset;
  String get name => p['name']! as String;
  bool flag(String k) => p[k] == true;
  bool get locked => flag('locked');
  bool get hidden => flag('hidden');
  double n(String k) => number(p[k]);
  String s(String k) => str(p[k]);
  Rect get rect => Rect.fromLTWH(n('x'), n('y'), n('w'), n('h'));
  Json toJson() => {
    'id': id,
    'type': type,
    if (group != '') 'group': group,
    'props': p,
  };
  factory Layer.parse(Json j) => Layer(
    str(j['type']),
    id: _id(j['id']),
    group: j.containsKey('group') ? _id(j['group']) : '',
    props: asMap(j['props']),
  );
  Layer clone({bool fresh = false}) => Layer._clone(
    type,
    _validatedAsset,
    id: fresh ? uid() : id,
    group: group,
    props: p,
  );
  void check() {
    final spec = catalog[type]!;
    for (final k in p.keys) {
      if (!sharedKeys.contains(k) && !spec.props.containsKey(k)) {
        invalid('$type 没有 $k 属性');
      }
      final v = p[k];
      if (k == 'overrides' && type == 'instance') {
        final overrides = asMap(v);
        for (final entry in overrides.entries) {
          _id(entry.key);
          final patch = asMap(entry.value);
          for (final propKey in patch.keys) {
            if (overrideDeniedKeys.contains(propKey)) {
              invalid('组件覆盖不允许修改 $propKey');
            }
          }
        }
      } else if (protections.contains(k) ||
          k == 'hidden' ||
          spec.props[k] is bool) {
        if (v is! bool) invalid('$k 必须是布尔值');
      } else if (_rectKeys.contains(k) ||
          k == 'opacity' ||
          spec.props[k] is num) {
        final value = number(v);
        final (lo, hi) = switch (k) {
          'w' || 'h' => (4, 8192),
          'font' => (8, 256),
          'value' || 'opacity' => (0, 1),
          'tracking' => (-2, 24),
          'lineHeight' => (0.8, 3),
          'strokeWidth' => (.5, 32),
          'amount' => (-99999, 99999),
          'radius' => (0, 500),
          'thickness' => (1, 128),
          'index' => (0, 7),
          _ => (-16384, 16384),
        };
        if (value < lo ||
            value > hi ||
            (k == 'index' || k == 'amount') && v is! int) {
          invalid('$k 超出范围 $lo – $hi');
        }
      } else {
        final value = str(v);
        if (k == 'name') caption(value);
        if (k == 'componentId' && value.isNotEmpty) _id(value);
        if ((k == 'color' || k == 'stroke') &&
            !(value.isEmpty &&
                (k == 'stroke' || (type != 'panel' && type != 'ellipse'))) &&
            !isColor(value)) {
          invalid('颜色格式 #RRGGBB');
        }
        if (k != 'asset' && value.length > 2000) invalid('文字过长');
        final options = _choiceSet(k, type);
        if (options.isNotEmpty && !options.contains(value)) invalid('$k 值不支持');
        if (k == 'asset') {
          if (value.isEmpty) {
            _validatedAsset = null;
          } else if (!identical(value, _validatedAsset)) {
            if (value.length > 8000000 || !_isValidBase64(value)) {
              invalid('图片数据不正确');
            }
            _validatedAsset = value;
          }
        }
      }
    }
    if (type == 'segments' || type == 'combo') {
      final items = s('text').split('|');
      if (items.length < 2 ||
          items.length > 8 ||
          items.any((v) => v.trim().isEmpty) ||
          n('index') >= items.length) {
        invalid('分段需用 | 分隔 2–8 项，并检查选中项');
      }
    }
  }
}

Json geometry(Rect r) => {'x': r.left, 'y': r.top, 'w': r.width, 'h': r.height};
Rect bounds(Iterable<Layer> layers) =>
    layers.map((e) => e.rect).reduce((a, b) => a.expandToInclude(b));
Rect anchored(Layer l, Size delta) {
  final r = l.rect;
  double move(String k, double v) => switch (l.s(k)) {
    'center' => v / 2,
    'end' => v,
    _ => 0,
  };
  return Rect.fromLTWH(
    r.left + move('anchorX', delta.width),
    r.top + move('anchorY', delta.height),
    math.max(4, r.width + (l.s('anchorX') == 'stretch' ? delta.width : 0)),
    math.max(4, r.height + (l.s('anchorY') == 'stretch' ? delta.height : 0)),
  );
}

/// Persistent, single-level automatic layout for one existing layer group.
/// Member order is explicit and independent from paint/z order.
class FlowLayout {
  FlowLayout({
    required this.axis,
    required this.gap,
    required this.cross,
    required Iterable<String> members,
  }) : members = List.unmodifiable(members) {
    if (!{'row', 'column'}.contains(axis) ||
        !{'start', 'center', 'end'}.contains(cross) ||
        !gap.isFinite ||
        gap < 0 ||
        gap > 4096 ||
        this.members.length < 2 ||
        this.members.toSet().length != this.members.length) {
      invalid('自动布局配置无效');
    }
  }
  final String axis, cross;
  final double gap;
  final List<String> members;
  Json toJson() => {
    'axis': axis,
    'gap': gap,
    'cross': cross,
    'members': members,
  };
  factory FlowLayout.parse(Json data) => FlowLayout(
    axis: str(data['axis']),
    gap: number(data['gap']),
    cross: str(data['cross']),
    members: asList(data['members']).map(_id),
  );
  FlowLayout remap(Map<String, String> ids) => FlowLayout(
    axis: axis,
    gap: gap,
    cross: cross,
    members: members.map((id) => ids[id] ?? invalid('自动布局成员丢失')),
  );
}

class Sheet {
  Sheet(
    this.name, {
    String? id,
    this.width = 1280,
    this.height = 720,
    this.background = '',
    List<Layer>? layers,
    Map<String, FlowLayout>? flows,
  }) : id = id ?? uid(),
       layers = layers ?? [],
       flows = flows ?? {};
  final String id;
  String name, background;
  double width, height;
  Size get size => Size(width, height);
  final List<Layer> layers;
  final Map<String, FlowLayout> flows;
  Json toJson() => {
    'id': id,
    'name': name,
    'width': width,
    'height': height,
    'background': background,
    'layers': [for (final l in layers) l.toJson()],
    if (flows.isNotEmpty)
      'flows': {
        for (final entry in flows.entries) entry.key: entry.value.toJson(),
      },
  };
  factory Sheet.parse(Json j) => Sheet(
    caption(j['name']),
    id: _id(j['id']),
    width: number(j['width']),
    height: number(j['height']),
    background: str(j['background']),
    layers: [for (final l in asList(j['layers'])) Layer.parse(asMap(l))],
    flows: {
      if (j['flows'] != null)
        for (final entry in asMap(j['flows']).entries)
          _id(entry.key): FlowLayout.parse(asMap(entry.value)),
    },
  );
  Sheet clone({bool fresh = false}) {
    final copy = Sheet(
      name,
      id: fresh ? null : id,
      width: width,
      height: height,
      background: background,
      layers: [for (final l in layers) l.clone(fresh: fresh)],
      flows: fresh ? {} : {...flows},
    );
    if (fresh) {
      final groups = <String, String>{};
      final ids = <String, String>{};
      for (final (i, l) in copy.layers.indexed) {
        ids[layers[i].id] = l.id;
        if (l.group != '') l.group = groups.putIfAbsent(l.group, uid);
        if (l.p['target'] == id) l.p['target'] = copy.id;
      }
      for (final entry in flows.entries) {
        copy.flows[groups[entry.key]!] = entry.value.remap(ids);
      }
    }
    return copy;
  }
}

/// Reusable component definition stored in [Design.components].
/// Slot layers are stored in local coordinates relative to (0, 0).
class ComponentDef {
  ComponentDef(
    this.name, {
    String? id,
    required this.width,
    required this.height,
    List<Layer>? layers,
    Map<String, FlowLayout>? flows,
  }) : id = id ?? uid(),
       layers = layers ?? [],
       flows = flows ?? {};
  final String id;
  String name;
  double width, height;
  Size get size => Size(width, height);
  final List<Layer> layers;
  final Map<String, FlowLayout> flows;

  Json toJson() => {
    'id': id,
    'name': name,
    'width': width,
    'height': height,
    'layers': [for (final l in layers) l.toJson()],
    if (flows.isNotEmpty)
      'flows': {
        for (final entry in flows.entries) entry.key: entry.value.toJson(),
      },
  };

  factory ComponentDef.parse(Json j) => ComponentDef(
    caption(j['name']),
    id: _id(j['id']),
    width: number(j['width']),
    height: number(j['height']),
    layers: [for (final l in asList(j['layers'])) Layer.parse(asMap(l))],
    flows: {
      if (j['flows'] != null)
        for (final entry in asMap(j['flows']).entries)
          _id(entry.key): FlowLayout.parse(asMap(entry.value)),
    },
  );

  ComponentDef clone({bool fresh = false}) {
    final copy = ComponentDef(
      name,
      id: fresh ? null : id,
      width: width,
      height: height,
      layers: [for (final l in layers) l.clone(fresh: fresh)],
      flows: fresh ? {} : {...flows},
    );
    if (fresh) {
      final groups = <String, String>{};
      final ids = <String, String>{};
      for (final (i, l) in copy.layers.indexed) {
        ids[layers[i].id] = l.id;
        if (l.group != '') l.group = groups.putIfAbsent(l.group, uid);
      }
      for (final entry in flows.entries) {
        copy.flows[groups[entry.key]!] = entry.value.remap(ids);
      }
    }
    return copy;
  }

  void check({Set<Layer>? dirty}) {
    _id(id);
    caption(name);
    if (!width.isFinite ||
        !height.isFinite ||
        width < 4 ||
        height < 4 ||
        width > 8192 ||
        height > 8192) {
      invalid('组件尺寸无效 (4×4 至 8192×8192)');
    }
    if (layers.isEmpty || layers.length > 200) {
      invalid('组件图层数量需为 1–200');
    }
    final slotIds = <String>{};
    for (final l in layers) {
      if (!slotIds.add(l.id)) invalid('组件插槽 ID 重复');
      if (dirty == null || dirty.contains(l)) l.check();
    }
    for (final entry in flows.entries) {
      final group = entry.key;
      final actual = layers
          .where((l) => l.group == group)
          .map((l) => l.id)
          .toSet();
      if (group.isEmpty ||
          actual.length != entry.value.members.length ||
          !actual.containsAll(entry.value.members)) {
        invalid('自动布局成员与组合不一致');
      }
    }
  }
}

class Design {
  Design({
    this.dark = false,
    this.seed = '#315EE8',
    this.variant = 'tonalSpot',
    this.contrastLevel = 0.0,
    this.density = 'standard',
    this.surfacePreset = 'none',
    this.backlightMode = 'off',
    this.backlightTone = 'primary',
    this.backlightIntensity = 0.85,
    Map<String, ComponentDef>? components,
    List<Sheet>? pages,
  }) : components = components ?? {},
       pages = pages ?? [Sheet('页面 1')];
  final List<Sheet> pages;
  final Map<String, ComponentDef> components;
  bool dark;
  String seed;
  String variant;
  double contrastLevel;
  String density;
  String surfacePreset;
  String backlightMode;
  String backlightTone;
  double backlightIntensity;

  Json toJson() => {
    'version': 2,
    'dark': dark,
    'seed': seed,
    'variant': variant,
    'contrastLevel': contrastLevel,
    'density': density,
    'surfacePreset': surfacePreset,
    'backlightMode': backlightMode,
    'backlightTone': backlightTone,
    'backlightIntensity': backlightIntensity,
    if (components.isNotEmpty)
      'components': {
        for (final entry in components.entries) entry.key: entry.value.toJson(),
      },
    'pages': [for (final p in pages) p.toJson()],
  };

  Design clone() => Design(
    seed: seed,
    dark: dark,
    variant: variant,
    contrastLevel: contrastLevel,
    density: density,
    surfacePreset: surfacePreset,
    backlightMode: backlightMode,
    backlightTone: backlightTone,
    backlightIntensity: backlightIntensity,
    components: {
      for (final entry in components.entries) entry.key: entry.value.clone(),
    },
    pages: [for (final p in pages) p.clone()],
  );

  factory Design.parse(Object? data) {
    final j = asMap(data);
    final version = j['version'];
    if ((version != 1 && version != 2) || j['dark'] is! bool) {
      invalid('无法识别的 .aether 文档');
    }
    final parsedComponents = <String, ComponentDef>{};
    if (j['components'] != null) {
      for (final entry in asMap(j['components']).entries) {
        final key = _id(entry.key);
        final def = ComponentDef.parse(asMap(entry.value));
        if (def.id != key) invalid('组件 ID 不一致');
        parsedComponents[key] = def;
      }
    }
    return Design(
      seed: str(j['seed']),
      dark: j['dark'] == true,
      variant: j['variant'] == null ? 'tonalSpot' : str(j['variant']),
      contrastLevel: j['contrastLevel'] == null
          ? 0.0
          : number(j['contrastLevel']),
      density: j['density'] == null ? 'standard' : str(j['density']),
      surfacePreset: j['surfacePreset'] == null
          ? 'none'
          : str(j['surfacePreset']),
      backlightMode: j['backlightMode'] == null
          ? 'off'
          : str(j['backlightMode']),
      backlightTone: j['backlightTone'] == null
          ? 'primary'
          : str(j['backlightTone']),
      backlightIntensity: j['backlightIntensity'] == null
          ? 0.85
          : number(j['backlightIntensity']),
      components: parsedComponents,
      pages: [for (final p in asList(j['pages'])) Sheet.parse(asMap(p))],
    )..check();
  }

  /// Only skip local checks for layers known to be valid. [dirty] must
  /// contain instances from this design, not from a previous frame.
  /// Page, flow, ID, target and size constraints always apply.
  void check({Set<Layer>? dirty}) {
    if (!isHexColor(seed) ||
        !_variantChoiceSet.contains(variant) ||
        !contrastLevel.isFinite ||
        contrastLevel < 0.0 ||
        contrastLevel > 1.0 ||
        !_densityChoiceSet.contains(density) ||
        !_surfacePresetChoiceSet.contains(surfacePreset) ||
        !_backlightModeChoiceSet.contains(backlightMode) ||
        !_toneChoiceSet.contains(backlightTone) ||
        !backlightIntensity.isFinite ||
        backlightIntensity < 0.0 ||
        backlightIntensity > 1.0 ||
        pages.isEmpty ||
        pages.length > 100) {
      invalid('主题或页面数量无效');
    }
    if (components.length > 200) invalid('组件数量过多');
    final pageIds = <String>{for (final p in pages) p.id};
    final ids = <String>{};
    var total = 0, assets = 0;

    void checkInstance(Layer l) {
      final compId = l.s('componentId');
      final overrides = asMap(l.p['overrides']);
      if (compId.isEmpty) {
        if (overrides.isNotEmpty) invalid('组件覆盖目标不存在');
        return;
      }
      final def = components[compId];
      if (def == null) invalid('引用的组件不存在');
      if (overrides.isEmpty) return;
      final slotsById = {for (final s in def.layers) s.id: s};
      for (final entry in overrides.entries) {
        final slot = slotsById[entry.key];
        if (slot == null) invalid('组件覆盖目标不存在');
        final patch = asMap(entry.value);
        if (patch.isEmpty) continue;
        final merged = slot.clone();
        merged.p.addAll(patch);
        merged.check();
        if (patch.containsKey('asset') && merged.type == 'image') {
          assets += merged.s('asset').length;
        }
        if (patch.containsKey('target') && merged.p.containsKey('target')) {
          final target = merged.s('target');
          if (target != '' && !pageIds.contains(target)) {
            invalid('跳转目标不存在');
          }
        }
      }
    }

    if (components.isNotEmpty) {
      for (final entry in components.entries) {
        final def = entry.value;
        if (entry.key != def.id) invalid('组件 ID 不一致');
        def.check(dirty: dirty);
        for (final slot in def.layers) {
          if (slot.type == 'image') assets += slot.s('asset').length;
          if (slot.p.containsKey('target')) {
            final target = slot.s('target');
            if (target != '' && !pageIds.contains(target)) {
              invalid('跳转目标不存在');
            }
          }
          total++;
        }
      }
      // Acyclic component reference check and max nesting depth check.
      final visiting = <String>{};
      final maxDepthMemo = <String, int>{};
      int dfs(String compId) {
        if (visiting.contains(compId)) invalid('检测到循环组件引用');
        final cached = maxDepthMemo[compId];
        if (cached != null) return cached;
        visiting.add(compId);
        var depth = 1;
        final def = components[compId]!;
        for (final slot in def.layers) {
          if (slot.type == 'instance') {
            checkInstance(slot);
            final childId = slot.s('componentId');
            if (childId.isNotEmpty) {
              final childDepth = 1 + dfs(childId);
              if (childDepth > depth) depth = childDepth;
            }
          }
        }
        visiting.remove(compId);
        if (depth > 8) invalid('组件嵌套层级过深');
        maxDepthMemo[compId] = depth;
        return depth;
      }

      for (final compId in components.keys) {
        dfs(compId);
      }
    }

    for (final p in pages) {
      if (!ids.add(p.id) ||
          p.layers.length > 500 ||
          p.width < 160 ||
          p.height < 120 ||
          p.width > 4096 ||
          p.height > 4096 ||
          p.background != '' && !isColor(p.background)) {
        invalid('页面或尺寸无效 (160×120 至 4096×4096)');
      }
      caption(p.name);
      for (final entry in p.flows.entries) {
        final group = entry.key;
        final actual = p.layers
            .where((l) => l.group == group)
            .map((l) => l.id)
            .toSet();
        if (group.isEmpty ||
            actual.length != entry.value.members.length ||
            !actual.containsAll(entry.value.members)) {
          invalid('自动布局成员与组合不一致');
        }
      }
      for (final l in p.layers) {
        if (!ids.add(l.id)) invalid('图层 ID 重复');
        if (dirty == null || dirty.contains(l)) l.check();
        if (l.type == 'image') assets += l.s('asset').length;
        if (l.type == 'instance') checkInstance(l);
        if (l.p.containsKey('target')) {
          final target = l.s('target');
          if (target != '' && !pageIds.contains(target)) {
            invalid('跳转目标不存在');
          }
        }
        total++;
      }
    }
    if (total > 3000 || assets > 24000000) invalid('文档过大');
  }

  String encode() => jsonEncode(toJson());
}
