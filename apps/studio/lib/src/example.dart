import 'package:aether_designer/aether_designer.dart';

Design example() {
  final page = Sheet('设备概览', width: 1120, height: 720, background: '#EFF2F8');
  final detail = Sheet('连接设置', width: 1120, height: 720, background: '#EFF2F8');
  Layer add(String type, String name, int x, int y, int w, int h, Json props) {
    final item = Layer(
      type,
      props: {'name': name, 'x': x, 'y': y, 'w': w, 'h': h, ...props},
    );
    page.layers.add(item);
    return item;
  }

  void text(
    String s,
    int x,
    int y,
    int size, {
    String color = '#17243C',
    bool bold = false,
    int w = 340,
  }) {
    add('text', s, x, y, w, size + 14, {
      'text': s,
      'font': size,
      'bold': bold,
      'color': color,
    });
  }

  void box(String name, int x, int y, int w, int h, String color, int radius) {
    add('panel', name, x, y, w, h, {'color': color, 'radius': radius});
  }

  box('品牌底色', 54, 42, 52, 52, '#304CBC', 16);
  add('icon', '品牌图标', 66, 54, 28, 28, {'icon': 'hub', 'color': '#FFFFFF'});
  text('WOD  /  CONTROL', 124, 47, 26, bold: true);
  add('tag', '连接状态', 914, 42, 154, 52, {'text': '已连接', 'tone': 'success'});
  box('概览背景', 54, 132, 1012, 162, '#243D98', 26);
  text('控制器  01', 86, 157, 20, color: '#CEDCFF', bold: true);
  text('机械臂工作站', 86, 198, 38, bold: true, color: '#FFFFFF');
  add('icon', '信号图标', 850, 163, 100, 100, {
    'icon': 'sensors',
    'color': '#7B9BFF',
  });
  box('负载面板', 54, 320, 564, 344, '#FFFFFF', 24);
  text('关节负载', 88, 347, 26, bold: true);
  text('实时反馈  /  示例', 88, 396, 17, color: '#697992');
  for (final (i, value) in [32, 68, 54].indexed) {
    final y = 465 + i * 58;
    text('J${i + 1}', 88, y, 20, bold: true, w: 48);
    add('progress', 'J${i + 1} 负载', 152, y + 6, 344, 22, {
      'value': value / 100,
      'thickness': 11,
    });
    text('$value%', 516, y, 19, w: 76);
  }
  box('控制面板', 642, 320, 424, 344, '#FFFFFF', 24);
  text('设备选项', 678, 347, 26, bold: true);
  add('switch', '姿态同步', 672, 411, 166, 48, {'text': '同步姿态'});
  add('switch', '告警提示', 838, 411, 166, 48, {'text': '提醒', 'checked': false});
  add('segments', '模式', 676, 479, 352, 56, {'text': '手动|辅助|自动', 'index': 1});
  add('button', '连接设置', 676, 570, 352, 56, {
    'text': '连接设置',
    'icon': 'settings',
    'target': detail.id,
  });
  detail.layers.addAll([
    Layer(
      'text',
      props: {
        'text': '连接设置',
        'name': '标题',
        'x': 120,
        'y': 124,
        'font': 36,
        'bold': true,
        'w': 410,
        'h': 64,
      },
    ),
    Layer(
      'input',
      props: {'text': '请输入设备名称', 'x': 120, 'y': 256, 'w': 452, 'h': 60},
    ),
    Layer(
      'button',
      props: {
        'text': '返回设备概览',
        'icon': 'arrowBack',
        'target': page.id,
        'x': 120,
        'y': 390,
        'w': 220,
        'h': 54,
      },
    ),
  ]);
  return Design(pages: [page, detail]);
}
