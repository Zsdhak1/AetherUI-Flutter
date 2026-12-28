import 'dart:math' as math;

import 'package:aether_ui/aether_ui.dart';
import 'package:material_ui/material_ui.dart';

class ControlsPage extends StatefulWidget {
  const ControlsPage({super.key, this.choicesFirst = false});
  final bool choicesFirst;
  @override
  State<ControlsPage> createState() => _ControlsPageState();
}

class _ControlsPageState extends State<ControlsPage> {
  bool playing = true,
      favorite = false,
      sync = true,
      normalize = true,
      stereo = true,
      invalid = false,
      saved = false,
      spatial = true,
      backlightFabExpanded = true,
      backlightDisableButtons = false;
  int mode = 1, format = 0, count = 3, backlightBeams = 1;
  double volume = 72,
      balance = -30,
      backlightPeriodSec = 1.8,
      backlightSpread = 14.0,
      backlightIntensity = 0.85,
      backlightProgress = 0.68;
  AetherBacklightMode backlightMode = AetherBacklightMode.orbit;
  AetherTone backlightTone = AetherTone.primary;
  final name = AetherTextFieldController(text: 'Night drive');
  final tags = {'Ambient', 'Electronic', 'Instrumental'};
  final selected = {'Ambient'};
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    Widget section(String title, AetherIconName icon, List<Widget> children) =>
        AetherCard(
          variant: AetherCardVariant.elevated,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Row(
                spacing: 10,
                children: [
                  AetherIcon(icon, color: c.primary, size: 20),
                  Expanded(
                    child: AetherText(
                      title,
                      role: AetherTypeRole.titleLarge,
                      emphasized: true,
                    ),
                  ),
                ],
              ),
              ...children,
            ],
          ),
        );
    Widget meter(String title, double value, String unit) => Row(
      children: [
        Expanded(child: AetherText(title)),
        AetherText(
          '${value.round()}$unit',
          tabularFigures: true,
          color: c.primary,
          emphasized: true,
        ),
      ],
    );
    final transport = section('Playback', AetherIcons.playArrow, [
      Row(
        spacing: 16,
        children: [
          AetherExpressiveButton(
            heroSize: 68,
            running: playing,
            semanticLabel: playing ? 'Pause' : 'Play',
            onPressed: () => setState(() => playing = !playing),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                AetherText(
                  playing ? 'Playing' : 'Paused',
                  color: c.primary,
                  role: AetherTypeRole.labelMedium,
                ),
                AetherText(
                  'Midnight orbit',
                  role: AetherTypeRole.titleMedium,
                  emphasized: true,
                ),
                AetherText(
                  'Aether Sessions   /   04:18',
                  role: AetherTypeRole.bodySmall,
                  color: c.onSurfaceVariant,
                ),
              ],
            ),
          ),
          AetherIconButton(
            icon: AetherIcons.favorite,
            semanticLabel: 'Favorite',
            selected: favorite,
            tone: AetherTone.danger,
            variant: AetherIconButtonVariant.tonal,
            onChanged: (v) => setState(() => favorite = v),
          ),
        ],
      ),
      SizedBox(
        height: 54,
        child: CustomPaint(
          painter: _Wave(c.primary, c.outlineVariant, playing),
        ),
      ),
      AetherSegmentedControl<int>(
        segments: const [
          AetherSegment(value: 0, label: 'Focus'),
          AetherSegment(value: 1, label: 'Studio'),
          AetherSegment(value: 2, label: 'Live'),
        ],
        value: mode,
        onChanged: (v) => setState(() {
          mode = v;
          volume = [50, 72, 90][v].toDouble();
          balance = [0, -30, 20][v].toDouble();
        }),
      ),
    ]);
    final mix = section('Mixer', AetherIcons.tune, [
      meter('Volume', volume, '%'),
      AetherSlider(
        value: volume,
        max: 100,
        defaultValue: 72,
        suffix: '%',
        semanticLabel: 'Volume',
        onChanged: (v) => setState(() => volume = v),
      ),
      meter('Balance', balance, ''),
      AetherSlider(
        value: balance,
        min: -100,
        max: 100,
        bipolar: true,
        divisions: 20,
        showTicks: true,
        defaultValue: 0,
        semanticLabel: 'Balance',
        onChanged: (v) => setState(() => balance = v),
      ),
      const AetherDivider(),
      AetherSwitch(
        value: normalize,
        label: 'Normalize volume',
        description: 'Keep a consistent level between tracks.',
        checkedIcon: AetherIcons.check,
        onChanged: (v) => setState(() => normalize = v),
      ),
    ]);
    final preset = section('Preset', AetherIcons.layers, [
      AetherTextField(
        controller: name,
        hintText: 'Preset name',
        leadingIcon: AetherIcons.edit,
        maxLength: 24,
        showCounter: true,
        clearable: true,
        invalid: invalid,
        onChanged: (_) => setState(() {
          saved = false;
          invalid = false;
        }),
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final tag in tags)
            AetherTag(
              key: ValueKey(tag),
              pill: true,
              label: tag,
              checked: selected.contains(tag),
              tone: AetherTone.primary,
              onChanged: (v) => setState(() {
                if (v) {
                  selected.add(tag);
                } else {
                  selected.remove(tag);
                }
              }),
            ),
          if (spatial)
            AetherTag(
              label: 'Spatial',
              tone: AetherTone.success,
              dot: true,
              pill: true,
              onClose: () => setState(() => spatial = false),
            ),
        ],
      ),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          AetherButton(
            label: saved ? 'Saved' : 'Save preset',
            leadingIcon: saved ? AetherIcons.check : AetherIcons.save,
            onPressed: () {
              setState(() {
                invalid = name.text.trim().isEmpty;
                saved = !invalid;
              });
              if (invalid) name.shake();
            },
          ),
          AetherButton(
            label: 'Reset',
            variant: AetherButtonVariant.outlined,
            onPressed: () => setState(() {
              name.text = 'Night drive';
              selected
                ..clear()
                ..add('Ambient');
              spatial = true;
              invalid = saved = false;
            }),
          ),
          AetherIconButton(
            icon: AetherIcons.notifications,
            semanticLabel: 'Clear notifications',
            badge: AetherBadge(count: count),
            onPressed: () => setState(() => count = count == 0 ? 3 : 0),
          ),
        ],
      ),
      AetherSwitch(
        label: 'Sync across devices',
        value: sync,
        onChanged: (v) => setState(() => sync = v),
      ),
    ]);
    final output = section('Output', AetherIcons.volumeUp, [
      AetherCard(
        variant: AetherCardVariant.outlined,
        selected: stereo,
        onPressed: () => setState(() => stereo = !stereo),
        child: Row(
          spacing: 12,
          children: [
            AetherIcon(AetherIcons.bluetooth, color: c.primary),
            Expanded(
              child: AetherText(
                stereo ? 'Studio headphones' : 'Built-in speakers',
                emphasized: true,
              ),
            ),
            const AetherBadge(
              label: 'Ready',
              tone: AetherTone.success,
              bordered: false,
            ),
          ],
        ),
      ),
      const AetherDivider(
        label: 'Audio format',
        labelAlignment: AetherDividerAlignment.start,
      ),
      Wrap(
        spacing: 16,
        runSpacing: 8,
        children: [
          for (final (i, label) in ['AAC', 'FLAC', 'WAV'].indexed)
            AetherRadioButton<int>(
              value: i,
              groupValue: format,
              label: label,
              onChanged: (v) => setState(() => format = v),
            ),
        ],
      ),
      AetherCheckBox(
        value: stereo,
        label: 'Use headphones',
        description: 'Switch between headphones and speakers.',
        onChanged: (v) => setState(() => stereo = v!),
      ),
    ]);
    Widget stack(List<Widget> cards) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: cards,
    );
    if (widget.choicesFirst) return stack([mix, output, preset]);

    final backlightStyle = AetherBacklightStyle(
      mode: backlightMode,
      tone: backlightTone,
      period: Duration(milliseconds: (backlightPeriodSec * 1000).round()),
      spread: backlightSpread,
      intensity: backlightIntensity,
      beamCount: backlightBeams,
      progress: backlightMode == AetherBacklightMode.progress
          ? backlightProgress
          : null,
      semanticStatus: backlightMode == AetherBacklightMode.off
          ? null
          : 'Backlight: ${backlightMode.name}',
    );
    final backlightCard = section('Backlight', AetherIcons.autoAwesome, [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (m, label) in const [
            (AetherBacklightMode.off, 'Off'),
            (AetherBacklightMode.solid, 'Solid'),
            (AetherBacklightMode.orbit, 'Orbit'),
            (AetherBacklightMode.shimmer, 'Shimmer'),
            (AetherBacklightMode.pendulum, 'Pendulum'),
            (AetherBacklightMode.aurora, 'Aurora'),
            (AetherBacklightMode.breathe, 'Breathe'),
            (AetherBacklightMode.pulse, 'Pulse'),
            (AetherBacklightMode.progress, 'Progress'),
          ])
            AetherTag(
              pill: true,
              label: label,
              checked: backlightMode == m,
              onChanged: (_) => setState(() => backlightMode = m),
            ),
        ],
      ),
      if (backlightMode == AetherBacklightMode.orbit)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in const [1, 2])
              AetherTag(
                pill: true,
                label: 'Beams: $b',
                checked: backlightBeams == b,
                onChanged: (_) => setState(() => backlightBeams = b),
              ),
          ],
        ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (t, label) in const [
            (AetherTone.primary, 'Primary'),
            (AetherTone.success, 'Success'),
            (AetherTone.warning, 'Warning'),
            (AetherTone.danger, 'Danger'),
          ])
            AetherTag(
              pill: true,
              label: label,
              tone: t,
              checked: backlightTone == t,
              onChanged: (_) => setState(() => backlightTone = t),
            ),
        ],
      ),
      meter('Spread', backlightSpread, ' dp'),
      AetherSlider(
        value: backlightSpread,
        min: 6,
        max: 24,
        defaultValue: 14,
        suffix: ' dp',
        semanticLabel: 'Spread',
        onChanged: (v) => setState(() => backlightSpread = v),
      ),
      meter('Intensity', backlightIntensity * 100, '%'),
      AetherSlider(
        value: backlightIntensity,
        min: 0.3,
        max: 1.0,
        defaultValue: 0.85,
        decimals: 2,
        semanticLabel: 'Intensity',
        onChanged: (v) => setState(() => backlightIntensity = v),
      ),
      if (backlightMode.isAnimated) ...[
        meter('Cycle period', backlightPeriodSec * 1000, ' ms'),
        AetherSlider(
          value: backlightPeriodSec,
          min: 0.6,
          max: 3.2,
          defaultValue: 1.8,
          decimals: 1,
          suffix: ' s',
          semanticLabel: 'Cycle period',
          onChanged: (v) => setState(() => backlightPeriodSec = v),
        ),
      ],
      if (backlightMode == AetherBacklightMode.progress) ...[
        meter('Progress', backlightProgress * 100, '%'),
        AetherSlider(
          value: backlightProgress * 100,
          min: 0,
          max: 100,
          defaultValue: 68,
          suffix: '%',
          semanticLabel: 'Progress',
          onChanged: (v) => setState(() => backlightProgress = v / 100),
        ),
      ],
      AetherSwitch(
        label: 'Disable buttons while running',
        value: backlightDisableButtons,
        onChanged: (v) => setState(() => backlightDisableButtons = v),
      ),
      Wrap(
        spacing: 24,
        runSpacing: 20,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          AetherButton(
            label: 'Sync',
            leadingIcon: AetherIcons.sync,
            backlight: backlightStyle,
            onPressed: backlightDisableButtons ? null : () {},
          ),
          AetherButton(
            label: 'Analyze',
            variant: AetherButtonVariant.tonal,
            leadingIcon: AetherIcons.bolt,
            backlight: backlightStyle,
            onPressed: backlightDisableButtons ? null : () {},
          ),
          AetherButton(
            label: 'Deploy',
            variant: AetherButtonVariant.outlined,
            pill: false,
            leadingIcon: AetherIcons.cloudSync,
            backlight: backlightStyle,
            onPressed: backlightDisableButtons ? null : () {},
          ),
          AetherIconButton(
            icon: AetherIcons.refresh,
            semanticLabel: 'Refresh status',
            variant: AetherIconButtonVariant.tonal,
            backlight: backlightStyle,
            onPressed: backlightDisableButtons ? null : () {},
          ),
        ],
      ),
      const AetherDivider(
        label: 'Controls and surfaces',
        labelAlignment: AetherDividerAlignment.start,
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Wrap(
          spacing: 24,
          runSpacing: 20,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AetherSplitButton(
              label: 'Run',
              items: const [
                AetherMenuItem('Run selection'),
                AetherMenuItem('Run all'),
              ],
              backlight: backlightStyle,
              onPressed: backlightDisableButtons ? null : () {},
            ),
            AetherFab(
              icon: AetherIcons.autoAwesome,
              semanticLabel: 'Suggest',
              backlight: backlightStyle,
              onPressed: backlightDisableButtons ? null : () {},
            ),
            AetherExtendedFab(
              icon: AetherIcons.bolt,
              label: 'Generate',
              expanded: backlightFabExpanded,
              backlight: backlightStyle,
              onPressed: backlightDisableButtons
                  ? null
                  : () => setState(
                      () => backlightFabExpanded = !backlightFabExpanded,
                    ),
            ),
            AetherTag(
              label: 'Indexing',
              pill: true,
              checked: true,
              enabled: !backlightDisableButtons,
              backlight: backlightStyle,
            ),
            AetherTag(
              label: 'Realtime',
              pill: true,
              outlined: true,
              enabled: !backlightDisableButtons,
              backlight: backlightStyle,
            ),
            AetherTextField(
              label: 'AI prompt',
              initialValue: 'Summarize workspace changes',
              hintText: 'Ask anything...',
              leadingIcon: AetherIcons.autoAwesome,
              enabled: !backlightDisableButtons,
              backlight: backlightStyle,
            ),
            AetherCard(
              variant: AetherCardVariant.elevated,
              backlight: backlightStyle,
              onPressed: backlightDisableButtons ? null : () {},
              child: Row(
                spacing: 12,
                children: [
                  AetherIcon(AetherIcons.layers, color: c.primary),
                  const Expanded(
                    child: AetherText('Workspace', emphasized: true),
                  ),
                  const AetherBadge(
                    label: 'Synced',
                    tone: AetherTone.success,
                    bordered: false,
                  ),
                ],
              ),
            ),
            AetherFloatingBar(
              backlight: backlightStyle,
              children: [
                for (final (icon, label) in const [
                  (AetherIcons.formatBold, 'Bold'),
                  (AetherIcons.formatItalic, 'Italic'),
                  (AetherIcons.formatUnderlined, 'Underline'),
                ])
                  AetherIconButton(
                    icon: icon,
                    semanticLabel: label,
                    onPressed: backlightDisableButtons ? null : () {},
                  ),
              ],
            ),
          ],
        ),
      ),
    ]);
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 780) {
          return stack([transport, mix, preset, backlightCard, output]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            Expanded(child: stack([transport, mix])),
            Expanded(child: stack([preset, backlightCard, output])),
          ],
        );
      },
    );
  }
}

class _Wave extends CustomPainter {
  _Wave(this.active, this.idle, this.playing);
  final Color active, idle;
  final bool playing;
  @override
  void paint(Canvas canvas, Size size) {
    final n = (size.width / 5).floor();
    final paint = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < n; i++) {
      final x = (i + .5) * size.width / n;
      final h =
          2 +
          23 * (.5 + .5 * math.sin(i * .31)) * (.65 + .35 * math.sin(i * 1.7));
      canvas.drawLine(
        Offset(x, 27 - h),
        Offset(x, 27 + h),
        paint..color = playing && i < n * .62 ? active : idle,
      );
    }
  }

  @override
  bool shouldRepaint(_Wave old) =>
      old.active != active || old.idle != idle || old.playing != playing;
}
