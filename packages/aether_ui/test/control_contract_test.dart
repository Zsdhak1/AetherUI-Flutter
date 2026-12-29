import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _harness(Widget child) {
  final theme = AetherThemeData(reduceMotion: true);
  return MaterialApp(
    theme: theme.toThemeData(),
    builder: (context, inner) => AetherTheme(data: theme, child: inner!),
    home: AetherOverlayHost(
      child: Scaffold(
        body: Center(child: SizedBox(width: 280, child: child)),
      ),
    ),
  );
}

class _ControlSpec {
  const _ControlSpec({
    required this.name,
    required this.build,
    required this.triggerPointer,
    required this.triggerKeyboard,
    this.supportsNullCallbackDisable = true,
    this.fallbackSemanticLabel,
  });

  final String name;
  final Widget Function({
    required bool enabled,
    required bool bindCallback,
    required VoidCallback onActivated,
    FocusNode? focusNode,
    bool autofocus,
    String? tooltip,
    String? semanticLabel,
    AetherOverlayController? overlayController,
  })
  build;
  final Future<void> Function(WidgetTester tester) triggerPointer;
  final Future<void> Function(WidgetTester tester, FocusNode node)
  triggerKeyboard;
  final bool supportsNullCallbackDisable;
  final String? fallbackSemanticLabel;
}

List<_ControlSpec> _controlSpecs() => [
  _ControlSpec(
    name: 'AetherButton',
    fallbackSemanticLabel: 'Run action',
    build:
        ({
          required enabled,
          required bindCallback,
          required onActivated,
          focusNode,
          autofocus = false,
          tooltip,
          semanticLabel,
          overlayController,
        }) => AetherButton(
          label: 'Run action',
          onPressed: bindCallback ? onActivated : null,
          enabled: enabled,
          focusNode: focusNode,
          autofocus: autofocus,
          tooltip: tooltip,
          semanticLabel: semanticLabel,
        ),
    triggerPointer: (t) async {
      await t.tap(find.byType(AetherButton));
      await t.pump();
    },
    triggerKeyboard: (t, node) async {
      node.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
    },
  ),
  _ControlSpec(
    name: 'AetherSplitButton',
    fallbackSemanticLabel: 'Deploy',
    build:
        ({
          required enabled,
          required bindCallback,
          required onActivated,
          focusNode,
          autofocus = false,
          tooltip,
          semanticLabel,
          overlayController,
        }) => AetherSplitButton(
          label: 'Deploy',
          onPressed: bindCallback ? onActivated : null,
          items: const [AetherMenuItem('Stage')],
          enabled: enabled,
          focusNode: focusNode,
          autofocus: autofocus,
          tooltip: tooltip,
          semanticLabel: semanticLabel,
        ),
    triggerPointer: (t) async {
      await t.tap(find.text('Deploy'));
      await t.pump();
    },
    triggerKeyboard: (t, node) async {
      node.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
    },
  ),
  _ControlSpec(
    name: 'AetherFab',
    build:
        ({
          required enabled,
          required bindCallback,
          required onActivated,
          focusNode,
          autofocus = false,
          tooltip,
          semanticLabel,
          overlayController,
        }) => AetherFab(
          icon: AetherIcons.add,
          onPressed: bindCallback ? onActivated : null,
          enabled: enabled,
          focusNode: focusNode,
          autofocus: autofocus,
          tooltip: tooltip,
          semanticLabel: semanticLabel,
        ),
    triggerPointer: (t) async {
      await t.tap(find.byType(AetherFab));
      await t.pump();
    },
    triggerKeyboard: (t, node) async {
      node.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
    },
  ),
  _ControlSpec(
    name: 'AetherExtendedFab',
    fallbackSemanticLabel: 'Compose',
    build:
        ({
          required enabled,
          required bindCallback,
          required onActivated,
          focusNode,
          autofocus = false,
          tooltip,
          semanticLabel,
          overlayController,
        }) => AetherExtendedFab(
          icon: AetherIcons.add,
          label: 'Compose',
          onPressed: bindCallback ? onActivated : null,
          enabled: enabled,
          focusNode: focusNode,
          autofocus: autofocus,
          tooltip: tooltip,
          semanticLabel: semanticLabel,
        ),
    triggerPointer: (t) async {
      await t.tap(find.byType(AetherExtendedFab));
      await t.pump();
    },
    triggerKeyboard: (t, node) async {
      node.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
    },
  ),
  _ControlSpec(
    name: 'AetherCheckBox',
    fallbackSemanticLabel: 'Enable alerts',
    build:
        ({
          required enabled,
          required bindCallback,
          required onActivated,
          focusNode,
          autofocus = false,
          tooltip,
          semanticLabel,
          overlayController,
        }) => AetherCheckBox(
          value: false,
          label: 'Enable alerts',
          onChanged: bindCallback ? (_) => onActivated() : null,
          enabled: enabled,
          focusNode: focusNode,
          autofocus: autofocus,
          tooltip: tooltip,
          semanticLabel: semanticLabel,
        ),
    triggerPointer: (t) async {
      await t.tap(find.byType(AetherCheckBox));
      await t.pump();
    },
    triggerKeyboard: (t, node) async {
      node.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
    },
  ),
  _ControlSpec(
    name: 'AetherSwitch',
    fallbackSemanticLabel: 'Auto sync',
    build:
        ({
          required enabled,
          required bindCallback,
          required onActivated,
          focusNode,
          autofocus = false,
          tooltip,
          semanticLabel,
          overlayController,
        }) => AetherSwitch(
          value: false,
          label: 'Auto sync',
          onChanged: bindCallback ? (_) => onActivated() : null,
          enabled: enabled,
          focusNode: focusNode,
          autofocus: autofocus,
          tooltip: tooltip,
          semanticLabel: semanticLabel,
        ),
    triggerPointer: (t) async {
      await t.tap(find.byType(AetherSwitch));
      await t.pump();
    },
    triggerKeyboard: (t, node) async {
      node.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
    },
  ),
  _ControlSpec(
    name: 'AetherTextArea',
    supportsNullCallbackDisable: false,
    fallbackSemanticLabel: 'Notes',
    build:
        ({
          required enabled,
          required bindCallback,
          required onActivated,
          focusNode,
          autofocus = false,
          tooltip,
          semanticLabel,
          overlayController,
        }) => AetherTextArea(
          label: 'Notes',
          onChanged: bindCallback ? (_) => onActivated() : null,
          enabled: enabled,
          focusNode: focusNode,
          autofocus: autofocus,
          tooltip: tooltip,
          semanticLabel: semanticLabel,
        ),
    triggerPointer: (t) async {
      await t.tap(find.byType(EditableText));
      await t.pump();
      await t.enterText(find.byType(EditableText), 'hello');
      await t.pump();
    },
    triggerKeyboard: (t, node) async {
      node.requestFocus();
      await t.pump();
      if (node.hasFocus) {
        await t.enterText(find.byType(EditableText), 'world');
        await t.pump();
      }
    },
  ),
  _ControlSpec(
    name: 'AetherComboBox',
    supportsNullCallbackDisable: false,
    fallbackSemanticLabel: 'Alpha',
    build:
        ({
          required enabled,
          required bindCallback,
          required onActivated,
          focusNode,
          autofocus = false,
          tooltip,
          semanticLabel,
          overlayController,
        }) => AetherComboBox<String>(
          controller: overlayController,
          items: const ['Alpha', 'Beta'],
          value: 'Alpha',
          onChanged: bindCallback ? (_) => onActivated() : null,
          enabled: enabled,
          focusNode: focusNode,
          autofocus: autofocus,
          tooltip: tooltip,
          semanticLabel: semanticLabel,
        ),
    triggerPointer: (t) async {
      await t.tap(find.byType(AetherComboBox<String>));
      await t.pump(const Duration(milliseconds: 50));
    },
    triggerKeyboard: (t, node) async {
      node.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump(const Duration(milliseconds: 50));
    },
  ),
  _ControlSpec(
    name: 'AetherSpinBox',
    fallbackSemanticLabel: 'Count',
    build:
        ({
          required enabled,
          required bindCallback,
          required onActivated,
          focusNode,
          autofocus = false,
          tooltip,
          semanticLabel,
          overlayController,
        }) => AetherSpinBox(
          value: 5,
          prefix: 'Count',
          onChanged: bindCallback ? (_) => onActivated() : null,
          enabled: enabled,
          focusNode: focusNode,
          autofocus: autofocus,
          tooltip: tooltip,
          semanticLabel: semanticLabel,
        ),
    triggerPointer: (t) async {
      await t.tap(find.bySemanticsLabel('Increase'));
      await t.pump();
    },
    triggerKeyboard: (t, node) async {
      node.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await t.pump();
    },
  ),
  _ControlSpec(
    name: 'AetherListItem',
    fallbackSemanticLabel: 'Workspace',
    build:
        ({
          required enabled,
          required bindCallback,
          required onActivated,
          focusNode,
          autofocus = false,
          tooltip,
          semanticLabel,
          overlayController,
        }) => AetherListItem(
          title: 'Workspace',
          onPressed: bindCallback ? onActivated : null,
          enabled: enabled,
          focusNode: focusNode,
          autofocus: autofocus,
          tooltip: tooltip,
          semanticLabel: semanticLabel,
        ),
    triggerPointer: (t) async {
      await t.tap(find.byType(AetherListItem));
      await t.pump();
    },
    triggerKeyboard: (t, node) async {
      node.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
    },
  ),
  _ControlSpec(
    name: 'AetherSettingRow',
    fallbackSemanticLabel: 'Notifications',
    build:
        ({
          required enabled,
          required bindCallback,
          required onActivated,
          focusNode,
          autofocus = false,
          tooltip,
          semanticLabel,
          overlayController,
        }) => AetherSettingRow(
          title: 'Notifications',
          onPressed: bindCallback ? onActivated : null,
          enabled: enabled,
          focusNode: focusNode,
          autofocus: autofocus,
          tooltip: tooltip,
          semanticLabel: semanticLabel,
        ),
    triggerPointer: (t) async {
      await t.tap(find.byType(AetherSettingRow));
      await t.pump();
    },
    triggerKeyboard: (t, node) async {
      node.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
    },
  ),
  _ControlSpec(
    name: 'AetherExpander',
    supportsNullCallbackDisable: false,
    fallbackSemanticLabel: 'Advanced',
    build:
        ({
          required enabled,
          required bindCallback,
          required onActivated,
          focusNode,
          autofocus = false,
          tooltip,
          semanticLabel,
          overlayController,
        }) => AetherExpander(
          title: 'Advanced',
          onChanged: bindCallback ? (_) => onActivated() : null,
          enabled: enabled,
          focusNode: focusNode,
          autofocus: autofocus,
          tooltip: tooltip,
          semanticLabel: semanticLabel,
          child: const Text('Inner content'),
        ),
    triggerPointer: (t) async {
      await t.tap(find.text('Advanced'));
      await t.pump();
    },
    triggerKeyboard: (t, node) async {
      node.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
    },
  ),
];

void main() {
  for (final spec in _controlSpecs()) {
    group('${spec.name} standard contract', () {
      testWidgets('enabled gating blocks pointer and keyboard activation', (
        t,
      ) async {
        var count = 0;
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);
        final comboController = AetherOverlayController();

        // Enabled: pointer and keyboard activation succeed.
        await t.pumpWidget(
          _harness(
            spec.build(
              enabled: true,
              bindCallback: true,
              onActivated: () => count++,
              focusNode: focusNode,
              overlayController: comboController,
            ),
          ),
        );
        await spec.triggerPointer(t);
        if (spec.name == 'AetherComboBox') {
          expect(comboController.isOpen, isTrue);
          comboController.close();
          await t.pump(const Duration(milliseconds: 50));
          await spec.triggerKeyboard(t, focusNode);
          expect(comboController.isOpen, isTrue);
          comboController.close();
          await t.pump(const Duration(milliseconds: 50));
        } else {
          expect(count, greaterThanOrEqualTo(1));
          final afterPointer = count;
          await spec.triggerKeyboard(t, focusNode);
          expect(count, greaterThan(afterPointer));
        }

        // Disabled via enabled: false with non-null callback blocks both.
        count = 0;
        await t.pumpWidget(
          _harness(
            spec.build(
              enabled: false,
              bindCallback: true,
              onActivated: () => count++,
              focusNode: focusNode,
              overlayController: comboController,
            ),
          ),
        );
        await spec.triggerPointer(t);
        await spec.triggerKeyboard(t, focusNode);
        if (spec.name == 'AetherComboBox') {
          expect(comboController.isOpen, isFalse);
        } else {
          expect(count, 0);
        }

        // Null callback continues to disable when enabled: true.
        if (spec.supportsNullCallbackDisable) {
          count = 0;
          await t.pumpWidget(
            _harness(
              spec.build(
                enabled: true,
                bindCallback: false,
                onActivated: () => count++,
                focusNode: focusNode,
                overlayController: comboController,
              ),
            ),
          );
          await spec.triggerPointer(t);
          await spec.triggerKeyboard(t, focusNode);
          expect(count, 0);
        }
      });

      testWidgets(
        'focusNode supports programmatic focus, autofocus, and safe unmount',
        (t) async {
          final focusNode = FocusNode();
          addTearDown(focusNode.dispose);

          await t.pumpWidget(
            _harness(
              spec.build(
                enabled: true,
                bindCallback: true,
                onActivated: () {},
                focusNode: focusNode,
                autofocus: false,
              ),
            ),
          );
          expect(focusNode.hasFocus, isFalse);
          focusNode.requestFocus();
          await t.pump();
          expect(focusNode.hasFocus, isTrue);

          // Unmount must not dispose the caller-owned FocusNode.
          await t.pumpWidget(_harness(const SizedBox.shrink()));
          expect(focusNode.hasFocus, isFalse);
          void noop() {}
          focusNode.addListener(noop);
          focusNode.removeListener(noop);

          // Autofocus focuses on initial mount.
          final autoNode = FocusNode();
          addTearDown(autoNode.dispose);
          await t.pumpWidget(
            _harness(
              spec.build(
                enabled: true,
                bindCallback: true,
                onActivated: () {},
                focusNode: autoNode,
                autofocus: true,
              ),
            ),
          );
          await t.pump();
          expect(autoNode.hasFocus, isTrue);
        },
      );

      testWidgets('tooltip renders on hover and adds no wrapper when omitted', (
        t,
      ) async {
        // Omitting tooltip adds no AetherTooltip widget.
        await t.pumpWidget(
          _harness(
            spec.build(
              enabled: true,
              bindCallback: true,
              onActivated: () {},
              tooltip: null,
            ),
          ),
        );
        expect(find.byType(AetherTooltip), findsNothing);

        // Providing tooltip wraps in AetherTooltip and displays on hover.
        const tip = 'Helpful control tip';
        await t.pumpWidget(
          _harness(
            spec.build(
              enabled: true,
              bindCallback: true,
              onActivated: () {},
              tooltip: tip,
            ),
          ),
        );
        expect(find.byType(AetherTooltip), findsOneWidget);
        final gesture = await t.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);
        await gesture.moveTo(t.getCenter(find.byType(AetherTooltip)));
        await t.pump(const Duration(milliseconds: 350));
        expect(find.text(tip), findsOneWidget);
      });

      testWidgets('semanticLabel overrides and falls back cleanly', (t) async {
        final semantics = t.ensureSemantics();
        try {
          const customLabel = 'Accessible control label';
          await t.pumpWidget(
            _harness(
              spec.build(
                enabled: true,
                bindCallback: true,
                onActivated: () {},
                semanticLabel: customLabel,
              ),
            ),
          );
          expect(find.bySemanticsLabel(customLabel), findsOneWidget);

          if (spec.fallbackSemanticLabel != null) {
            await t.pumpWidget(
              _harness(
                spec.build(
                  enabled: true,
                  bindCallback: true,
                  onActivated: () {},
                  semanticLabel: null,
                ),
              ),
            );
            expect(
              find.bySemanticsLabel(spec.fallbackSemanticLabel!),
              findsAtLeastNWidgets(1),
            );
          }
        } finally {
          semantics.dispose();
        }
      });
    });
  }

  testWidgets(
    'disabled backlight-capable controls preserve AetherBacklight while blocking input',
    (t) async {
      var taps = 0;
      const style = AetherBacklightStyle.solid(color: Color(0xFF3366FF));
      final controls = <Widget>[
        AetherButton(
          label: 'Btn',
          enabled: false,
          onPressed: () => taps++,
          backlight: style,
        ),
        AetherSplitButton(
          label: 'Split',
          enabled: false,
          onPressed: () => taps++,
          items: const [AetherMenuItem('More')],
          backlight: style,
        ),
        AetherFab(
          icon: AetherIcons.add,
          enabled: false,
          onPressed: () => taps++,
          backlight: style,
        ),
        AetherExtendedFab(
          icon: AetherIcons.add,
          label: 'Ext',
          enabled: false,
          onPressed: () => taps++,
          backlight: style,
        ),
      ];

      await t.pumpWidget(
        _harness(
          Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: controls,
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 50));

      expect(find.byType(AetherBacklight), findsNWidgets(4));

      await t.tap(find.byType(AetherButton));
      await t.tap(find.text('Split'));
      await t.tap(find.byType(AetherFab));
      await t.tap(find.byType(AetherExtendedFab));
      await t.pump();
      expect(taps, 0);
    },
  );
}
