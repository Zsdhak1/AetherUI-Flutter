import 'dart:convert';
import 'dart:math' as math;

import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/surface_lab.dart';
import 'package:material_ui/material_ui.dart';

import 'layout.dart';
import 'model.dart';

/// The editor, PNG capture and exported screens use this same component registry.
class DesignSurface extends StatefulWidget {
  const DesignSurface({
    super.key,
    required this.design,
    required this.page,
    this.interactive = false,
    this.onAction,
    this.onNavigate,
    this.overrides = const {},
    this.copyPreview = false,
    this.viewport,
    this.preloadedImages = const {},
  });
  final Design design;
  final Sheet page;
  final bool interactive;
  final ValueChanged<String>? onAction, onNavigate;
  final Map<String, Rect> overrides;
  final bool copyPreview;
  final Size? viewport;
  final Map<String, ImageProvider> preloadedImages;
  @override
  State<DesignSurface> createState() => _DesignSurfaceState();
}

/// On a pointer move only rectangles change. Reuse the immutable widget
/// subtrees and the theme until a document revision changes the layers.
class _DesignSurfaceState extends State<DesignSurface> {
  late AetherThemeData theme;
  late AetherBacklightStyle backlight;
  late List<Widget> children;
  void rebuild() {
    final design = widget.design;
    theme = AetherThemeData(
      seedColor: colorOf(design.seed),
      brightness: design.dark ? Brightness.dark : Brightness.light,
      variant: DynamicSchemeVariant.values.byName(design.variant),
      contrastLevel: design.contrastLevel,
      density: AetherDensity.values.byName(design.density),
    );
    final mode = AetherBacklightMode.values.byName(design.backlightMode);
    backlight = mode == AetherBacklightMode.off
        ? const AetherBacklightStyle.off()
        : AetherBacklightStyle(
            mode: mode,
            tone: AetherTone.values.byName(design.backlightTone),
            intensity: design.backlightIntensity,
          );
    children = [for (final l in widget.page.layers) content(l)];
  }

  @override
  void initState() {
    super.initState();
    rebuild();
  }

  @override
  void didUpdateWidget(DesignSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page ||
        oldWidget.design != widget.design ||
        oldWidget.interactive != widget.interactive ||
        oldWidget.preloadedImages != widget.preloadedImages) {
      rebuild();
    }
  }

  Widget content(Layer l) => ClipRect(
    child: ExcludeFocus(
      excluding: !widget.interactive,
      child: IgnorePointer(
        ignoring: !widget.interactive,
        child: Opacity(
          opacity: l.n('opacity'),
          child: Component(
            layer: l,
            design: widget.design,
            backlight: backlight,
            imageProvider: widget.preloadedImages[l.id],
            preloadedImages: widget.preloadedImages,
            interactive: widget.interactive,
            onNavigate: widget.onNavigate,
            onTap: () {
              if (l.p.containsKey('target') && l.s('target') != '') {
                widget.onNavigate?.call(l.s('target'));
              }
              widget.onAction?.call(l.id);
            },
          ),
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final size = widget.viewport ?? page.size;
    final overrides = widget.overrides;
    final copyPreview = widget.copyPreview;
    final delta = Size(size.width - page.width, size.height - page.height);
    final responsive = page.flows.isNotEmpty && size != page.size
        ? responsiveRects(page, size)
        : const <String, Rect>{};
    final surfaceEnabled = widget.design.surfacePreset != 'none';
    final surfacePreset = surfaceEnabled
        ? AetherSurfacePreset.values.byName(widget.design.surfacePreset)
        : AetherSurfacePreset.standard;
    return SizedBox.fromSize(
      size: size,
      child: Theme(
        data: theme.toThemeData(),
        child: AetherTheme(
          data: theme,
          child: AetherSurfaceLab.preset(
            surfacePreset,
            enabled: surfaceEnabled,
            child: AetherOverlayHost(
              child: Material(
                color: page.background == ''
                    ? theme.colors.surface
                    : resolveColor(page.background, theme.colors),
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    for (final (index, l) in page.layers.indexed)
                      if (!l.hidden)
                        Positioned.fromRect(
                          key: ValueKey(l.id),
                          rect:
                              (copyPreview ? null : overrides[l.id]) ??
                              responsive[l.id] ??
                              anchored(l, delta),
                          child: children[index],
                        ),
                    if (copyPreview)
                      for (final l in page.layers)
                        if (!l.hidden && overrides.containsKey(l.id))
                          Positioned.fromRect(
                            rect: overrides[l.id]!,
                            key: ValueKey('ghost-${l.id}'),
                            child: content(l),
                          ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Component extends StatefulWidget {
  const Component({
    super.key,
    required this.layer,
    this.design,
    this.backlight,
    this.onTap,
    this.onNavigate,
    this.interactive = false,
    this.imageProvider,
    this.preloadedImages = const {},
    this.imagePrefix = '',
    this.depth = 0,
  });
  final Layer layer;
  final Design? design;
  final AetherBacklightStyle? backlight;
  final bool interactive;
  final VoidCallback? onTap;
  final ValueChanged<String>? onNavigate;
  final ImageProvider? imageProvider;
  final Map<String, ImageProvider> preloadedImages;
  final String imagePrefix;
  final int depth;
  @override
  State<Component> createState() => _ComponentState();
}

class _ComponentState extends State<Component> {
  Object? simulated;
  ImageProvider? _image;
  String? _encoded;
  @override
  void didUpdateWidget(Component oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.interactive || oldWidget.layer.id != widget.layer.id) {
      simulated = null;
    }
  }

  void setValue(Object? v) {
    if (!widget.interactive) return;
    setState(() => simulated = v);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.layer;
    final p = l.p;
    final label = p['text'] as String? ?? '';
    final enabled = p['enabled'] != false;
    final tone = AetherTone.values.byName(p['tone'] as String? ?? 'primary');
    final palette = AetherTheme.colorsOf(context);
    final color = p['color'] is String && p['color'] != ''
        ? resolveColor(l.s('color'), palette)
        : null;
    final icon = p['icon'] is String && p['icon'] != ''
        ? AetherIcons.values.byName(l.s('icon'))
        : null;
    final backlight =
        widget.backlight != null && widget.backlight!.mode.isVisible
        ? widget.backlight
        : null;
    final value = simulated ?? p['value'] ?? p['checked'] ?? p['index'];
    switch (l.type) {
      case 'instance':
        final design = widget.design;
        final compId = l.s('componentId');
        if (design == null ||
            compId.isEmpty ||
            !design.components.containsKey(compId) ||
            widget.depth >= 8) {
          return DecoratedBox(
            decoration: BoxDecoration(
              color: palette.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.outlineVariant),
            ),
            child: Center(
              child: AetherIcon(
                AetherIcons.layers,
                color: palette.onSurfaceVariant,
                size: 24,
              ),
            ),
          );
        }
        final slots = resolveInstanceLayers(design, l);
        final prefix = '${widget.imagePrefix}${l.id}:';
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            for (final slot in slots)
              if (!slot.hidden)
                Positioned.fromRect(
                  key: ValueKey('${l.id}:${slot.id}'),
                  rect: slot.rect,
                  child: ClipRect(
                    child: Opacity(
                      opacity: slot.n('opacity'),
                      child: Component(
                        layer: slot,
                        design: design,
                        backlight: widget.backlight,
                        interactive: widget.interactive,
                        imageProvider:
                            widget.preloadedImages['$prefix${slot.id}'] ??
                            widget.preloadedImages[slot.id],
                        preloadedImages: widget.preloadedImages,
                        imagePrefix: prefix,
                        depth: widget.depth + 1,
                        onNavigate: widget.onNavigate,
                        onTap: () {
                          if (slot.p.containsKey('target') &&
                              slot.s('target') != '') {
                            widget.onNavigate?.call(slot.s('target'));
                          }
                          widget.onTap?.call();
                        },
                      ),
                    ),
                  ),
                ),
          ],
        );
      case 'text':
        final align = TextAlign.values.byName(l.s('align'));
        return Align(
          alignment: align == TextAlign.left
              ? Alignment.centerLeft
              : align == TextAlign.right
              ? Alignment.centerRight
              : Alignment.center,
          child: Text(
            label,
            textAlign: align,
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              color: color ?? palette.onSurface,
              fontSize: l.n('font'),
              fontWeight: l.flag('bold') ? FontWeight.w700 : FontWeight.w400,
              height: l.n('lineHeight'),
              letterSpacing: l.n('tracking'),
              fontStyle: l.flag('italic') ? FontStyle.italic : FontStyle.normal,
              decoration: l.flag('underline')
                  ? TextDecoration.underline
                  : TextDecoration.none,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 16,
          ),
        );
      case 'ellipse':
        final stroke = l.flag('border') ? l.n('strokeWidth') : 0.0;
        return ClipOval(
          child: ColoredBox(
            color: stroke == 0
                ? color!
                : l.s('stroke').isEmpty
                ? palette.outlineVariant
                : resolveColor(l.s('stroke'), palette),
            child: Padding(
              padding: EdgeInsets.all(stroke),
              child: ClipOval(child: ColoredBox(color: color!)),
            ),
          ),
        );
      case 'panel':
        return DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(l.n('radius')),
            border: l.flag('border')
                ? Border.all(
                    color: l.s('stroke').isEmpty
                        ? palette.outlineVariant
                        : resolveColor(l.s('stroke'), palette),
                    width: l.n('strokeWidth'),
                  )
                : null,
          ),
        );
      case 'card':
        return AetherCard(
          variant: AetherCardVariant.values.byName(l.s('variant')),
          borderRadius: BorderRadius.circular(l.n('radius')),
          padding: EdgeInsets.zero,
          backlight: backlight,
          child: const SizedBox.expand(),
        );
      case 'icon':
        return LayoutBuilder(
          builder: (_, b) => Center(
            child: AetherIcon(
              icon!,
              size: b.biggest.shortestSide,
              color: color ?? palette.primary,
            ),
          ),
        );
      case 'image':
        if (widget.imageProvider == null && _encoded != l.s('asset')) {
          _encoded = l.s('asset');
          _image = null;
          if (_encoded!.isNotEmpty) {
            try {
              _image = MemoryImage(base64Decode(_encoded!));
            } on FormatException {
              _image = null;
            }
          }
        }
        final placeholder = ColoredBox(
          color: palette.surfaceContainerHigh,
          child: Center(
            child: AetherIcon(
              AetherIcons.image,
              color: palette.onSurfaceVariant,
              size: 30,
            ),
          ),
        );
        final image = widget.imageProvider ?? _image;
        return image == null
            ? placeholder
            : Image(
                image: image,
                fit: BoxFit.values.byName(l.s('fit')),
                errorBuilder: (_, _, _) => placeholder,
              );
      case 'divider':
        return Center(
          child: AetherDivider(axis: Axis.values.byName(l.s('axis'))),
        );
      case 'ring':
        return LayoutBuilder(
          builder: (_, b) {
            final size = b.biggest.shortestSide;
            return Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AetherBusyIndicator(
                    size: size,
                    value: number(value),
                    running: false,
                    morphing: false,
                    strokeWidth: math.min(size / 4, l.n('thickness')),
                    color: color ?? palette.primary,
                    showTrack: true,
                  ),
                  if (l.flag('percentage'))
                    Text(
                      '${(number(value) * 100).round()}%',
                      style: TextStyle(
                        color: color ?? palette.onSurface,
                        fontSize: size * .18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            );
          },
        );
      case 'skeleton':
        return LayoutBuilder(
          builder: (_, b) => AetherSkeleton(
            width: b.maxWidth,
            height: b.maxHeight,
            active: widget.interactive && l.flag('active'),
          ),
        );
      case 'progress':
        return Center(
          child: AetherProgressBar(
            value: number(value),
            height: l.n('thickness'),
            tone: tone,
            showStopIndicator: false,
          ),
        );
    }
    final control = switch (l.type) {
      'iconButton' => AetherIconButton(
        icon: icon,
        semanticLabel: l.name,
        tone: tone,
        circular: l.flag('circular'),
        variant: AetherIconButtonVariant.values.byName(l.s('variant')),
        backlight: backlight,
        onPressed: enabled ? widget.onTap : null,
      ),
      'fab' => AetherFab(
        icon: icon!,
        tone: tone,
        backlight: backlight,
        onPressed: enabled ? widget.onTap : null,
      ),
      'combo' => AetherComboBox<int>(
        items: List.generate(label.split('|').length, (i) => i),
        labelFor: (i) => label.split('|')[i],
        value: value! as int,
        enabled: enabled,
        searchable: l.flag('searchable'),
        searchHintText: '搜索',
        onChanged: setValue,
      ),
      'number' => AetherSpinBox(
        value: (simulated ?? p['amount'])! as int,
        from: -99999,
        to: 99999,
        onChanged: enabled ? setValue : null,
      ),
      'textarea' => AetherTextArea(
        hintText: label,
        enabled: enabled,
        minLines: 2,
        maxLines: 3,
        showCounter: false,
      ),
      'alert' => AetherInlineAlert(
        message: label,
        compact: true,
        tone: AetherFeedbackTone.values.byName(l.s('status')),
      ),
      'button' => AetherButton(
        label: label,
        variant: AetherButtonVariant.values.byName(l.s('variant')),
        tone: tone,
        pill: l.flag('pill'),
        leadingIcon: icon,
        backlight: backlight,
        onPressed: enabled ? widget.onTap : null,
      ),
      'switch' => AetherSwitch(
        label: label.isEmpty ? null : label,
        tone: tone,
        value: value == true,
        onChanged: enabled ? setValue : null,
      ),
      'check' => AetherCheckBox(
        label: label.isEmpty ? null : label,
        tone: tone,
        value: value == true,
        onChanged: enabled ? setValue : null,
      ),
      'slider' => AetherSlider(
        value: number(value),
        tone: tone,
        onChanged: enabled ? setValue : null,
      ),
      'tag' => AetherTag(
        label: label,
        dot: l.flag('dot'),
        tone: tone,
        backlight: backlight,
        onPressed: widget.onTap,
      ),
      'badge' => AetherBadge(label: label, tone: tone),
      'input' => AetherTextField(
        hintText: label,
        enabled: enabled,
        backlight: backlight,
      ),
      'segments' => AetherSegmentedControl<int>(
        segments: [
          for (final (i, v) in label.split('|').indexed)
            AetherSegment(value: i, label: v),
        ],
        value: value! as int,
        onChanged: setValue,
      ),
      _ => const SizedBox.shrink(),
    };
    // Render small boxes at an accessible intrinsic size, then scale as one unit.
    return LayoutBuilder(
      builder: (_, b) {
        final minWidth = switch (l.type) {
          'segments' => label.split('|').length * 86.0,
          'button' => icon == null ? 84.0 : 118.0,
          'input' || 'combo' || 'number' => 155.0,
          'fab' => 56.0,
          'iconButton' => 40.0,
          'alert' || 'textarea' => 240.0,
          'slider' => 100.0,
          _ => 80.0,
        };
        final w = math.max(minWidth, b.maxWidth);
        final h = math.max(switch (l.type) {
          'input' || 'combo' || 'number' => 56.0,
          'fab' => 56.0,
          'alert' => 64.0,
          'textarea' => 112.0,
          _ => 44.0,
        }, b.maxHeight);
        final centered = {
          'badge',
          'tag',
          'switch',
          'check',
          'fab',
          'iconButton',
        }.contains(l.type);
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: w,
            height: h,
            child: centered
                ? Center(child: control)
                : l.type == 'button' || l.type == 'alert'
                ? control
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [control],
                  ),
          ),
        );
      },
    );
  }
}

/// Navigation and simulated controls are kept separate from the saved design.
class DesignPlayer extends StatefulWidget {
  const DesignPlayer({
    super.key,
    required this.design,
    this.initialPage,
    this.onAction,
    this.responsive = false,
  });
  final Design design;
  final String? initialPage;
  final ValueChanged<String>? onAction;
  final bool responsive;
  @override
  State<DesignPlayer> createState() => _PlayerState();
}

class _PlayerState extends State<DesignPlayer> {
  String? active;
  @override
  Widget build(BuildContext context) {
    final doc = widget.design;
    final p = doc.pages.firstWhere(
      (v) => v.id == (active ?? widget.initialPage),
      orElse: () => doc.pages.first,
    );
    return LayoutBuilder(
      builder: (_, b) {
        final fluid = widget.responsive && b.biggest.isFinite;
        final surface = DesignSurface(
          key: ValueKey(p.id),
          page: p,
          design: doc,
          interactive: true,
          onAction: widget.onAction,
          onNavigate: (v) => setState(() => active = v),
          viewport: fluid ? b.biggest : null,
        );
        return fluid
            ? surface
            : Center(
                child: FittedBox(fit: BoxFit.contain, child: surface),
              );
      },
    );
  }
}
