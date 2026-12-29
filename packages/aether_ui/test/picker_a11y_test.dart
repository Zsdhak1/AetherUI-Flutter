import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(
  Widget child, {
  bool reduceMotion = false,
  Brightness brightness = Brightness.dark,
}) {
  final theme = AetherThemeData(
    brightness: brightness,
    reduceMotion: reduceMotion,
  );
  return MaterialApp(
    theme: theme.toThemeData(),
    home: AetherTheme(
      data: theme,
      child: AetherOverlayHost(
        child: Material(
          child: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    ),
  );
}

Finder _key(String s) => find.byKey(ValueKey(s));

Future<void> _sendShiftKey(WidgetTester t, LogicalKeyboardKey key) async {
  await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await t.sendKeyEvent(key);
  await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await t.pumpAndSettle();
}

void main() {
  group('AetherColorPicker keyboard focus, focus rings, and semantics', () {
    testWidgets(
      'Tab traversal reaches plane, hue, alpha, and roving swatch grid with AetherFocusRing',
      (t) async {
        Color color = const Color(0xff2563eb);
        final afterFocus = FocusNode();
        addTearDown(afterFocus.dispose);

        await t.pumpWidget(
          _app(
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AetherColorPicker(
                  value: color,
                  showSliders: false,
                  onChanged: (c) => color = c,
                ),
                Focus(focusNode: afterFocus, child: const SizedBox(height: 10)),
              ],
            ),
          ),
        );
        await t.pumpAndSettle();

        // Tab into segmented control, then Plane, Hue, Alpha.
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        expect(
          find.ancestor(
            of: find.byWidgetPredicate(
              (w) => w is Focus && (w.focusNode?.hasFocus ?? false),
            ),
            matching: find.byType(AetherSegmentedControl<AetherColorSpace>),
          ),
          findsOneWidget,
        );

        // Tab -> Plane
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        final planeFocus = t.widget<Focus>(
          find.ancestor(of: _key('Plane'), matching: find.byType(Focus)).first,
        );
        expect(planeFocus.focusNode?.hasFocus, isTrue);
        expect(
          find.ancestor(
            of: _key('Plane'),
            matching: find.byType(AetherFocusRing),
          ),
          findsOneWidget,
        );

        // Tab -> Hue
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        final hueFocus = t.widget<Focus>(
          find.ancestor(of: _key('Hue'), matching: find.byType(Focus)).first,
        );
        expect(hueFocus.focusNode?.hasFocus, isTrue);
        expect(
          find.ancestor(
            of: _key('Hue'),
            matching: find.byType(AetherFocusRing),
          ),
          findsOneWidget,
        );

        // Tab -> Alpha
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        final alphaFocus = t.widget<Focus>(
          find.ancestor(of: _key('Alpha'), matching: find.byType(Focus)).first,
        );
        expect(alphaFocus.focusNode?.hasFocus, isTrue);
        expect(
          find.ancestor(
            of: _key('Alpha'),
            matching: find.byType(AetherFocusRing),
          ),
          findsOneWidget,
        );

        // Tab through H, S, V inputs + Hex input (4 inputs) -> Swatch grid
        for (var i = 0; i < 5; i++) {
          await t.sendKeyEvent(LogicalKeyboardKey.tab);
          await t.pumpAndSettle();
        }
        // First swatch (#2563EB, active) should now have focus with AetherFocusRing.
        final activeSwatch = find.bySemanticsLabel('#2563EB');
        final swatchFocus = t.widget<Focus>(
          find.descendant(of: activeSwatch, matching: find.byType(Focus)).first,
        );
        expect(swatchFocus.focusNode?.hasFocus, isTrue);
        expect(
          find.descendant(
            of: activeSwatch,
            matching: find.byType(AetherFocusRing),
          ),
          findsOneWidget,
        );

        // Next Tab exits the entire swatch grid (roving tabindex) to afterFocus.
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        expect(afterFocus.hasFocus, isTrue);
      },
    );

    testWidgets(
      'Plane, Hue, and Alpha support fine arrows, Shift coarse arrows, Home/End, and onCommit',
      (t) async {
        Color color = HSVColor.fromAHSV(0.5, 180, 0.5, 0.5).toColor();
        final commits = <Color>[];

        await t.pumpWidget(
          _app(
            StatefulBuilder(
              builder: (_, setState) => AetherColorPicker(
                value: color,
                showSliders: false,
                onChanged: (c) => setState(() => color = c),
                onCommit: commits.add,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();

        // Focus Plane
        final planeFocus = t.widget<Focus>(
          find.ancestor(of: _key('Plane'), matching: find.byType(Focus)).first,
        );
        planeFocus.focusNode!.requestFocus();
        await t.pumpAndSettle();

        final initialHsv = HSVColor.fromColor(color);
        await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await t.pumpAndSettle();
        expect(
          HSVColor.fromColor(color).saturation,
          closeTo(initialHsv.saturation + 0.01, 0.015),
        );
        expect(commits, hasLength(1));

        await _sendShiftKey(t, LogicalKeyboardKey.arrowUp);
        expect(
          HSVColor.fromColor(color).value,
          closeTo(initialHsv.value + 0.10, 0.02),
        );
        expect(commits, hasLength(2));

        await t.sendKeyEvent(LogicalKeyboardKey.home);
        await t.pumpAndSettle();
        expect(HSVColor.fromColor(color).value, closeTo(0.0, 0.01));
        expect(commits, hasLength(3));

        await t.sendKeyEvent(LogicalKeyboardKey.end);
        await t.pumpAndSettle();
        expect(HSVColor.fromColor(color).saturation, closeTo(1.0, 0.01));
        expect(HSVColor.fromColor(color).value, closeTo(1.0, 0.01));
        expect(commits, hasLength(4));

        // Focus Hue
        commits.clear();
        final hueFocus = t.widget<Focus>(
          find.ancestor(of: _key('Hue'), matching: find.byType(Focus)).first,
        );
        hueFocus.focusNode!.requestFocus();
        await t.pumpAndSettle();

        final hueBefore = HSVColor.fromColor(color).hue;
        await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await t.pumpAndSettle();
        expect(HSVColor.fromColor(color).hue, closeTo(hueBefore + 1.0, 1.5));
        expect(commits, hasLength(1));

        await _sendShiftKey(t, LogicalKeyboardKey.arrowRight);
        expect(HSVColor.fromColor(color).hue, closeTo(hueBefore + 11.0, 1.5));
        expect(commits, hasLength(2));

        await t.sendKeyEvent(LogicalKeyboardKey.home);
        await t.pumpAndSettle();
        expect(HSVColor.fromColor(color).hue, closeTo(0.0, 1.0));

        // Focus Alpha
        commits.clear();
        final alphaFocus = t.widget<Focus>(
          find.ancestor(of: _key('Alpha'), matching: find.byType(Focus)).first,
        );
        alphaFocus.focusNode!.requestFocus();
        await t.pumpAndSettle();

        final alphaBefore = color.a;
        await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await t.pumpAndSettle();
        expect(color.a, closeTo(alphaBefore + 0.01, 0.01));
        expect(commits, hasLength(1));

        await _sendShiftKey(t, LogicalKeyboardKey.arrowLeft);
        expect(color.a, closeTo(alphaBefore - 0.09, 0.015));
        expect(commits, hasLength(2));

        await t.sendKeyEvent(LogicalKeyboardKey.end);
        await t.pumpAndSettle();
        expect(color.a, closeTo(1.0, 0.01));

        await t.sendKeyEvent(LogicalKeyboardKey.home);
        await t.pumpAndSettle();
        expect(color.a, closeTo(0.0, 0.01));
      },
    );

    testWidgets(
      'Swatch grid supports arrow traversal and Enter/Space activation with onCommit',
      (t) async {
        const swatches = [
          Color(0xff111111),
          Color(0xff222222),
          Color(0xff333333),
          Color(0xff444444),
        ];
        Color color = swatches[0];
        final commits = <Color>[];

        await t.pumpWidget(
          _app(
            StatefulBuilder(
              builder: (_, setState) => AetherColorPicker(
                value: color,
                swatches: swatches,
                showSliders: false,
                onChanged: (c) => setState(() => color = c),
                onCommit: commits.add,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();

        final firstSwatchFocus = t.widget<Focus>(
          find
              .descendant(
                of: find.bySemanticsLabel('#111111'),
                matching: find.byType(Focus),
              )
              .first,
        );
        firstSwatchFocus.focusNode!.requestFocus();
        await t.pumpAndSettle();

        // ArrowRight moves focus to second swatch without selecting yet.
        await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await t.pumpAndSettle();
        expect(color, swatches[0]);
        expect(commits, isEmpty);

        // Space selects second swatch and fires onCommit.
        await t.sendKeyEvent(LogicalKeyboardKey.space);
        await t.pumpAndSettle();
        expect(color, swatches[1]);
        expect(commits, [swatches[1]]);

        // End moves to last swatch, Enter selects and commits.
        await t.sendKeyEvent(LogicalKeyboardKey.end);
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(color, swatches[3]);
        expect(commits, [swatches[1], swatches[3]]);
      },
    );

    testWidgets(
      'Plane, Hue, and Alpha expose slider semantics with value, onIncrease, and onDecrease',
      (t) async {
        final handle = t.ensureSemantics();
        try {
          Color color = HSVColor.fromAHSV(0.5, 120, 0.5, 0.8).toColor();
          final commits = <Color>[];
          await t.pumpWidget(
            _app(
              StatefulBuilder(
                builder: (_, setState) => AetherColorPicker(
                  value: color,
                  showSliders: false,
                  onChanged: (c) => setState(() => color = c),
                  onCommit: commits.add,
                ),
              ),
            ),
          );
          await t.pumpAndSettle();

          for (final name in ['Plane', 'Hue', 'Alpha']) {
            final node = t.getSemantics(find.bySemanticsLabel(name));
            expect(
              node.flagsCollection.isSlider,
              isTrue,
              reason: '$name should expose slider semantics',
            );
            expect(node.value, isNotEmpty);
            expect(node.increasedValue, isNotEmpty);
            expect(node.decreasedValue, isNotEmpty);
            final data = node.getSemanticsData();
            expect(data.hasAction(SemanticsAction.increase), isTrue);
            expect(data.hasAction(SemanticsAction.decrease), isTrue);
          }

          // Trigger semantic increase on Hue.
          final hueNode = t.getSemantics(find.bySemanticsLabel('Hue'));
          final hueBefore = HSVColor.fromColor(color).hue;
          t.binding.renderViews.first.owner!.semanticsOwner!.performAction(
            hueNode.id,
            SemanticsAction.increase,
          );
          await t.pumpAndSettle();
          expect(HSVColor.fromColor(color).hue, greaterThan(hueBefore));
          expect(commits, isNotEmpty);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'AetherColorWell trigger renders a single AetherFocusRing and restores focus on Escape',
      (t) async {
        Color color = const Color(0xff2563eb);
        await t.pumpWidget(
          _app(AetherColorWell(value: color, onChanged: (c) => color = c)),
        );
        await t.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byType(AetherColorWell),
            matching: find.byType(AetherFocusRing),
          ),
          findsOneWidget,
        );

        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        final triggerFocus = FocusManager.instance.primaryFocus;
        expect(triggerFocus, isNotNull);

        // Open popover via Enter.
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(find.byType(AetherColorPicker), findsOneWidget);

        // Close popover via Escape and verify focus returns to trigger.
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        expect(find.byType(AetherColorPicker), findsNothing);
        expect(FocusManager.instance.primaryFocus, triggerFocus);
      },
    );
  });

  group('AetherDateTimePicker keyboard focus, focus rings, and semantics', () {
    testWidgets(
      'Trigger and inline clear button support Tab focus, AetherFocusRing, and Space/Enter activation',
      (t) async {
        DateTime? value = DateTime(2026, 12, 29, 14, 30);
        var cleared = 0;

        await t.pumpWidget(
          _app(
            StatefulBuilder(
              builder: (_, setState) => AetherDateTimePicker(
                value: value,
                clearable: true,
                onChanged: (d) => setState(() => value = d),
                onClear: () => setState(() {
                  cleared++;
                  value = null;
                }),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();

        // Trigger has AetherFocusRing, inline clear button also has AetherFocusRing.
        expect(
          find.descendant(
            of: find.byType(AetherDateTimePicker),
            matching: find.byType(AetherFocusRing),
          ),
          findsNWidgets(2),
        );

        // Tab focuses trigger.
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        final triggerFocus = FocusManager.instance.primaryFocus;
        expect(triggerFocus, isNotNull);

        // Enter opens popover, Escape closes and restores focus to trigger.
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(_key('dayGrid'), findsOneWidget);

        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        expect(_key('dayGrid'), findsNothing);
        expect(FocusManager.instance.primaryFocus, triggerFocus);

        // Next Tab moves focus to inline clear button.
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        final clearFocus = t.widget<Focus>(
          find
              .descendant(
                of: find.bySemanticsLabel('Clear'),
                matching: find.byType(Focus),
              )
              .first,
        );
        expect(clearFocus.focusNode?.hasFocus, isTrue);

        // Space activates inline clear without opening the popover.
        await t.sendKeyEvent(LogicalKeyboardKey.space);
        await t.pumpAndSettle();
        expect(cleared, 1);
        expect(value, isNull);
        expect(_key('dayGrid'), findsNothing);
      },
    );

    testWidgets(
      'Calendar header, _YmTogglePill, and _CalendarGrid support roving focus, arrows, PageUp/PageDown, and selection',
      (t) async {
        DateTime value = DateTime(2026, 12, 15, 14, 30);

        await t.pumpWidget(
          _app(
            StatefulBuilder(
              builder: (_, setState) => AetherDateTimePicker(
                value: value,
                mode: AetherDateTimeMode.date,
                onChanged: (d) => setState(() => value = d),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();

        // Open via tap
        await t.tap(find.byType(AetherDateTimePicker));
        await t.pumpAndSettle();

        // Focus _YmTogglePill ('December 2026') and toggle to month grid via Enter.
        final ymPill = find.bySemanticsLabel('December 2026');
        expect(ymPill, findsOneWidget);
        expect(
          find.descendant(of: ymPill, matching: find.byType(AetherFocusRing)),
          findsOneWidget,
        );
        final ymFocus = t.widget<Focus>(
          find
              .descendant(
                of: ymPill,
                matching: find.byWidgetPredicate(
                  (w) => w is Focus && w.focusNode != null,
                ),
              )
              .first,
        );
        ymFocus.focusNode!.requestFocus();
        await t.pumpAndSettle();

        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(_key('monthGrid'), findsOneWidget);

        // Focus Dec cell in monthGrid, navigate to Nov with ArrowLeft, select with Space.
        final decFocus = t.widget<Focus>(
          find
              .ancestor(
                of: find.text('Dec'),
                matching: find.byWidgetPredicate(
                  (w) => w is Focus && w.focusNode != null,
                ),
              )
              .first,
        );
        decFocus.focusNode!.requestFocus();
        await t.pumpAndSettle();
        expect(
          find.descendant(
            of: _key('monthGrid'),
            matching: find.byType(AetherFocusRing),
          ),
          findsOneWidget,
        );

        await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.space);
        await t.pumpAndSettle();
        expect(value.month, 11);
        expect(_key('dayGrid'), findsOneWidget);
        expect(
          find.descendant(
            of: _key('dayGrid'),
            matching: find.byType(AetherFocusRing),
          ),
          findsOneWidget,
        );

        // Focus should be restored to day 15 in dayGrid.
        final day15Focus = t.widget<Focus>(
          find
              .ancestor(
                of: find.descendant(
                  of: _key('dayGrid'),
                  matching: find.text('15'),
                ),
                matching: find.byWidgetPredicate(
                  (w) => w is Focus && w.focusNode != null,
                ),
              )
              .first,
        );
        expect(day15Focus.focusNode?.hasFocus, isTrue);

        // ArrowRight -> 16, ArrowDown -> 23, Enter selects 23.
        await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(value.day, 23);

        // Home -> day 1, Enter selects 1.
        await t.sendKeyEvent(LogicalKeyboardKey.home);
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(value.day, 1);

        // End -> day 30 (November), Enter selects 30.
        await t.sendKeyEvent(LogicalKeyboardKey.end);
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(value.day, 30);

        // PageDown -> December 2026, focus stays inside dayGrid.
        await t.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await t.pumpAndSettle();
        expect(value.month, 12);
        expect(
          find.ancestor(
            of: find.byWidgetPredicate(
              (w) => w is Focus && (w.focusNode?.hasFocus ?? false),
            ),
            matching: _key('dayGrid'),
          ),
          findsOneWidget,
        );

        // PageUp -> November 2026.
        await t.sendKeyEvent(LogicalKeyboardKey.pageUp);
        await t.pumpAndSettle();
        expect(value.month, 11);
      },
    );

    testWidgets(
      '_TimeColumn and _AmPmTrack support keyboard stepping, reduceMotion, AetherFocusRing, and unit Semantics',
      (t) async {
        final handle = t.ensureSemantics();
        try {
          DateTime value = DateTime(2026, 12, 29, 9, 15, 30);

          await t.pumpWidget(
            _app(
              reduceMotion: true,
              StatefulBuilder(
                builder: (_, setState) => AetherDateTimePicker(
                  value: value,
                  mode: AetherDateTimeMode.time,
                  use24Hour: false,
                  showSeconds: true,
                  onChanged: (d) => setState(() => value = d),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();

          await t.tap(find.byType(AetherDateTimePicker));
          await t.pumpAndSettle();

          // Verify unit semantics on Hour, Minute, Second, and Period.
          for (final unit in ['Hour', 'Minute', 'Second']) {
            final colFinder = _key(unit);
            expect(
              find.ancestor(
                of: colFinder,
                matching: find.byType(AetherFocusRing),
              ),
              findsOneWidget,
            );
            final node = t.getSemantics(find.bySemanticsLabel(unit));
            expect(node.label, unit);
            expect(node.value, isNotEmpty);
            final data = node.getSemanticsData();
            expect(data.hasAction(SemanticsAction.increase), isTrue);
            expect(data.hasAction(SemanticsAction.decrease), isTrue);
          }

          // Focus Hour column and step with ArrowDown / ArrowUp.
          final hourFocus = t.widget<Focus>(
            find.ancestor(of: _key('Hour'), matching: find.byType(Focus)).first,
          );
          hourFocus.focusNode!.requestFocus();
          await t.pumpAndSettle();

          await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await t.pumpAndSettle();
          expect(value.hour, 10);

          await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
          await t.pumpAndSettle();
          expect(value.hour, 9);

          // Focus Minute column and step via SemanticsAction.increase.
          final minuteNode = t.getSemantics(find.bySemanticsLabel('Minute'));
          t.binding.renderViews.first.owner!.semanticsOwner!.performAction(
            minuteNode.id,
            SemanticsAction.increase,
          );
          await t.pumpAndSettle();
          expect(value.minute, 16);

          // Focus Second column and step via ArrowDown.
          final secondFocus = t.widget<Focus>(
            find
                .ancestor(of: _key('Second'), matching: find.byType(Focus))
                .first,
          );
          secondFocus.focusNode!.requestFocus();
          await t.pumpAndSettle();
          await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await t.pumpAndSettle();
          expect(value.second, 31);

          // Focus Period (_AmPmTrack) and toggle with Space, ArrowUp, ArrowDown.
          expect(
            find.ancestor(
              of: _key('Period'),
              matching: find.byType(AetherFocusRing),
            ),
            findsOneWidget,
          );
          final periodFocus = t.widget<Focus>(
            find
                .ancestor(of: _key('Period'), matching: find.byType(Focus))
                .first,
          );
          periodFocus.focusNode!.requestFocus();
          await t.pumpAndSettle();

          await t.sendKeyEvent(LogicalKeyboardKey.space);
          await t.pumpAndSettle();
          expect(value.hour, 21); // 9 PM

          await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
          await t.pumpAndSettle();
          expect(value.hour, 9); // 9 AM

          await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await t.pumpAndSettle();
          expect(value.hour, 21); // 9 PM
        } finally {
          handle.dispose();
        }
      },
    );
  });
}
