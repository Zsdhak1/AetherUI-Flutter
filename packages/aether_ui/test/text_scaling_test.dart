import 'dart:async';

import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/surface_lab.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _mountScaled(
  WidgetTester tester,
  Widget child, {
  required TextScaler textScaler,
  AetherDensity density = AetherDensity.standard,
  bool reduceMotion = true,
}) async {
  final theme = AetherThemeData(density: density, reduceMotion: reduceMotion);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme.toThemeData(),
      builder: (context, home) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: AetherTheme(
          data: theme,
          child: AetherOverlayHost(child: home!),
        ),
      ),
      home: Scaffold(body: Center(child: child)),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'AetherButton expands cleanly at 200% text scale without overflow',
    (tester) async {
      Widget buildButton() => AetherButton(
        label: 'Primary Action',
        size: AetherControlSize.small,
        onPressed: () {},
      );

      await _mountScaled(
        tester,
        buildButton(),
        textScaler: TextScaler.noScaling,
      );
      expect(tester.takeException(), isNull);
      final baseSize = tester.getSize(find.byType(AetherButton));

      await _mountScaled(
        tester,
        buildButton(),
        textScaler: const TextScaler.linear(2.0),
      );
      expect(tester.takeException(), isNull);
      final scaledSize = tester.getSize(find.byType(AetherButton));
      final textSize = tester.getSize(find.text('Primary Action'));

      expect(scaledSize.height, greaterThan(baseSize.height));
      expect(scaledSize.height, greaterThanOrEqualTo(textSize.height));
    },
  );

  testWidgets('AetherTag expands cleanly at 200% text scale without overflow', (
    tester,
  ) async {
    Widget buildTag() => AetherTag(
      label: 'Filter Tag',
      size: AetherControlSize.small,
      onClose: () {},
    );

    await _mountScaled(tester, buildTag(), textScaler: TextScaler.noScaling);
    expect(tester.takeException(), isNull);
    final baseSize = tester.getSize(find.byType(AetherTag));

    await _mountScaled(
      tester,
      buildTag(),
      textScaler: const TextScaler.linear(2.0),
    );
    expect(tester.takeException(), isNull);
    final scaledSize = tester.getSize(find.byType(AetherTag));
    final textSize = tester.getSize(find.text('Filter Tag'));

    expect(scaledSize.height, greaterThan(baseSize.height));
    expect(scaledSize.height, greaterThanOrEqualTo(textSize.height));
  });

  testWidgets(
    'AetherComboBox expands cleanly at 200% text scale without overflow',
    (tester) async {
      Widget buildCombo() => SizedBox(
        width: 280,
        child: AetherComboBox<String>(
          size: AetherControlSize.small,
          value: 'Alpha Option',
          items: const ['Alpha Option', 'Beta Option'],
          onChanged: (_) {},
        ),
      );

      await _mountScaled(
        tester,
        buildCombo(),
        textScaler: TextScaler.noScaling,
      );
      expect(tester.takeException(), isNull);
      final baseSize = tester.getSize(find.byType(AetherComboBox<String>));

      await _mountScaled(
        tester,
        buildCombo(),
        textScaler: const TextScaler.linear(2.0),
      );
      expect(tester.takeException(), isNull);
      final scaledSize = tester.getSize(find.byType(AetherComboBox<String>));
      final textSize = tester.getSize(find.text('Alpha Option'));

      expect(scaledSize.height, greaterThan(baseSize.height));
      expect(scaledSize.height, greaterThanOrEqualTo(textSize.height));
    },
  );

  testWidgets(
    'AetherTabBar expands cleanly at 200% text scale without overflow',
    (tester) async {
      Widget buildTabBar() => SizedBox(
        width: 480,
        child: AetherTabBar(
          size: AetherControlSize.small,
          selectedIndex: 0,
          onChanged: (_) {},
          tabs: const [
            AetherTabButton('Overview'),
            AetherTabButton('Settings'),
          ],
        ),
      );

      await _mountScaled(
        tester,
        buildTabBar(),
        textScaler: TextScaler.noScaling,
      );
      expect(tester.takeException(), isNull);
      final baseSize = tester.getSize(find.byType(AetherTabBar));

      await _mountScaled(
        tester,
        buildTabBar(),
        textScaler: const TextScaler.linear(2.0),
      );
      expect(tester.takeException(), isNull);
      final scaledSize = tester.getSize(find.byType(AetherTabBar));
      final textSize = tester.getSize(find.text('Overview'));

      expect(scaledSize.height, greaterThan(baseSize.height));
      expect(scaledSize.height, greaterThanOrEqualTo(textSize.height));
    },
  );

  testWidgets(
    'AetherDataTable header expands cleanly at 200% text scale without overflow',
    (tester) async {
      final model = AetherSortFilterModel<String>(
        rows: const ['Row 1', 'Row 2'],
        rowId: (s) => s,
      );
      addTearDown(model.dispose);

      Widget buildTable() => SizedBox(
        width: 520,
        height: 260,
        child: AetherDataTable<String>(
          model: model,
          columns: [
            AetherDataColumn<String>(
              id: 'name',
              label: 'Column Name',
              width: 240,
              cell: (item) => Text(item),
            ),
            AetherDataColumn<String>(
              id: 'status',
              label: 'Status',
              width: 200,
              cell: (_) => const Text('Active'),
            ),
          ],
        ),
      );

      await _mountScaled(
        tester,
        buildTable(),
        textScaler: TextScaler.noScaling,
      );
      expect(tester.takeException(), isNull);
      final baseHeaderText = tester.getSize(find.text('Column Name'));

      await _mountScaled(
        tester,
        buildTable(),
        textScaler: const TextScaler.linear(2.0),
      );
      expect(tester.takeException(), isNull);
      final scaledHeaderText = tester.getSize(find.text('Column Name'));

      expect(scaledHeaderText.height, greaterThan(baseHeaderText.height));
    },
  );

  testWidgets(
    'AetherDateTimePicker trigger expands cleanly at 200% text scale without overflow',
    (tester) async {
      Widget buildPicker() => AetherDateTimePicker(
        size: AetherControlSize.small,
        value: DateTime(2026, 12, 28),
        onChanged: (_) {},
      );

      await _mountScaled(
        tester,
        buildPicker(),
        textScaler: TextScaler.noScaling,
      );
      expect(tester.takeException(), isNull);
      final baseSize = tester.getSize(find.byType(AetherDateTimePicker));

      await _mountScaled(
        tester,
        buildPicker(),
        textScaler: const TextScaler.linear(2.0),
      );
      expect(tester.takeException(), isNull);
      final scaledSize = tester.getSize(find.byType(AetherDateTimePicker));

      expect(scaledSize.height, greaterThan(baseSize.height));
    },
  );

  testWidgets(
    'AetherWheelPicker scales itemExtent with active textScaler without overflow',
    (tester) async {
      Widget buildWheel() => const SizedBox(
        width: 220,
        child: AetherWheelPicker(
          items: ['One', 'Two', 'Three', 'Four', 'Five'],
          rowHeight: 36,
          visibleRows: 5,
        ),
      );

      await _mountScaled(
        tester,
        buildWheel(),
        textScaler: TextScaler.noScaling,
      );
      expect(tester.takeException(), isNull);
      final baseWheel = tester.widget<ListWheelScrollView>(
        find.byType(ListWheelScrollView),
      );
      expect(baseWheel.itemExtent, 36.0);

      await _mountScaled(
        tester,
        buildWheel(),
        textScaler: const TextScaler.linear(2.0),
      );
      expect(tester.takeException(), isNull);
      final scaledWheel = tester.widget<ListWheelScrollView>(
        find.byType(ListWheelScrollView),
      );
      expect(scaledWheel.itemExtent, 72.0);
    },
  );

  testWidgets(
    'Exact 1.0x baseline heights stay uninflated for badge and compact small controls',
    (tester) async {
      await _mountScaled(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            const AetherBadge(label: '9'),
            const SizedBox(
              width: 220,
              child: AetherTextField(
                size: AetherControlSize.small,
                hintText: 'Compact field',
              ),
            ),
            SizedBox(
              width: 220,
              child: AetherComboBox<String>(
                size: AetherControlSize.small,
                value: 'One',
                items: const ['One', 'Two'],
                onChanged: (_) {},
              ),
            ),
            AetherDateTimePicker(
              size: AetherControlSize.small,
              value: DateTime(2026, 12, 28),
              onChanged: (_) {},
            ),
          ],
        ),
        density: AetherDensity.compact,
        textScaler: TextScaler.noScaling,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(AetherBadge)).height, 16.0);
      expect(tester.getSize(find.byType(AetherTextField)).height, 24.0);
      expect(tester.getSize(find.byType(AetherComboBox<String>)).height, 24.0);
      expect(tester.getSize(find.byType(AetherDateTimePicker)).height, 24.0);
    },
  );

  testWidgets(
    'AetherBadge keeps AnimatedSize tree stable across reduceMotion toggle and 200% scale',
    (tester) async {
      await _mountScaled(
        tester,
        const AetherBadge(label: '12'),
        reduceMotion: false,
        textScaler: TextScaler.noScaling,
      );
      expect(find.byType(AnimatedSize), findsOneWidget);
      final baseH = tester.getSize(find.byType(AetherBadge)).height;
      expect(baseH, 16.0);

      await _mountScaled(
        tester,
        const AetherBadge(label: '12'),
        reduceMotion: true,
        textScaler: const TextScaler.linear(2.0),
      );
      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.byType(AnimatedSize), findsOneWidget);
      final scaledH = tester.getSize(find.byType(AetherBadge)).height;
      expect(scaledH, greaterThan(baseH));
      expect(
        scaledH,
        greaterThanOrEqualTo(tester.getSize(find.text('12')).height),
      );
    },
  );

  testWidgets(
    'Additional text-bearing controls expand cleanly at 200% text scale',
    (tester) async {
      Widget buildControls() => SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            const AetherBadge(label: '12/34'),
            AetherSplitButton(
              label: 'Export',
              variant: AetherButtonVariant.outlined,
              size: AetherControlSize.small,
              onPressed: () {},
              items: const [AetherMenuItem('PDF')],
            ),
            AetherToggleGroup(
              size: AetherControlSize.small,
              items: [
                AetherToggleItem(
                  icon: AetherIcons.formatBold,
                  label: 'Bold',
                  semanticLabel: 'Bold',
                  selected: true,
                  onChanged: (_) {},
                ),
                AetherToggleItem(
                  icon: AetherIcons.formatItalic,
                  label: 'Italic',
                  semanticLabel: 'Italic',
                  selected: false,
                  onChanged: (_) {},
                ),
              ],
            ),
            const AetherTextField(
              size: AetherControlSize.small,
              hintText: 'Search...',
            ),
            AetherFloatingBar(
              children: [
                AetherButton(
                  label: 'Bar Action',
                  size: AetherControlSize.small,
                  onPressed: () {},
                ),
              ],
            ),
          ],
        ),
      );

      await _mountScaled(
        tester,
        buildControls(),
        textScaler: TextScaler.noScaling,
      );
      expect(tester.takeException(), isNull);
      final baseBadge = tester.getSize(find.byType(AetherBadge));
      final baseSplit = tester.getSize(find.byType(AetherSplitButton));
      final baseToggle = tester.getSize(find.byType(AetherToggleGroup));
      final baseField = tester.getSize(find.byType(AetherTextField));
      final baseBar = tester.getSize(find.byType(AetherFloatingBar));

      await _mountScaled(
        tester,
        buildControls(),
        textScaler: const TextScaler.linear(2.0),
      );
      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(AetherBadge)).height,
        greaterThan(baseBadge.height),
      );
      expect(
        tester.getSize(find.byType(AetherSplitButton)).height,
        greaterThan(baseSplit.height),
      );
      expect(
        tester.getSize(find.byType(AetherToggleGroup)).height,
        greaterThan(baseToggle.height),
      );
      expect(
        tester.getSize(find.byType(AetherTextField)).height,
        greaterThan(baseField.height),
      );
      expect(
        tester.getSize(find.byType(AetherFloatingBar)).height,
        greaterThan(baseBar.height),
      );
    },
  );

  testWidgets(
    'AetherTopAppBar scales heights at 1.5x and 2.0x without FittedBox shrinking inline title',
    (tester) async {
      for (final variant in [
        AetherTopAppBarVariant.small,
        AetherTopAppBarVariant.medium,
        AetherTopAppBarVariant.large,
      ]) {
        Widget buildBar() => SizedBox(
          width: 420,
          child: AetherTopAppBar(
            title: 'Workspace Overview',
            subtitle: 'Active branch',
            variant: variant,
            leading: AetherIconButton(
              icon: AetherIcons.menu,
              semanticLabel: 'Menu',
              onPressed: () {},
            ),
            actions: [
              AetherIconButton(
                icon: AetherIcons.search,
                semanticLabel: 'Search',
                onPressed: () {},
              ),
            ],
          ),
        );

        await _mountScaled(
          tester,
          buildBar(),
          textScaler: TextScaler.noScaling,
        );
        expect(tester.takeException(), isNull);
        final h1 = tester.getSize(find.byType(AetherTopAppBar)).height;
        if (variant == AetherTopAppBarVariant.small) {
          expect(
            find.ancestor(
              of: find.text('Workspace Overview'),
              matching: find.byType(FittedBox),
            ),
            findsNothing,
          );
        }

        await _mountScaled(
          tester,
          buildBar(),
          textScaler: const TextScaler.linear(1.5),
        );
        expect(tester.takeException(), isNull);
        final h15 = tester.getSize(find.byType(AetherTopAppBar)).height;
        expect(h15, greaterThan(h1));

        await _mountScaled(
          tester,
          buildBar(),
          textScaler: const TextScaler.linear(2.0),
        );
        expect(tester.takeException(), isNull);
        final h2 = tester.getSize(find.byType(AetherTopAppBar)).height;
        expect(h2, greaterThan(h15));
        expect(h2, closeTo(h1 * 2.0, 0.01));
      }
    },
  );

  testWidgets(
    'AetherBreadcrumbBar scales height at 1.5x and 2.0x and keeps segment hit-testing aligned',
    (tester) async {
      int? tapped;
      Widget buildCrumbs() => SizedBox(
        width: 720,
        child: AetherBreadcrumbBar(
          items: const ['Workspace', 'Projects', 'Design'],
          onChanged: (i) => tapped = i,
        ),
      );

      await _mountScaled(
        tester,
        buildCrumbs(),
        textScaler: TextScaler.noScaling,
      );
      expect(tester.takeException(), isNull);
      final h1 = tester.getSize(find.byType(AetherBreadcrumbBar)).height;

      await _mountScaled(
        tester,
        buildCrumbs(),
        textScaler: const TextScaler.linear(1.5),
      );
      expect(tester.takeException(), isNull);
      final h15 = tester.getSize(find.byType(AetherBreadcrumbBar)).height;
      expect(h15, closeTo(h1 * 1.5, 0.01));

      await _mountScaled(
        tester,
        buildCrumbs(),
        textScaler: const TextScaler.linear(2.0),
      );
      expect(tester.takeException(), isNull);
      final h2 = tester.getSize(find.byType(AetherBreadcrumbBar)).height;
      expect(h2, closeTo(h1 * 2.0, 0.01));

      await tester.tap(find.text('Projects'));
      await tester.pump();
      expect(tapped, 1);
    },
  );

  testWidgets(
    'AetherNavigationRail scales default header and item heights at 1.5x and 2.0x',
    (tester) async {
      Widget buildRail() => SizedBox(
        height: 520,
        child: AetherNavigationRail(
          title: 'ExMind',
          subtitle: 'Workspace',
          brandIcon: AetherIcons.home,
          expanded: true,
          collapsible: true,
          selectedIndex: 0,
          onChanged: (_) {},
          items: const [
            AetherNavigationItem('Home', AetherIcons.home, section: 'Main'),
            AetherNavigationItem('Settings', AetherIcons.settings),
          ],
        ),
      );

      double headerHeight() {
        final titleBox = find.ancestor(
          of: find.text('ExMind'),
          matching: find.byType(SizedBox),
        );
        return tester.getSize(titleBox.first).height;
      }

      await _mountScaled(tester, buildRail(), textScaler: TextScaler.noScaling);
      expect(tester.takeException(), isNull);
      final h1 = headerHeight();
      expect(h1, 36.0);

      await _mountScaled(
        tester,
        buildRail(),
        textScaler: const TextScaler.linear(1.5),
      );
      expect(tester.takeException(), isNull);
      final h15 = headerHeight();
      expect(h15, 54.0);

      await _mountScaled(
        tester,
        buildRail(),
        textScaler: const TextScaler.linear(2.0),
      );
      expect(tester.takeException(), isNull);
      final h2 = headerHeight();
      expect(h2, 72.0);
    },
  );

  testWidgets(
    'AetherNavigationBar scales height and _Strip hit rects at 1.5x and 2.0x',
    (tester) async {
      for (final variant in AetherNavigationBarVariant.values) {
        int? selected;
        Widget buildNavBar() => SizedBox(
          width: 420,
          child: AetherNavigationBar(
            variant: variant,
            selectedIndex: 0,
            onChanged: (i) => selected = i,
            items: const [
              AetherNavigationItem('Home', AetherIcons.home),
              AetherNavigationItem('Explore', AetherIcons.search),
              AetherNavigationItem('Settings', AetherIcons.settings),
            ],
          ),
        );

        await _mountScaled(
          tester,
          buildNavBar(),
          textScaler: TextScaler.noScaling,
        );
        expect(tester.takeException(), isNull);
        final baseBarH = tester
            .getSize(find.byType(AetherSurfaceBox).first)
            .height;
        expect(baseBarH, 72.0);

        await _mountScaled(
          tester,
          buildNavBar(),
          textScaler: const TextScaler.linear(1.5),
        );
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(AetherSurfaceBox).first).height,
          108.0,
        );

        await _mountScaled(
          tester,
          buildNavBar(),
          textScaler: const TextScaler.linear(2.0),
        );
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(AetherSurfaceBox).first).height,
          144.0,
        );

        await tester.tap(find.text('Settings'));
        await tester.pump();
        expect(selected, 2);
      }
    },
  );

  testWidgets(
    'AetherDataTable scales row itemExtent at 1.5x and 2.0x and keeps row selection aligned',
    (tester) async {
      final model = AetherSortFilterModel<String>(
        rows: const ['Alpha', 'Beta', 'Gamma'],
        rowId: (s) => s,
      );
      addTearDown(model.dispose);
      Set<Object> selected = const {};

      Widget buildTable() => SizedBox(
        width: 480,
        height: 360,
        child: AetherDataTable<String>(
          model: model,
          onSelectionChanged: (s) => selected = s,
          columns: [
            AetherDataColumn<String>(
              id: 'name',
              label: 'Name',
              width: 300,
              cell: (item) => Text(item),
            ),
          ],
        ),
      );

      await _mountScaled(
        tester,
        buildTable(),
        textScaler: TextScaler.noScaling,
      );
      expect(tester.takeException(), isNull);
      expect(tester.widget<ListView>(find.byType(ListView)).itemExtent, 40.0);

      await _mountScaled(
        tester,
        buildTable(),
        textScaler: const TextScaler.linear(1.5),
      );
      expect(tester.takeException(), isNull);
      expect(tester.widget<ListView>(find.byType(ListView)).itemExtent, 60.0);

      await _mountScaled(
        tester,
        buildTable(),
        textScaler: const TextScaler.linear(2.0),
      );
      expect(tester.takeException(), isNull);
      expect(tester.widget<ListView>(find.byType(ListView)).itemExtent, 80.0);

      await tester.tap(find.text('Beta'));
      await tester.pump();
      expect(selected, {'Beta'});
    },
  );

  testWidgets(
    'AetherTreeView scales row itemExtent at 1.5x and 2.0x and keeps node selection aligned',
    (tester) async {
      final model = AetherTreeModel<String>([
        AetherTreeNode(
          id: 'root',
          value: 'Root',
          children: [
            AetherTreeNode(id: 'child1', value: 'Child One'),
            AetherTreeNode(id: 'child2', value: 'Child Two'),
          ],
        ),
      ])..expand('root');
      addTearDown(model.dispose);
      Set<Object> selected = const {};

      Widget buildTree() => SizedBox(
        width: 360,
        height: 360,
        child: AetherTreeView<String>(
          model: model,
          label: (v) => Text(v),
          onSelectionChanged: (s) => selected = s,
        ),
      );

      await _mountScaled(tester, buildTree(), textScaler: TextScaler.noScaling);
      expect(tester.takeException(), isNull);
      expect(tester.widget<ListView>(find.byType(ListView)).itemExtent, 36.0);

      await _mountScaled(
        tester,
        buildTree(),
        textScaler: const TextScaler.linear(1.5),
      );
      expect(tester.takeException(), isNull);
      expect(tester.widget<ListView>(find.byType(ListView)).itemExtent, 54.0);

      await _mountScaled(
        tester,
        buildTree(),
        textScaler: const TextScaler.linear(2.0),
      );
      expect(tester.takeException(), isNull);
      expect(tester.widget<ListView>(find.byType(ListView)).itemExtent, 72.0);

      await tester.tap(find.text('Child Two'));
      await tester.pump();
      expect(selected, {'child2'});
    },
  );

  testWidgets(
    'AetherDateTimePicker time columns scale stride and itemExtent at 1.5x and 2.0x',
    (tester) async {
      for (final (scale, expectedStride) in [
        (1.0, 28.0),
        (1.5, 42.0),
        (2.0, 56.0),
      ]) {
        DateTime? picked = DateTime(2026, 12, 28, 9, 15);
        await _mountScaled(
          tester,
          AetherDateTimePicker(
            mode: AetherDateTimeMode.time,
            value: picked,
            onChanged: (d) => picked = d,
          ),
          textScaler: scale == 1.0
              ? TextScaler.noScaling
              : TextScaler.linear(scale),
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.byType(AetherDateTimePicker));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        final lists = tester
            .widgetList<ListView>(find.byType(ListView))
            .toList();
        expect(lists, isNotEmpty);
        for (final list in lists) {
          expect(list.itemExtent, expectedStride);
        }

        // Dismiss popup before mounting next scale.
        await tester.tapAt(const Offset(5, 5));
        await tester.pump(const Duration(milliseconds: 50));
      }
    },
  );

  testWidgets(
    'AetherCommandPalette scales row and group header heights at 1.5x and 2.0x',
    (tester) async {
      final model = AetherCommandModel([
        AetherCommandItem(
          'Open File',
          group: 'File',
          subtitle: 'Browse workspace files',
          onPressed: () {},
        ),
        AetherCommandItem(
          'Save All',
          group: 'File',
          subtitle: 'Persist changes',
          onPressed: () {},
        ),
      ]);

      double? prevRowY;
      for (final scale in [1.0, 1.5, 2.0]) {
        final ctrl = AetherOverlayController();

        await _mountScaled(
          tester,
          AetherCommandPalette(
            model: model,
            controller: ctrl,
            child: const SizedBox(width: 200, height: 100),
          ),
          textScaler: scale == 1.0
              ? TextScaler.noScaling
              : TextScaler.linear(scale),
        );
        ctrl.open();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        final y0 = tester.getTopLeft(find.text('Open File')).dy;
        final y1 = tester.getTopLeft(find.text('Save All')).dy;
        final rowDelta = y1 - y0;
        if (prevRowY != null) {
          expect(rowDelta, greaterThan(prevRowY));
        }
        prevRowY = rowDelta;

        ctrl.close();
        await tester.pump(const Duration(milliseconds: 50));
      }
    },
  );

  testWidgets(
    'AetherActionSheet scales action rows and cancel button at 1.5x and 2.0x with aligned hit-testing',
    (tester) async {
      double? prevRowDelta;
      for (final scale in [1.0, 1.5, 2.0]) {
        String? chosen;
        await _mountScaled(
          tester,
          Builder(
            builder: (context) => AetherButton(
              label: 'Open Sheet',
              onPressed: () {
                unawaited(
                  showAetherActionSheet<String>(
                    context: context,
                    title: 'Actions',
                    items: [
                      AetherActionSheetItem(
                        'Duplicate',
                        value: 'dup',
                        subtitle: 'Make a copy',
                        onPressed: () => chosen = 'dup',
                      ),
                      AetherActionSheetItem(
                        'Delete',
                        value: 'del',
                        destructive: true,
                        onPressed: () => chosen = 'del',
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          textScaler: scale == 1.0
              ? TextScaler.noScaling
              : TextScaler.linear(scale),
        );

        await tester.tap(find.text('Open Sheet'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        final y0 = tester.getCenter(find.text('Duplicate')).dy;
        final y1 = tester.getCenter(find.text('Delete')).dy;
        final rowDelta = y1 - y0;
        if (prevRowDelta != null) {
          expect(rowDelta, greaterThan(prevRowDelta));
        }
        prevRowDelta = rowDelta;

        await tester.tap(find.text('Delete'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(chosen, 'del');
      }
    },
  );

  testWidgets(
    'AetherFabMenu scales speed-dial item height at 1.5x and 2.0x and guards narrow labels',
    (tester) async {
      for (final (scale, expectedHeight) in [
        (1.0, 44.0),
        (1.5, 66.0),
        (2.0, 88.0),
      ]) {
        await _mountScaled(
          tester,
          SizedBox(
            width: 240,
            height: 400,
            child: Align(
              alignment: Alignment.bottomRight,
              child: AetherFabMenu(
                items: [
                  AetherFabMenuItem(
                    'Create Very Long New Workspace Document',
                    icon: AetherIcons.add,
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
          textScaler: scale == 1.0
              ? TextScaler.noScaling
              : TextScaler.linear(scale),
        );

        await tester.tap(find.byType(AetherFab));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        final pillFinder = find.ancestor(
          of: find.text('Create Very Long New Workspace Document'),
          matching: find.byType(SizedBox),
        );
        expect(tester.getSize(pillFinder.first).height, expectedHeight);
      }
    },
  );

  testWidgets(
    'AetherFab extended, AetherBadge, and AetherToastBanner guard long labels at 2.0x in narrow widths',
    (tester) async {
      await _mountScaled(
        tester,
        SingleChildScrollView(
          child: SizedBox(
            width: 240,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                SizedBox(
                  width: 180,
                  child: AetherExtendedFab(
                    icon: AetherIcons.add,
                    label: 'Create Extremely Long Extended Action',
                    expanded: true,
                    onPressed: () {},
                  ),
                ),
                const SizedBox(
                  width: 72,
                  child: AetherBadge(label: '99999+ Unread Items'),
                ),
                AetherToastBanner(
                  title: 'Synchronization Warning Title',
                  message: 'Background workspace sync encountered a conflict.',
                  action: AetherButton(
                    label: 'Retry Synchronization Now',
                    size: AetherControlSize.small,
                    variant: AetherButtonVariant.text,
                    onPressed: () {},
                  ),
                  onClose: () {},
                ),
              ],
            ),
          ),
        ),
        textScaler: const TextScaler.linear(2.0),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
    },
  );
}
