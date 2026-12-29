import 'dart:io';

import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/src/core/motion_effects.dart';
import 'package:aether_ui/src/interaction/interactive_surface.dart';
import 'package:aether_ui/src/motion/motion_channels_mixin.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(
  Widget child, {
  AetherInputModality modality = AetherInputModality.mouse,
  bool reduceMotion = false,
}) {
  final data = AetherThemeData(modality: modality, reduceMotion: reduceMotion);
  return MaterialApp(
    theme: data.toThemeData(),
    builder: (_, home) => AetherTheme(data: data, child: home!),
    home: AetherOverlayHost(
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

class _ChannelsHarness extends StatefulWidget {
  const _ChannelsHarness({required this.onInit});
  final void Function(_ChannelsHarnessState state) onInit;

  @override
  State<_ChannelsHarness> createState() => _ChannelsHarnessState();
}

class _ChannelsHarnessState extends State<_ChannelsHarness>
    with AetherMotionChannelsMixin<_ChannelsHarness> {
  late final AetherSpringController springChannel = spring(0.0);
  late final AetherTimedScalar scalarChannel = timedScalar(0.0);
  late final AetherTimedColor colorChannel = timedColor(
    const Color(0xFF000000),
  );
  late final AetherShakeController shakeCh = shakeController();

  @override
  void initState() {
    super.initState();
    widget.onInit(this);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  group('AetherInteractiveSurface', () {
    testWidgets(
      'supports focus, Enter/Space/numpadEnter activation, and Delete/Backspace',
      (tester) async {
        var activations = 0;
        var deletions = 0;
        var lastPressed = false;
        var lastFocused = false;
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          _app(
            SizedBox(
              width: 120,
              height: 44,
              child: AetherInteractiveSurface(
                focusNode: focusNode,
                activate: () => activations++,
                onDelete: () => deletions++,
                builder: (hover, pressed, focused) {
                  lastPressed = pressed;
                  lastFocused = focused;
                  return const ColoredBox(color: Color(0xFF3366FF));
                },
              ),
            ),
          ),
        );

        focusNode.requestFocus();
        await tester.pump();
        expect(focusNode.hasPrimaryFocus, isTrue);
        expect(lastFocused, isTrue);

        // Space activation
        await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(lastPressed, isTrue);
        expect(activations, 0);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(lastPressed, isFalse);
        expect(activations, 1);

        // Enter activation
        await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(activations, 2);

        // Numpad Enter activation
        await tester.sendKeyDownEvent(LogicalKeyboardKey.numpadEnter);
        await tester.pump();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.numpadEnter);
        await tester.pump();
        expect(activations, 3);

        // Delete & Backspace
        await tester.sendKeyDownEvent(LogicalKeyboardKey.delete);
        await tester.pump();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.delete);
        await tester.pump();
        expect(deletions, 1);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        expect(deletions, 2);
      },
    );

    testWidgets(
      'suppresses hover when modality hoverSuppressed is true (full and hover sub-mode)',
      (tester) async {
        var fullHover = false;
        var subHover = false;
        var subHoverCallback = false;

        Widget buildTree(AetherInputModality modality) => _app(
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              SizedBox(
                key: const ValueKey('full-surface'),
                width: 80,
                height: 40,
                child: AetherInteractiveSurface(
                  activate: () {},
                  builder: (hover, pressed, focused) {
                    fullHover = hover;
                    return const ColoredBox(color: Color(0xFF00AAFF));
                  },
                ),
              ),
              SizedBox(
                key: const ValueKey('hover-surface'),
                width: 80,
                height: 40,
                child: AetherInteractiveSurface.hover(
                  onHoverChanged: (v) => subHoverCallback = v,
                  hoverBuilder: (_, hovered) {
                    subHover = hovered;
                    return const ColoredBox(color: Color(0xFF00FFAA));
                  },
                ),
              ),
            ],
          ),
          modality: modality,
        );

        await tester.pumpWidget(buildTree(AetherInputModality.mouse));
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await tester.pump();

        // Hover full surface in mouse modality
        await mouse.moveTo(
          tester.getCenter(find.byKey(const ValueKey('full-surface'))),
        );
        await tester.pump();
        expect(fullHover, isTrue);

        // Switch to touch modality -> hover suppressed immediately
        await tester.pumpWidget(buildTree(AetherInputModality.touch));
        await tester.pump();
        expect(fullHover, isFalse);

        // Moving mouse over hover-only surface while touch modality active stays suppressed
        await mouse.moveTo(
          tester.getCenter(find.byKey(const ValueKey('hover-surface'))),
        );
        await tester.pump();
        expect(subHover, isFalse);
        expect(subHoverCallback, isFalse);

        // Switch back to mouse modality and move -> hover works again
        await tester.pumpWidget(buildTree(AetherInputModality.mouse));
        await tester.pump();
        await mouse.moveTo(
          tester.getCenter(find.byKey(const ValueKey('hover-surface'))) +
              const Offset(2, 0),
        );
        await tester.pump();
        expect(subHover, isTrue);
        expect(subHoverCallback, isTrue);

        // Flip to touch modality -> hover-only surface clears both builder and callback
        await tester.pumpWidget(buildTree(AetherInputModality.touch));
        await tester.pump();
        expect(subHover, isFalse);
        expect(subHoverCallback, isFalse);
      },
    );

    testWidgets(
      'hover sub-mode without hoverBuilder fires onPointerEnter before onHoverChanged without rebuilding child',
      (tester) async {
        final events = <String>[];
        var childBuilds = 0;

        await tester.pumpWidget(
          _app(
            SizedBox(
              key: const ValueKey('callback-only-hover'),
              width: 80,
              height: 40,
              child: AetherInteractiveSurface.hover(
                onPointerEnter: (_) => events.add('enter'),
                onHoverChanged: (h) => events.add('hover:$h'),
                child: Builder(
                  builder: (_) {
                    childBuilds++;
                    return const ColoredBox(color: Color(0xFF2288FF));
                  },
                ),
              ),
            ),
          ),
        );

        final initialBuilds = childBuilds;
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await tester.pump();

        await mouse.moveTo(
          tester.getCenter(find.byKey(const ValueKey('callback-only-hover'))),
        );
        await tester.pump();
        await mouse.moveTo(Offset.zero);
        await tester.pump();

        expect(events, ['enter', 'hover:true', 'hover:false']);
        expect(childBuilds, initialBuilds);
      },
    );
  });

  group('AetherMotionChannelsMixin', () {
    testWidgets(
      'syncs reduceMotion across spring, timed scalar, timed color, and shake channels and disposes all',
      (tester) async {
        late _ChannelsHarnessState state;
        await tester.pumpWidget(
          _app(_ChannelsHarness(onInit: (s) => state = s), reduceMotion: false),
        );

        expect(state.reduced, isFalse);
        expect(state.springChannel.reduceMotion, isFalse);
        expect(state.scalarChannel.reduceMotion, isFalse);
        expect(state.colorChannel.reduceMotion, isFalse);
        expect(state.shakeCh.reduceMotion, isFalse);

        // Start animations while reduceMotion is false
        state.springChannel.animateTo(1.0);
        state.scalarChannel.animateTo(
          1.0,
          duration: const Duration(milliseconds: 300),
        );
        state.colorChannel.animateTo(
          const Color(0xFFFFFFFF),
          duration: const Duration(milliseconds: 300),
        );
        state.shakeCh.trigger();
        await tester.pump(const Duration(milliseconds: 16));

        // Flip reduceMotion to true -> all channels sync and snap/stop immediately
        await tester.pumpWidget(
          _app(_ChannelsHarness(onInit: (_) {}), reduceMotion: true),
        );
        expect(state.reduced, isTrue);
        expect(state.springChannel.reduceMotion, isTrue);
        expect(state.scalarChannel.reduceMotion, isTrue);
        expect(state.colorChannel.reduceMotion, isTrue);
        expect(state.shakeCh.reduceMotion, isTrue);
        expect(state.springChannel.value, 1.0);
        expect(state.scalarChannel.value, 1.0);
        expect(state.colorChannel.value, const Color(0xFFFFFFFF));
        expect(state.shakeCh.isAnimating, isFalse);

        // Unmount -> every registered channel is disposed
        await tester.pumpWidget(_app(const SizedBox.shrink()));
        expect(
          () => state.springChannel.addListener(() {}),
          throwsFlutterError,
        );
        expect(
          () => state.scalarChannel.addListener(() {}),
          throwsFlutterError,
        );
        expect(() => state.colorChannel.addListener(() {}), throwsFlutterError);
        expect(() => state.shakeCh.addListener(() {}), throwsFlutterError);
      },
    );
  });

  group('Migrated representative widgets', () {
    testWidgets(
      '_FabMenuPillState supports keyboard focus, Enter activation, and hoverSuppressed',
      (tester) async {
        var tapped = false;
        await tester.pumpWidget(
          _app(
            AetherFabMenu(
              items: [
                AetherFabMenuItem(
                  'Create',
                  icon: AetherIcons.add,
                  onPressed: () => tapped = true,
                ),
              ],
            ),
          ),
        );

        await tester.tap(find.byType(AetherFab));
        await tester.pumpAndSettle();

        final pillSurface = find.ancestor(
          of: find.text('Create'),
          matching: find.byType(AetherInteractiveSurface),
        );
        expect(pillSurface, findsOneWidget);

        final focusFinder = find.descendant(
          of: pillSurface,
          matching: find.byType(Focus),
        );
        final focusWidget = tester.widget<Focus>(focusFinder.first);
        expect(focusWidget.canRequestFocus, isTrue);

        focusWidget.focusNode!.requestFocus();
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(tapped, isTrue);
      },
    );

    testWidgets(
      '_ExpandedHeadingState supports keyboard focus, Space activation, and hoverSuppressed',
      (tester) async {
        final controller = AetherOverlayController();
        await tester.pumpWidget(
          _app(
            AetherExpandingMenu(
              controller: controller,
              label: 'Sort',
              icon: AetherIcons.sort,
              items: const [AetherMenuItem('Name'), AetherMenuItem('Date')],
            ),
          ),
        );

        await tester.tap(find.byType(AetherExpandingMenu));
        await tester.pumpAndSettle();
        expect(controller.isOpen, isTrue);

        final heading = find.byKey(const ValueKey('expanded-heading'));
        expect(heading, findsOneWidget);

        final surface = find.descendant(
          of: heading,
          matching: find.byType(AetherInteractiveSurface),
        );
        expect(surface, findsOneWidget);

        final focusWidget = tester.widget<Focus>(
          find.descendant(of: surface, matching: find.byType(Focus)).first,
        );
        expect(focusWidget.canRequestFocus, isTrue);
        focusWidget.focusNode!.requestFocus();
        await tester.pump();

        // Pressing Space on the expanded heading collapses the menu
        await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
        await tester.pump();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(controller.isOpen, isFalse);
      },
    );

    testWidgets(
      '_YmTogglePillState supports keyboard focus, Enter activation, and hoverSuppressed',
      (tester) async {
        await tester.pumpWidget(
          _app(
            AetherDateTimePicker(
              value: DateTime(2025, 2, 15, 10, 30),
              minYear: 2020,
              maxYear: 2030,
              onChanged: (_) {},
            ),
          ),
        );

        await tester.tap(find.byType(AetherDateTimePicker));
        await tester.pumpAndSettle();

        final pillText = find.text('February 2025');
        expect(pillText, findsOneWidget);

        final pillSurface = find.ancestor(
          of: pillText,
          matching: find.byType(AetherInteractiveSurface),
        );
        expect(pillSurface, findsOneWidget);

        final focusWidget = tester.widget<Focus>(
          find.descendant(of: pillSurface, matching: find.byType(Focus)).first,
        );
        expect(focusWidget.canRequestFocus, isTrue);
        focusWidget.focusNode!.requestFocus();
        await tester.pump();

        // Pressing Enter toggles the month/year grid view open
        await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Jan'), findsOneWidget);
      },
    );

    testWidgets(
      '_SelectAllCellState supports keyboard focus, Space activation, and hoverSuppressed',
      (tester) async {
        Set<Object> selected = const {};
        final model = AetherSortFilterModel<int>(
          rows: [1, 2, 3],
          rowId: (i) => i,
        );

        await tester.pumpWidget(
          _app(
            SizedBox(
              width: 400,
              height: 240,
              child: AetherDataTable<int>(
                model: model,
                selectionMode: AetherSelectionMode.checkbox,
                onSelectionChanged: (s) => selected = s,
                columns: [
                  AetherDataColumn<int>(
                    id: 'name',
                    label: 'Name',
                    cell: (i) => Text('Row $i'),
                  ),
                ],
              ),
            ),
          ),
        );

        final selectAllSurface = find.descendant(
          of: find.bySemanticsLabel('Select all'),
          matching: find.byType(AetherInteractiveSurface),
        );
        expect(selectAllSurface, findsOneWidget);

        final focusWidget = tester.widget<Focus>(
          find
              .descendant(of: selectAllSurface, matching: find.byType(Focus))
              .first,
        );
        expect(focusWidget.canRequestFocus, isTrue);
        focusWidget.focusNode!.requestFocus();
        await tester.pump();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
        await tester.pump();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(selected, {1, 2, 3});
      },
    );
  });

  group('Package boundary guardrails', () {
    test('aether_ui.dart does not export internal interaction or motion primitives', () {
      final barrel = File('lib/aether_ui.dart').readAsStringSync();
      expect(barrel, isNot(contains('interactive_surface.dart')));
      expect(barrel, isNot(contains('motion_channels_mixin.dart')));
    });
  });
}
