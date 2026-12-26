import 'package:aether_ui/aether_ui.dart';
import 'package:material_ui/material_ui.dart';

class DataPickersPage extends StatefulWidget {
  const DataPickersPage({
    super.key,
    required this.onBack,
    this.scheduleFirst = false,
  });
  final bool scheduleFirst;
  final VoidCallback onBack;
  @override
  State<DataPickersPage> createState() => _DataPage();
}

class _DataPage extends State<DataPickersPage> {
  static const projects = [
    'Aurora',
    'Orbit',
    'Cobalt',
    'Meridian',
    'Summit',
    'Lumen',
    'Atlas',
    'Horizon',
  ];
  static const teams = ['Design', 'Engineering', 'Research', 'Operations'];
  String name(int i) =>
      '${projects[i % 8]} ${(i ~/ 8 + 1).toString().padLeft(3, "0")}';
  String team(int i) => teams[(i + i ~/ 8) % 4];
  int tasks(int i) => (i * 71 + 26) % 497;
  late final rows = AetherSortFilterModel<int>(
    rows: List.generate(100000, (i) => i),
    rowId: (i) => i,
    searchText: (i) => '${name(i)} ${team(i)}',
  );
  late final tree = AetherTreeModel<String>([
    for (final team in teams)
      AetherTreeNode(
        id: team,
        value: team,
        loadChildren: () => [
          for (final project in projects.take(3))
            AetherTreeNode(id: '$team/$project', value: project),
        ],
      ),
  ])..expand(teams.first);
  int selected = 0;
  DateTime date = DateTime(2028, 2, 29, 14, 30);
  Color color = const Color(0xff365cd4);
  void pick(Color next) => setState(() => color = next);
  @override
  void dispose() {
    rows.dispose();
    tree.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context), t = Theme.of(context).textTheme;
    final w = MediaQuery.sizeOf(context).width;
    Widget panel(String title, List<Widget> children, {Widget? trailing}) =>
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: c.surfaceContainerLow,
            borderRadius: BorderRadius.circular(
              AetherTheme.shapesOf(context).lgIncreased,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(title, style: t.titleMedium),
                  ?trailing,
                ],
              ),
              ...children,
            ],
          ),
        );
    final table = panel(
      'Projects',
      [
        AetherTextField(
          hintText: 'Filter by project or team',
          leadingIcon: AetherIcons.search,
          clearable: true,
          onChanged: (s) => setState(() => rows.query = s),
        ),
        SizedBox(
          height: 282,
          child: AetherDataTable<int>(
            model: rows,
            selectionMode: AetherSelectionMode.checkbox,
            onSelectionChanged: (s) => setState(() => selected = s.length),
            columns: [
              AetherDataColumn(
                id: 'name',
                width: 214,
                label: 'Project',
                cell: (i) => Text(name(i)),
                compare: (a, b) => name(a).compareTo(name(b)),
              ),
              AetherDataColumn(
                id: 'team',
                width: 184,
                label: 'Team',
                cell: (i) => Text(team(i)),
                compare: (a, b) => team(a).compareTo(team(b)),
              ),
              AetherDataColumn(
                id: 'tasks',
                width: 116,
                label: 'Tasks',
                numeric: true,
                cell: (i) => Text('${tasks(i)}'),
                compare: (a, b) => tasks(a).compareTo(tasks(b)),
              ),
              AetherDataColumn(
                id: 'progress',
                width: 154,
                label: 'Progress',
                cell: (i) => Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: LinearProgressIndicator(
                        value: tasks(i) % 100 / 100,
                        color: color,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Text('${tasks(i) % 100}%'),
                  ],
                ),
                compare: (a, b) => (tasks(a) % 100).compareTo(tasks(b) % 100),
              ),
            ],
          ),
        ),
        Text(
          'Shift-click to sort by multiple columns. Drag a heading to move it or its edge to resize.',
          style: t.bodySmall,
        ),
      ],
      trailing: Text(
        '${rows.length == 100000 ? "100,000" : rows.length} rows   /   $selected selected',
        style: t.labelMedium?.copyWith(color: c.primary),
      ),
    );
    final folders = panel('Workspace', [
      SizedBox(
        height: 210,
        child: AetherTreeView<String>(
          model: tree,
          label: Text.new,
          multiSelect: true,
        ),
      ),
    ]);
    final dates = panel('Review schedule', [
      Text('Date and time', style: t.labelMedium),
      Align(
        alignment: Alignment.centerLeft,
        child: AetherDateTimePicker(
          value: date,
          minuteStep: 5,
          onChanged: (v) => setState(() => date = v),
        ),
      ),
      Text('Local time · 12-hour clock', style: t.labelMedium),
      Align(
        alignment: Alignment.centerLeft,
        child: AetherDateTimePicker(
          value: date,
          mode: AetherDateTimeMode.time,
          use24Hour: false,
          showSeconds: true,
          onChanged: (v) => setState(() => date = v),
        ),
      ),
    ]);
    final colors = panel('Project color', [
      Container(
        height: 108,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.center,
        child: Text(
          name(0),
          style: t.headlineSmall?.copyWith(
            color: AetherColorMath.ensureContrast(
              Colors.white,
              Color.alphaBlend(color, c.surfaceContainerLow),
              4.5,
            ),
          ),
        ),
      ),
      AetherColorPicker(value: color, onChanged: pick),
      Text('Color well', style: t.labelMedium),
      Align(
        alignment: Alignment.centerLeft,
        child: AetherColorWell(value: color, onChanged: pick),
      ),
    ]);
    final data = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (widget.scheduleFirst) dates,
        table,
        if (w >= 740)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              Expanded(child: folders),
              if (!widget.scheduleFirst) Expanded(child: dates),
            ],
          )
        else ...[
          folders,
          if (!widget.scheduleFirst) dates,
        ],
      ],
    );
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(w >= 740 ? 26 : 12),
          children: [
            Row(
              spacing: 14,
              children: [
                AetherIconButton(
                  icon: AetherIcons.arrowBack,
                  semanticLabel: 'Back',
                  onPressed: widget.onBack,
                ),
                Expanded(
                  child: Text('Projects & pickers', style: t.headlineSmall),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (w >= 1120)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 18,
                children: [
                  Expanded(child: data),
                  SizedBox(width: 368, child: colors),
                ],
              )
            else ...[
              data,
              const SizedBox(height: 16),
              colors,
            ],
          ],
        ),
      ),
    );
  }
}
