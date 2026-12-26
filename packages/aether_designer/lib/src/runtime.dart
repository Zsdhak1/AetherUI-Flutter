import 'dart:convert';
import 'dart:math' as math;

import 'package:aether_ui/aether_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'model.dart';

/// The editor, PNG capture and exported screens use this same component registry.
class DesignSurface extends StatelessWidget {
  const DesignSurface({
    super.key,
    required this.design,
    required this.page,
    this.interactive = false,
    this.onAction,
    this.onNavigate,
    this.overrides = const {},
    this.viewport,
  });
  final Design design;
  final Sheet page;
  final bool interactive;
  final ValueChanged<String>? onAction, onNavigate;
  final Map<String, Rect> overrides;
  final Size? viewport;
  @override
  Widget build(BuildContext context) {
    final size = viewport ?? page.size;
    final theme = AetherThemeData(
      seedColor: colorOf(design.seed),
      brightness: design.dark ? Brightness.dark : Brightness.light,
    );
    final delta = Size(size.width - page.width, size.height - page.height);
    return SizedBox.fromSize(
      size: size,
      child: Theme(
        data: theme.toThemeData(),
        child: AetherTheme(
          data: theme,
          child: AetherOverlayHost(
            child: Material(
              color: page.background == ''
                  ? theme.colors.surface
                  : colorOf(page.background),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  for (final l in page.layers)
                    if (!l.hidden)
                      Positioned.fromRect(
                        key: ValueKey(l.id),
                        rect: overrides[l.id] ?? anchored(l, delta),
                        child: ClipRect(
                          child: ExcludeFocus(
                            excluding: !interactive,
                            child: IgnorePointer(
                              ignoring: !interactive,
                              child: Component(
                                layer: l,
                                interactive: interactive,
                                onTap: () {
                                  if (l.type == 'button' &&
                                      l.s('target') != '') {
                                    onNavigate?.call(l.s('target'));
                                  }
                                  onAction?.call(l.id);
                                },
                              ),
                            ),
                          ),
                        ),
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

class Component extends StatefulWidget {
  const Component({
    super.key,
    required this.layer,
    this.onTap,
    this.interactive = false,
  });
  final Layer layer;
  final bool interactive;
  final VoidCallback? onTap;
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
        ? colorOf(l.s('color'))
        : null;
    final icon = p['icon'] is String && p['icon'] != ''
        ? AetherIcons.values.byName(l.s('icon'))
        : null;
    final value = simulated ?? p['value'] ?? p['checked'] ?? p['index'];
    switch (l.type) {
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
              height: 1.18,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 16,
          ),
        );
      case 'panel':
        return DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(l.n('radius')),
            border: l.flag('border')
                ? Border.all(color: palette.outlineVariant)
                : null,
          ),
        );
      case 'card':
        return AetherCard(
          variant: AetherCardVariant.values.byName(l.s('variant')),
          borderRadius: BorderRadius.circular(l.n('radius')),
          padding: EdgeInsets.zero,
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
        if (_encoded != l.s('asset')) {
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
        return _image == null
            ? placeholder
            : Image(
                image: _image!,
                fit: BoxFit.values.byName(l.s('fit')),
                errorBuilder: (_, _, _) => placeholder,
              );
      case 'divider':
        return Center(
          child: AetherDivider(axis: Axis.values.byName(l.s('axis'))),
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
      'button' => AetherButton(
        label: label,
        variant: AetherButtonVariant.values.byName(l.s('variant')),
        tone: tone,
        pill: l.flag('pill'),
        leadingIcon: icon,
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
        onPressed: widget.onTap,
      ),
      'badge' => AetherBadge(label: label, tone: tone),
      'input' => AetherTextField(hintText: label, enabled: enabled),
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
          'input' => 130.0,
          'slider' => 100.0,
          _ => 80.0,
        };
        final w = math.max(minWidth, b.maxWidth);
        final h = math.max(l.type == 'input' ? 54.0 : 44.0, b.maxHeight);
        final centered = {'badge', 'tag', 'switch', 'check'}.contains(l.type);
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: w,
            height: h,
            child: centered
                ? Center(child: control)
                : l.type == 'button'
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
