import 'dart:ui' show CheckedState, Tristate;

import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(
  Widget child, {
  AetherInputModality modality = AetherInputModality.mouse,
  TextDirection textDirection = TextDirection.ltr,
}) {
  final data = AetherThemeData(
    brightness: Brightness.light,
    modality: modality,
    reduceMotion: true,
  );
  return MaterialApp(
    theme: data.toThemeData(),
    builder: (context, inner) => Directionality(
      textDirection: textDirection,
      child: AetherTheme(
        data: data,
        child: AetherOverlayHost(child: inner!),
      ),
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('AetherInteractive', () {
    testWidgets(
      'supports tap, KeyUp Space/Enter activation, delete, semantics, and state visuals',
      (tester) async {
        final handle = tester.ensureSemantics();
        var taps = 0;
        var deletes = 0;
        var hoverStates = <bool>[];
        var focusStates = <bool>[];
        final node = FocusNode(debugLabel: 'interactive-ext');

        await tester.pumpWidget(
          _host(
            AetherInteractive(
              focusNode: node,
              semanticLabel: 'Archive item',
              semanticHint: 'Press Enter to archive',
              selected: true,
              checked: false,
              expanded: true,
              tooltip: 'Archive',
              onTap: () => taps++,
              onDelete: () => deletes++,
              onHoverChange: hoverStates.add,
              onFocusChange: focusStates.add,
              child: const SizedBox(
                width: 80,
                height: 36,
                child: Center(child: Text('Item')),
              ),
            ),
          ),
        );
        await tester.pump();

        // Pointer hover and state layer.
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(find.byType(AetherInteractive)));
        await tester.pump();
        expect(hoverStates.last, isTrue);

        // Focus ring and keyboard Space/Enter KeyDown-then-KeyUp semantics.
        node.requestFocus();
        await tester.pump();
        await tester.pump();
        expect(focusStates.last, isTrue);
        final ring = tester.widget<AetherFocusRing>(
          find.byType(AetherFocusRing),
        );
        expect(ring.focused, isTrue);
        final layer = tester.widget<AetherStateLayer>(
          find.byType(AetherStateLayer),
        );
        expect(layer.hovered, isTrue);
        expect(layer.selected, isTrue);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(taps, 0);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(taps, 1);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(taps, 1);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(taps, 2);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.delete);
        await tester.pump();
        expect(deletes, 1);

        // Pointer tap.
        await tester.tap(find.byType(AetherInteractive));
        await tester.pump();
        expect(taps, 3);

        // Tooltip is mounted when supplied.
        expect(find.byType(AetherTooltip), findsOneWidget);

        // Semantics metadata (default merges child text with semanticLabel).
        final semNode = tester.getSemantics(
          find.bySemanticsLabel(RegExp('Archive item')),
        );
        final semData = semNode.getSemanticsData();
        expect(semData.label, contains('Archive item'));
        expect(semData.hint, 'Press Enter to archive');
        expect(semData.flagsCollection.isSelected, Tristate.isTrue);
        expect(semData.flagsCollection.isChecked, CheckedState.isFalse);
        expect(semData.flagsCollection.isExpanded, Tristate.isTrue);
        expect(semData.flagsCollection.isEnabled, Tristate.isTrue);

        // External FocusNode must remain usable after unmount.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(() => node.hasFocus, returnsNormally);
        node.dispose();
        handle.dispose();
      },
    );

    testWidgets(
      'supports extra gestures, disables interaction cleanly, and suppresses hover in touch modality',
      (tester) async {
        var taps = 0;
        var doubleTaps = 0;
        var longPresses = 0;
        final hoverStates = <bool>[];
        final node = FocusNode();

        await tester.pumpWidget(
          _host(
            AetherInteractive(
              focusNode: node,
              onTap: () => taps++,
              onDoubleTap: () => doubleTaps++,
              onLongPress: () => longPresses++,
              onHoverChange: hoverStates.add,
              child: const SizedBox(width: 80, height: 40),
            ),
            modality: AetherInputModality.touch,
          ),
        );
        await tester.pump();

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(find.byType(AetherInteractive)));
        await tester.pump();
        expect(hoverStates.contains(true), isFalse);

        await tester.longPress(find.byType(AetherInteractive));
        await tester.pump();
        expect(longPresses, 1);

        await tester.tap(find.byType(AetherInteractive));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.byType(AetherInteractive));
        await tester.pump(const Duration(milliseconds: 300));
        expect(doubleTaps, 1);

        // Disable via enabled: false.
        await tester.pumpWidget(
          _host(
            AetherInteractive(
              enabled: false,
              focusNode: node,
              onTap: () => taps++,
              child: const SizedBox(width: 80, height: 40),
            ),
          ),
        );
        await tester.pump();
        expect(node.canRequestFocus, isFalse);
        await tester.tap(find.byType(AetherInteractive));
        await tester.pump();
        expect(taps, 0);
        node.dispose();
      },
    );
  });

  group('AetherAdjustable', () {
    testWidgets(
      'handles 1D horizontal/vertical stepping, Shift coarse, Home/End, KeyUp activate, and slider semantics',
      (tester) async {
        final handle = tester.ensureSemantics();
        double value = 50;
        var activated = 0;
        final node = FocusNode(debugLabel: 'adj-ext');

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (context, setState) => AetherAdjustable(
                focusNode: node,
                tooltip: 'Gain control',
                semanticLabel: 'Gain',
                semanticValue: '${value.round()}',
                increasedValue: value < 100 ? '${(value + 1).round()}' : null,
                decreasedValue: value > 0 ? '${(value - 1).round()}' : null,
                onStep: (delta) =>
                    setState(() => value = (value + delta).clamp(0, 100)),
                onHome: () => setState(() => value = 0),
                onEnd: () => setState(() => value = 100),
                onActivate: () => activated++,
                builder: (context, hovered, focused) =>
                    const SizedBox(width: 120, height: 32),
              ),
            ),
          ),
        );
        await tester.pump();
        node.requestFocus();
        await tester.pump();

        expect(find.byType(AetherTooltip), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(value, 51);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(value, 61);

        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pump();
        expect(value, 51);

        await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
        await tester.pump();
        expect(value, 61);

        await tester.sendKeyEvent(LogicalKeyboardKey.home);
        await tester.pump();
        expect(value, 0);

        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pump();
        expect(value, 100);

        // Activation fires on KeyUp only.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(activated, 0);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(activated, 1);

        // Slider semantics expose decrease at upper bound and omit increase when bound is null.
        final sem = tester.getSemantics(find.bySemanticsLabel('Gain'));
        final semData = sem.getSemanticsData();
        expect(semData.flagsCollection.isSlider, isTrue);
        expect(semData.value, '100');
        expect(semData.hasAction(SemanticsAction.increase), isFalse);
        expect(semData.hasAction(SemanticsAction.decrease), isTrue);

        tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
          sem.id,
          SemanticsAction.decrease,
        );
        await tester.pump();
        expect(value, 99);

        // Vertical inverted stepping.
        await tester.pumpWidget(
          _host(
            AetherAdjustable(
              focusNode: node,
              axis: Axis.vertical,
              invertVertical: true,
              onStep: (delta) => value += delta,
              builder: (context, hovered, focused) =>
                  const SizedBox(width: 40, height: 120),
            ),
          ),
        );
        await tester.pump();
        node.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(value, 100);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pump();
        expect(value, 99);

        // External FocusNode not disposed on unmount.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(() => node.hasFocus, returnsNormally);
        node.dispose();
        handle.dispose();
      },
    );

    testWidgets('handles 2D stepping and disabled state', (tester) async {
      Offset pos = Offset.zero;
      final hoverStates = <bool>[];
      final node = FocusNode();

      await tester.pumpWidget(
        _host(
          AetherAdjustable(
            focusNode: node,
            onHoverChange: hoverStates.add,
            onStep2D: (delta) => pos += delta,
            builder: (context, hovered, focused) =>
                const SizedBox(width: 100, height: 100),
          ),
        ),
      );
      await tester.pump();
      node.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(pos, const Offset(1, 1));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(pos, const Offset(-9, 1));

      // Disabled blocks key input, focus, and hover.
      await tester.pumpWidget(
        _host(
          AetherAdjustable(
            enabled: false,
            focusNode: node,
            onHoverChange: hoverStates.add,
            onStep2D: (delta) => pos += delta,
            builder: (context, hovered, focused) =>
                const SizedBox(width: 100, height: 100),
          ),
        ),
      );
      await tester.pump();
      expect(node.canRequestFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(pos, const Offset(-9, 1));
      node.dispose();
    });
  });

  group('AetherListItem.trailingText', () {
    testWidgets(
      'caps long trailing text without overflowing at narrow width and supports IntrinsicHeight + RTL',
      (tester) async {
        await tester.pumpWidget(
          _host(
            const SizedBox(
              width: 180,
              child: IntrinsicHeight(
                child: AetherListItem(
                  leadingIcon: AetherIcons.folder,
                  title: 'Very long list item title that must fit',
                  trailingText: 'Extremely long trailing status description',
                  badgeCount: 3,
                  trailingIcon: AetherIcons.chevronRight,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        final titleRect = tester.getRect(
          find.text('Very long list item title that must fit'),
        );
        final trailingRect = tester.getRect(
          find.text('Extremely long trailing status description'),
        );
        expect(trailingRect.left, greaterThanOrEqualTo(titleRect.right));
        expect(trailingRect.width, lessThan(90));

        // Verify RTL positions trailingText to the left of title.
        await tester.pumpWidget(
          _host(
            const SizedBox(
              width: 240,
              child: AetherListItem(title: 'العنوان', trailingText: 'الحالة'),
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final rtlTitle = tester.getRect(find.text('العنوان'));
        final rtlTrailing = tester.getRect(find.text('الحالة'));
        expect(rtlTrailing.right, lessThanOrEqualTo(rtlTitle.left));
      },
    );
  });
}
