import 'package:aether_ui/aether_ui.dart';
import 'package:material_ui/material_ui.dart';

class OverlaysPage extends StatefulWidget {
  const OverlaysPage({super.key, this.actionsFirst = false});
  final bool actionsFirst;
  @override
  State<OverlaysPage> createState() => _OverlaysPageState();
}

class _OverlaysPageState extends State<OverlaysPage> {
  static const genres = [
    'Ambient',
    'Piano',
    'Electronic',
    'Jazz',
    'Chill',
    'Acoustic',
    'Live',
    'Instrumental',
    'Soundtrack',
  ];
  String? format = 'FLAC', device = 'Studio monitors';
  List<String> tags = genres.toList();
  String status = 'Ready to export';
  bool pinned = true;
  void report(String text) => setState(() => status = text);

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    Widget card(String title, AetherIconName icon, List<Widget> children) =>
        AetherCard(
          variant: AetherCardVariant.elevated,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Row(
                spacing: 10,
                children: [
                  AetherIcon(icon, color: c.primary),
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
    Widget label(String text) => AetherText(
      text,
      role: AetherTypeRole.labelMedium,
      color: c.onSurfaceVariant,
    );
    final fields = card('Export settings', AetherIcons.settings, [
      label('Audio format'),
      AetherComboBox<String>(
        items: const ['FLAC', 'WAV', 'AAC', 'MP3'],
        value: format,
        onChanged: (v) => setState(() => format = v),
      ),
      label('Playback device  ·  Search'),
      AetherComboBox<String>(
        items: const [
          'Studio monitors',
          'Headphones',
          'USB interface',
          'System output',
        ],
        value: device,
        leadingIcon: AetherIcons.search,
        clearable: true,
        searchable: true,
        onChanged: (v) => setState(() => device = v),
      ),
      label('Tags  ·  Multiple selection'),
      AetherComboBox<String>(
        items: genres,
        selectedValues: tags,
        clearable: true,
        onSelectionChanged: (v) => setState(() => tags = v),
      ),
    ]);
    final actions = card('Track actions', AetherIcons.folder, [
      label('Night drive   /   Mix 04'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          AetherPopover(
            trigger: (_, open) => AetherButton(
              label: 'Details',
              leadingIcon: AetherIcons.info,
              onPressed: open,
              variant: AetherButtonVariant.tonal,
            ),
            title: 'Night drive',
            content: const Text('Stereo   ·   48 kHz   ·   03:42'),
          ),
          AetherTooltip(
            message: 'Show track options',
            shortcut: 'Shift + F10',
            child: AetherMenu(
              trigger: (_, open) => AetherButton(
                label: 'Options',
                leadingIcon: AetherIcons.moreHoriz,
                onPressed: open,
              ),
              items: [
                const AetherMenuSectionHeader('TRACK'),
                AetherMenuItem(
                  'Favorite',
                  icon: AetherIcons.star,
                  checked: pinned,
                  keepOpen: true,
                  onPressed: () => setState(() => pinned = !pinned),
                ),
                AetherMenuItem(
                  'Move to',
                  icon: AetherIcons.folder,
                  submenu: [
                    for (final name in ['Demos', 'Mastered'])
                      AetherMenuItem(
                        name,
                        onPressed: () => report('Moved to $name'),
                      ),
                  ],
                ),
                const AetherMenuItem(
                  'Rename',
                  shortcut: 'F2',
                  icon: AetherIcons.edit,
                  enabled: false,
                ),
                const AetherMenuSeparator(),
                AetherMenuItem(
                  'Remove',
                  icon: AetherIcons.delete,
                  destructive: true,
                  onPressed: () => report('Removed from queue'),
                ),
              ],
            ),
          ),
        ],
      ),
      const AetherDivider(),
      label('Confirmation'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          AetherDialog(
            trigger: (_, open) =>
                AetherButton(label: 'Export mix', onPressed: open),
            header: const Text('Export mix?'),
            body: Text(
              'Save Night drive as ${format ?? "audio"} with ${tags.length} tags.',
            ),
            acceptText: 'Export',
            onAccept: () => report('Export confirmed'),
          ),
          AetherPopconfirm(
            trigger: (_, open) => AetherButton(
              label: 'Reset tags',
              tone: AetherTone.danger,
              variant: AetherButtonVariant.tonal,
              onPressed: open,
            ),
            title: 'Reset all tags?',
            description: 'Restore the default track labels.',
            destructive: true,
            confirmText: 'Reset',
            onConfirm: () => setState(() {
              tags = genres.take(5).toList();
              status = 'Tags restored';
            }),
          ),
        ],
      ),
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Row(
          children: [
            const Expanded(
              child: AetherText(
                'Night drive',
                role: AetherTypeRole.headlineSmall,
                emphasized: true,
              ),
            ),
            AetherTag(label: status, tone: AetherTone.success, dot: true),
          ],
        ),
        LayoutBuilder(
          builder: (_, box) => box.maxWidth < 690
              ? Column(
                  spacing: 16,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: widget.actionsFirst
                      ? [actions, fields]
                      : [fields, actions],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 16,
                  children: [
                    Expanded(child: fields),
                    Expanded(child: actions),
                  ],
                ),
        ),
        label(
          'Hover over Options for a shortcut hint. Use ↑ and ↓ to move, Enter to select and Esc to close.',
        ),
      ],
    );
  }
}
