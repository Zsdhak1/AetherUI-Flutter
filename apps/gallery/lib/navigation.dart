import 'dart:math' as math;

import 'package:aether_ui/aether_ui.dart';
import 'package:material_ui/material_ui.dart';

class NavigationPage extends StatefulWidget {
  const NavigationPage({super.key, required this.onBack});
  final VoidCallback onBack;
  @override
  State<NavigationPage> createState() => _NavigationPageState();
}

class _NavigationPageState extends State<NavigationPage> {
  final drawer = AetherOverlayController(), palette = AetherOverlayController();
  static const destinations = [
    AetherNavigationItem('Overview', AetherIcons.dashboard),
    AetherNavigationItem('Services', AetherIcons.layers),
    AetherNavigationItem(
      'Alerts',
      AetherIcons.notifications,
      badge: AetherBadge(count: 3),
    ),
    AetherNavigationItem('History', AetherIcons.history),
  ];
  final tabs = ['Production', 'Staging', 'Sandbox'];
  int page = 0, tab = 0, sample = 0;
  bool expanded = true, floating = false, details = true;
  void select(int value) => setState(() => page = value);
  void toggle() => setState(() => expanded = !expanded);
  void refresh() => setState(() => sample++);
  void layout() => setState(() => floating = !floating);
  void inspect() => setState(() => details = !details);
  late final commands = AetherCommandModel([
    for (final (i, item) in destinations.indexed)
      AetherCommandItem(
        item.label,
        icon: item.icon,
        group: 'Navigate',
        onPressed: () => select(i),
      ),
    AetherCommandItem(
      'Refresh metrics',
      icon: AetherIcons.refresh,
      group: 'Workspace',
      onPressed: refresh,
    ),
    AetherCommandItem(
      'Toggle navigation rail',
      icon: AetherIcons.menu,
      group: 'Workspace',
      onPressed: toggle,
    ),
    AetherCommandItem(
      'Toggle floating bar',
      icon: AetherIcons.splitscreen,
      group: 'Workspace',
      onPressed: layout,
    ),
    AetherCommandItem(
      'Show commands',
      shortcut: 'Ctrl+K',
      icon: AetherIcons.search,
      group: 'Workspace',
      onPressed: () =>
          AetherToastManager.of(context).show('Press Ctrl+K to search'),
    ),
    AetherCommandItem(
      'Back to gallery',
      icon: AetherIcons.arrowBack,
      group: 'Workspace',
      onPressed: widget.onBack,
    ),
  ]);
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context), t = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600, wide = width >= 1040;
    final name = destinations[page].label;
    final tools = AetherToolBar(
      actions: [
        AetherMenuItem(
          'Refresh',
          icon: AetherIcons.refresh,
          onPressed: refresh,
        ),
        AetherMenuItem(
          'Activity',
          icon: AetherIcons.history,
          onPressed: inspect,
        ),
        AetherMenuItem(
          compact ? 'Float bar' : 'Toggle rail',
          icon: AetherIcons.splitscreen,
          onPressed: compact ? layout : toggle,
        ),
        AetherMenuItem(
          'Commands',
          icon: AetherIcons.terminal,
          onPressed: palette.open,
        ),
      ],
    );
    final feed = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListView(
        primary: false,
        children: [
          Text('Activity', style: t.titleMedium),
          for (final (i, event) in [
            'Deployment complete',
            'Latency recovered',
            'Cache refreshed',
            'New build started',
            'Health check passed',
          ].indexed) ...[
            const SizedBox(height: 24),
            Row(
              spacing: 10,
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: i.isEven
                      ? c.primaryContainer
                      : c.tertiaryContainer,
                  child: AetherIcon(
                    [
                      AetherIcons.cloudDone,
                      AetherIcons.speed,
                      AetherIcons.sync,
                      AetherIcons.build,
                      AetherIcons.check,
                    ][i],
                    color: i.isEven
                        ? c.onPrimaryContainer
                        : c.onTertiaryContainer,
                    size: 17,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(event, style: t.labelLarge),
                      Text(
                        [
                          '2 min ago',
                          '8 min ago',
                          '19 min ago',
                          '34 min ago',
                          '1 hour ago',
                        ][i],
                        style: t.bodySmall?.copyWith(color: c.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
    final dashboard = ListView(
      primary: false,
      children: [
        AetherResponsiveGrid(
          children: [
            for (final (i, metric) in [
              'Requests',
              'Response time',
              'Availability',
              'Error rate',
            ].indexed)
              _Metric(
                metric,
                ['124.8k', '86 ms', '99.98%', '0.02%'][i],
                [
                  AetherIcons.bolt,
                  AetherIcons.speed,
                  AetherIcons.cloudDone,
                  AetherIcons.bugReport,
                ][i],
                i + sample + tab * 2 + page,
                compact,
              ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: c.surfaceContainerLow,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Network throughput', style: t.titleMedium),
              const SizedBox(height: 6),
              Text('Last 24 hours   /   MB per second', style: t.bodySmall),
              const SizedBox(height: 12),
              SizedBox(
                height: 132,
                width: double.infinity,
                child: CustomPaint(
                  painter: _Signal(c.primary, sample + tab + page, grid: true),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final s in ['00:00', '06:00', '12:00', '18:00', '24:00'])
                    Text(s, style: t.labelSmall),
                ],
              ),
            ],
          ),
        ),
        if (!wide && details)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: SizedBox(height: 400, child: feed),
          ),
      ],
    );
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        bottom: false,
        child: AetherCommandPalette(
          model: commands,
          enableShortcut: false,
          controller: palette,
          child: AetherAppShell(
            items: destinations,
            selectedIndex: page,
            onChanged: select,
            railExpanded: expanded && wide,
            barVariant: floating
                ? AetherNavigationBarVariant.floating
                : AetherNavigationBarVariant.docked,
            railHeader: const SizedBox(height: 16),
            railFooter: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: AetherIconButton(
                icon: AetherIcons.arrowBack,
                semanticLabel: 'Back to gallery',
                onPressed: widget.onBack,
              ),
            ),
            topBar: AetherTopAppBar(
              title: 'Aether Studio',
              leading: AetherIconButton(
                icon: AetherIcons.menu,
                semanticLabel: 'Workspace menu',
                onPressed: drawer.open,
              ),
              actions: [
                if (!compact) const AetherKbd('Ctrl+K'),
                AetherIconButton(
                  icon: AetherIcons.search,
                  semanticLabel: 'Search commands',
                  onPressed: palette.open,
                ),
                AetherIconButton(
                  icon: AetherIcons.close,
                  semanticLabel: 'Exit preview',
                  onPressed: widget.onBack,
                ),
              ],
            ),
            drawerController: drawer,
            drawer: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('Workspace', style: t.titleLarge),
                const SizedBox(height: 20),
                for (final (i, d) in destinations.indexed)
                  ListTile(
                    leading: AetherIcon(d.icon),
                    title: Text(d.label),
                    selected: i == page,
                    onTap: () {
                      select(i);
                      drawer.close();
                    },
                  ),
                ListTile(
                  title: const Text('Back to gallery'),
                  leading: const AetherIcon(AetherIcons.arrowBack),
                  onTap: widget.onBack,
                ),
              ],
            ),
            statusBar: compact
                ? null
                : Container(
                    height: 32,
                    color: c.surfaceContainer,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(
                      spacing: 8,
                      children: [
                        AetherIcon(
                          AetherIcons.checkCircle,
                          size: 16,
                          color: c.success,
                        ),
                        Text('Connected', style: t.labelMedium),
                        const Spacer(),
                        Text('Workspace preview', style: t.labelMedium),
                      ],
                    ),
                  ),
            body: Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 16 : 24,
                8,
                compact ? 16 : 24,
                12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AetherBreadcrumbBar(
                    items: ['Studio', 'Cloud', name],
                    onChanged: (i) {
                      if (i == 0) {
                        widget.onBack();
                      } else if (i == 1) {
                        drawer.open();
                      }
                    },
                  ),
                  AetherTabBar(
                    tabs: [
                      for (final (i, label) in tabs.indexed)
                        AetherTabButton(
                          label,
                          onClose: i == 0
                              ? null
                              : () => setState(() {
                                  tabs.removeAt(i);
                                  if (tab >= i) tab--;
                                }),
                        ),
                    ],
                    selectedIndex: tab,
                    onChanged: (v) => setState(() => tab = v),
                  ),
                  const SizedBox(height: 12),
                  if (wide)
                    Row(
                      children: [
                        Text(name, style: t.headlineMedium),
                        const SizedBox(width: 24),
                        Expanded(child: tools),
                      ],
                    )
                  else ...[
                    Text(name, style: t.headlineSmall),
                    tools,
                  ],
                  const SizedBox(height: 12),
                  Expanded(
                    child: wide && details
                        ? AetherSplitView(
                            panes: [
                              AetherSplitPane(
                                child: dashboard,
                                minExtent: 400,
                                ratio: 2.5,
                              ),
                              AetherSplitPane(
                                child: feed,
                                minExtent: 220,
                                maxExtent: 380,
                              ),
                            ],
                          )
                        : dashboard,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.name, this.value, this.icon, this.seed, this.compact);
  final String name, value;
  final AetherIconName icon;
  final int seed;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context), t = Theme.of(context).textTheme;
    final color = [c.primary, c.tertiary, c.success, c.info][seed % 4];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    AetherIcon(icon, size: 18, color: color),
                    Expanded(
                      child: Text(
                        name,
                        style: t.labelLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 6 : 16),
                Text(
                  value,
                  style: t.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SizedBox(
              height: 60,
              child: CustomPaint(painter: _Signal(color, seed)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Signal extends CustomPainter {
  const _Signal(this.color, this.seed, {this.grid = false});
  final Color color;
  final int seed;
  final bool grid;
  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(seed + 31);
    final line = Path();
    final count = grid ? 72 : 18;
    if (grid) {
      for (var i = 0; i <= 4; i++) {
        final y = size.height * i / 4;
        canvas.drawLine(
          Offset(0, y),
          Offset(size.width, y),
          Paint()..color = color.withValues(alpha: .13),
        );
      }
    }
    double y = 0;
    for (var i = 0; i <= count; i++) {
      final x = size.width * i / count;
      final next =
          size.height *
          (.62 -
              .32 * i / count +
              .14 * math.sin(i * .45 + seed) +
              .24 * (random.nextDouble() - .5));
      if (i == 0) {
        line.moveTo(x, next);
      } else {
        final mid = x - size.width / count / 2;
        line.cubicTo(mid, y, mid, next, x, next);
      }
      y = next;
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: .3), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
    canvas.drawCircle(Offset(size.width, y), 3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Signal old) =>
      color != old.color || seed != old.seed || grid != old.grid;
}
