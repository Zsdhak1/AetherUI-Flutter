import 'package:aether_ui/aether_ui.dart';
import 'package:material_ui/material_ui.dart';

enum _Sort {
  edited('Last edited', AetherIcons.history),
  title('Name', AetherIcons.sort),
  size('File size', AetherIcons.storage),
  type('File type', AetherIcons.layers);

  const _Sort(this.label, this.icon);
  final String label;
  final AetherIconName icon;
}

typedef _File = ({String name, int kb, int minutes, AetherIconName icon});
const _files = <_File>[
  (name: 'Palette.json', kb: 32, minutes: 6, icon: AetherIcons.palette),
  (name: 'Spring specs.md', kb: 18, minutes: 24, icon: AetherIcons.description),
  (name: 'Aether UI.fig', kb: 860, minutes: 47, icon: AetherIcons.widgets),
  (name: 'Icon set.svg', kb: 218, minutes: 86, icon: AetherIcons.autoAwesome),
  (name: 'Gallery.dart', kb: 44, minutes: 142, icon: AetherIcons.code),
];

class MenuMotionPage extends StatefulWidget {
  const MenuMotionPage({super.key});
  @override
  State<MenuMotionPage> createState() => _MenuMotionState();
}

class _MenuMotionState extends State<MenuMotionPage> {
  _Sort sort = _Sort.edited;
  bool reverse = false, slow = false, below = false;
  List<_File> get sorted {
    final copy = [..._files]
      ..sort(
        (a, b) => switch (sort) {
          _Sort.edited => a.minutes.compareTo(b.minutes),
          _Sort.title => a.name.compareTo(b.name),
          _Sort.size => b.kb.compareTo(a.kb),
          _Sort.type =>
            a.name.split('.').last.compareTo(b.name.split('.').last),
        },
      );
    return reverse ? copy.reversed.toList() : copy;
  }

  Widget sample(bool joined) {
    final a = AetherTheme.of(context), c = a.colors;
    final rows = sorted;
    final bar = Row(
      spacing: 6,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: AetherExpandingMenu(
              key: ValueKey(joined ? 'connected' : 'classic'),
              icon: sort.icon,
              label: sort.label,
              connected: joined,
              preferAbove: below,
              slowMotion: slow,
              items: [
                for (final item in _Sort.values)
                  AetherMenuItem(
                    item.label,
                    icon: item.icon,
                    checked: item == sort,
                    onPressed: () => setState(() => sort = item),
                  ),
                const AetherMenuSeparator(),
                AetherMenuItem(
                  'Reverse order',
                  icon: AetherIcons.swapVert,
                  checked: reverse,
                  onPressed: () => setState(() => reverse = !reverse),
                ),
              ],
            ),
          ),
        ),
        Tooltip(
          message: 'Reverse order',
          child: AetherIconButton(
            icon: reverse ? AetherIcons.arrowUpward : AetherIcons.arrowDownward,
            semanticLabel: 'Reverse order',
            onPressed: () => setState(() => reverse = !reverse),
          ),
        ),
      ],
    );
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(a.shapes.lg),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Row(
            spacing: 10,
            children: [
              AetherText(
                joined ? 'B' : 'A',
                role: AetherTypeRole.monoBody,
                color: c.primary,
                emphasized: true,
              ),
              Expanded(
                child: AetherText(
                  joined ? 'Expanding menu' : 'Classic menu',
                  role: AetherTypeRole.titleLarge,
                  emphasized: true,
                ),
              ),
            ],
          ),
          if (!below) bar,
          const AetherDivider(),
          Column(
            children: [
              for (final file in rows)
                SizedBox(
                  key: ValueKey(file.name),
                  height: a.metrics.rowHeight + 16,
                  child: Row(
                    spacing: 12,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: c.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(a.shapes.sm),
                        ),
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        child: AetherIcon(
                          file.icon,
                          size: 18,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                      Expanded(child: AetherText(file.name, maxLines: 1)),
                      AetherText(
                        switch (sort) {
                          _Sort.size => '${file.kb} KB',
                          _Sort.type => file.name.split('.').last.toUpperCase(),
                          _ =>
                            file.minutes < 60
                                ? '${file.minutes} min'
                                : '${file.minutes ~/ 60} h',
                        },
                        role: AetherTypeRole.bodySmall,
                        tabularFigures: true,
                        color: c.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (below) ...[const AetherDivider(), bar],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    final wide = MediaQuery.sizeOf(context).width >= 760;
    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 4, wide ? 24 : 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 18,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                runSpacing: 12,
                spacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 238,
                    child: AetherSegmentedControl<bool>(
                      segments: const [
                        AetherSegment(value: false, label: 'Top toolbar'),
                        AetherSegment(value: true, label: 'Bottom toolbar'),
                      ],
                      value: below,
                      onChanged: (v) => setState(() => below = v),
                    ),
                  ),
                  AetherSwitch(
                    key: const ValueKey('menu-slow'),
                    label: 'Slow motion',
                    value: slow,
                    onChanged: (v) => setState(() => slow = v),
                  ),
                ],
              ),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 18,
                  children: [
                    Expanded(child: sample(false)),
                    Expanded(child: sample(true)),
                  ],
                )
              else ...[
                sample(true),
                sample(false),
              ],
              AetherText(
                'Both lists share the same sort order. Choose a field, or press Esc to close.',
                color: c.onSurfaceVariant,
                role: AetherTypeRole.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
