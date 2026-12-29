import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child, {AetherInputModalityController? input}) =>
    MaterialApp(
      home: AetherTheme(
        data: AetherThemeData(reduceMotion: true),
        inputController: input,
        child: Material(child: Center(child: child)),
      ),
    );

void main() {
  testWidgets(
    'AetherInteractive supports Tab focus, Enter and Space activation, and AetherFocusRing',
    (tester) async {
      final input = AetherInputModalityController();
      addTearDown(input.dispose);

      var tapCount = 0;
      var focusedState = false;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _wrap(
          AetherInteractive(
            label: 'Primary action',
            button: true,
            focusNode: focusNode,
            onFocusChange: (focused) => focusedState = focused,
            onTap: () => tapCount++,
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Run'),
            ),
          ),
          input: input,
        ),
      );

      expect(focusNode.hasFocus, isFalse);
      expect(focusedState, isFalse);

      // Tab into the interactive control.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(focusNode.hasFocus, isTrue);
      expect(focusedState, isTrue);
      expect(input.keyboardHighlight.value, isTrue);

      final focusRing = tester.widget<AetherFocusRing>(
        find.byType(AetherFocusRing),
      );
      expect(focusRing.focused, isTrue);

      // Activate with Enter.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(tapCount, 1);

      // Activate with Space.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(tapCount, 2);

      // Activate with Numpad Enter.
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      await tester.pump();
      expect(tapCount, 3);
    },
  );

  testWidgets('AetherInteractive exposes WCAG 4.1.2 semantic properties', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        _wrap(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AetherInteractive(
                key: const ValueKey('btn'),
                label: 'Expand section',
                button: true,
                expanded: true,
                selected: true,
                excludeSemantics: true,
                onTap: () {},
                child: const Text('Section'),
              ),
              AetherInteractive(
                key: const ValueKey('check'),
                label: 'Complete task',
                checked: true,
                excludeSemantics: true,
                onTap: () {},
                child: const SizedBox.square(dimension: 20),
              ),
              AetherInteractive(
                key: const ValueKey('toggle'),
                label: 'Reasoning mode',
                button: true,
                toggled: true,
                excludeSemantics: true,
                onTap: () {},
                child: const Text('Reasoning'),
              ),
            ],
          ),
        ),
      );

      expect(
        tester.getSemantics(find.byKey(const ValueKey('btn'))),
        matchesSemantics(
          label: 'Expand section',
          isButton: true,
          hasExpandedState: true,
          isExpanded: true,
          hasSelectedState: true,
          isSelected: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
        ),
      );

      expect(
        tester.getSemantics(find.byKey(const ValueKey('check'))),
        matchesSemantics(
          label: 'Complete task',
          hasCheckedState: true,
          isChecked: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
        ),
      );

      expect(
        tester.getSemantics(find.byKey(const ValueKey('toggle'))),
        matchesSemantics(
          label: 'Reasoning mode',
          isButton: true,
          hasToggledState: true,
          isToggled: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
        ),
      );
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('AetherInteractive disabled state blocks focus and activation', (
    tester,
  ) async {
    var tapCount = 0;
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      _wrap(
        AetherInteractive(
          label: 'Disabled action',
          button: true,
          enabled: false,
          focusNode: focusNode,
          onTap: () => tapCount++,
          child: const Text('Disabled'),
        ),
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focusNode.hasFocus, isFalse);

    await tester.tap(find.text('Disabled'));
    await tester.pump();
    expect(tapCount, 0);
  });
}
