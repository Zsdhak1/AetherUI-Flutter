import 'dart:async';

import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/surface_lab.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

enum _Dial {
  intensity('Intensity', 85, 150),
  edge('Edge brightness', 34, 80),
  recess('Inset depth', 2, 5, unit: ' dp', step: .25),
  opacity('Opacity', 36, 80),
  distance('Distance', 2, 6, unit: ' dp', step: .25),
  blur('Blur', 6, 18, unit: ' dp', step: .5),
  lift('Lift gain', 160, 300, step: 5),
  parallax('Parallax', 65, 100),
  thickness('Thickness', 1.5, 4, unit: ' dp', step: .25),
  gap('Rest height', 0, 6, unit: ' dp', step: .25),
  rise('Lift travel', 24, 30, unit: ' dp', step: .5),
  pull('Pointer pull', 48, 100),
  detent('Detent strength', 68, 100),
  rebound('Rebound', 78, 100);

  const _Dial(
    this.label,
    this.initial,
    this.max, {
    this.unit = '%',
    this.step = 1,
  });
  final String label, unit;
  final double initial, max, step;
  String format(double value) =>
      '${value.toStringAsFixed(step == .25
          ? 2
          : step == .5
          ? 1
          : 0)}$unit';
}

/// Session state survives a visit to Playground or the full theme editor.
class MaterialLabSettings {
  static const comparisonMode = 4;
  static const depthMode = 5;
  bool tactile = true;
  static const _reference = {
    _Dial.intensity: 60.0,
    _Dial.edge: 32.0,
    _Dial.recess: 5.0,
    _Dial.opacity: 36.0,
    _Dial.distance: 6.0,
    _Dial.blur: 3.5,
    _Dial.lift: 300.0,
    _Dial.parallax: 100.0,
  };
  MaterialLabSettings({bool compare = false, bool depth = false})
    : _view = depth
          ? depthMode
          : compare
          ? comparisonMode
          : null;
  final _groups = List.generate(3, (_) => <_Dial, double>{});
  bool get studying => _view == depthMode;
  bool get comparing => studying || _view == comparisonMode;
  int get _group => studying
      ? 2
      : comparing
      ? 1
      : 0;
  Map<_Dial, double> get _values => _groups[_group];
  final _directions = [0, 1, 3];
  int get _light => _directions[_group];
  set _light(int v) => _directions[_group] = v;
  bool get automatic => _light == 3;
  double _rest = 2;
  double get rest => _rest.clamp(0.0, _read(_Dial.distance));
  int? _view;
  double _initial(_Dial dial) =>
      comparing ? _reference[dial] ?? dial.initial : dial.initial;
  double _read(_Dial dial) => _values[dial] ?? _initial(dial);
  void _reset() {
    _values.clear();
    if (_view == comparisonMode) _rest = 2;
    if (studying) tactile = true;
    _light = studying
        ? 3
        : comparing
        ? 1
        : 0;
  }

  AetherDepth get body => AetherDepth(
    thickness: _read(_Dial.thickness),
    gap: _read(_Dial.gap),
    rise: _read(_Dial.rise),
    pull: _read(_Dial.pull) / 100,
    detent: _read(_Dial.detent) / 100,
    rebound: _read(_Dial.rebound) / 100,
  );

  AetherLighting get lighting => (
    direction: automatic ? 0 : _light - 1.0,
    intensity: _read(_Dial.intensity) / 100,
    edge: _read(_Dial.edge) / 100,
    recess: _read(_Dial.recess),
    opacity: _read(_Dial.opacity) / 100,
    distance: _read(_Dial.distance),
    blur: _read(_Dial.blur),
    lift: _read(_Dial.lift) / 100,
    parallax: _read(_Dial.parallax) / 100,
  );
}

class MaterialLab extends StatefulWidget {
  const MaterialLab({super.key, required this.settings, required this.theme});
  final MaterialLabSettings settings;
  final AetherThemeData theme;
  @override
  State<MaterialLab> createState() => _MaterialLabState();
}

class _MaterialLabState extends State<MaterialLab> {
  MaterialLabSettings get settings => widget.settings;
  final preview = AetherSpringController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    preview.reduceMotion = AetherTheme.motionOf(context).reduceMotion;
  }

  final name = AetherTextFieldController(text: 'Aether UI');
  final fields = List.generate(4, (_) => FocusNode());
  final previewScroll = ScrollController(), editorScroll = ScrollController();
  int segment = 1, counter = 0;
  bool sync = true, favorite = false, copied = false;
  Timer? message;
  static const labels = ['Flat', 'Shadow', 'Relief', 'Dynamic'];
  static const details = [
    'Solid fill',
    'Contact shadow',
    'Raised & inset',
    'Lift & parallax',
  ];
  static const directions = ['Left', 'Top', 'Right', 'Auto'];
  final previewViewport = GlobalKey();
  late final pageLight = AetherPageLight(previewViewport, previewScroll);

  @override
  void dispose() {
    preview.dispose();
    message?.cancel();
    previewScroll.dispose();
    editorScroll.dispose();
    for (final node in fields) {
      node.dispose();
    }
    name.dispose();
    super.dispose();
  }

  void edit(VoidCallback action) => setState(() {
    copied = false;
    action();
  });

  Future<void> copy(int? mode) async {
    final t = widget.theme;
    final output = [
      'Aether UI · Material lab',
      'View: ${settings.studying
          ? "Depth"
          : settings.comparing
          ? "M3 A/B"
          : mode == null
          ? "All"
          : "M$mode"}',
      if (settings.studying)
        'A: M3 · 1 dp → 24 dp'
      else if (settings.comparing)
        'B rest: ${settings.rest.toStringAsFixed(2)} dp',
      '${t.brightness.name} / ${t.density.name} / #${t.seedColor.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
      'Light: ${directions[settings._light]}',
      if (settings.studying) 'Tactile motion: ${settings.tactile}',
      for (final d in _Dial.values.where(_referenceDial))
        '${d.label}: ${d.format(settings._read(d))}',
    ].join('\n');
    try {
      await Clipboard.setData(ClipboardData(text: output));
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Clipboard unavailable')));
      }
      return;
    }
    if (!mounted) return;
    setState(() => copied = true);
    message?.cancel();
    message = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => copied = false);
    });
  }

  bool _referenceDial(_Dial d) =>
      settings.studying || MaterialLabSettings._reference.containsKey(d);

  Widget fieldMenu(int i) => AetherMenu(
    trigger: (_, open) => AetherIconButton(
      icon: AetherIcons.moreHoriz,
      semanticLabel: 'Project options',
      variant: AetherIconButtonVariant.tonal,
      onPressed: open,
    ),
    items: [
      AetherMenuItem(
        'Rename',
        icon: AetherIcons.edit,
        onPressed: () {
          fields[i].requestFocus();
          name.selection = TextSelection(
            baseOffset: 0,
            extentOffset: name.text.length,
          );
        },
      ),
      AetherMenuItem(
        'Favorite',
        icon: AetherIcons.star,
        checked: favorite,
        onPressed: () => setState(() => favorite = !favorite),
      ),
      const AetherMenuSeparator(),
      AetherMenuItem(
        'Reset samples',
        icon: AetherIcons.restartAlt,
        onPressed: () => setState(() {
          name.text = 'Aether UI';
          counter = 0;
          favorite = false;
          sync = true;
          segment = 1;
        }),
      ),
    ],
  );

  Widget specimen(int i, double minHeight) {
    final pair = settings.comparing;
    final depth = settings.studying;
    final body = depth && i == 1 ? settings.body : null;
    final rest = i == 0 ? settings.lighting.distance : settings.rest;
    final c = AetherTheme.colorsOf(context);
    final mono = widget.theme.typography.monoBody;
    return RepaintBoundary(
      key: ValueKey('sample-$i'),
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        decoration: BoxDecoration(
          color: c.surfaceContainerLow,
          borderRadius: BorderRadius.circular(widget.theme.shapes.lg),
        ),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              spacing: 10,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.secondaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    child: Text(
                      pair ? (i == 0 ? 'A' : 'B') : 'M$i',
                      style: mono.copyWith(color: c.onSecondaryContainer),
                    ),
                  ),
                ),
                AetherText(
                  depth
                      ? (i == 0 ? 'M3 · 1 dp' : 'Solid body')
                      : pair
                      ? (i == 0 ? 'Original M3' : 'Soft rest')
                      : labels[i],
                  role: AetherTypeRole.titleMedium,
                  emphasized: true,
                ),
                Expanded(
                  child: AetherText(
                    depth
                        ? (i == 0 ? 'Reference' : 'Adjustable')
                        : pair
                        ? 'Rest  ${rest.toStringAsFixed(2)} dp'
                        : details[i],
                    role: AetherTypeRole.bodySmall,
                    color: c.onSurfaceVariant,
                    maxLines: 1,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 430,
                  minHeight: minHeight - 78,
                ),
                child: AetherSurfaceLab(
                  pageLight: settings.automatic ? pageLight : null,
                  finish: pair ? AetherFinish.dynamic : AetherFinish.values[i],
                  depth: body,
                  tactile: settings.tactile,
                  restDistance: depth
                      ? (i == 0 ? 1 : null)
                      : pair && i == 1
                      ? rest
                      : null,
                  preview: pair ? preview : null,
                  lighting: settings.lighting,
                  child: LayoutBuilder(
                    builder: (context, box) {
                      // Keep the full 24 dp shadow clear of the next control.
                      final gap = depth
                          ? 44.0
                          : pair
                          ? 38.0
                          : (minHeight * .09).clamp(16.0, 32.0);
                      final tight = box.maxWidth < 291;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: gap,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            runAlignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 10,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 8,
                                children: [
                                  AetherButton(
                                    key: ValueKey('new-$i'),
                                    label: 'New',
                                    leadingIcon: AetherIcons.add,
                                    onPressed: () => setState(() {
                                      name.text = 'Project ${++counter}';
                                    }),
                                  ),
                                  AetherExpressiveButton(
                                    semanticLabel: 'Favorite',
                                    heroSize:
                                        widget.theme.metrics.controlHeight + 6,
                                    icon: AetherIcons.star,
                                    activeIcon: AetherIcons.check,
                                    restShape: AetherShapeType.cookie7,
                                    activeShape: AetherShapeType.squircle,
                                    checked: favorite,
                                    spinWhenActive: false,
                                    onPressed: () =>
                                        setState(() => favorite = !favorite),
                                  ),
                                  fieldMenu(i),
                                ],
                              ),
                              AetherSwitch(
                                key: ValueKey('sync-$i'),
                                label: 'Sync',
                                value: sync,
                                checkedIcon: AetherIcons.check,
                                onChanged: (v) => setState(() => sync = v),
                              ),
                            ],
                          ),
                          AetherSegmentedControl<int>(
                            key: ValueKey('track-$i'),
                            value: segment,
                            onChanged: (v) => setState(() => segment = v),
                            segments: [
                              AetherSegment(
                                value: 0,
                                label: 'List',
                                icon: tight ? null : AetherIcons.viewList,
                              ),
                              AetherSegment(
                                value: 1,
                                label: 'Grid',
                                icon: tight ? null : AetherIcons.gridView,
                              ),
                              AetherSegment(
                                value: 2,
                                label: 'Split',
                                icon: tight ? null : AetherIcons.splitscreen,
                              ),
                            ],
                          ),
                          AetherTextField(
                            key: ValueKey('name-$i'),
                            controller: name,
                            focusNode: fields[i],
                            semanticLabel: 'Project name',
                            hintText: 'Project name',
                            clearable: true,
                            leadingIcon: AetherIcons.folder,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget dial(_Dial d) {
    final v = settings._read(d);
    final c = AetherTheme.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: AetherText(d.label, role: AetherTypeRole.bodyMedium),
            ),
            Text(
              d.format(v),
              style: widget.theme.typography.monoBody.copyWith(
                color: c.primary,
              ),
            ),
          ],
        ),
        AetherSlider(
          key: ValueKey('dial-${d.name}'),
          semanticLabel: d.label,
          value: v,
          max: d.max,
          defaultValue: settings._initial(d),
          divisions: (d.max / d.step).round(),
          decimals: d.step == .25
              ? 2
              : d.step == .5
              ? 1
              : 0,
          suffix: d.unit,
          showValueBubble: false,
          size: AetherControlSize.small,
          onChanged:
              !settings.tactile &&
                  settings.studying &&
                  const {_Dial.pull, _Dial.detent, _Dial.rebound}.contains(d)
              ? null
              : (v) => edit(() => settings._values[d] = v),
        ),
      ],
    );
  }

  Widget inspector(int? mode, {bool dense = false}) {
    final c = AetherTheme.colorsOf(context);
    Widget heading(String title, String modes) => Row(
      children: [
        Expanded(
          child: AetherText(
            title,
            role: AetherTypeRole.titleMedium,
            emphasized: true,
          ),
        ),
        AetherText(
          modes,
          role: AetherTypeRole.bodySmall,
          color: c.onSurfaceVariant,
        ),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(widget.theme.shapes.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: dense ? 1 : 5,
          children: [
            Row(
              children: [
                const Expanded(
                  child: AetherText(
                    'Lighting',
                    role: AetherTypeRole.titleMedium,
                    emphasized: true,
                  ),
                ),
                if (dense)
                  Tooltip(
                    message: copied ? 'Copied' : 'Copy settings',
                    child: AetherIconButton(
                      key: const ValueKey('copy-material'),
                      icon: copied
                          ? AetherIcons.check
                          : AetherIcons.contentCopy,
                      semanticLabel: copied ? 'Copied' : 'Copy settings',
                      onPressed: () => copy(mode),
                    ),
                  ),
                Tooltip(
                  message: 'Restore default lighting',
                  child: AetherIconButton(
                    key: const ValueKey('reset-light'),
                    icon: AetherIcons.restartAlt,
                    semanticLabel: 'Restore default lighting',
                    onPressed: () {
                      preview.snapTo(0);
                      edit(settings._reset);
                    },
                  ),
                ),
              ],
            ),
            AetherSegmentedControl<int>(
              key: const ValueKey('light-direction'),
              value: settings._light,
              segments: [
                for (final (i, title) in directions.indexed)
                  AetherSegment(value: i, label: title),
              ],
              onChanged: (v) => edit(() => settings._light = v),
            ),
            const SizedBox(height: 2),
            if (settings.studying) ...[
              const AetherDivider(),
              heading('Body', 'B'),
              dial(_Dial.thickness),
              dial(_Dial.gap),
              dial(_Dial.rise),
              const AetherDivider(),
              Row(
                children: [
                  const Expanded(
                    child: AetherText(
                      'Tactile motion',
                      role: AetherTypeRole.titleMedium,
                      emphasized: true,
                    ),
                  ),
                  Semantics(
                    label: 'Tactile motion',
                    child: AetherSwitch(
                      key: const ValueKey('feel'),
                      value: settings.tactile,
                      onChanged: (v) => edit(() => settings.tactile = v),
                    ),
                  ),
                ],
              ),
              dial(_Dial.pull),
              dial(_Dial.detent),
              dial(_Dial.rebound),
              const AetherDivider(),
              AetherText(
                settings.automatic
                    ? 'Auto light · above the preview centre'
                    : 'Double-click a slider to reset it.',
                role: AetherTypeRole.bodySmall,
              ),
            ] else ...[
              dial(_Dial.intensity),
              const AetherDivider(),
              heading('Shadow', settings.comparing ? 'A + B' : 'M1 – M3'),
              dial(_Dial.opacity),
              dial(_Dial.distance),
              dial(_Dial.blur),
              const AetherDivider(),
              heading('Relief', settings.comparing ? 'A + B' : 'M2 – M3'),
              dial(_Dial.edge),
              dial(_Dial.recess),
              const AetherDivider(),
              heading('Motion', settings.comparing ? 'A + B' : 'M3'),
              dial(_Dial.lift),
              dial(_Dial.parallax),
            ],
            const SizedBox(height: 2),
            if (!dense)
              AetherButton(
                key: const ValueKey('copy-material'),
                label: copied ? 'Copied' : 'Copy settings',
                variant: AetherButtonVariant.tonal,
                leadingIcon: copied
                    ? AetherIcons.check
                    : AetherIcons.contentCopy,
                onPressed: () => copy(mode),
              ),
          ],
        ),
      ),
    );
  }

  void setLift(double target) {
    final pair = AetherMotionTokens.grabLift;
    preview
      ..updateSpec(target > preview.value ? pair.enter : pair.exit)
      ..animateTo(target);
  }

  Widget comparisonPanel() {
    final c = AetherTheme.colorsOf(context);
    final light = settings.lighting;
    final mono = widget.theme.typography.monoBody.copyWith(color: c.primary);
    final peak = light.distance * (1 + light.lift);
    final body = settings.studying ? settings.body : null;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(widget.theme.shapes.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: body != null ? 5 : 8,
          children: [
            if (body != null) ...[
              const AetherText(
                'Lift preview · B side view',
                role: AetherTypeRole.titleMedium,
                emphasized: true,
              ),
              ListenableBuilder(
                listenable: preview,
                builder: (_, _) =>
                    _Profile(body, preview.value.clamp(0.0, 1.0)),
              ),
            ] else ...[
              Row(
                children: [
                  const Expanded(
                    child: AetherText(
                      'B · Rest distance',
                      role: AetherTypeRole.titleMedium,
                      emphasized: true,
                    ),
                  ),
                  Text('${settings.rest.toStringAsFixed(2)} dp', style: mono),
                ],
              ),
              AetherSlider(
                key: const ValueKey('b-rest'),
                semanticLabel: 'B resting distance',
                value: settings.rest,
                max: light.distance > 0 ? light.distance : .25,
                divisions: (light.distance * 4).round().clamp(1, 24),
                decimals: 2,
                suffix: ' dp',
                showValueBubble: false,
                onChanged: light.distance > 0
                    ? (value) => edit(() => settings._rest = value)
                    : null,
              ),
            ],
            if (body == null) const AetherDivider(),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                AetherText(
                  body == null ? 'Lift preview' : 'Linked handles',
                  role: AetherTypeRole.titleMedium,
                  emphasized: true,
                ),
                ListenableBuilder(
                  listenable: preview,
                  builder: (_, _) {
                    final t = preview.value.clamp(0.0, 1.0);
                    String offset(double from) =>
                        (from + (peak - from) * t).toStringAsFixed(1);
                    return Text(
                      body == null
                          ? 'A  ${offset(light.distance)} dp     B  ${offset(settings.rest)} dp'
                          : 'A  ${offset(1)} dp base    B  ${body.clearance(t).toStringAsFixed(1)} dp gap',
                      style: mono,
                    );
                  },
                ),
              ],
            ),
            ListenableBuilder(
              listenable: preview,
              builder: (_, _) => AetherSlider(
                key: const ValueKey('lift-preview'),
                semanticLabel: 'Linked lift preview',
                value: preview.value.clamp(0.0, 1.0) * 100,
                snapIntervals: settings.studying && settings.tactile ? 4 : null,
                snapStrength: settings._read(_Dial.detent) / 100,
                showTicks: settings.studying && settings.tactile,
                max: 100,
                divisions: 100,
                suffix: '%',
                showValueBubble: false,
                onChanged: (value) => preview.snapTo(value / 100),
              ),
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (title, v) in [
                  ('Rest', 0.0),
                  ('Half', .5),
                  ('Full lift', 1.0),
                ])
                  AetherButton(
                    label: title,
                    size: AetherControlSize.small,
                    variant: AetherButtonVariant.tonal,
                    onPressed: () => setLift(v),
                  ),
              ],
            ),
            AetherText(
              settings.studying
                  ? 'Pull past the edge and release. Pause near a stop to snap into place.'
                  : 'Use Rest to drag freely. Half and Full lift raise both switches and segments.',
              role: AetherTypeRole.bodySmall,
              color: c.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Widget modeSelector(int? mode) => AetherSegmentedControl<int>(
    key: const ValueKey('material-mode'),
    value: mode ?? -1,
    segments: [
      const AetherSegment(value: -1, label: 'All'),
      for (int i = 0; i < 4; i++) AetherSegment(value: i, label: 'M$i'),
      const AetherSegment(
        value: MaterialLabSettings.comparisonMode,
        label: 'A/B',
      ),
      const AetherSegment(value: MaterialLabSettings.depthMode, label: 'Depth'),
    ],
    onChanged: (v) {
      preview.snapTo(0);
      edit(() => settings._view = v);
      if (previewScroll.hasClients) previewScroll.jumpTo(0);
    },
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final split = box.maxWidth >= 920;
      final two = box.maxWidth >= 650;
      final padding = box.maxWidth < 600 ? 16.0 : 24.0;
      final chosen = settings._view ?? (two ? -1 : 3);
      final mode = chosen < 0 ? null : chosen;
      final c = AetherTheme.colorsOf(context);
      final paneWidth = box.maxWidth >= 1020 ? 284.0 : 262.0;
      final minHeight = ((box.maxHeight - 118) / 2).clamp(226.0, 324.0);
      final title = settings.comparing
          ? 'M3  /  Resting shadow'
          : mode == null
          ? 'All samples share the same state.'
          : 'M$mode  ·  ${labels[mode]}';
      final samples = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 16,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: modeSelector(mode),
                  ),
                ),
              ),
              if (two && !settings.studying)
                AetherText(
                  title,
                  role: AetherTypeRole.bodySmall,
                  color: c.onSurfaceVariant,
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (settings.comparing) ...[
            if (two)
              Row(
                spacing: 14,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < 2; i++)
                    Expanded(child: specimen(i, minHeight.clamp(274.0, 324.0))),
                ],
              )
            else ...[
              specimen(0, 255),
              const SizedBox(height: 12),
              specimen(1, 255),
            ],
            const SizedBox(height: 14),
            comparisonPanel(),
          ] else if (mode == null && two)
            for (final first in [0, 2])
              Padding(
                padding: EdgeInsets.only(bottom: first == 0 ? 14 : 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 14,
                  children: [
                    for (int i = first; i < first + 2; i++)
                      Expanded(child: specimen(i, minHeight)),
                  ],
                ),
              )
          else if (mode != null)
            specimen(mode, two ? 310 : 236)
          else
            for (int i = 0; i < 4; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: specimen(i, 236),
              ),
          if (two && !settings.comparing)
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 14, 0, 0),
              child: AetherText(
                'Drag the selected segment or hold New to compare depth.',
                role: AetherTypeRole.bodySmall,
                color: c.onSurfaceVariant,
              ),
            ),
          if (!split) ...[const SizedBox(height: 16), inspector(mode)],
        ],
      );
      return Padding(
        padding: EdgeInsets.fromLTRB(padding, 4, padding, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 18,
          children: [
            Expanded(
              child: SingleChildScrollView(
                key: previewViewport,
                controller: previewScroll,
                primary: false,
                padding: EdgeInsets.only(bottom: padding),
                child: samples,
              ),
            ),
            if (split)
              SizedBox(
                width: paneWidth,
                child: SingleChildScrollView(
                  controller: editorScroll,
                  primary: false,
                  padding: EdgeInsets.only(bottom: padding),
                  child: inspector(mode, dense: box.maxHeight < 710),
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// Cross section of the B handle at the linked preview position. The floor
/// stays fixed, while the face and the solid side wall move as a unit.
class _Profile extends StatelessWidget {
  const _Profile(this.body, this.progress);
  final AetherDepth body;
  final double progress;
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final gap = body.clearance(progress);
    return Row(
      spacing: 16,
      children: [
        Expanded(
          child: SizedBox(
            height: 52,
            child: CustomPaint(painter: _ProfilePaint(body.thickness, gap, c)),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AetherText(
              'Body   ${body.thickness.toStringAsFixed(2)} dp',
              role: AetherTypeRole.monoBody,
              color: c.primary,
            ),
            AetherText(
              'Gap    ${gap.toStringAsFixed(2)} dp',
              role: AetherTypeRole.monoBody,
              color: c.onSurfaceVariant,
            ),
          ],
        ),
      ],
    );
  }
}

class _ProfilePaint extends CustomPainter {
  const _ProfilePaint(this.thickness, this.gap, this.colors);
  final double thickness, gap;
  final AetherColorPalette colors;
  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width * .5, floor = size.height - 3;
    final scale = (floor - 4) / 40;
    final bottom = floor - gap * scale;
    final top = bottom - thickness * scale;
    final w = size.width * .55;
    final ink = Paint();
    canvas.drawRect(
      Rect.fromLTWH(0, floor, size.width, 1),
      ink..color = colors.outlineVariant,
    );
    canvas.drawRect(
      Rect.fromLTWH(x - w / 2, top, w, bottom - top),
      ink..color = colors.primary.withValues(alpha: .62),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x - w / 2, top - 2, w, 2),
        const Radius.circular(1),
      ),
      ink..color = colors.primary,
    );
    if (gap > 2) {
      for (double y = bottom + 1; y < floor - 2; y += 4) {
        canvas.drawRect(Rect.fromLTWH(x, y, 1, 2), ink..color = colors.outline);
      }
    }
  }

  @override
  bool shouldRepaint(_ProfilePaint old) =>
      old.thickness != thickness || old.gap != gap || old.colors != colors;
}
