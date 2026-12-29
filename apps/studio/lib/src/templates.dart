import 'dart:ui';

import 'package:aether_designer/aether_designer.dart';

/// Blocks consist entirely of normal editable layers. No special preview renderer.
enum StudioBlock {
  meter('负载仪表'),
  controls('模式切换'),
  message('状态提示'),
  readout('数值卡'),
  command('操作按钮'),
  section('图标标题');

  const StudioBlock(this.title);
  final String title;
}

List<Layer> blockLayers(StudioBlock block, {bool dark = false}) {
  final group = uid();
  final layers = <Layer>[];
  const surface = 'token:surfaceContainerHigh';
  const ink = 'token:onSurface';
  const muted = 'token:onSurfaceVariant';
  const accent = 'token:primary';
  var slotIndex = 0;
  void add(
    String type,
    String name,
    double x,
    double y,
    double w,
    double h,
    Json props,
  ) {
    layers.add(
      Layer(
        type,
        id: '${block.name}_slot_${slotIndex++}',
        group: group,
        props: {'name': name, 'x': x, 'y': y, 'w': w, 'h': h, ...props},
      ),
    );
  }

  void label(
    String text,
    double x,
    double y,
    double w,
    double h,
    int size,
    String color, {
    bool bold = false,
  }) {
    add('text', text, x, y, w, h, {
      'text': text,
      'font': size,
      'color': color,
      'bold': bold,
    });
  }

  void plate(double w, double h) =>
      add('panel', block.title, 0, 0, w, h, {'color': surface, 'radius': 18});
  switch (block) {
    case StudioBlock.meter:
      plate(300, 132);
      add('ring', '负载率', 20, 22, 88, 88, {
        'thickness': 8,
        'value': .56,
        'color': accent,
      });
      label('J1  关节负载', 132, 26, 158, 36, 19, ink, bold: true);
      label('误差   +0.2°', 132, 66, 156, 34, 17, muted);
    case StudioBlock.controls:
      plate(352, 126);
      label('工作模式', 20, 12, 240, 32, 19, ink, bold: true);
      add('segments', '选取模式', 20, 58, 312, 48, {
        'text': '手动|辅助|自动',
        'index': 1,
      });
    case StudioBlock.message:
      plate(340, 86);
      add('icon', '状态', 22, 27, 32, 32, {
        'icon': 'checkCircle',
        'color': accent,
      });
      label('控制器已连接', 72, 12, 250, 31, 19, ink, bold: true);
      label('串口  /  COM4', 72, 44, 240, 25, 14, muted);
    case StudioBlock.readout:
      plate(226, 132);
      label('回传间隔', 20, 16, 146, 32, 18, muted);
      add('icon', '速率', 174, 17, 28, 28, {'icon': 'speed', 'color': accent});
      label('18', 20, 52, 104, 60, 46, ink, bold: true);
      label('ms', 130, 75, 60, 32, 20, muted);
    case StudioBlock.command:
      add('button', '应用', 0, 0, 146, 46, {
        'text': '应用',
        'icon': 'check',
        'pill': false,
      });
      add('button', '取消', 158, 0, 146, 46, {
        'text': '取消',
        'variant': 'outlined',
        'pill': false,
      });
    case StudioBlock.section:
      add('icon', '图标', 0, 5, 30, 30, {
        'icon': 'monitorHeart',
        'color': accent,
      });
      label('设备监控', 44, 0, 188, 40, 22, ink, bold: true);
  }
  return layers;
}

/// A second starting point for checking contrast and grid layout on a 16:9 display.
Design telemetryExample() {
  final page = Sheet(
    '关节监测',
    width: 1280,
    height: 720,
    background: 'token:surface',
  );
  void add(
    String type,
    String name,
    int x,
    int y,
    int w,
    int h,
    Json p, {
    String group = '',
  }) {
    page.layers.add(
      Layer(
        type,
        group: group,
        props: {'name': name, 'x': x, 'y': y, 'w': w, 'h': h, ...p},
      ),
    );
  }

  void label(
    String title,
    int x,
    int y,
    int w,
    int h,
    int font,
    String color, {
    bool bold = false,
    String group = '',
  }) {
    add('text', title, x, y, w, h, {
      'text': title,
      'font': font,
      'color': color,
      'bold': bold,
    }, group: group);
  }

  const ink = 'token:onSurface';
  const muted = 'token:onSurfaceVariant';
  const mint = 'token:primary';
  const amber = 'token:warning';
  add('panel', '品牌底色', 48, 38, 56, 56, {
    'radius': 17,
    'color': 'token:primaryContainer',
  });
  add('icon', '品牌图标', 58, 48, 36, 36, {'icon': 'hub', 'color': mint});
  label('WOD   /   重装 01', 122, 42, 310, 48, 27, ink, bold: true);
  add('segments', '工作区', 477, 41, 326, 48, {'text': '机械臂|态势|链路'});
  add('tag', '演示标识', 1045, 43, 118, 42, {'text': '模拟数据', 'tone': 'warning'});
  add('iconButton', '设置', 1184, 42, 48, 48, {'icon': 'settings'});
  add('divider', '标题分隔', 48, 119, 1184, 4, {});
  label('关节反馈', 48, 152, 248, 54, 34, ink, bold: true);
  label('负载率与跟随误差', 50, 206, 320, 32, 19, muted);
  add('icon', '负载告警', 906, 169, 30, 30, {'icon': 'warning', 'color': amber});
  label('J3 负载偏高', 950, 164, 212, 40, 22, amber, bold: true);
  label('持续 1.2 秒', 950, 205, 192, 32, 17, muted);
  const values = [22, 48, 86, 31, 18, 12];
  const angles = ['+0.2', '−0.5', '+2.4', '+0.3', '−0.1', '+0.1'];
  for (final (i, v) in values.indexed) {
    final id = 'J${i + 1}', group = uid();
    final x = 48 + (i % 3) * 400, y = 266 + (i ~/ 3) * 168;
    final accent = i == 2 ? amber : mint;
    add('panel', '$id 外框', x, y, 384, 152, {
      'radius': 18,
      'color': i == 2 ? 'token:warningContainer' : 'token:surfaceContainerHigh',
      'border': i == 2,
      'stroke': 'token:warning',
    }, group: group);
    add('ring', '$id 负载', x + 26, y + 26, 100, 100, {
      'value': v / 100,
      'thickness': 8,
      'color': accent,
    }, group: group);
    label(
      '$id  /  关节 ${i + 1}',
      x + 150,
      y + 31,
      206,
      40,
      25,
      ink,
      bold: true,
      group: group,
    );
    label(
      '误差   ${angles[i]}°',
      x + 150,
      y + 81,
      190,
      36,
      20,
      i == 2 ? amber : muted,
      group: group,
    );
  }
  add('divider', '页脚分隔', 48, 620, 1184, 4, {});
  add('icon', '链路', 48, 652, 24, 24, {'icon': 'link', 'color': mint});
  label('MQTT 已连接', 86, 646, 190, 36, 18, ink);
  label('COM4    ·    上行转发中', 282, 646, 348, 36, 18, muted);
  label('上次回传   18 ms 前', 1010, 646, 220, 36, 18, muted);
  return Design(pages: [page], seed: '#41C5B7', dark: true);
}

ComponentDef blockComponentDef(StudioBlock block) {
  final layers = blockLayers(block);
  final box = bounds(layers);
  for (final l in layers) {
    l.group = '';
    l.p['x'] = l.n('x') - box.left;
    l.p['y'] = l.n('y') - box.top;
  }
  return ComponentDef(
    block.title,
    id: 'block_${block.name}',
    width: box.width,
    height: box.height,
    layers: layers,
  );
}

List<Json> placeBlock(StudioBlock block, Sheet page, bool dark, Offset point) {
  final def = blockComponentDef(block);
  final dx = (point.dx - def.width / 2)
      .clamp(0.0, (page.width - def.width).clamp(0.0, page.width))
      .round();
  final dy = (point.dy - def.height / 2)
      .clamp(0.0, (page.height - def.height).clamp(0.0, page.height))
      .round();
  return [
    {
      'op': 'component',
      'action': 'insert',
      'componentId': def.id,
      'definition': def.toJson(),
      'x': dx,
      'y': dy,
    },
  ];
}
