import 'package:aether_ui/aether_ui.dart';
import 'package:material_ui/material_ui.dart';

class DesktopPage extends StatefulWidget {
  const DesktopPage({super.key, required this.onBack, required this.filesOnly});
  final bool filesOnly;
  final VoidCallback onBack;
  @override
  State<DesktopPage> createState() => _DesktopPageState();
}

class _DesktopPageState extends State<DesktopPage> {
  final zone = GlobalKey<AetherDropZoneState>();
  bool conflict = false;
  final shortcut = GlobalKey<AetherKeySequenceInputState>();
  bool max = false, bloom = false;
  String? hidden;
  int sample = 0;
  void toggle() => setState(() => max = !max);
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final t = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= 800;
    Widget panel(String title, AetherIcons icon, List<Widget> children) =>
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: c.surfaceContainerLow,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon.outline, color: c.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(title, style: t.titleLarge)),
                ],
              ),
              const SizedBox(height: 20),
              ...children,
            ],
          ),
        );
    final preview = Container(
      height: 196,
      alignment: Alignment.center,
      padding: max
          ? EdgeInsets.zero
          : EdgeInsets.symmetric(horizontal: wide ? 60 : 12, vertical: 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [c.primaryContainer, c.secondaryContainer],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: hidden != null
          ? FilledButton(
              onPressed: () => setState(() => hidden = null),
              child: Text('Reopen preview · $hidden'),
            )
          : Container(
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(max ? 0 : 12),
                boxShadow: [
                  BoxShadow(
                    color: c.onSurface.withValues(alpha: .16),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: AetherWindow(
                titleBar: AetherTitleBar(
                  maximized: max,
                  onToggleMaximize: toggle,
                  onClose: () => setState(() => hidden = 'Closed'),
                  onMinimize: () => setState(() => hidden = 'Minimized'),
                  leading: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Icon(
                      AetherIcons.layers.filled,
                      color: c.primary,
                      size: 18,
                    ),
                  ),
                  center: wide
                      ? Text('Aether Studio', style: t.labelLarge)
                      : null,
                  trailing: wide
                      ? IconButton(
                          tooltip: 'Toggle preview size',
                          onPressed: toggle,
                          icon: Icon(
                            AetherIcons.desktopWindows.outline,
                            size: 18,
                          ),
                        )
                      : null,
                ),
                body: ColoredBox(
                  color: c.surfaceContainerLow,
                  child: Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      children: [
                        Text(
                          max ? 'Maximized' : 'Normal',
                          style: t.titleMedium,
                        ),
                        const AetherKbd('38 dp'),
                        const AetherKbd('46 dp'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
    final keys = panel('Keyboard shortcuts', AetherIcons.keyboard, [
      Text(
        'Click to record up to four chords. Pause to save, Esc to cancel or Backspace to clear.',
        style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant),
      ),
      const SizedBox(height: 18),
      AetherKeySequenceInput(
        key: shortcut,
        maxChordLength: 4,
        initialValue: const ['Ctrl+K', 'Ctrl+P'],
        onChanged: (v) => setState(() => conflict = v.join(',') == 'Ctrl+K'),
        conflictChecker: (keys) => keys.join(',') == 'Ctrl+K'
            ? 'Ctrl+K is reserved for the command palette.'
            : null,
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          FilledButton.tonal(
            onPressed: () {
              shortcut.currentState!.setSequence(
                conflict ? const ['Ctrl+K', 'Ctrl+P'] : const ['Ctrl+K'],
              );
            },
            child: Text(conflict ? 'Reset shortcut' : 'Show conflict'),
          ),
          TextButton(
            onPressed: () => shortcut.currentState?.shake(),
            child: const Text('Shake'),
          ),
        ],
      ),
    ]);
    final drop = panel('File drop', AetherIcons.folderOpen, [
      AetherDropZone(
        key: zone,
        dragOver: bloom,
        initialFiles: const ['Aether.png'],
        acceptedExtensions: const ['png', 'svg', 'pdf'],
        onBrowse: () =>
            zone.currentState!.onFilesDropped(['Sample-${++sample}.svg']),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          FilledButton.tonal(
            onPressed: () =>
                zone.currentState!.onFilesDropped(['Brief.pdf', 'Archive.zip']),
            child: const Text('Test validation'),
          ),
          FilterChip(
            label: const Text('Bloom preview'),
            selected: bloom,
            onSelected: (v) => setState(() => bloom = v),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        'Browse adds a sample SVG. Validation tests PDF and ZIP.',
        style: t.bodySmall?.copyWith(color: c.onSurfaceVariant),
      ),
    ]);
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(wide ? 32 : 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Back to studio',
                        onPressed: widget.onBack,
                        icon: Icon(AetherIcons.arrowBack.outline),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Desktop & files',
                          style: wide ? t.headlineMedium : t.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  if (!widget.filesOnly) ...[
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runSpacing: 8,
                      children: [
                        Text('Window preview', style: t.titleLarge),
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: false, label: Text('Normal')),
                            ButtonSegment(
                              value: true,
                              label: Text('Maximized'),
                            ),
                          ],
                          selected: {max},
                          onSelectionChanged: (v) => setState(() {
                            max = v.single;
                            hidden = null;
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    preview,
                    const SizedBox(height: 10),
                    Text(
                      'Double-click the title bar to toggle size. Caption buttons affect this preview only.',
                      style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant),
                    ),
                    const SizedBox(height: 24),
                  ],
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: keys),
                        const SizedBox(width: 20),
                        Expanded(child: drop),
                      ],
                    )
                  else ...[
                    keys,
                    const SizedBox(height: 16),
                    drop,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
