import 'package:aether_ui/aether_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _mountScaled(
  WidgetTester tester,
  Widget child, {
  required TextScaler textScaler,
}) async {
  final theme = AetherThemeData(reduceMotion: true);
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
}
