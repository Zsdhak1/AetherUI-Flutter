import 'dart:async';

import 'package:aether_ui/aether_ui.dart';
import 'package:aether_window/aether_window.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'controls.dart';
import 'data_pickers.dart';
import 'desktop.dart';
import 'forms_feedback.dart';
import 'material_lab.dart';
import 'menu_motion.dart';
import 'mobile_media.dart';
import 'motion_panel.dart';
import 'navigation.dart';
import 'overlays.dart';
import 'playground.dart';
import 'primitives.dart';
import 'sections.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const compare = bool.fromEnvironment('LIFT_COMPARISON');
  const depth = bool.fromEnvironment('DEPTH_STUDY');
  const menu = bool.fromEnvironment('MENU_STUDY');
  final window = AetherWindowController();
  if (await window.attach()) {
    runApp(
      Gallery(
        window: window,
        compareLift: compare,
        studyDepth: depth,
        studyMenu: menu,
      ),
    );
  } else {
    window.dispose();
    runApp(
      const Gallery(compareLift: compare, studyDepth: depth, studyMenu: menu),
    );
  }
}

class Gallery extends StatefulWidget {
  const Gallery({
    super.key,
    this.window,
    this.compareLift = false,
    this.studyDepth = false,
    this.studyMenu = false,
  });
  final AetherWindowController? window;
  final bool compareLift;
  final bool studyDepth;
  final bool studyMenu;
  @override
  State<Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<Gallery> {
  late final lighting = MaterialLabSettings(
    compare: widget.compareLift,
    depth: widget.studyDepth,
  );
  late AetherThemeData data = AetherThemeData(
    brightness: widget.compareLift || widget.studyDepth || widget.studyMenu
        ? Brightness.light
        : Brightness.dark,
  );
  int _seedRevision = 0;
  int page = 0;
  late int section = widget.studyMenu
      ? sections.first.indexOf(GallerySection.menuMotion)
      : 0;
  bool fallback = false;
  bool? _lastWindowDark;
  double? viewport;
  double safe = 0, keyboard = 0;
  final palette = AetherOverlayController();
  static const categories = [
    AetherNavigationItem('Studio', AetherIcons.palette),
    AetherNavigationItem('Foundations', AetherIcons.layers),
    AetherNavigationItem('Actions', AetherIcons.bolt),
    AetherNavigationItem('Communication', AetherIcons.notifications),
    AetherNavigationItem('Containment', AetherIcons.widgets),
    AetherNavigationItem('Navigation', AetherIcons.dashboard),
    AetherNavigationItem('Selection', AetherIcons.tune),
    AetherNavigationItem('Text Inputs', AetherIcons.keyboard),
  ];
  static const sections = [
    [
      GallerySection.materials,
      GallerySection.playground,
      GallerySection.studio,
      GallerySection.menuMotion,
    ],
    [GallerySection.primitives],
    [GallerySection.playback, GallerySection.floating],
    [GallerySection.feedback, GallerySection.confirmations],
    [GallerySection.panels, GallerySection.dialogs, GallerySection.sheets],
    [GallerySection.workspace, GallerySection.pages, GallerySection.chrome],
    [
      GallerySection.mixer,
      GallerySection.menus,
      GallerySection.projects,
      GallerySection.media,
      GallerySection.settings,
    ],
    [GallerySection.fields, GallerySection.schedule, GallerySection.files],
  ];
  void go(int index, [int tab = 0]) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      page = index;
      section = tab;
    });
  }

  void openStudio(GallerySection target) =>
      go(0, sections.first.indexOf(target));

  late final commands = AetherCommandModel([
    for (final (i, item) in categories.indexed)
      AetherCommandItem(
        item.label,
        group: 'Gallery',
        icon: item.icon,
        onPressed: () => go(i),
      ),
    for (final (i, labels) in sections.indexed)
      for (final (j, label) in labels.indexed)
        AetherCommandItem(
          label.title,
          group: 'Sections',
          subtitle: categories[i].label,
          icon: categories[i].icon,
          onPressed: () => go(i, j),
        ),
  ]);
  static const seeds = [
    0x2563eb,
    0x7c3aed,
    0xec4899,
    0xd97706,
    0x059669,
    0x0f766e,
  ];
  void update(AetherThemeData next) => setState(() => data = next);

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Aether Studio',
    debugShowCheckedModeBanner: false,
    theme: data.toThemeData(),
    themeAnimationDuration: Duration.zero,
    home: AetherShaderScope(
      forceFallback: fallback,
      child: Builder(builder: _viewport),
    ),
  );

  @override
  void dispose() {
    widget.window?.dispose();
    super.dispose();
  }

  Widget _shell(BuildContext context) {
    final window = widget.window;
    final content = Center(
      child: SizedBox(
        width: MediaQuery.sizeOf(context).width,
        child: Builder(builder: _catalog),
      ),
    );
    if (window == null) return AetherOverlayHost(child: content);
    final dark =
        AetherTheme.colorsOf(context).scheme.brightness == Brightness.dark;
    if (_lastWindowDark != dark) {
      _lastWindowDark = dark;
      unawaited(window.setDarkMode(dark));
    }
    return AetherWindow(
      backend: window,
      body: content,
      titleBarBuilder: (_) => AetherTitleBar(
        leading: const Padding(
          padding: EdgeInsets.only(left: 14),
          child: Text('Aether Studio', overflow: TextOverflow.ellipsis),
        ),
        leadingInteractive: false,
        active: window.state.active,
        maximized: window.state.maximized,
        maximizeHovered: window.state.maximizeHovered,
        maximizePressed: window.state.maximizePressed,
        onMinimize: window.minimize,
        onClose: window.close,
        onToggleMaximize: window.toggleMaximize,
        onStartDrag: window.startDrag,
        onHitRegionsChanged: (height, max, rects, dpr) => unawaited(
          window.setHitRegions(
            AetherWindowHitGeometry(
              titleBarHeight: height,
              maximizeButtonRect: max,
              interactiveRects: rects,
              dpr: dpr,
            ),
          ),
        ),
      ),
    );
  }

  Widget _viewport(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = (viewport ?? media.size.width).clamp(0.0, media.size.width);
    final padding = media.padding.copyWith(top: media.padding.top + safe);
    final insets = media.viewInsets.copyWith(
      bottom: media.viewInsets.bottom + keyboard,
    );
    return MediaQuery(
      data: media.copyWith(
        size: Size(width, media.size.height),
        padding: padding,
        viewPadding: media.viewPadding.copyWith(top: padding.top),
        viewInsets: insets,
      ),
      child: AetherTheme(
        data: data,
        child: Builder(builder: _shell),
      ),
    );
  }

  Widget _catalog(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600, expanded = width >= 1100;
    final dark = data.brightness == Brightness.dark;
    final c = data.colors;
    final current = categories[page];
    final tabs = sections[page];
    final items = compact
        ? [
            categories[0],
            const AetherNavigationItem('Basics', AetherIcons.layers),
            categories[2],
            const AetherNavigationItem('Browse', AetherIcons.gridView),
          ]
        : categories;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AetherCommandPalette(
          controller: palette,
          model: commands,
          child: AetherAppShell(
            items: items,
            selectedIndex: compact && page > 2 ? 3 : page,
            onChanged: (i) => compact && i == 3 ? palette.open() : go(i),
            railExpanded: expanded,
            railHeader: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 12,
                children: [
                  AetherIcon(
                    AetherIcons.autoAwesome,
                    filled: true,
                    color: c.primary,
                    size: 26,
                  ),
                  if (expanded)
                    const Flexible(
                      child: AetherText(
                        'Aether UI',
                        role: AetherTypeRole.titleLarge,
                        emphasized: true,
                        maxLines: 1,
                      ),
                    ),
                ],
              ),
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(compact ? 16 : 24, 16, 16, 16),
                  child: Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: AetherText(
                          page == 0 ? tabs[section].title : current.label,
                          maxLines: 1,
                          role: compact
                              ? AetherTypeRole.titleLarge
                              : AetherTypeRole.headlineMedium,
                          emphasized: true,
                        ),
                      ),
                      if (page == 0)
                        for (final dest in tabs.where(
                          (entry) => entry != tabs[section],
                        ))
                          if (!expanded || width < 1400)
                            Tooltip(
                              message: dest.title,
                              child: AetherIconButton(
                                semanticLabel: dest.title,
                                icon: _studioIcon(dest),
                                onPressed: () => openStudio(dest),
                              ),
                            )
                          else
                            AetherButton(
                              label: dest.title,
                              leadingIcon: _studioIcon(dest),
                              variant: AetherButtonVariant.text,
                              tone: AetherTone.neutral,
                              onPressed: () => openStudio(dest),
                            ),
                      if (compact)
                        AetherIconButton(
                          icon: AetherIcons.search,
                          semanticLabel: 'Find',
                          onPressed: palette.open,
                        )
                      else
                        AetherButton(
                          variant: AetherButtonVariant.text,
                          tone: AetherTone.neutral,
                          leadingIcon: AetherIcons.search,
                          label: 'Find   Ctrl+K',
                          onPressed: palette.open,
                        ),
                      Tooltip(
                        message: dark ? 'Light mode' : 'Dark mode',
                        child: AetherIconButton(
                          semanticLabel: dark ? 'Light mode' : 'Dark mode',
                          variant: AetherIconButtonVariant.tonal,
                          icon: dark
                              ? AetherIcons.lightMode
                              : AetherIcons.darkMode,
                          onPressed: () => update(
                            data.copyWith(
                              brightness: dark
                                  ? Brightness.light
                                  : Brightness.dark,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (page != 0 && tabs.length > 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: AetherTabBar(
                      key: ValueKey(page),
                      tabs: [
                        for (final label in tabs) AetherTabButton(label.title),
                      ],
                      selectedIndex: section,
                      onChanged: (i) => go(page, i),
                    ),
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(size: box.biggest),
                      child: KeyedSubtree(
                        key: ValueKey((page, section)),
                        child: Builder(builder: _demo),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  AetherIcons _studioIcon(GallerySection section) => switch (section) {
    GallerySection.materials => AetherIcons.layers,
    GallerySection.playground => AetherIcons.widgets,
    GallerySection.menuMotion => AetherIcons.menu,
    _ => AetherIcons.palette,
  };

  Widget _demo(BuildContext context) {
    void back() => go(0);
    final label = sections[page][section];
    switch (label) {
      case GallerySection.menuMotion:
        return const MenuMotionPage();
      case GallerySection.materials:
        return MaterialLab(settings: lighting, theme: data);
      case GallerySection.playground:
        return Playground(
          theme: data,
          onTheme: update,
          swatches: _swatches(),
          onStudio: () => openStudio(GallerySection.studio),
        );
      case GallerySection.workspace:
        return NavigationPage(onBack: back);
      case GallerySection.chrome:
      case GallerySection.files:
        return DesktopPage(
          onBack: back,
          filesOnly: label == GallerySection.files,
        );
      case GallerySection.projects:
      case GallerySection.schedule:
        return DataPickersPage(
          onBack: back,
          scheduleFirst: label == GallerySection.schedule,
        );
      case GallerySection.media:
      case GallerySection.sheets:
      case GallerySection.pages:
        return MobileMediaPage(onBack: back, focus: label);
      default:
        break;
    }
    final child = switch (label) {
      GallerySection.studio => _studio(context),
      GallerySection.primitives => const Primitives(),
      GallerySection.playback => const ControlsPage(),
      GallerySection.mixer => const ControlsPage(choicesFirst: true),
      GallerySection.confirmations ||
      GallerySection.dialogs ||
      GallerySection.menus => OverlaysPage(
        actionsFirst: label != GallerySection.menus,
      ),
      _ => FormsFeedbackPage(section: label),
    };
    final width = MediaQuery.sizeOf(context).width;
    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.all(width < 600 ? 16 : 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: child,
        ),
      ),
    );
  }

  Widget _swatches() => Row(
    children: [
      for (final seed in seeds)
        Expanded(
          child: _Seed(
            color: Color(0xff000000 | seed),
            onSelect: (color) => update(data.copyWith(seedColor: color)),
          ),
        ),
    ],
  );

  Widget _studio(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final dark = c.scheme.brightness == Brightness.dark;

    final theme = data.copyWith(
      reduceMotion: AetherTheme.motionOf(context).reduceMotion,
    );
    final t = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= 810;
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(theme.shapes.lgIncreased),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Theme', style: t.titleLarge),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: Text('Accent seed', style: t.labelLarge)),
                SizedBox(
                  width: 118,
                  child: AetherTextField(
                    key: ValueKey((data.seedColor, _seedRevision)),
                    initialValue: data.seedColor
                        .toARGB32()
                        .toRadixString(16)
                        .substring(2)
                        .toUpperCase(),
                    prefix: '#',
                    hintText: 'RRGGBB',
                    tabularFigures: true,
                    semanticLabel: 'Accent seed',
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp('[a-fA-F0-9]')),
                      LengthLimitingTextInputFormatter(6),
                    ],
                    onSubmitted: (value) {
                      if (value.length == 6) {
                        update(
                          data.copyWith(
                            seedColor: Color(
                              0xff000000 | int.parse(value, radix: 16),
                            ),
                          ),
                        );
                      } else {
                        setState(() {
                          _seedRevision++;
                        });
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _swatches(),
            const SizedBox(height: 14),
            Text('Color scheme', style: t.labelLarge),
            const SizedBox(height: 8),
            AetherComboBox<DynamicSchemeVariant>(
              value: data.variant,
              items: DynamicSchemeVariant.values,
              labelFor: (v) => switch (v) {
                DynamicSchemeVariant.tonalSpot => 'Tonal spot',
                DynamicSchemeVariant.fruitSalad => 'Fruit salad',
                _ => v.name[0].toUpperCase() + v.name.substring(1),
              },
              onChanged: (v) => update(data.copyWith(variant: v)),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: Text('Contrast', style: t.labelLarge)),
                Text(
                  '${(data.contrastLevel * 100).round()}%',
                  style: theme.typography.monoBody,
                ),
              ],
            ),
            AetherSlider(
              key: const ValueKey('contrast'),
              value: data.contrastLevel,
              divisions: 20,
              decimals: 2,
              semanticLabel: 'Contrast',
              onChanged: (v) => update(data.copyWith(contrastLevel: v)),
            ),
            Text('Density', style: t.labelLarge),
            const SizedBox(height: 8),
            AetherSegmentedControl<AetherDensity>(
              dynamicLift: true,
              segments: const [
                AetherSegment(value: AetherDensity.compact, label: 'Compact'),
                AetherSegment(value: AetherDensity.standard, label: 'Standard'),
                AetherSegment(value: AetherDensity.touch, label: 'Touch'),
              ],
              value: data.density,
              onChanged: (v) => update(data.copyWith(density: v)),
            ),
            const SizedBox(height: 12),
            AetherSwitch(
              key: const ValueKey('reduce-motion'),
              label: 'Reduce motion',
              value: theme.motion.reduceMotion,
              onChanged: MediaQuery.disableAnimationsOf(context)
                  ? null
                  : (v) => update(data.copyWith(reduceMotion: v)),
            ),
            const SizedBox(height: 8),
            Divider(color: c.outlineVariant),
            const SizedBox(height: 12),
            Text('Surface tones', style: t.labelLarge),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Row(
                children: [
                  for (final (i, color) in [
                    c.surfaceContainerLowest,
                    c.surfaceContainerLow,
                    c.surfaceContainer,
                    c.surfaceContainerHigh,
                    c.surfaceContainerHighest,
                  ].indexed)
                    Expanded(
                      child: Container(
                        height: 42,
                        color: color,
                        alignment: Alignment.center,
                        child: Text(
                          (dark
                                  ? [4, 11, 15, 20, 26]
                                  : [100, 96, 94, 92, 90])[i]
                              .toString(),
                          style: theme.typography.monoBody,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final appearance = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        panel,
        DecoratedBox(
          decoration: BoxDecoration(
            color: c.surfaceContainerLow,
            borderRadius: BorderRadius.circular(theme.shapes.lgIncreased),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 20,
              vertical: wide ? 20 : 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                if (wide) Text('Shape & color', style: t.titleLarge),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final (i, shape) in [
                      AetherShapeType.clover,
                      AetherShapeType.cookie7,
                      AetherShapeType.squircle,
                      AetherShapeType.softBurst,
                    ].indexed)
                      Flexible(
                        child: AetherExpressiveShape(
                          size: 56,
                          shape: shape,
                          color: [
                            c.primary,
                            c.tertiary,
                            c.success,
                            c.warning,
                          ][i],
                          glowRadius: 10,
                          highlight: .6,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
    final preview = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        const MotionPanel(),
        const _ScopePreview(),
        AetherCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text('Rendering & viewport', style: t.titleLarge),
              AetherSwitch(
                label: 'Reduce transparency',
                value: data.accessibility.reduceTransparency,
                onChanged: (v) => update(data.copyWith(reduceTransparency: v)),
              ),
              AetherSwitch(
                label: 'Force Canvas fallback',
                value: fallback,
                onChanged: (v) => setState(() => fallback = v),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final size in <double?>[null, 390, 840, 1440])
                    ChoiceChip(
                      label: Text(size == null ? 'Auto' : '${size.toInt()} dp'),
                      selected: viewport == size,
                      onSelected: (_) => setState(() => viewport = size),
                    ),
                ],
              ),
              for (final (name, value, max, change)
                  in <(String, double, double, ValueChanged<double>)>[
                    ('Safe area', safe, 64, (v) => setState(() => safe = v)),
                    (
                      'Keyboard inset',
                      keyboard,
                      300,
                      (v) => setState(() => keyboard = v),
                    ),
                  ]) ...[
                Text('$name   ${value.round()} dp'),
                AetherSlider(
                  value: value,
                  max: max,
                  semanticLabel: name,
                  onChanged: change,
                ),
              ],
            ],
          ),
        ),
      ],
    );
    return wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 24,
            children: [
              SizedBox(width: 336, child: appearance),
              Expanded(child: preview),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [appearance, preview],
          );
  }
}

class _Seed extends StatelessWidget {
  const _Seed({required this.color, required this.onSelect});
  final Color color;
  final ValueChanged<Color> onSelect;
  @override
  Widget build(BuildContext context) {
    final active = AetherTheme.of(context).seedColor == color;
    final label =
        '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
    return Semantics(
      selected: active,
      child: IconButton(
        tooltip: label,
        padding: EdgeInsets.zero,
        onPressed: () => onSelect(color),
        icon: CircleAvatar(
          radius: 13,
          backgroundColor: color,
          child: active
              ? Icon(
                  AetherIcons.check.filled,
                  color: AetherColorMath.ensureContrast(
                    Colors.white,
                    color,
                    4.5,
                  ),
                  size: 18,
                )
              : null,
        ),
      ),
    );
  }
}

class _ScopePreview extends StatelessWidget {
  const _ScopePreview();
  @override
  Widget build(BuildContext context) {
    final dark =
        AetherTheme.colorsOf(context).scheme.brightness == Brightness.dark;
    const local = AetherDensity.compact;
    final examples = [
      const _Sample('Inherited'),
      AetherThemeScope(
        colorMode: dark ? AetherColorMode.light : AetherColorMode.dark,
        child: const AetherThemeScope(
          density: local,
          accentSeed: Color(0xff0f766e),
          child: _Sample('Nested scope'),
        ),
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= 470
          ? Row(
              children: [
                Expanded(child: examples.first),
                const SizedBox(width: 12),
                Expanded(child: examples.last),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                examples.first,
                const SizedBox(height: 12),
                examples.last,
              ],
            ),
    );
  }
}

class _Sample extends StatelessWidget {
  const _Sample(this.title);
  final String title;
  @override
  Widget build(BuildContext context) {
    final a = AetherTheme.of(context);
    final c = a.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(a.shapes.lg),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            '${a.brightness.name}  /  ${a.density.name}',
            style: a.typography.monoBody.copyWith(color: c.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: Row(
              children: [
                Container(
                  height: a.metrics.controlHeight,
                  padding: EdgeInsets.symmetric(
                    horizontal: a.metrics.formPaddingH,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.primary,
                    borderRadius: BorderRadius.circular(a.shapes.sm),
                  ),
                  child: Text(
                    '${a.metrics.controlHeight.toInt()} dp',
                    style: TextStyle(color: c.onPrimary),
                  ),
                ),
                const Spacer(),
                for (final color in [c.info, c.success, c.warning, c.danger])
                  Padding(
                    padding: const EdgeInsets.only(left: 5),
                    child: CircleAvatar(radius: 7, backgroundColor: color),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
