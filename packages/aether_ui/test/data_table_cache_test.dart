import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
  home: AetherTheme(
    data: AetherThemeData(),
    child: AetherOverlayHost(
      child: Material(
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 480, height: 260, child: child),
        ),
      ),
    ),
  ),
);

AetherDataColumn<int> _col(String id, {double width = 160}) =>
    AetherDataColumn<int>(
      id: id,
      label: id,
      width: width,
      cell: (i) => Text('$id$i'),
      compare: (a, b) => a.compareTo(b),
    );

void main() {
  testWidgets(
    'keyboard navigation covers arrow, page, Home, End, Space, Enter and unhandled keys across modes',
    (t) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final model = AetherSortFilterModel<int>(
        rows: List.generate(30, (i) => i),
        rowId: (i) => i,
      );
      addTearDown(model.dispose);
      var selection = <Object>{};
      var parentUnhandledKeys = 0;

      Widget buildTable(AetherSelectionMode mode) => _host(
        Focus(
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent) parentUnhandledKeys++;
            return KeyEventResult.handled;
          },
          child: AetherDataTable<int>(
            model: model,
            focusNode: focus,
            selectionMode: mode,
            onSelectionChanged: (s) => selection = s,
            columns: [_col('A'), _col('B')],
          ),
        ),
      );

      // Single mode: ArrowDown, ArrowUp, PageDown, PageUp, End, Home, Enter, Space, unhandled key.
      await t.pumpWidget(buildTable(AetherSelectionMode.single));
      focus.requestFocus();
      await t.pump();

      // Space/Enter before any row is current are ignored and bubble to parent.
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
      expect(parentUnhandledKeys, 2);
      expect(selection, isEmpty);

      // Unhandled key bubbles without mutating selection.
      await t.sendKeyEvent(LogicalKeyboardKey.keyX);
      await t.pump();
      expect(parentUnhandledKeys, 3);

      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pump();
      expect(selection, {0});

      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pump();
      expect(selection, {1});

      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await t.pump();
      expect(selection, {0});

      await t.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await t.pump();
      expect(selection.single, greaterThan(0));
      final afterPageDown = selection.single as int;

      await t.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await t.pump();
      expect(selection.single as int, lessThan(afterPageDown));

      await t.sendKeyEvent(LogicalKeyboardKey.end);
      await t.pump();
      expect(selection, {29});

      await t.sendKeyEvent(LogicalKeyboardKey.home);
      await t.pump();
      expect(selection, {0});

      await t.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      await t.pump();
      expect(selection, {0});
      expect(parentUnhandledKeys, 3);

      // Multi mode: arrows move current row without changing selection; Space toggles; Enter is handled no-op.
      selection = <Object>{};
      await t.pumpWidget(buildTable(AetherSelectionMode.multi));
      focus.requestFocus();
      await t.pump();

      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pump();
      expect(selection, isEmpty);

      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      expect(selection, {0});

      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      expect(selection, {0, 1});

      // Enter in multi mode is handled without changing selection.
      final unhandledBeforeEnter = parentUnhandledKeys;
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
      expect(selection, {0, 1});
      expect(parentUnhandledKeys, unhandledBeforeEnter);

      // Checkbox mode: Home/End/Arrow + Space toggles selection and updates header checkbox.
      selection = <Object>{};
      await t.pumpWidget(buildTable(AetherSelectionMode.checkbox));
      focus.requestFocus();
      await t.pump();

      await t.sendKeyEvent(LogicalKeyboardKey.end);
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      expect(selection, {29});

      await t.sendKeyEvent(LogicalKeyboardKey.home);
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      expect(selection, {29, 0});
    },
  );

  testWidgets(
    'filter, sort, rows replacement and model swap keep index and selection count accurate',
    (t) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final model = AetherSortFilterModel<int>(
        rows: [0, 1, 2, 3, 4, 5],
        rowId: (i) => i,
      );
      addTearDown(model.dispose);
      var selection = <Object>{};
      var parentUnhandledKeys = 0;

      Widget buildTable(AetherSortFilterModel<int> m) => _host(
        Focus(
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent) parentUnhandledKeys++;
            return KeyEventResult.handled;
          },
          child: AetherDataTable<int>(
            model: m,
            focusNode: focus,
            selectionMode: AetherSelectionMode.checkbox,
            onSelectionChanged: (s) => selection = s,
            columns: [_col('A')],
          ),
        ),
      );

      await t.pumpWidget(buildTable(model));
      focus.requestFocus();
      await t.pump();

      // Move to row 1 and select it.
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pumpAndSettle();
      expect(selection, {1});
      expect(find.bySemanticsLabel('Select all'), findsOneWidget);

      // Filter hides current row 1 -> Space/Enter should return ignored (bubble to parent).
      model.predicate = (i) => i.isEven;
      await t.pumpAndSettle();
      final beforeSpace = parentUnhandledKeys;
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
      expect(parentUnhandledKeys, beforeSpace + 2);
      expect(selection, {1});

      // Select all on filtered view {0, 2, 4} keeps hidden row 1 intact.
      await t.tap(find.bySemanticsLabel('Select all'));
      await t.pumpAndSettle();
      expect(selection, {1, 0, 2, 4});
      expect(find.bySemanticsLabel('Deselect all'), findsOneWidget);

      // Deselect all on filtered view removes only {0, 2, 4}, keeping hidden row 1.
      await t.tap(find.bySemanticsLabel('Deselect all'));
      await t.pumpAndSettle();
      expect(selection, {1});
      expect(find.bySemanticsLabel('Select all'), findsOneWidget);

      // Clear filter and sort descending -> current row 1 is now at index 4; ArrowDown goes to 0 (index 5).
      model.predicate = null;
      model.sort('A', (a, b) => a.compareTo(b), AetherSortDirection.descending);
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pumpAndSettle();
      expect(selection, {1, 0});

      // Replace rows removing 0 -> selection prunes to {1} and visibleSelected updates.
      model.rows = [1];
      await t.pumpAndSettle();
      expect(selection, {1});
      expect(find.bySemanticsLabel('Deselect all'), findsOneWidget);

      // Swapping model in didUpdateWidget clears selection and cached visibleSelected.
      final model2 = AetherSortFilterModel<int>(
        rows: [10, 11],
        rowId: (i) => i,
      );
      addTearDown(model2.dispose);
      await t.pumpWidget(buildTable(model2));
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('Select all'), findsOneWidget);
    },
  );

  testWidgets('duplicate row IDs preserve first-index lookup semantics', (
    t,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    // Row 0 ('dup'), Row 1 ('unique'), Row 2 ('dup') -> first index of 'dup' is 0.
    final model = AetherSortFilterModel<({int idx, String id})>(
      rows: const [
        (idx: 0, id: 'dup'),
        (idx: 1, id: 'unique'),
        (idx: 2, id: 'dup'),
      ],
      rowId: (r) => r.id,
    );
    addTearDown(model.dispose);
    var selection = <Object>{};

    await t.pumpWidget(
      _host(
        AetherDataTable<({int idx, String id})>(
          model: model,
          focusNode: focus,
          selectionMode: AetherSelectionMode.single,
          onSelectionChanged: (s) => selection = s,
          columns: [
            AetherDataColumn<({int idx, String id})>(
              id: 'name',
              label: 'Name',
              cell: (r) => Text('${r.idx}:${r.id}'),
            ),
          ],
        ),
      ),
    );
    focus.requestFocus();
    await t.pump();

    // End lands on row 2 ('dup'); next ArrowDown looks up first match (index 0) and moves to index 1 ('unique').
    await t.sendKeyEvent(LogicalKeyboardKey.end);
    await t.pump();
    expect(selection, {'dup'});

    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pump();
    expect(selection, {'unique'});
  });

  testWidgets(
    'rowId calls stay O(1) during repeated ArrowDown, unhandled keys and column resize rebuilds on a large model',
    (t) async {
      const rowCount = 5000;
      var rowIdCalls = 0;
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final model = AetherSortFilterModel<int>(
        rows: List.generate(rowCount, (i) => i),
        rowId: (i) {
          rowIdCalls++;
          return i;
        },
      );
      addTearDown(model.dispose);

      await t.pumpWidget(
        _host(
          AetherDataTable<int>(
            model: model,
            focusNode: focus,
            selectionMode: AetherSelectionMode.checkbox,
            columns: [_col('A'), _col('B')],
          ),
        ),
      );
      focus.requestFocus();
      await t.pump();

      // Unhandled keys and Home/End before any index build should not trigger O(N) scans.
      rowIdCalls = 0;
      for (var i = 0; i < 10; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.keyA);
        await t.pump();
      }
      expect(rowIdCalls, lessThan(200));

      await t.sendKeyEvent(LogicalKeyboardKey.home);
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();

      // Prime the lazy view-index map with one ArrowDown, then measure 40 repeated ArrowDown ticks.
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pump();

      rowIdCalls = 0;
      for (var i = 0; i < 40; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await t.pump();
      }
      // Without caching, 40 ticks x (5,000 key scan + 5,000 build scan) = 400,000+ calls.
      // With caching, only visible ListView rows + 1 target idAt per tick are read (~<2,000 total).
      expect(rowIdCalls, lessThan(2000));

      // Column resize rebuilds with active selection in checkbox mode should not rescan all 5,000 rows.
      rowIdCalls = 0;
      final divider = find.byType(VerticalDivider).first;
      final drag = await t.startGesture(t.getCenter(divider));
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(const Offset(4, 0));
        await t.pump();
      }
      await drag.up();
      await t.pumpAndSettle();
      expect(rowIdCalls, lessThan(1000));
    },
  );
}
