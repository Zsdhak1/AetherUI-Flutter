import 'dart:ui' show Tristate;

import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(
  Widget child, {
  AetherDensity density = AetherDensity.standard,
  bool reduceMotion = true,
}) {
  final data = AetherThemeData(
    brightness: Brightness.light,
    density: density,
    reduceMotion: reduceMotion,
  );
  return MaterialApp(
    theme: data.toThemeData(),
    builder: (context, inner) => AetherTheme(
      data: data,
      child: AetherOverlayHost(child: inner!),
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

Future<void> _pressKey(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(key);
  await tester.pump();
  await tester.sendKeyUpEvent(key);
  await tester.pump();
}

Future<bool> _tabUntil(
  WidgetTester tester,
  bool Function() predicate, {
  int maxTabs = 12,
}) async {
  for (var i = 0; i < maxTabs; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    if (predicate()) return true;
  }
  return false;
}

void main() {
  group('AetherDataTable column resize handle accessibility', () {
    testWidgets(
      'supports Tab focus, focus ring, fine/coarse stepping, Home/End bounds, Enter/Space reset, slider semantics, and >=24px hit area',
      (tester) async {
        final semHandle = tester.ensureSemantics();
        final model = AetherSortFilterModel<int>(
          rows: const [1, 2, 3],
          rowId: (r) => r,
        );
        addTearDown(model.dispose);
        final resizeEvents = <(String, double)>[];

        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 500,
              height: 240,
              child: AetherDataTable<int>(
                model: model,
                onResize: (id, width) => resizeEvents.add((id, width)),
                columns: [
                  AetherDataColumn<int>(
                    id: 'name',
                    label: 'Name',
                    width: 160,
                    cell: (r) => Text('Row $r'),
                  ),
                  AetherDataColumn<int>(
                    id: 'value',
                    label: 'Value',
                    width: 140,
                    cell: (r) => Text('${r * 10}'),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        final adjustableFinder = find.descendant(
          of: find.byType(AetherDataTable<int>),
          matching: find.byType(AetherAdjustable),
        );
        expect(adjustableFinder, findsOneWidget);

        // Layout width remains 10px while touch hit area semantic bounds are >= 24x24.
        expect(tester.getSize(adjustableFinder).width, 10.0);
        final hitAreaFinder = find.ancestor(
          of: adjustableFinder,
          matching: find.byType(AetherTouchHitArea),
        );
        expect(hitAreaFinder, findsOneWidget);
        final semNode = tester.getSemantics(
          find.bySemanticsLabel('Resize Name column'),
        );
        final semData = semNode.getSemanticsData();
        expect(semData.flagsCollection.isSlider, isTrue);
        expect(semData.value, '160 px');
        expect(semData.increasedValue, '168 px');
        expect(semData.decreasedValue, '152 px');
        expect(semNode.rect.width, greaterThanOrEqualTo(24.0));
        expect(semNode.rect.height, greaterThanOrEqualTo(24.0));

        // Tab to the resize handle and verify AetherFocusRing becomes focused.
        final reached = await _tabUntil(tester, () {
          final ring = tester.widget<AetherFocusRing>(
            find.descendant(
              of: adjustableFinder,
              matching: find.byType(AetherFocusRing),
            ),
          );
          return ring.focused == true;
        });
        expect(reached, isTrue);

        // Fine step right (+8) and left (-8).
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(resizeEvents.last, ('name', 168.0));
        expect(
          tester
              .getSemantics(find.bySemanticsLabel('Resize Name column'))
              .getSemanticsData()
              .value,
          '168 px',
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(resizeEvents.last, ('name', 160.0));

        // Coarse step Shift+ArrowRight (+32) and PageDown (-32).
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(resizeEvents.last, ('name', 192.0));

        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pump();
        expect(resizeEvents.last, ('name', 160.0));

        await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
        await tester.pump();
        expect(resizeEvents.last, ('name', 192.0));

        // Home jumps to minimum 72px and disables decreasedValue.
        await tester.sendKeyEvent(LogicalKeyboardKey.home);
        await tester.pump();
        expect(resizeEvents.last, ('name', 72.0));
        final minSemData = tester
            .getSemantics(find.bySemanticsLabel('Resize Name column'))
            .getSemanticsData();
        expect(minSemData.value, '72 px');
        expect(minSemData.decreasedValue, isEmpty);

        // End jumps to default width (160px).
        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pump();
        expect(resizeEvents.last, ('name', 160.0));

        // Step away, then reset with Enter and Space (KeyDown + KeyUp).
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(resizeEvents.last, ('name', 168.0));
        await _pressKey(tester, LogicalKeyboardKey.enter);
        expect(resizeEvents.last, ('name', 160.0));

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(resizeEvents.last, ('name', 168.0));
        await _pressKey(tester, LogicalKeyboardKey.space);
        expect(resizeEvents.last, ('name', 160.0));

        // Pointer drag and double-tap reset still work.
        final center = tester.getCenter(adjustableFinder);
        await tester.dragFrom(center, const Offset(44, 0));
        await tester.pump();
        expect(resizeEvents.last.$2, greaterThan(160.0));

        final newCenter = tester.getCenter(adjustableFinder);
        await tester.tapAt(newCenter);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(newCenter);
        await tester.pump(const Duration(milliseconds: 300));
        expect(resizeEvents.last, ('name', 160.0));

        semHandle.dispose();
      },
    );
  });

  group('AetherSplitView handle accessibility', () {
    for (final axis in Axis.values) {
      testWidgets(
        'supports Tab focus, focus ring, axis-aware stepping, Home/End bounds, Enter/Space reset, slider semantics, and >=24px hit area ($axis)',
        (tester) async {
          final semHandle = tester.ensureSemantics();
          final horizontal = axis == Axis.horizontal;

          await tester.pumpWidget(
            _host(
              SizedBox(
                width: 412,
                height: 412,
                child: AetherSplitView(
                  axis: axis,
                  panes: const [
                    AetherSplitPane(
                      minExtent: 100,
                      maxExtent: 240,
                      child: SizedBox(key: ValueKey('pane-a')),
                    ),
                    AetherSplitPane(
                      minExtent: 130,
                      child: SizedBox(key: ValueKey('pane-b')),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();

          final paneA = find.byKey(const ValueKey('pane-a'));
          double paneExtent() => horizontal
              ? tester.getSize(paneA).width
              : tester.getSize(paneA).height;
          expect(paneExtent(), 200.0);

          final adjustableFinder = find.descendant(
            of: find.byType(AetherSplitView),
            matching: find.byType(AetherAdjustable),
          );
          expect(adjustableFinder, findsOneWidget);

          // Layout thickness stays 12px while semantic hit bounds are >= 24px.
          final handleSize = tester.getSize(adjustableFinder);
          expect(horizontal ? handleSize.width : handleSize.height, 12.0);
          final semNode = tester.getSemantics(
            find.bySemanticsLabel('Resize split pane'),
          );
          final semData = semNode.getSemanticsData();
          expect(semData.flagsCollection.isSlider, isTrue);
          expect(semData.value, '50%');
          expect(semData.increasedValue, '54%');
          expect(semData.decreasedValue, '46%');
          expect(semNode.rect.width, greaterThanOrEqualTo(24.0));
          expect(semNode.rect.height, greaterThanOrEqualTo(24.0));

          // Tab to the split handle and verify AetherFocusRing becomes focused.
          final reached = await _tabUntil(tester, () {
            final ring = tester.widget<AetherFocusRing>(
              find.descendant(
                of: adjustableFinder,
                matching: find.byType(AetherFocusRing),
              ),
            );
            return ring.focused == true;
          });
          expect(reached, isTrue);

          // Axis-aware fine stepping (+/- 16px).
          final incKey = horizontal
              ? LogicalKeyboardKey.arrowRight
              : LogicalKeyboardKey.arrowDown;
          final decKey = horizontal
              ? LogicalKeyboardKey.arrowLeft
              : LogicalKeyboardKey.arrowUp;

          await tester.sendKeyEvent(incKey);
          await tester.pump();
          expect(paneExtent(), closeTo(216.0, 0.01));
          expect(
            tester
                .getSemantics(find.bySemanticsLabel('Resize split pane'))
                .getSemanticsData()
                .value,
            '54%',
          );

          await tester.sendKeyEvent(decKey);
          await tester.pump();
          expect(paneExtent(), closeTo(200.0, 0.01));

          // Coarse stepping with Shift+Arrow (64px, clamped to maxExtent 240).
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(incKey);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pump();
          expect(paneExtent(), closeTo(240.0, 0.01));

          // Coarse stepping back with Shift+decKey (-64px -> 176px).
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(decKey);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pump();
          expect(paneExtent(), closeTo(176.0, 0.01));

          // Home jumps to minExtent (100px), End jumps to maxExtent (240px).
          await tester.sendKeyEvent(LogicalKeyboardKey.home);
          await tester.pump();
          expect(paneExtent(), closeTo(100.0, 0.01));
          expect(
            tester
                .getSemantics(find.bySemanticsLabel('Resize split pane'))
                .getSemanticsData()
                .decreasedValue,
            isEmpty,
          );

          await tester.sendKeyEvent(LogicalKeyboardKey.end);
          await tester.pump();
          expect(paneExtent(), closeTo(240.0, 0.01));
          expect(
            tester
                .getSemantics(find.bySemanticsLabel('Resize split pane'))
                .getSemanticsData()
                .increasedValue,
            isEmpty,
          );

          // Reset with Enter and Space.
          await _pressKey(tester, LogicalKeyboardKey.enter);
          expect(paneExtent(), closeTo(200.0, 0.01));

          await tester.sendKeyEvent(incKey);
          await tester.pump();
          expect(paneExtent(), closeTo(216.0, 0.01));
          await _pressKey(tester, LogicalKeyboardKey.space);
          expect(paneExtent(), closeTo(200.0, 0.01));

          semHandle.dispose();
        },
      );
    }
  });

  group('AetherKeySequenceInput clear button accessibility', () {
    testWidgets(
      'supports Tab focus, focus ring, Enter/Space activation, 22px visual icon, and >=24px hit area',
      (tester) async {
        final semHandle = tester.ensureSemantics();
        List<String> current = const ['Ctrl+K'];

        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 320,
              child: AetherKeySequenceInput(
                initialValue: current,
                onChanged: (v) => current = v,
              ),
            ),
          ),
        );
        await tester.pump();

        final clearInteractive = find.descendant(
          of: find.byType(AetherKeySequenceInput),
          matching: find.byType(AetherInteractive),
        );
        expect(clearInteractive, findsOneWidget);
        expect(tester.getSize(clearInteractive), const Size.square(22));

        final clearHitArea = find.ancestor(
          of: clearInteractive,
          matching: find.byType(AetherTouchHitArea),
        );
        expect(clearHitArea, findsOneWidget);

        final hitSem = tester.getSemantics(clearHitArea);
        expect(hitSem.rect.width, greaterThanOrEqualTo(24.0));
        expect(hitSem.rect.height, greaterThanOrEqualTo(24.0));

        final buttonSem = tester
            .getSemantics(find.bySemanticsLabel('Clear shortcut'))
            .getSemanticsData();
        expect(buttonSem.flagsCollection.isButton, isTrue);

        // Tab to the clear button and verify AetherFocusRing becomes focused.
        final reached = await _tabUntil(tester, () {
          final ring = tester.widget<AetherFocusRing>(
            find.descendant(
              of: clearInteractive,
              matching: find.byType(AetherFocusRing),
            ),
          );
          return ring.focused == true;
        });
        expect(reached, isTrue);

        // Activate with Enter to clear.
        await _pressKey(tester, LogicalKeyboardKey.enter);
        expect(current, isEmpty);

        // Re-mount with a shortcut and test Space activation.
        current = const ['Ctrl+Shift+P'];
        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 320,
              child: AetherKeySequenceInput(
                key: const ValueKey('second'),
                initialValue: current,
                onChanged: (v) => current = v,
              ),
            ),
          ),
        );
        await tester.pump();

        final secondClear = find.descendant(
          of: find.byType(AetherKeySequenceInput),
          matching: find.byType(AetherInteractive),
        );
        final reachedSecond = await _tabUntil(tester, () {
          final ring = tester.widget<AetherFocusRing>(
            find.descendant(
              of: secondClear,
              matching: find.byType(AetherFocusRing),
            ),
          );
          return ring.focused == true;
        });
        expect(reachedSecond, isTrue);

        await _pressKey(tester, LogicalKeyboardKey.space);
        expect(current, isEmpty);

        // Re-mount and test offset tap 11.5px from center (outside 22px, inside 24px hit area).
        for (final offset in const [
          Offset(-11.5, 0),
          Offset(0, -11.5),
          Offset(0, 11.5),
        ]) {
          current = const ['Alt+S'];
          await tester.pumpWidget(
            _host(
              SizedBox(
                width: 320,
                child: AetherKeySequenceInput(
                  key: ValueKey('offset-$offset'),
                  initialValue: current,
                  onChanged: (v) => current = v,
                ),
              ),
            ),
          );
          await tester.pump();

          final clearBtn = find.descendant(
            of: find.byType(AetherKeySequenceInput),
            matching: find.byType(AetherInteractive),
          );
          final center = tester.getCenter(clearBtn);
          await tester.tapAt(center + offset);
          await tester.pump();
          expect(current, isEmpty, reason: 'Expected tap at $offset to clear');
        }

        semHandle.dispose();
      },
    );
  });

  group('AetherPageIndicator dot accessibility', () {
    testWidgets(
      'supports Tab focus, focus ring, Enter/Space page selection, selected semantics, and 36px hit area',
      (tester) async {
        final semHandle = tester.ensureSemantics();
        var selected = 0;

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (context, setState) => AetherPageIndicator(
                count: 3,
                index: selected,
                onChanged: (i) => setState(() => selected = i),
              ),
            ),
          ),
        );
        await tester.pump();

        final interactives = find.descendant(
          of: find.byType(AetherPageIndicator),
          matching: find.byType(AetherInteractive),
        );
        expect(interactives, findsNWidgets(3));
        expect(tester.getSize(interactives.first), const Size.square(36));

        // Check selected & button semantics on initial state.
        final page1Sem = tester
            .getSemantics(find.bySemanticsLabel('Page 1 of 3'))
            .getSemanticsData();
        final page2Sem = tester
            .getSemantics(find.bySemanticsLabel('Page 2 of 3'))
            .getSemanticsData();
        expect(page1Sem.flagsCollection.isButton, isTrue);
        expect(page1Sem.flagsCollection.isSelected, Tristate.isTrue);
        expect(page2Sem.flagsCollection.isButton, isTrue);
        expect(page2Sem.flagsCollection.isSelected, Tristate.isFalse);

        // Tab to second dot and verify focus ring, then activate with Enter.
        final reachedSecond = await _tabUntil(tester, () {
          final ring = tester.widget<AetherFocusRing>(
            find.descendant(
              of: interactives.at(1),
              matching: find.byType(AetherFocusRing),
            ),
          );
          return ring.focused == true;
        });
        expect(reachedSecond, isTrue);

        await _pressKey(tester, LogicalKeyboardKey.enter);
        expect(selected, 1);
        expect(
          tester
              .getSemantics(find.bySemanticsLabel('Page 2 of 3'))
              .getSemanticsData()
              .flagsCollection
              .isSelected,
          Tristate.isTrue,
        );

        // Tab to third dot and activate with Space.
        final reachedThird = await _tabUntil(tester, () {
          final ring = tester.widget<AetherFocusRing>(
            find.descendant(
              of: interactives.at(2),
              matching: find.byType(AetherFocusRing),
            ),
          );
          return ring.focused == true;
        });
        expect(reachedThird, isTrue);

        await _pressKey(tester, LogicalKeyboardKey.space);
        expect(selected, 2);
        expect(
          tester
              .getSemantics(find.bySemanticsLabel('Page 3 of 3'))
              .getSemanticsData()
              .flagsCollection
              .isSelected,
          Tristate.isTrue,
        );

        // Non-interactive indicator omits AetherInteractive while keeping selected semantics.
        await tester.pumpWidget(
          _host(
            const AetherPageIndicator(count: 3, index: 1, interactive: false),
          ),
        );
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(AetherPageIndicator),
            matching: find.byType(AetherInteractive),
          ),
          findsNothing,
        );
        final staticPage2 = tester
            .getSemantics(find.bySemanticsLabel('Page 2 of 3'))
            .getSemanticsData();
        expect(staticPage2.flagsCollection.isButton, isFalse);
        expect(staticPage2.flagsCollection.isSelected, Tristate.isTrue);

        semHandle.dispose();
      },
    );
  });
}
