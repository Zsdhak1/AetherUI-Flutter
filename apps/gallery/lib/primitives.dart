import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class Primitives extends StatelessWidget {
  const Primitives({super.key});
  @override
  Widget build(BuildContext context) {
    const left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ShapeStudio(),
        SizedBox(height: 16),
        _TypeAndIcons(),
        SizedBox(height: 16),
        _Shadows(),
      ],
    );
    const right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HoverDemo(),
        SizedBox(height: 16),
        _States(),
        SizedBox(height: 16),
        _HitDemo(),
        SizedBox(height: 16),
        _Panel(
          'Magnetic region',
          Center(
            child: AetherMagneticRegion(
              hoverScale: 1.08,
              maxOffsetX: 10,
              maxOffsetY: 8,
              child: Padding(
                padding: EdgeInsets.all(20),
                child: AetherIcon(AetherIcons.autoAwesome, size: 56),
              ),
            ),
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= 790
          ? const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: left),
                SizedBox(width: 16),
                Expanded(flex: 2, child: right),
              ],
            )
          : const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [left, SizedBox(height: 16), right],
            ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel(this.title, this.child, {this.note});
  final String title;
  final String? note;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final colors = AetherTheme.colorsOf(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(
          AetherTheme.shapesOf(context).lgIncreased,
        ),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: AetherText(
                  title,
                  role: AetherTypeRole.titleMedium,
                  emphasized: true,
                ),
              ),
              if (note != null)
                AetherText(
                  note!,
                  role: AetherTypeRole.monoBody,
                  color: colors.onSurfaceVariant,
                ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _ShapeStudio extends StatefulWidget {
  const _ShapeStudio();
  @override
  State<_ShapeStudio> createState() => _ShapeStudioState();
}

class _ShapeStudioState extends State<_ShapeStudio> {
  AetherShapeType shape = AetherShapeType.cookie9;
  bool spin = true, pulse = false;
  double amplitude = 1;
  static const names = [
    'Circle',
    'Squircle',
    'Cookie 4',
    'Cookie 7',
    'Cookie 9',
    'Cookie 12',
    'Clover',
    'Soft burst',
  ];
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final reduce = AetherTheme.motionOf(context).reduceMotion;
    final choices = [
      c.primary,
      c.tertiary,
      c.warning,
      c.success,
      c.primary,
      c.tertiary,
      c.danger,
      c.info,
    ];
    final color = choices[shape.index];
    final preview = Padding(
      padding: const EdgeInsets.all(16),
      child: AetherExpressiveShape(
        size: 126,
        shape: shape,
        spinning: spin,
        pulse: pulse,
        amplitude: amplitude,
        color: color,
        glowRadius: 18,
        highlight: .85,
        strokeWidth: 1.5,
        strokeColor: c.onSurface.withValues(alpha: .32),
        child: Center(
          child: AetherIcon(
            AetherIconName.autoAwesome,
            filled: true,
            size: 40,
            color: c.surfaceContainerLowest,
          ),
        ),
      ),
    );
    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              label: const Text('Rotate'),
              selected: spin,
              onSelected: reduce ? null : (v) => setState(() => spin = v),
            ),
            FilterChip(
              label: const Text('Pulse'),
              selected: pulse,
              onSelected: reduce ? null : (v) => setState(() => pulse = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              child: AetherText('Amplitude', role: AetherTypeRole.labelLarge),
            ),
            AetherText(
              amplitude.toStringAsFixed(2),
              role: AetherTypeRole.monoBody,
              tabularFigures: true,
              color: c.primary,
            ),
          ],
        ),
        Slider(
          value: amplitude,
          max: 1.4,
          onChanged: (v) => setState(() => amplitude = v),
        ),
      ],
    );
    return _Panel(
      'Expressive shape',
      Column(
        children: [
          LayoutBuilder(
            builder: (context, box) => box.maxWidth < 425
                ? Column(children: [preview, controls])
                : Row(
                    children: [
                      Expanded(flex: 4, child: Center(child: preview)),
                      const SizedBox(width: 16),
                      Expanded(flex: 5, child: controls),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final t in AetherShapeType.values)
                Semantics(
                  selected: t == shape,
                  button: true,
                  child: Tooltip(
                    message: names[t.index],
                    child: Material(
                      color: t == shape
                          ? c.surfaceContainerHighest
                          : c.surfaceContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: t == shape
                            ? BorderSide(color: color, width: 1.5)
                            : BorderSide.none,
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => shape = t),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: AetherExpressiveShape(
                            size: 28,
                            shape: t,
                            color: choices[t.index],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      note: names[shape.index],
    );
  }
}

class _TypeAndIcons extends StatelessWidget {
  const _TypeAndIcons();
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    return _Panel(
      'Typography & icons',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (final role in AetherTypeRole.values)
            Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AetherText(
                  '${role.name}  0123',
                  role: role,
                  tabularFigures: true,
                ),
              ),
            ),
          for (final filled in [false, true])
            AetherExpander(
              title: filled ? 'Filled icons' : 'Outline icons',
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final name in AetherIcons.values)
                    Tooltip(
                      message: name.symbol,
                      child: AetherIcon(
                        name,
                        filled: filled,
                        color: filled ? c.primary : c.onSurface,
                        size: 25,
                        semanticLabel: name.symbol,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
      note: '16 / 150',
    );
  }
}

class _Shadows extends StatelessWidget {
  const _Shadows();
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final r = BorderRadius.circular(12);
    return _Panel(
      'Elevation',
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var level = 0; level <= 4; level++)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: AetherElevationShadow(
                    elevation: level,
                    borderRadius: r,
                    child: Container(
                      width: 82,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.surfaceContainerHigh,
                        borderRadius: r,
                      ),
                      child: AetherText(
                        '$level',
                        role: AetherTypeRole.titleMedium,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      note: 'Key + ambient',
    );
  }
}

class _HoverDemo extends StatefulWidget {
  const _HoverDemo();
  @override
  State<_HoverDemo> createState() => _HoverDemoState();
}

class _HoverDemoState extends State<_HoverDemo> {
  static const rows = [
    (AetherIconName.edit, 'Rename', 'F2'),
    (AetherIconName.contentCopy, 'Duplicate', 'Ctrl D'),
    (AetherIconName.folder, 'Move to folder', 'Ctrl M'),
    (AetherIconName.bookmark, 'Bookmark', 'Ctrl B'),
    (AetherIconName.delete, 'Delete', 'Del'),
  ];
  final controller = AetherHoverIndicatorController(
    leaveDelay: const Duration(milliseconds: 32),
  );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final input = AetherTheme.inputOf(context);
    final height = AetherTheme.metricsOf(context).rowHeight + 8;
    return _Panel(
      'Shared hover indicator',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              Rect rect(int i) =>
                  Rect.fromLTWH(0, height * i, box.maxWidth, height - 2);
              AetherHoverTone tone(int i) => i == rows.length - 1
                  ? AetherHoverTone.destructive
                  : AetherHoverTone.standard;
              void point(Offset p) {
                if (input.hoverSuppressed) return;
                controller
                  ..hoverSuppressed = false
                  ..pointerEnter();
                final i = (p.dy / height).floor();
                if (i < 0 || i >= rows.length || !rect(i).contains(p)) {
                  controller.emptySpace();
                } else {
                  controller.hover(i, rect(i), tone: tone(i));
                }
              }

              return Focus(
                onFocusChange: (v) {
                  if (!v) controller.clearKeyboardHighlight();
                },
                onKeyEvent: (node, event) {
                  if (event is KeyUpEvent) return KeyEventResult.ignored;
                  final step = event.logicalKey == LogicalKeyboardKey.arrowDown
                      ? 1
                      : event.logicalKey == LogicalKeyboardKey.arrowUp
                      ? -1
                      : 0;
                  if (step == 0) return KeyEventResult.ignored;
                  final start = controller.hoveredIndex < 0 && step < 0
                      ? 0
                      : controller.hoveredIndex;
                  final i = (start + step) % rows.length;
                  controller.setKeyboardHighlight(i, rect(i), tone: tone(i));
                  return KeyEventResult.handled;
                },
                child: MouseRegion(
                  onEnter: (e) => point(e.localPosition),
                  onHover: (e) {
                    input.handlePointer(e);
                    point(e.localPosition);
                  },
                  onExit: (_) => controller.pointerExit(),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: AetherHoverIndicatorLayer(
                          controller: controller,
                          alpha: .12,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      Column(
                        children: [
                          for (final (i, row) in rows.indexed)
                            SizedBox(
                              height: height,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Row(
                                  children: [
                                    AetherIcon(
                                      row.$1,
                                      color: tone(i).resolve(c),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: AetherText(
                                        row.$2,
                                        color: tone(i).resolve(c),
                                      ),
                                    ),
                                    AetherText(
                                      row.$3,
                                      role: AetherTypeRole.monoBody,
                                      color: c.onSurfaceVariant,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          AetherText(
            'Hover a row or use ↑ ↓. Leave Delete to see it fade in place.',
            role: AetherTypeRole.bodySmall,
            color: c.onSurfaceVariant,
          ),
        ],
      ),
      note: '32 ms',
    );
  }
}

class _States extends StatefulWidget {
  const _States();
  @override
  State<_States> createState() => _StatesState();
}

class _StatesState extends State<_States> {
  bool hover = false, press = false, invalid = false;
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final r = BorderRadius.circular(12);
    return _Panel(
      'State layer & focus ring',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AetherFocusRing(
                borderRadius: r,
                invalid: invalid,
                superellipse: true,
                child: FocusableActionDetector(
                  onShowHoverHighlight: (value) =>
                      setState(() => hover = value),
                  actions: {
                    ActivateIntent: CallbackAction<ActivateIntent>(
                      onInvoke: (_) {
                        setState(() => invalid = !invalid);
                        return null;
                      },
                    ),
                  },
                  child: GestureDetector(
                    onTap: () => setState(() => invalid = !invalid),
                    onTapDown: (_) => setState(() => press = true),
                    onTapUp: (_) => setState(() => press = false),
                    onTapCancel: () => setState(() => press = false),
                    child: AetherStateLayer(
                      hovered: hover,
                      pressed: press,
                      borderRadius: r,
                      superellipse: true,
                      child: Container(
                        decoration: ShapeDecoration(
                          color: c.surfaceContainerHigh,
                          shape: RoundedSuperellipseBorder(borderRadius: r),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 18,
                        ),
                        child: AetherText(
                          invalid ? 'Invalid' : 'Focus me',
                          color: invalid ? c.danger : c.primary,
                          emphasized: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              FilterChip(
                label: const Text('Invalid'),
                selected: invalid,
                onSelected: (v) => setState(() => invalid = v),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AetherText(
            'Tab to focus. Press Space to switch the ring color.',
            role: AetherTypeRole.bodySmall,
            color: c.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _HitDemo extends StatefulWidget {
  const _HitDemo();
  @override
  State<_HitDemo> createState() => _HitDemoState();
}

class _HitDemoState extends State<_HitDemo> {
  int taps = 0;
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    return _Panel(
      'Touch hit area',
      Row(
        children: [
          SizedBox.square(
            dimension: 60,
            child: Center(
              child: AetherTouchHitArea(
                showDebugBounds: true,
                minHitSize: 48,
                hapticStyle: AetherHapticStyle.selection,
                onTap: () => setState(() => taps++),
                child: AetherIcon(
                  AetherIconName.favorite,
                  semanticLabel: 'Like',
                  filled: taps.isOdd,
                  color: c.primary,
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AetherText(
                  '20 dp icon  /  48 dp target',
                  role: AetherTypeRole.labelLarge,
                ),
                const SizedBox(height: 4),
                AetherText(
                  'Hits  $taps',
                  role: AetherTypeRole.monoBody,
                  color: c.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ],
      ),
      note: AetherTheme.modalityOf(context).name,
    );
  }
}
