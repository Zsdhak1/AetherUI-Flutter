import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child, {AetherThemeData? data}) => MaterialApp(
  home: AetherTheme(
    data: data ?? AetherThemeData(),
    child: AetherOverlayHost(child: Scaffold(body: child)),
  ),
);

void main() {
  group('AetherTheme controller retirement', () {
    testWidgets(
      'swapping from owned controller to external inputController does not throw',
      (tester) async {
        final external = AetherInputModalityController(
          initial: AetherInputModality.touch,
        );
        addTearDown(external.dispose);

        Widget buildTree({AetherInputModalityController? controller}) =>
            MaterialApp(
              home: AetherTheme(
                data: AetherThemeData(modality: AetherInputModality.mouse),
                inputController: controller,
                child: const Scaffold(
                  body: Center(
                    child: AetherFocusRing(
                      focused: true,
                      child: SizedBox(width: 80, height: 32),
                    ),
                  ),
                ),
              ),
            );

        await tester.pumpWidget(buildTree());
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(buildTree(controller: external));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final ctx = tester.element(find.byType(AetherFocusRing));
        expect(AetherTheme.inputOf(ctx), same(external));
        expect(AetherTheme.modalityOf(ctx), AetherInputModality.touch);
      },
    );

    testWidgets(
      'changing widget.data.modality with AetherFocusRing descendant does not throw',
      (tester) async {
        Widget buildTree(AetherInputModality modality) => MaterialApp(
          home: AetherTheme(
            data: AetherThemeData(modality: modality),
            child: const Scaffold(
              body: Center(
                child: AetherFocusRing(
                  focused: true,
                  child: SizedBox(width: 80, height: 32),
                ),
              ),
            ),
          ),
        );

        await tester.pumpWidget(buildTree(AetherInputModality.mouse));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(buildTree(AetherInputModality.touch));
        await tester.pump();
        expect(tester.takeException(), isNull);

        final ctx = tester.element(find.byType(AetherFocusRing));
        expect(AetherTheme.modalityOf(ctx), AetherInputModality.touch);

        await tester.pumpWidget(buildTree(AetherInputModality.pen));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(AetherTheme.modalityOf(ctx), AetherInputModality.pen);
      },
    );

    testWidgets('unmounting immediately after modality swap flushes cleanly', (
      tester,
    ) async {
      Widget buildTree(AetherInputModality modality) => MaterialApp(
        home: AetherTheme(
          data: AetherThemeData(modality: modality),
          child: const AetherFocusRing(
            focused: true,
            child: SizedBox(width: 40, height: 20),
          ),
        ),
      );

      await tester.pumpWidget(buildTree(AetherInputModality.mouse));
      await tester.pumpWidget(buildTree(AetherInputModality.touch));
      // Unmount before any additional frame settles.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('AetherTextArea controlled to uncontrolled handoff', () {
    testWidgets(
      'rebuilding with controller: null preserves text, selection, and shake()',
      (tester) async {
        final key = GlobalKey<AetherTextAreaState>();
        final controller = AetherTextFieldController(text: 'Hello AetherUI')
          ..selection = const TextSelection(baseOffset: 6, extentOffset: 14);
        addTearDown(controller.dispose);

        Widget buildTree(AetherTextFieldController? c) => _wrap(
          Center(
            child: SizedBox(
              width: 300,
              child: AetherTextArea(key: key, controller: c),
            ),
          ),
        );

        await tester.pumpWidget(buildTree(controller));
        await tester.pumpAndSettle();

        expect(
          tester.widget<EditableText>(find.byType(EditableText)).controller,
          same(controller),
        );

        // Transition from controlled to uncontrolled.
        await tester.pumpWidget(buildTree(null));
        await tester.pumpAndSettle();

        final editable = tester.widget<EditableText>(find.byType(EditableText));
        expect(editable.controller, isNot(same(controller)));
        expect(editable.controller.text, 'Hello AetherUI');
        expect(
          editable.controller.selection,
          const TextSelection(baseOffset: 6, extentOffset: 14),
        );

        // Public shake() method continues to work on the internal controller.
        key.currentState!.shake();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('AetherCarousel controller swap and item shrink', () {
    testWidgets(
      'swapping PageController syncs _currentIndex, arrows, and keyboard navigation',
      (tester) async {
        final focusNode = FocusNode();
        final c1 = PageController(initialPage: 0);
        final c2 = PageController(initialPage: 2);
        addTearDown(focusNode.dispose);
        addTearDown(c1.dispose);
        addTearDown(c2.dispose);

        List<Widget> slides(int count) => [
          for (var i = 0; i < count; i++) Center(child: Text('Slide $i')),
        ];

        Widget buildTree(PageController c, int count) => _wrap(
          Center(
            child: SizedBox(
              width: 400,
              height: 200,
              child: AetherCarousel(
                controller: c,
                focusNode: focusNode,
                children: slides(count),
              ),
            ),
          ),
          data: AetherThemeData(
            modality: AetherInputModality.mouse,
            reduceMotion: true,
          ),
        );

        await tester.pumpWidget(buildTree(c1, 4));
        await tester.pumpAndSettle();

        AetherIconButton prevBtn() => tester.widget<AetherIconButton>(
          find.byWidgetPredicate(
            (w) => w is AetherIconButton && w.semanticLabel == 'Previous',
          ),
        );
        AetherIconButton nextBtn() => tester.widget<AetherIconButton>(
          find.byWidgetPredicate(
            (w) => w is AetherIconButton && w.semanticLabel == 'Next',
          ),
        );

        expect(prevBtn().onPressed, isNull);
        expect(nextBtn().onPressed, isNotNull);

        // Swap to c2 starting at page 2.
        await tester.pumpWidget(buildTree(c2, 4));
        await tester.pumpAndSettle();

        expect(prevBtn().onPressed, isNotNull);
        expect(nextBtn().onPressed, isNotNull);
        expect(c2.page?.round(), 2);

        // Keyboard right arrow should advance from 2 -> 3 (not 0 -> 1).
        focusNode.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();

        expect(c2.page?.round(), 3);
        expect(nextBtn().onPressed, isNull);
        expect(prevBtn().onPressed, isNotNull);
      },
    );

    testWidgets(
      'shrinking children clamps _currentIndex and clears out-of-range hover/press',
      (tester) async {
        final focusNode = FocusNode();
        final c = PageController(initialPage: 3, viewportFraction: 0.45);
        addTearDown(focusNode.dispose);
        addTearDown(c.dispose);

        List<Widget> slides(int count) => [
          for (var i = 0; i < count; i++) Center(child: Text('Slide $i')),
        ];

        Widget buildTree(int count) => _wrap(
          Center(
            child: SizedBox(
              width: 400,
              height: 200,
              child: AetherCarousel(
                controller: c,
                focusNode: focusNode,
                children: slides(count),
              ),
            ),
          ),
          data: AetherThemeData(
            modality: AetherInputModality.mouse,
            reduceMotion: true,
          ),
        );

        await tester.pumpWidget(buildTree(4));
        await tester.pumpAndSettle();
        expect(c.page?.round(), 3);

        // Hover over slide 3 before shrinking to 2 slides.
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(find.text('Slide 3')));
        await tester.pump();

        // Shrink from 4 slides to 2 slides while at index 3.
        await tester.pumpWidget(buildTree(2));
        await tester.pumpAndSettle();

        AetherIconButton prevBtn() => tester.widget<AetherIconButton>(
          find.byWidgetPredicate(
            (w) => w is AetherIconButton && w.semanticLabel == 'Previous',
          ),
        );
        AetherIconButton nextBtn() => tester.widget<AetherIconButton>(
          find.byWidgetPredicate(
            (w) => w is AetherIconButton && w.semanticLabel == 'Next',
          ),
        );

        expect(prevBtn().onPressed, isNotNull);
        expect(nextBtn().onPressed, isNull);

        // Keyboard left arrow should move from clamped index 1 -> 0.
        focusNode.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();

        expect(c.page?.round(), 0);
        expect(prevBtn().onPressed, isNull);
        expect(nextBtn().onPressed, isNotNull);

        // Tap inactive slide 1 to verify slide tap target works.
        await tester.tap(find.text('Slide 1'));
        await tester.pumpAndSettle();
        expect(c.page?.round(), 1);

        await mouse.removePointer();
      },
    );
  });

  group('AetherFocusRing lifecycle sync', () {
    testWidgets(
      'toggling focused, keyboardHighlight, and reduceMotion updates fade outside build',
      (tester) async {
        Widget buildTree({
          required bool focused,
          required bool keyboardHighlight,
          bool reduceMotion = false,
        }) => MaterialApp(
          home: AetherTheme(
            data: AetherThemeData(reduceMotion: reduceMotion),
            child: Scaffold(
              body: Center(
                child: AetherFocusRing(
                  focused: focused,
                  keyboardHighlight: keyboardHighlight,
                  child: const SizedBox(width: 100, height: 40),
                ),
              ),
            ),
          ),
        );

        await tester.pumpWidget(
          buildTree(focused: false, keyboardHighlight: true),
        );
        expect(tester.takeException(), isNull);

        // Enable focus -> animates smoothly via didUpdateWidget (not inside build).
        await tester.pumpWidget(
          buildTree(focused: true, keyboardHighlight: true),
        );
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.takeException(), isNull);

        // Toggle keyboardHighlight off -> animates out cleanly.
        await tester.pumpWidget(
          buildTree(focused: true, keyboardHighlight: false),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Enable reduceMotion and toggle keyboardHighlight back on -> snaps immediately.
        await tester.pumpWidget(
          buildTree(focused: true, keyboardHighlight: true, reduceMotion: true),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('AetherScrollView controller and policy updates', () {
    testWidgets(
      'swapping controllers and policies updates dual-axis cornerInset after rebuild',
      (tester) async {
        final v1 = ScrollController();
        final v2 = ScrollController();
        final h1 = ScrollController();
        final h2 = ScrollController();
        addTearDown(v1.dispose);
        addTearDown(v2.dispose);
        addTearDown(h1.dispose);
        addTearDown(h2.dispose);

        Widget buildTree({
          ScrollController? v,
          ScrollController? h,
          AetherScrollBarPolicy vPolicy = AetherScrollBarPolicy.asNeeded,
          AetherScrollBarPolicy hPolicy = AetherScrollBarPolicy.asNeeded,
        }) => _wrap(
          Center(
            child: SizedBox(
              width: 200,
              height: 200,
              child: AetherScrollView(
                controller: v,
                horizontalController: h,
                verticalPolicy: vPolicy,
                horizontalPolicy: hPolicy,
                child: const SizedBox(width: 600, height: 600),
              ),
            ),
          ),
        );

        // Start with only vertical controller (no horizontal scrollbar).
        await tester.pumpWidget(buildTree(v: v1));
        await tester.pump();
        await tester.pump();

        var bars = tester
            .widgetList<AetherScrollBar>(find.byType(AetherScrollBar))
            .toList();
        expect(bars, hasLength(1));
        expect(bars.single.cornerInset, 0.0);

        // Add horizontalController -> both axes scrollable -> cornerInset becomes 12.0.
        await tester.pumpWidget(buildTree(v: v1, h: h1));
        await tester.pump();
        await tester.pump();

        bars = tester
            .widgetList<AetherScrollBar>(find.byType(AetherScrollBar))
            .toList();
        expect(bars, hasLength(2));
        expect(bars.every((b) => b.cornerInset == 12.0), isTrue);

        // Swap both controllers -> cornerInset stays 12.0 after post-frame refresh.
        await tester.pumpWidget(buildTree(v: v2, h: h2));
        await tester.pump();
        await tester.pump();

        bars = tester
            .widgetList<AetherScrollBar>(find.byType(AetherScrollBar))
            .toList();
        expect(bars, hasLength(2));
        expect(bars.every((b) => b.cornerInset == 12.0), isTrue);

        // Disable horizontal policy -> cornerInset becomes 0.0.
        await tester.pumpWidget(
          buildTree(v: v2, h: h2, hPolicy: AetherScrollBarPolicy.alwaysOff),
        );
        await tester.pump();
        await tester.pump();

        bars = tester
            .widgetList<AetherScrollBar>(find.byType(AetherScrollBar))
            .toList();
        expect(bars, hasLength(2));
        expect(bars.every((b) => b.cornerInset == 0.0), isTrue);
      },
    );
  });
}
