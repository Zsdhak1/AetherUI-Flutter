import 'dart:math' as math;

import 'package:aether_ui/aether_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'sections.dart';

class MobileMediaPage extends StatefulWidget {
  const MobileMediaPage({super.key, required this.onBack, required this.focus});
  final GallerySection focus;
  final VoidCallback onBack;
  @override
  State<MobileMediaPage> createState() => _Media();
}

class _Media extends State<MobileMediaPage> {
  static const titles = [
    'Blue hour',
    'Coral coast',
    'Northern lights',
    'Afterglow',
  ];
  final pages = PageController();
  final saved = <int>{0};
  bool play = false, show = false;
  int selected = 0, seconds = 4, revision = 0;
  void bookmark(int i) => setState(() {
    if (!saved.add(i)) saved.remove(i);
  });
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context), t = Theme.of(context).textTheme;
    final shapes = AetherTheme.shapesOf(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    Widget panel(String title, Widget child, {Widget? trailing}) => Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(shapes.lgIncreased),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: t.titleMedium)),
              ?trailing,
            ],
          ),
          child,
        ],
      ),
    );
    Widget art(int i) => ClipRRect(
      borderRadius: BorderRadius.circular(shapes.md),
      child: CustomPaint(
        painter: _Landscape(i),
        child: const SizedBox.expand(),
      ),
    );
    Widget preview(int i) => SizedBox(width: 60, height: 44, child: art(i));
    final media = panel(
      'Landscapes',
      Column(
        children: [
          SizedBox(
            height: wide ? 248 : 180,
            child: AetherCarousel(
              controller: pages,
              autoPlay: play,
              interval: Duration(seconds: seconds),
              children: [
                for (var i = 0; i < titles.length; i++)
                  Stack(
                    fit: StackFit.expand,
                    children: [
                      art(i),
                      Positioned(
                        left: 22,
                        bottom: 18,
                        child: Text(
                          titles[i],
                          style: t.headlineSmall!.copyWith(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          AetherPageIndicator(count: titles.length, controller: pages),
        ],
      ),
      trailing: AetherSwitch(
        value: play,
        label: 'Auto play',
        onChanged: (v) => setState(() => play = v),
      ),
    );
    final zoom = panel(
      'Zoom & pan',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 248,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(shapes.md),
              child: AetherPinchZoomView(child: art(2)),
            ),
          ),
          SizedBox(
            height: 36,
            child: Center(
              child: Text(
                'Double tap to zoom  /  Drag to pan',
                style: t.bodySmall,
              ),
            ),
          ),
        ],
      ),
    );
    final tools = panel(
      'Playback',
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 14,
              children: [
                Text('Slide interval', style: t.bodyMedium),
                Text('$seconds seconds', style: t.titleLarge),
                AetherBottomSheet(
                  trigger: (_, open) => AetherButton(
                    label: 'Playlist',
                    onPressed: open,
                    leadingIcon: AetherIcons.add,
                  ),
                  header: Text('Playlist', style: t.titleMedium),
                  child: ListView(
                    children: [
                      for (var i = 0; i < 16; i++)
                        AetherListItem(
                          title: titles[i % 4],
                          leading: preview(i % 4),
                          subtitle: 'Scene ${i + 1}',
                        ),
                    ],
                  ),
                ),
                AetherActionSheet(
                  trigger: (_, open) => AetherButton(
                    label: 'Actions',
                    variant: AetherButtonVariant.tonal,
                    onPressed: open,
                  ),
                  items: [
                    AetherActionSheetItem(
                      'Save scene',
                      icon: AetherIcons.bookmark,
                      subtitle: titles[selected],
                      onPressed: () => setState(() => saved.add(selected)),
                    ),
                    const AetherActionSheetItem(
                      'Export',
                      icon: AetherIcons.arrowUpward,
                      disabled: true,
                    ),
                    AetherActionSheetItem(
                      'Clear saved scenes',
                      icon: AetherIcons.delete,
                      destructive: true,
                      onPressed: () => setState(saved.clear),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(
            width: 104,
            child: AetherWheelPicker(
              items: List.generate(12, (i) => '${i + 1} s'),
              initialIndex: seconds - 1,
              onChanged: (i) => setState(() => seconds = i + 1),
            ),
          ),
        ],
      ),
    );
    final library = panel(
      'Scene library',
      SizedBox(
        height: 260,
        child: AetherListDetailPane(
          showDetail: show,
          backgroundColor: c.surfaceContainerLow,
          onBack: () => setState(() => show = false),
          list: AetherPullToRefresh(
            onRefresh: () async {
              await Future<void>.delayed(const Duration(milliseconds: 900));
              if (mounted) setState(() => revision++);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < 4; i++)
                  AetherSwipeListItem(
                    key: ValueKey(i),
                    onFullLeading: () => bookmark(i),
                    leadingActions: [
                      TextButton(
                        onPressed: () => bookmark(i),
                        child: Text(saved.contains(i) ? 'Unsave' : 'Save'),
                      ),
                    ],
                    trailingActions: [
                      TextButton(
                        onPressed: () => setState(() {
                          selected = i;
                          show = true;
                        }),
                        child: const Text('Open'),
                      ),
                    ],
                    onFullTrailing: () => setState(() {
                      selected = i;
                      show = true;
                    }),
                    child: AetherListItem(
                      title: titles[i],
                      leading: preview(i),
                      selected: selected == i,
                      subtitle: 'Scene 0${i + 1}',
                      trailing: saved.contains(i)
                          ? AetherIcon(
                              AetherIcons.bookmark,
                              filled: true,
                              color: c.primary,
                            )
                          : null,
                      onPressed: () => setState(() {
                        selected = i;
                        show = true;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          detail: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Expanded(child: art(selected)),
                Row(
                  children: [
                    Expanded(
                      child: Text(titles[selected], style: t.titleMedium),
                    ),
                    AetherIconButton(
                      icon: AetherIcons.bookmark,
                      semanticLabel: 'Bookmark',
                      selected: saved.contains(selected),
                      onPressed: () => bookmark(selected),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      trailing: Text(
        revision == 0
            ? 'Swipe or pull to refresh'
            : 'Refreshed \u00b7 $revision',
        style: t.bodySmall,
      ),
    );
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(wide ? 26 : 12),
          children: [
            Row(
              spacing: 12,
              children: [
                AetherIconButton(
                  icon: AetherIcons.arrowBack,
                  semanticLabel: 'Back',
                  onPressed: widget.onBack,
                ),
                Expanded(child: Text('Scene explorer', style: t.headlineSmall)),
              ],
            ),
            const SizedBox(height: 18),
            if (widget.focus == GallerySection.sheets) ...[
              tools,
              const SizedBox(height: 16),
              library,
            ] else if (widget.focus == GallerySection.pages) ...[
              library,
              const SizedBox(height: 16),
              SizedBox(
                height: 180,
                child: AetherScrollView(
                  child: Column(
                    children: [
                      for (int i = 1; i <= 24; i++)
                        AetherListItem(title: 'Chapter $i'),
                    ],
                  ),
                ),
              ),
            ] else if (wide) ...[
              Row(
                spacing: 18,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: media),
                  Expanded(flex: 3, child: zoom),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                spacing: 18,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: library),
                  SizedBox(width: 344, child: tools),
                ],
              ),
            ] else ...[
              media,
              const SizedBox(height: 12),
              tools,
              const SizedBox(height: 12),
              library,
              const SizedBox(height: 12),
              zoom,
            ],
          ],
        ),
      ),
    );
  }
}

class _Landscape extends CustomPainter {
  const _Landscape(this.index);
  final int index;
  static const palettes = [
    [0xff242563, 0xff8686fa, 0xffffb999, 0xff161944],
    [0xff932d61, 0xfffc757e, 0xffffd281, 0xff401a44],
    [0xff082950, 0xff107d89, 0xffa6ffd3, 0xff081f3b],
    [0xff491771, 0xffcc71f4, 0xffffb2bc, 0xff221436],
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, r = Offset.zero & size;
    final colors = palettes[index].map(Color.new).toList();
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.take(3).toList(),
          stops: const [0, .41, .7],
        ).createShader(r),
    );
    final rng = math.Random(9 + index);
    for (var i = 0; i < 90; i++) {
      canvas.drawCircle(
        Offset(w * rng.nextDouble(), h * .46 * rng.nextDouble()),
        rng.nextDouble() * 1.15,
        Paint()..color = Colors.white.withValues(alpha: rng.nextDouble() * .85),
      );
    }
    final sun = Offset(w * .66, h * .42);
    canvas.drawCircle(
      sun,
      h * .37,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x99fff2bf), Color(0x00ffdea8)],
        ).createShader(Rect.fromCircle(center: sun, radius: h * .37)),
    );
    canvas.drawCircle(sun, h * .146, Paint()..color = const Color(0xfffff6d9));
    for (var j = 0; j < 5; j++) {
      final path = Path()..moveTo(0, h);
      for (var i = 0; i <= 240; i++) {
        final x = i / 240;
        final a =
            math.sin(x * 7 + j * 1.3 + index) * .092 +
            math.sin(x * 15 + j) * .034 +
            math.cos(x * 29 - j) * .013;
        path.lineTo(x * w, h * (.51 + j * .091 + a + rng.nextDouble() * .009));
      }
      canvas.drawPath(
        path
          ..lineTo(w, h)
          ..close(),
        Paint()..color = Color.lerp(colors[1], colors.last, .22 + j * .195)!,
      );
    }
  }

  @override
  bool shouldRepaint(_Landscape old) => old.index != index;
}
