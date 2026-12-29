import 'dart:convert';

import 'package:aether_designer/aether_designer.dart';

const studioClipboardPrefix = 'AETHER-STUDIO-LAYERS/1\n';
const _maxClipboardCharacters = 32000000;

/// Versioned, data-only fragment. It never contains a document, session
/// secret or executable operation. Only explicit copy/paste uses the OS.
class StudioFragment {
  StudioFragment._(this.layers, this.flows);
  final List<Layer> layers;
  final Map<String, FlowLayout> flows;

  factory StudioFragment.fromSelection(Sheet page, Set<String> selected) {
    final groupCounts = <String, int>{};
    final selectionCounts = <String, int>{};
    for (final layer in page.layers) {
      if (layer.group.isEmpty) continue;
      groupCounts.update(layer.group, (n) => n + 1, ifAbsent: () => 1);
      if (selected.contains(layer.id)) {
        selectionCounts.update(layer.group, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final complete = {
      for (final entry in groupCounts.entries)
        if (entry.value > 1 && selectionCounts[entry.key] == entry.value)
          entry.key,
    };
    final fragment = StudioFragment._(
      [
        for (final layer in page.layers)
          if (selected.contains(layer.id))
            layer.clone()
              ..group = complete.contains(layer.group) ? layer.group : '',
      ],
      {
        for (final entry in page.flows.entries)
          if (complete.contains(entry.key)) entry.key: entry.value,
      },
    );
    fragment._validate();
    return fragment;
  }

  String encode() {
    final value =
        studioClipboardPrefix +
        jsonEncode({
          'layers': layers.map((l) => l.toJson()).toList(),
          'flows': {for (final e in flows.entries) e.key: e.value.toJson()},
        });
    if (value.length > _maxClipboardCharacters) invalid('剪贴板内容过大');
    return value;
  }

  factory StudioFragment.decode(String text) {
    if (!text.startsWith(studioClipboardPrefix)) {
      invalid(
        text.startsWith('AETHER-STUDIO-LAYERS/')
            ? '不支持此剪贴板版本'
            : '剪贴板不包含 Aether Studio 图层',
      );
    }
    if (text.length > _maxClipboardCharacters) invalid('剪贴板内容过大');
    final data = asMap(
      jsonDecode(text.substring(studioClipboardPrefix.length)),
    );
    if (data.length != 2 ||
        !data.containsKey('layers') ||
        !data.containsKey('flows')) {
      invalid('剪贴板结构无效');
    }
    final raw = asList(data['layers']);
    if (raw.isEmpty || raw.length > 500) invalid('剪贴板图层数量无效');
    final layers = <Layer>[];
    for (final item in raw) {
      final map = asMap(item);
      if (!map.keys.every({'id', 'type', 'group', 'props'}.contains) ||
          !map.containsKey('id') ||
          !map.containsKey('type') ||
          !map.containsKey('props')) {
        invalid('剪贴板图层结构无效');
      }
      layers.add(Layer.parse(map));
    }
    final rawFlows = asMap(data['flows']);
    if (rawFlows.length > layers.length ~/ 2) invalid('剪贴板布局数量无效');
    final flows = <String, FlowLayout>{};
    for (final entry in rawFlows.entries) {
      final map = asMap(entry.value);
      if (map.length != 4 ||
          !map.keys.every({'axis', 'gap', 'cross', 'members'}.contains)) {
        invalid('剪贴板布局结构无效');
      }
      flows[entry.key] = FlowLayout.parse(map);
    }
    final fragment = StudioFragment._(layers, flows);
    fragment._validate();
    return fragment;
  }

  void _validate() {
    if (layers.isEmpty || layers.length > 500) invalid('剪贴板图层数量无效');
    final ids = <String>{};
    final groups = <String, Set<String>>{};
    var assetCharacters = 0;
    for (final layer in layers) {
      layer.check();
      if (!ids.add(layer.id)) invalid('剪贴板图层 ID 重复');
      if (layer.group.isNotEmpty) (groups[layer.group] ??= {}).add(layer.id);
      if (layer.type == 'image') assetCharacters += layer.s('asset').length;
    }
    if (assetCharacters > 24000000) invalid('剪贴板图片过大');
    for (final entry in flows.entries) {
      final actual = groups[entry.key];
      if (actual == null ||
          actual.length != entry.value.members.length ||
          !actual.containsAll(entry.value.members)) {
        invalid('剪贴板自动布局成员不匹配');
      }
    }
  }
}
