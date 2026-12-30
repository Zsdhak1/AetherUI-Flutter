import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(
  Widget child, {
  TextDirection textDirection = TextDirection.rtl,
  AetherInputModality modality = AetherInputModality.mouse,
  Size? size,
}) {
  final data = AetherThemeData(
    brightness: Brightness.dark,
    modality: modality,
    reduceMotion: true,
  );
  Widget body = Center(child: child);
  if (size != null) {
    body = Center(
      child: SizedBox(width: size.width, height: size.height, child: child),
    );
  }
  return MaterialApp(
    theme: data.toThemeData(),
    builder: (context, inner) => Directionality(
      textDirection: textDirection,
      child: AetherTheme(
        data: data,
        child: AetherOverlayHost(child: inner!),
      ),
    ),
    home: Scaffold(body: body),
  );
}

class _TestPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

void main() {
  group('RTL layout primitives', () {
    testWidgets(
      'AetherTopAppBar places leading on right, title next to it, and actions on left in RTL',
      (tester) async {
        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 400,
              child: AetherTopAppBar(
                title: 'المشاريع',
                leading: AetherIconButton(
                  key: const ValueKey('leading'),
                  icon: AetherIcons.arrowBack,
                  semanticLabel: 'Back',
                  onPressed: () {},
                ),
                actions: [
                  AetherIconButton(
                    key: const ValueKey('action'),
                    icon: AetherIcons.search,
                    semanticLabel: 'Search',
                    onPressed: () {},
                  ),
                ],
              ),
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        final leadingRect = tester.getRect(
          find.byKey(const ValueKey('leading')),
        );
        final titleRect = tester.getRect(find.text('المشاريع'));
        final actionRect = tester.getRect(find.byKey(const ValueKey('action')));

        expect(leadingRect.center.dx, greaterThan(titleRect.center.dx));
        expect(titleRect.center.dx, greaterThan(actionRect.center.dx));
      },
    );

    testWidgets(
      'AetherTopAppBar medium expanded headline aligns to right in RTL',
      (tester) async {
        await tester.pumpWidget(
          _host(
            const SizedBox(
              width: 400,
              child: AetherTopAppBar(
                title: 'المشاريع',
                variant: AetherTopAppBarVariant.medium,
              ),
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        final barRect = tester.getRect(find.byType(AetherTopAppBar));
        final titleRect = tester.getRect(find.text('المشاريع'));
        expect(titleRect.center.dx, greaterThan(barRect.center.dx));
      },
    );

    testWidgets('AetherBreadcrumbBar flows right to left in RTL', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 600,
            child: AetherBreadcrumbBar(
              items: const ['أول', 'ثاني', 'ثالث'],
              onChanged: (_) {},
            ),
          ),
          textDirection: TextDirection.rtl,
        ),
      );
      await tester.pump();

      final first = tester.getRect(find.text('أول'));
      final second = tester.getRect(find.text('ثاني'));
      final third = tester.getRect(find.text('ثالث'));
      expect(first.left, greaterThan(second.right));
      expect(second.left, greaterThan(third.right));
    });

    testWidgets('AetherNavigationBar orders items right-to-left in RTL', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 360,
            child: AetherNavigationBar(
              selectedIndex: 0,
              onChanged: (_) {},
              items: const [
                AetherNavigationItem('Home', AetherIcons.home),
                AetherNavigationItem('Projects', AetherIcons.folder),
                AetherNavigationItem('Settings', AetherIcons.settings),
              ],
            ),
          ),
          textDirection: TextDirection.rtl,
        ),
      );
      await tester.pump();

      final homeRect = tester.getRect(find.text('Home'));
      final projectsRect = tester.getRect(find.text('Projects'));
      final settingsRect = tester.getRect(find.text('Settings'));
      expect(homeRect.center.dx, greaterThan(projectsRect.center.dx));
      expect(projectsRect.center.dx, greaterThan(settingsRect.center.dx));
    });

    testWidgets(
      'AetherFabMenu anchors follower to bottom-left (logical end) in RTL',
      (tester) async {
        await tester.pumpWidget(
          _host(
            Align(
              alignment: AlignmentDirectional.bottomEnd,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: AetherFabMenu(
                  items: [
                    AetherFabMenuItem(
                      'خريطة جديدة',
                      icon: AetherIcons.addBox,
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ),
            textDirection: TextDirection.rtl,
            size: const Size(360, 480),
          ),
        );
        await tester.pump();

        await tester.tap(find.byType(AetherFab));
        await tester.pump(const Duration(milliseconds: 250));

        final follower = tester.widget<CompositedTransformFollower>(
          find.byType(CompositedTransformFollower),
        );
        expect(follower.targetAnchor, Alignment.topLeft);
        expect(follower.followerAnchor, Alignment.bottomLeft);
      },
    );

    testWidgets('AetherExtendedFab aligns label to logical end in RTL', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          AetherExtendedFab(
            icon: AetherIcons.add,
            label: 'إضافة',
            onPressed: () {},
          ),
          textDirection: TextDirection.rtl,
        ),
      );
      await tester.pump();

      final iconRect = tester.getRect(find.byType(AetherIcon));
      final labelRect = tester.getRect(find.text('إضافة'));
      // In RTL, icon is at logical start (right) and label is to its left.
      expect(iconRect.center.dx, greaterThan(labelRect.center.dx));
    });

    testWidgets(
      'AetherCard selected badge and AetherInlineAlert accent align directionally in RTL',
      (tester) async {
        await tester.pumpWidget(
          _host(
            const Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 16,
              children: [
                SizedBox(
                  width: 300,
                  height: 80,
                  child: AetherCard(
                    selected: true,
                    showSelectedIndicator: true,
                    child: Text('بطاقة'),
                  ),
                ),
                SizedBox(
                  width: 300,
                  child: AetherInlineAlert(message: 'تنبيه'),
                ),
              ],
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        final cardRect = tester.getRect(find.byType(AetherCard));
        final checkIcon = tester.getRect(
          find.descendant(
            of: find.byType(AetherCard),
            matching: find.byType(AetherIcon),
          ),
        );
        // Selection badge sits at top-end (physical left in RTL).
        expect(checkIcon.center.dx, lessThan(cardRect.center.dx));

        final alertRect = tester.getRect(find.byType(AetherInlineAlert));
        final alertIcon = tester.getRect(
          find.descendant(
            of: find.byType(AetherInlineAlert),
            matching: find.byType(AetherIcon),
          ),
        );
        // Alert icon sits at logical start (physical right in RTL).
        expect(alertIcon.center.dx, greaterThan(alertRect.center.dx));
      },
    );
  });

  group('RTL gestures and sliders', () {
    testWidgets(
      'AetherSwipeListItem reveals leading actions on leftward drag (right edge) and trailing actions on rightward drag (left edge) in RTL',
      (tester) async {
        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 320,
              child: AetherSwipeListItem(
                actionWidth: 80,
                leadingActions: [
                  Container(
                    key: const ValueKey('leading_action'),
                    color: Colors.blue,
                    child: const Center(child: Text('مفضلة')),
                  ),
                ],
                trailingActions: [
                  Container(
                    key: const ValueKey('trailing_action'),
                    color: Colors.red,
                    child: const Center(child: Text('حذف')),
                  ),
                ],
                child: const SizedBox(
                  height: 64,
                  child: Center(child: Text('خريطة المنتج')),
                ),
              ),
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        final itemRect = tester.getRect(find.byType(AetherSwipeListItem));

        // Swipe left (dx < 0) in RTL reveals leadingActions on the physical right edge.
        await tester.drag(
          find.byType(AetherSwipeListItem),
          const Offset(-70, 0),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const ValueKey('leading_action')), findsOneWidget);
        final leadingRect = tester.getRect(
          find.byKey(const ValueKey('leading_action')),
        );
        expect(leadingRect.center.dx, greaterThan(itemRect.center.dx));

        // Swipe right past origin (dx > 0) reveals trailingActions on physical left edge.
        await tester.drag(
          find.byType(AetherSwipeListItem),
          const Offset(160, 0),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const ValueKey('trailing_action')), findsOneWidget);
        final trailingRect = tester.getRect(
          find.byKey(const ValueKey('trailing_action')),
        );
        expect(trailingRect.center.dx, lessThan(itemRect.center.dx));
      },
    );

    testWidgets(
      'AetherSlider maps pointer taps right-to-left and inverts arrow keys in RTL',
      (tester) async {
        var value = 0.5;
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) => SizedBox(
                width: 240,
                child: AetherSlider(
                  value: value,
                  min: 0,
                  max: 100,
                  divisions: 10,
                  focusNode: focusNode,
                  onChanged: (v) => setState(() => value = v),
                ),
              ),
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        final sliderRect = tester.getRect(find.byType(AetherSlider));
        // Clicking near physical left edge in RTL should produce a high value (> 70).
        await tester.tapAt(Offset(sliderRect.left + 20, sliderRect.center.dy));
        await tester.pump();
        expect(value, greaterThanOrEqualTo(80));

        // Clicking near physical right edge in RTL should produce a low value (< 30).
        await tester.tapAt(Offset(sliderRect.right - 20, sliderRect.center.dy));
        await tester.pump();
        expect(value, lessThanOrEqualTo(20));

        // Keyboard: ArrowLeft increases, ArrowRight decreases in RTL.
        final beforeLeft = value;
        focusNode.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(value, greaterThan(beforeLeft));

        final beforeRight = value;
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(value, lessThan(beforeRight));
      },
    );

    testWidgets(
      'AetherRangeSlider positions lower thumb on right, upper thumb on left, drags right-to-left, and inverts arrows in RTL',
      (tester) async {
        var values = const RangeValues(20.0, 70.0);

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) => SizedBox(
                width: 260,
                child: AetherRangeSlider(
                  values: values,
                  min: 0,
                  max: 100,
                  divisions: 10,
                  onChanged: (v) => setState(() => values = v),
                ),
              ),
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        final lowerThumb = tester.getRect(find.byKey(const ValueKey(false)));
        final upperThumb = tester.getRect(find.byKey(const ValueKey(true)));
        // In RTL, lower value (20) is to the physical right of upper value (70).
        expect(lowerThumb.center.dx, greaterThan(upperThumb.center.dx));

        // Tapping near physical left edge in RTL moves upper handle toward 100.
        final sliderRect = tester.getRect(find.byType(AetherRangeSlider));
        await tester.tapAt(Offset(sliderRect.left + 12, sliderRect.center.dy));
        await tester.pump();
        expect(values.end, greaterThanOrEqualTo(90));

        // Keyboard on focused upper handle: ArrowRight decreases in RTL.
        final beforeKey = values.end;
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(values.end, lessThan(beforeKey));

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(values.end, equals(beforeKey));
      },
    );
  });

  group('RTL keyboard navigation', () {
    testWidgets(
      'AetherAdjustable inverts horizontal arrows in 1D and 2D in RTL',
      (tester) async {
        final steps1D = <double>[];
        final steps2D = <Offset>[];
        final node1D = FocusNode();
        final node2D = FocusNode();
        addTearDown(() {
          node1D.dispose();
          node2D.dispose();
        });

        await tester.pumpWidget(
          _host(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AetherAdjustable(
                  focusNode: node1D,
                  onStep: steps1D.add,
                  builder: (_, _, _) => const SizedBox(width: 40, height: 40),
                ),
                AetherAdjustable(
                  focusNode: node2D,
                  onStep2D: steps2D.add,
                  builder: (_, _, _) => const SizedBox(width: 40, height: 40),
                ),
              ],
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        node1D.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        expect(steps1D, [1.0, -1.0]);

        node2D.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        expect(steps2D, [const Offset(1, 0), const Offset(-1, 0)]);
      },
    );

    testWidgets(
      'AetherTreeView expands on ArrowLeft and collapses on ArrowRight in RTL',
      (tester) async {
        final model = AetherTreeModel<String>([
          AetherTreeNode(
            id: 'root',
            value: 'Root',
            children: [AetherTreeNode(id: 'child', value: 'Child')],
          ),
        ]);

        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 280,
              height: 200,
              child: AetherTreeView<String>(
                model: model,
                label: (value) => Text(value),
              ),
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        await tester.tap(find.text('Root'));
        await tester.pump();
        expect(model.isExpanded('root'), isFalse);

        // ArrowLeft expands in RTL.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(model.isExpanded('root'), isTrue);

        // ArrowRight collapses in RTL.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(model.isExpanded('root'), isFalse);
      },
    );

    testWidgets(
      'AetherMenu opens submenu on ArrowLeft and closes it on ArrowRight in RTL',
      (tester) async {
        await tester.pumpWidget(
          _host(
            AetherMenu(
              items: [
                AetherMenuItem(
                  'More',
                  submenu: [AetherMenuItem('Subitem', onPressed: () {})],
                ),
              ],
              trigger: (_, open) =>
                  AetherButton(label: 'Open', onPressed: open),
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        await tester.tap(find.text('Open'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('More'), findsOneWidget);

        // Move keyboard highlight to 'More', then press ArrowLeft to open submenu.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Subitem'), findsOneWidget);

        // Move keyboard focus into the opened side submenu, then ArrowRight closes it in RTL.
        Focus.of(tester.element(find.text('Subitem'))).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(find.text('Subitem'), findsNothing);
      },
    );

    testWidgets(
      'AetherTabBar (strip.dart) steps forward on ArrowLeft and backward on ArrowRight in RTL',
      (tester) async {
        var selected = 0;

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) => AetherTabBar(
                tabs: const [
                  AetherTabButton('الأول'),
                  AetherTabButton('الثاني'),
                  AetherTabButton('الثالث'),
                ],
                selectedIndex: selected,
                onChanged: (i) => setState(() => selected = i),
              ),
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        // Focus the tab strip.
        await tester.tap(find.text('الأول'));
        await tester.pump();
        expect(selected, 0);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(selected, 1);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(selected, 0);
      },
    );

    testWidgets(
      'AetherCarousel advances on ArrowLeft, reverses on ArrowRight, and flips arrow buttons in RTL',
      (tester) async {
        var page = 0;

        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 320,
              height: 180,
              child: AetherCarousel(
                showArrows: true,
                onChanged: (i) => page = i,
                children: const [
                  Center(child: Text('Slide 1')),
                  Center(child: Text('Slide 2')),
                  Center(child: Text('Slide 3')),
                ],
              ),
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        final prevRect = tester.getRect(find.bySemanticsLabel('Previous'));
        final nextRect = tester.getRect(find.bySemanticsLabel('Next'));
        // In RTL, Next is on physical left and Previous is on physical right.
        expect(prevRect.center.dx, greaterThan(nextRect.center.dx));

        // Focus carousel and test keyboard navigation.
        final focus = tester.widget<Focus>(
          find
              .descendant(
                of: find.byType(AetherCarousel),
                matching: find.byType(Focus),
              )
              .first,
        );
        focus.focusNode!.requestFocus();
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump(const Duration(milliseconds: 50));
        expect(page, 1);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump(const Duration(milliseconds: 50));
        expect(page, 0);
      },
    );

    testWidgets(
      'AetherDateTimePicker calendar grid lays out days right-to-left and inverts arrow keys in RTL',
      (tester) async {
        var selected = DateTime(2026, 6, 10);

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) => AetherDateTimePicker(
                value: selected,
                mode: AetherDateTimeMode.date,
                onChanged: (d) => setState(() => selected = d),
              ),
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        await tester.tap(find.byType(AetherDateTimePicker));
        await tester.pump(const Duration(milliseconds: 250));

        final day10 = tester.getRect(find.text('10'));
        final day11 = tester.getRect(find.text('11'));
        // In RTL calendar grid, day 10 is to the physical right of day 11.
        expect(day10.center.dx, greaterThan(day11.center.dx));

        // Focus day 10 cell, then press ArrowLeft to move to day 11 and Enter to select.
        final day10Focus = tester.widget<Focus>(
          find
              .ancestor(
                of: find.text('10'),
                matching: find.byWidgetPredicate(
                  (w) => w is Focus && w.focusNode != null,
                ),
              )
              .first,
        );
        day10Focus.focusNode!.requestFocus();
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(selected.day, 11);

        // Pressing ArrowRight moves focus back to day 10; Enter selects 10.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(selected.day, 10);
      },
    );
  });

  group('RTL directional icons', () {
    testWidgets(
      'AetherIcon mirrors directional AetherIcons automatically in RTL and honors matchTextDirection overrides',
      (tester) async {
        expect(AetherIcons.arrowBack.matchTextDirection, isTrue);
        expect(AetherIcons.arrowForward.matchTextDirection, isTrue);
        expect(AetherIcons.chevronLeft.matchTextDirection, isTrue);
        expect(AetherIcons.chevronRight.matchTextDirection, isTrue);
        expect(AetherIcons.undo.matchTextDirection, isTrue);
        expect(AetherIcons.redo.matchTextDirection, isTrue);
        expect(AetherIcons.search.matchTextDirection, isFalse);
        expect(AetherIcons.formatAlignLeft.matchTextDirection, isFalse);

        await tester.pumpWidget(
          _host(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AetherIcon(
                  AetherIcons.arrowBack,
                  key: ValueKey('auto_mirror'),
                ),
                const AetherIcon(
                  AetherIcons.arrowBack,
                  key: ValueKey('opt_out'),
                  matchTextDirection: false,
                ),
                const AetherIcon(AetherIcons.search, key: ValueKey('non_dir')),
                const AetherIcon(
                  AetherIcons.search,
                  key: ValueKey('opt_in'),
                  matchTextDirection: true,
                ),
                AetherIcon.painter(
                  _TestPainter(),
                  key: const ValueKey('painter_opt_in'),
                  matchTextDirection: true,
                ),
              ],
            ),
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pump();

        // 1. Auto-mirrored directional icon: IconData.matchTextDirection is true, no textDirection override.
        final autoIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(const ValueKey('auto_mirror')),
            matching: find.byType(Icon),
          ),
        );
        expect(autoIcon.icon!.matchTextDirection, isTrue);
        expect(autoIcon.textDirection, isNull);

        // 2. Explicit matchTextDirection: false forces LTR on Icon to prevent mirroring.
        final optOutIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(const ValueKey('opt_out')),
            matching: find.byType(Icon),
          ),
        );
        expect(optOutIcon.textDirection, TextDirection.ltr);

        // 3. Non-directional icon stays unmirrored.
        final nonDirIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(const ValueKey('non_dir')),
            matching: find.byType(Icon),
          ),
        );
        expect(nonDirIcon.icon!.matchTextDirection, isFalse);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('non_dir')),
            matching: find.byType(Transform),
          ),
          findsNothing,
        );

        // 4. Explicit matchTextDirection: true wraps non-directional icon in a horizontal flip Transform.
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('opt_in')),
            matching: find.byType(Transform),
          ),
          findsOneWidget,
        );

        // 5. Painter with matchTextDirection: true is flipped in RTL.
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('painter_opt_in')),
            matching: find.byType(Transform),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
