import 'package:aether_ui/aether_ui.dart';
import 'package:material_ui/material_ui.dart';

enum _Sample {
  button('Button', 'AetherButton', 'Press and hold, then release.'),
  toggle('Switch', 'AetherSwitch', 'Drag the thumb or tap to toggle.'),
  segments(
    'Segmented control',
    'AetherSegmentedControl',
    'Drag across the track. Reverse direction before releasing.',
  ),
  input('Text field', 'AetherTextField', 'Click to focus. Press Esc to clear.'),
  menu('Menu', 'AetherMenu', 'Open the menu, then try the arrow keys.'),
  shape(
    'Expressive button',
    'AetherExpressiveButton',
    'Press to morph between the two shapes.',
  );

  const _Sample(this.title, this.type, this.hint);
  final String title, type, hint;
}

/// Uses the library controls themselves, including the thumbnails.
class Playground extends StatefulWidget {
  const Playground({
    super.key,
    required this.theme,
    required this.onTheme,
    required this.swatches,
    required this.onStudio,
  });
  final AetherThemeData theme;
  final ValueChanged<AetherThemeData> onTheme;
  final Widget swatches;
  final VoidCallback onStudio;

  @override
  State<Playground> createState() => _PlaygroundState();
}

class _PlaygroundState extends State<Playground> {
  _Sample sample = _Sample.segments;
  AetherControlSize size = AetherControlSize.standard;
  AetherButtonVariant variant = AetherButtonVariant.filled;
  final text = AetherTextFieldController(text: 'Aether UI');
  int selected = 1, count = 0;
  bool icons = true, lift = true, value = true, pressed = false;
  bool pill = true, magnetic = true, spin = false, enabled = true;
  bool invalid = false, pinned = false, compare = false;
  String lastAction = 'Options';
  final scroll = ScrollController();

  @override
  void dispose() {
    scroll.dispose();
    text.dispose();
    super.dispose();
  }

  void select(_Sample s) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      sample = s;
      enabled = true;
    });
    if (scroll.hasClients && scroll.offset > 0) scroll.jumpTo(0);
  }

  void reset() {
    setState(() {
      size = AetherControlSize.standard;
      enabled = icons = lift = pill = magnetic = value = true;
      invalid = spin = pressed = pinned = compare = false;
      variant = AetherButtonVariant.filled;
      count = 0;
      selected = 1;
      lastAction = 'Options';
      text.text = 'Aether UI';
    });
  }

  Widget preview() {
    final icon = icons;
    switch (sample) {
      case _Sample.segments:
        Widget track(bool dynamicLift) => ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: LayoutBuilder(
            builder: (_, box) {
              final glyphs = icon && box.maxWidth >= 320;
              return AetherSegmentedControl<int>(
                key: ValueKey(dynamicLift ? 'lift-track' : 'original-track'),
                size: size,
                value: selected,
                dynamicLift: dynamicLift,
                segments: [
                  AetherSegment(
                    value: 0,
                    label: 'Overview',
                    icon: glyphs ? AetherIcons.dashboard : null,
                  ),
                  AetherSegment(
                    value: 1,
                    label: 'Editor',
                    icon: glyphs ? AetherIcons.code : null,
                  ),
                  AetherSegment(
                    value: 2,
                    label: 'Preview',
                    icon: glyphs ? AetherIcons.visibility : null,
                  ),
                ],
                onChanged: enabled ? (v) => setState(() => selected = v) : null,
              );
            },
          ),
        );

        if (!compare) return track(lift);
        return Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 14,
          children: [
            for (final enhanced in [false, true])
              Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  AetherText(
                    enhanced ? 'Dynamic lift' : 'Original',
                    role: AetherTypeRole.labelMedium,
                    color: AetherTheme.colorsOf(context).onSurfaceVariant,
                  ),
                  track(enhanced),
                ],
              ),
          ],
        );
      case _Sample.button:
        return AetherButton(
          label: count == 0 ? 'Add item' : 'Added  $count',
          leadingIcon: icon ? AetherIcons.add : null,
          variant: variant,
          size: size,
          pill: pill,
          magneticHover: magnetic,
          onPressed: enabled ? () => setState(() => count++) : null,
        );
      case _Sample.toggle:
        return AetherSwitch(
          size: size,
          label: 'Sync changes',
          value: value,
          checkedIcon: icon ? AetherIcons.check : null,
          uncheckedIcon: icon ? AetherIcons.close : null,
          onChanged: enabled ? (v) => setState(() => value = v) : null,
        );
      case _Sample.input:
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 330),
          child: AetherTextField(
            controller: text,
            semanticLabel: 'Project name',
            hintText: 'Project name',
            leadingIcon: icon ? AetherIcons.folder : null,
            size: size,
            clearable: true,
            enabled: enabled,
            invalid: invalid,
          ),
        );
      case _Sample.menu:
        return AetherMenu(
          trigger: (_, open) => AetherButton(
            label: lastAction,
            size: size,
            trailingIcon: AetherIcons.expandMore,
            variant: AetherButtonVariant.tonal,
            onPressed: enabled ? open : null,
          ),
          items: [
            AetherMenuItem(
              'Pin to top',
              icon: icon ? AetherIcons.pushPin : null,
              checked: pinned,
              onPressed: () => setState(() => pinned = !pinned),
            ),
            for (final (name, glyph) in [
              ('Duplicate', AetherIcons.contentCopy),
              ('Export', AetherIcons.download),
            ])
              AetherMenuItem(
                name,
                icon: icon ? glyph : null,
                onPressed: () => setState(() => lastAction = name),
              ),
            const AetherMenuSeparator(),
            AetherMenuItem(
              'Reset',
              icon: icon ? AetherIcons.refresh : null,
              onPressed: reset,
            ),
          ],
        );
      case _Sample.shape:
        return AetherExpressiveButton(
          semanticLabel: pressed ? 'Pause' : 'Play',
          heroSize: [52.0, 68.0, 84.0][size.index],
          running: pressed,
          spinWhenActive: spin,
          restShape: AetherShapeType.squircle,
          activeShape: AetherShapeType.cookie9,
          magneticHover: magnetic,
          onPressed: enabled ? () => setState(() => pressed = !pressed) : null,
        );
    }
  }

  Widget thumb(_Sample s) {
    const small = AetherControlSize.small;
    return switch (s) {
      _Sample.button => AetherButton(
        label: 'New',
        leadingIcon: AetherIcons.add,
        size: small,
        onPressed: () {},
      ),
      _Sample.toggle => AetherSwitch(
        value: true,
        onChanged: (_) {},
        checkedIcon: AetherIcons.check,
      ),
      _Sample.segments => SizedBox(
        width: 132,
        child: AetherSegmentedControl<int>(
          size: small,
          value: 1,
          onChanged: (_) {},
          segments: const [
            AetherSegment(value: 0, label: 'D'),
            AetherSegment(value: 1, label: 'W'),
            AetherSegment(value: 2, label: 'M'),
          ],
        ),
      ),
      _Sample.input => const SizedBox(
        width: 132,
        child: AetherTextField(
          readOnly: true,
          size: small,
          leadingIcon: AetherIcons.search,
          hintText: 'Search',
        ),
      ),
      _Sample.menu => AetherButton(
        label: 'Options',
        trailingIcon: AetherIcons.expandMore,
        variant: AetherButtonVariant.tonal,
        size: small,
        onPressed: () {},
      ),
      _Sample.shape => AetherExpressiveButton(
        heroSize: 38,
        restShape: AetherShapeType.cookie7,
        icon: AetherIcons.star,
        semanticLabel: 'Star',
        onPressed: () {},
      ),
    };
  }

  Widget tile(_Sample s, double height) {
    final c = AetherTheme.colorsOf(context);
    final active = sample == s;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(widget.theme.shapes.md),
      side: active ? BorderSide(color: c.primary, width: 1.5) : BorderSide.none,
    );
    return Semantics(
      selected: active,
      button: true,
      label: s.title,
      child: Material(
        color: active
            ? Color.alphaBlend(
                c.primary.withValues(alpha: .085),
                c.surfaceContainerLow,
              )
            : c.surfaceContainerLow,
        shape: shape,
        child: InkWell(
          key: ValueKey('choose-${s.name}'),
          customBorder: shape,
          onTap: () => select(s),
          child: SizedBox(
            height: height,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: ExcludeSemantics(
                        child: ExcludeFocus(
                          child: IgnorePointer(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: thumb(s),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                  child: ExcludeSemantics(
                    child: AetherText(
                      s.title,
                      role: AetherTypeRole.labelLarge,
                      emphasized: active,
                      color: active ? c.primary : c.onSurfaceVariant,
                      maxLines: 1,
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

  Widget display(double height, bool wide) {
    final c = AetherTheme.colorsOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(widget.theme.shapes.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 14, 0),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: wide
                      ? AetherText(
                          sample.title,
                          role: AetherTypeRole.titleLarge,
                          emphasized: true,
                        )
                      : AetherComboBox<_Sample>(
                          items: _Sample.values,
                          value: sample,
                          labelFor: (s) => s.title,
                          onChanged: (s) {
                            if (s != null) select(s);
                          },
                        ),
                ),
                if (sample == _Sample.segments && wide)
                  AetherButton(
                    key: const ValueKey('compare'),
                    label: compare ? 'Single preview' : 'Compare',
                    variant: compare
                        ? AetherButtonVariant.tonal
                        : AetherButtonVariant.text,
                    size: AetherControlSize.small,
                    leadingIcon: AetherIcons.splitscreen,
                    onPressed: () => setState(() => compare = !compare),
                  )
                else if (sample == _Sample.segments)
                  Tooltip(
                    message: compare
                        ? 'Single preview'
                        : 'Compare with original',
                    child: AetherIconButton(
                      key: const ValueKey('compare'),
                      semanticLabel: 'Compare with original',
                      icon: AetherIcons.splitscreen,
                      selected: compare,
                      variant: compare
                          ? AetherIconButtonVariant.tonal
                          : AetherIconButtonVariant.standard,
                      onChanged: (v) => setState(() => compare = v),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: sample == _Sample.segments && compare
                ? height.clamp(212.0, double.infinity)
                : height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: CustomPaint(
                painter: _Dots(c.onSurface.withValues(alpha: .10)),
                child: Center(
                  child: KeyedSubtree(key: ValueKey(sample), child: preview()),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: AetherText(
              enabled
                  ? (sample == _Sample.segments && compare
                        ? 'Drag each handle to compare lift and shadow.'
                        : sample.hint)
                  : 'Enable the control in Properties to interact.',
              textAlign: TextAlign.center,
              role: AetherTypeRole.bodySmall,
              color: c.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget inspector() {
    final t = widget.theme;
    final c = AetherTheme.colorsOf(context);
    Widget caption(String label) => AetherText(
      label,
      role: AetherTypeRole.labelLarge,
      color: c.onSurfaceVariant,
    );
    Widget toggle(String title, bool checked, ValueChanged<bool>? change) =>
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: change == null ? null : () => change(!checked),
                child: AetherText(title),
              ),
            ),
            Semantics(
              label: title,
              child: AetherSwitch(
                key: ValueKey(title),
                value: checked,
                onChanged: change,
              ),
            ),
          ],
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          children: [
            const Expanded(
              child: AetherText(
                'Properties',
                role: AetherTypeRole.titleMedium,
                emphasized: true,
              ),
            ),
            Tooltip(
              message: 'Reset samples',
              child: AetherIconButton(
                icon: AetherIcons.restartAlt,
                semanticLabel: 'Reset samples',
                onPressed: reset,
              ),
            ),
          ],
        ),
        caption('Size'),
        AetherSegmentedControl<AetherControlSize>(
          dynamicLift: true,
          segments: const [
            AetherSegment(value: AetherControlSize.small, label: 'Small'),
            AetherSegment(value: AetherControlSize.standard, label: 'Standard'),
            AetherSegment(value: AetherControlSize.large, label: 'Large'),
          ],
          value: size,
          onChanged: (v) => setState(() => size = v),
        ),
        if (sample == _Sample.button)
          AetherComboBox<AetherButtonVariant>(
            items: AetherButtonVariant.values,
            value: variant,
            labelFor: (v) => v.name[0].toUpperCase() + v.name.substring(1),
            onChanged: (v) {
              if (v != null) setState(() => variant = v);
            },
          ),
        toggle('Enabled', enabled, (v) => setState(() => enabled = v)),
        if (sample != _Sample.shape)
          toggle('Show icons', icons, (v) => setState(() => icons = v)),
        if (sample == _Sample.segments && !compare)
          toggle('Dynamic lift', lift, (v) => setState(() => lift = v)),
        if (sample == _Sample.input)
          toggle('Error state', invalid, (v) => setState(() => invalid = v)),
        if (sample == _Sample.button)
          toggle('Pill shape', pill, (v) => setState(() => pill = v)),
        if (sample == _Sample.shape)
          toggle('Spin when active', spin, (v) => setState(() => spin = v)),
        if (sample == _Sample.shape || sample == _Sample.button)
          toggle(
            'Magnetic hover',
            magnetic,
            (v) => setState(() => magnetic = v),
          ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 4),
          child: AetherDivider(),
        ),
        const AetherText(
          'Appearance',
          role: AetherTypeRole.titleMedium,
          emphasized: true,
        ),
        caption('Accent color'),
        widget.swatches,
        caption('Density'),
        AetherSegmentedControl<AetherDensity>(
          dynamicLift: true,
          value: t.density,
          onChanged: (d) => widget.onTheme(t.copyWith(density: d)),
          segments: const [
            AetherSegment(value: AetherDensity.compact, label: 'Compact'),
            AetherSegment(value: AetherDensity.standard, label: 'Standard'),
            AetherSegment(value: AetherDensity.touch, label: 'Touch'),
          ],
        ),
        toggle(
          'Reduce motion',
          AetherTheme.motionOf(context).reduceMotion,
          MediaQuery.disableAnimationsOf(context)
              ? null
              : (v) => widget.onTheme(t.copyWith(reduceMotion: v)),
        ),
        AetherButton(
          label: 'Theme & Motion',
          variant: AetherButtonVariant.tonal,
          leadingIcon: AetherIcons.palette,
          trailingIcon: AetherIcons.arrowForward,
          onPressed: widget.onStudio,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 820;
      final c = AetherTheme.colorsOf(context);
      final gap = wide ? 24.0 : 16.0;
      final available = box.maxHeight;
      final panel = Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: c.surfaceContainerLow,
          borderRadius: BorderRadius.circular(widget.theme.shapes.lg),
        ),
        child: inspector(),
      );
      final tileHeight = ((available - 318) * .36).clamp(103.0, 158.0);
      final stageHeight = wide
          ? (available - 2 * tileHeight - 208).clamp(152.0, 336.0)
          : 144.0;
      final stage = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          display(stageHeight, wide),
          if (wide) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(
                  child: AetherText(
                    'Components',
                    role: AetherTypeRole.titleMedium,
                    emphasized: true,
                  ),
                ),
                Text(
                  sample.type,
                  style: widget.theme.typography.monoBody.copyWith(
                    color: c.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (int row = 0; row < 2; row++)
              Padding(
                padding: EdgeInsets.only(bottom: row == 0 ? 12 : 0),
                child: Row(
                  spacing: 12,
                  children: [
                    for (final s in _Sample.values.skip(row * 3).take(3))
                      Expanded(child: tile(s, tileHeight)),
                  ],
                ),
              ),
          ] else ...[
            SizedBox(height: gap),
            panel,
          ],
        ],
      );
      return Padding(
        padding: EdgeInsets.fromLTRB(gap, 4, gap, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 20,
          children: [
            Expanded(
              child: SingleChildScrollView(
                controller: scroll,
                primary: false,
                padding: EdgeInsets.only(bottom: gap),
                child: stage,
              ),
            ),
            if (wide)
              SizedBox(
                width: 300,
                child: SingleChildScrollView(
                  primary: false,
                  padding: EdgeInsets.only(bottom: gap),
                  child: panel,
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _Dots extends CustomPainter {
  const _Dots(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = color;
    for (double x = size.width / 2 % 16; x < size.width; x += 16) {
      for (double y = size.height / 2 % 16; y < size.height; y += 16) {
        canvas.drawCircle(Offset(x, y), .8, ink);
      }
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.color != color;
}
