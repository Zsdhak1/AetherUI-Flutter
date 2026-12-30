// Tiered component golden sheets grouped by widget family.
//
// Baseline OS: Linux (headless flutter test with AetherShaderScope Canvas
// fallback and bundled AetherRounded / AetherRoundedFilled icon fonts).
// Cross-platform pixel-identical goldens across Windows, macOS, and Linux are
// intentionally out of scope; regenerate baselines on Linux with:
//
//   cd packages/aether_ui
//   flutter test --update-goldens test/component_goldens_test.dart

import 'package:aether_ui/aether_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/theme_matrix_harness.dart';

Future<void> _expectGoldenSheet(
  WidgetTester tester, {
  required String goldenFile,
  required Size surfaceSize,
  required Widget Function(AetherMatrixConfig config) buildFamily,
  double cellWidth = 360,
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  const boundaryKey = ValueKey('golden-sheet');
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Material(
        color: const Color(0xff1e2430),
        child: Center(
          child: RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: const Color(0xff1e2430),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final config in kAetherGoldenPresets)
                      buildAetherGoldenCell(
                        config: config,
                        width: cellWidth,
                        child: buildFamily(config),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  expect(tester.takeException(), isNull);
  await expectLater(find.byKey(boundaryKey), matchesGoldenFile(goldenFile));
}

void main() {
  setUpAll(loadAetherTestFonts);

  testWidgets('1. Buttons and inputs golden sheet', (tester) async {
    await _expectGoldenSheet(
      tester,
      goldenFile: 'golden/buttons_and_inputs.png',
      surfaceSize: const Size(820, 740),
      buildFamily: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AetherButton(
                label: 'Primary',
                leadingIcon: AetherIcons.add,
                onPressed: () {},
              ),
              AetherButton(
                label: 'Tonal',
                variant: AetherButtonVariant.tonal,
                onPressed: () {},
              ),
              AetherButton(
                label: 'Outlined',
                variant: AetherButtonVariant.outlined,
                onPressed: () {},
              ),
              AetherIconButton(
                icon: AetherIcons.settings,
                semanticLabel: 'Settings',
                onPressed: () {},
              ),
            ],
          ),
          AetherSegmentedControl<int>(
            segments: const [
              AetherSegment(value: 0, label: 'Day'),
              AetherSegment(value: 1, label: 'Week'),
              AetherSegment(value: 2, label: 'Month'),
            ],
            value: 1,
            onChanged: (_) {},
          ),
          Row(
            spacing: 14,
            children: [
              AetherSwitch(label: 'Sync', value: true, onChanged: (_) {}),
              AetherCheckBox(label: 'Auto', value: true, onChanged: (_) {}),
            ],
          ),
          AetherSlider(value: 0.65, onChanged: (_) {}),
          const AetherTextField(hintText: 'Workspace title'),
        ],
      ),
    );
  });

  testWidgets('2. Navigation and bars golden sheet', (tester) async {
    await _expectGoldenSheet(
      tester,
      goldenFile: 'golden/navigation_and_bars.png',
      surfaceSize: const Size(820, 620),
      buildFamily: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          AetherToolBar(
            framed: true,
            actions: [
              AetherMenuItem('New', icon: AetherIcons.add, onPressed: () {}),
              AetherMenuItem(
                'Copy',
                icon: AetherIcons.contentCopy,
                onPressed: () {},
              ),
              AetherMenuItem(
                'Settings',
                icon: AetherIcons.settings,
                onPressed: () {},
              ),
            ],
          ),
          AetherTabBar(
            pillStyle: true,
            selectedIndex: 0,
            onChanged: (_) {},
            tabs: const [
              AetherTabButton('Overview'),
              AetherTabButton('Tokens'),
              AetherTabButton('Motion'),
            ],
          ),
          AetherBreadcrumbBar(
            items: const ['Workspace', 'Packages', 'AetherUI'],
            onChanged: (_) {},
          ),
          AetherFloatingBar(
            children: [
              AetherIconButton(
                icon: AetherIcons.search,
                semanticLabel: 'Search',
                onPressed: () {},
              ),
              AetherIconButton(
                icon: AetherIcons.star,
                semanticLabel: 'Star',
                onPressed: () {},
              ),
              AetherTag(label: 'Active', checked: true, onChanged: (_) {}),
            ],
          ),
        ],
      ),
    );
  });

  testWidgets('3. Overlays and feedback golden sheet', (tester) async {
    await _expectGoldenSheet(
      tester,
      goldenFile: 'golden/overlays_and_feedback.png',
      surfaceSize: const Size(820, 1020),
      buildFamily: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          const AetherInlineAlert(
            tone: AetherFeedbackTone.info,
            title: 'Info',
            message: 'Canvas fallback active.',
            compact: true,
          ),
          const AetherInlineAlert(
            tone: AetherFeedbackTone.success,
            message: 'All checks passed.',
            compact: true,
          ),
          const AetherInlineAlert(
            tone: AetherFeedbackTone.warning,
            message: 'Low disk space.',
            compact: true,
          ),
          const AetherInlineAlert(
            tone: AetherFeedbackTone.danger,
            message: 'Connection lost.',
            compact: true,
          ),
          const Row(
            spacing: 10,
            children: [
              Expanded(child: AetherProgressBar(value: 0.72)),
              AetherBusyIndicator(
                size: 24,
                value: 0.72,
                running: false,
                morphing: false,
                showTrack: true,
              ),
              AetherBadge(label: '12', tone: AetherTone.danger),
            ],
          ),
          AetherCard(
            child: AetherEmptyState(
              title: 'No results',
              description: 'Try another filter.',
              primaryAction: AetherButton(
                label: 'Reset',
                size: AetherControlSize.small,
                onPressed: () {},
              ),
            ),
          ),
        ],
      ),
    );
  });

  testWidgets('4. Data and tree views golden sheet', (tester) async {
    final tableModel = AetherSortFilterModel<({String id, String role})>(
      rows: const [(id: 'Alice', role: 'Design'), (id: 'Bob', role: 'Engine')],
      rowId: (r) => r.id,
    );
    final treeModel = AetherTreeModel<String>([
      AetherTreeNode(
        id: 'pkg',
        value: 'packages',
        children: [
          AetherTreeNode(id: 'ui', value: 'aether_ui'),
          AetherTreeNode(id: 'des', value: 'aether_designer'),
        ],
      ),
    ])..expand('pkg');
    addTearDown(() {
      tableModel.dispose();
      treeModel.dispose();
    });

    await _expectGoldenSheet(
      tester,
      goldenFile: 'golden/data_and_tree_views.png',
      surfaceSize: const Size(860, 1120),
      cellWidth: 380,
      buildFamily: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          SizedBox(
            height: 126,
            child: AetherDataTable<({String id, String role})>(
              model: tableModel,
              rowHeight: 34,
              columns: [
                AetherDataColumn<({String id, String role})>(
                  id: 'id',
                  label: 'Name',
                  width: 150,
                  cell: (r) => Text(r.id),
                ),
                AetherDataColumn<({String id, String role})>(
                  id: 'role',
                  label: 'Role',
                  width: 150,
                  cell: (r) => Text(r.role),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 112,
            child: AetherTreeView<String>(
              model: treeModel,
              rowHeight: 32,
              label: Text.new,
            ),
          ),
          const AetherExpander(
            title: 'Diagnostics',
            initiallyExpanded: true,
            child: Text('Zero warnings'),
          ),
          AetherSettingGroup(
            children: [
              AetherSettingRow(
                title: 'Auto-save',
                subtitle: 'Every 30 seconds',
                trailing: const AetherTag(
                  label: 'On',
                  tone: AetherTone.success,
                ),
                onPressed: () {},
              ),
            ],
          ),
        ],
      ),
    );
  });

  testWidgets('5. Mobile and pickers golden sheet', (tester) async {
    await _expectGoldenSheet(
      tester,
      goldenFile: 'golden/mobile_and_pickers.png',
      surfaceSize: const Size(820, 760),
      buildFamily: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          const Center(
            child: AetherPageIndicator(
              count: 4,
              index: 1,
              showBackgroundPill: true,
            ),
          ),
          const SizedBox(
            height: 114,
            child: AetherWheelPicker(
              items: ['Compact', 'Standard', 'Touch', 'HUD'],
              initialIndex: 1,
              visibleRows: 3,
              rowHeight: 34,
            ),
          ),
          AetherDateTimePicker(
            value: DateTime(2026, 12, 30, 14, 30),
            mode: AetherDateTimeMode.dateTime,
            use24Hour: false,
            onChanged: (_) {},
          ),
          AetherColorWell(value: const Color(0xff2563eb), onChanged: (_) {}),
        ],
      ),
    );
  });
}
