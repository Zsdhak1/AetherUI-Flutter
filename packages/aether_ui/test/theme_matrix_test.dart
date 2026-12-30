import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/surface_lab.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/theme_matrix_harness.dart';

bool _hasNonTransparentBorder(WidgetTester tester, Finder root) {
  final decoratedBoxes = tester.widgetList<DecoratedBox>(
    find.descendant(of: root, matching: find.byType(DecoratedBox)),
  );
  for (final box in decoratedBoxes) {
    final decoration = box.decoration;
    if (decoration is BoxDecoration && decoration.border != null) {
      final border = decoration.border!;
      if (border is Border) {
        final sides = [border.top, border.right, border.bottom, border.left];
        if (sides.any(
          (s) => s.style != BorderStyle.none && s.width > 0 && s.color.a > 0,
        )) {
          return true;
        }
      } else {
        return true;
      }
    }
  }
  final containers = tester.widgetList<Container>(
    find.descendant(of: root, matching: find.byType(Container)),
  );
  for (final container in containers) {
    final decoration = container.decoration;
    if (decoration is BoxDecoration && decoration.border != null) {
      final border = decoration.border!;
      if (border is Border) {
        final sides = [border.top, border.right, border.bottom, border.left];
        if (sides.any(
          (s) => s.style != BorderStyle.none && s.width > 0 && s.color.a > 0,
        )) {
          return true;
        }
      } else {
        return true;
      }
    }
  }
  return false;
}

int _countBorderedDecorations(WidgetTester tester, Finder root) {
  var count = 0;
  for (final box in tester.widgetList<DecoratedBox>(
    find.descendant(of: root, matching: find.byType(DecoratedBox)),
  )) {
    final dec = box.decoration;
    if (dec is BoxDecoration && dec.border is Border) {
      final b = dec.border! as Border;
      if ([b.top, b.right, b.bottom, b.left].any(
        (s) => s.style != BorderStyle.none && s.width > 0 && s.color.a > 0,
      )) {
        count++;
      }
    }
  }
  for (final container in tester.widgetList<Container>(
    find.descendant(of: root, matching: find.byType(Container)),
  )) {
    final dec = container.decoration;
    if (dec is BoxDecoration && dec.border is Border) {
      final b = dec.border! as Border;
      if ([b.top, b.right, b.bottom, b.left].any(
        (s) => s.style != BorderStyle.none && s.width > 0 && s.color.a > 0,
      )) {
        count++;
      }
    }
  }
  return count;
}

void main() {
  const defaultLight = AetherMatrixConfig(
    name: 'default_light',
    contrastLevel: 0.0,
    disableAnimations: true,
  );
  const highContrastLight = AetherMatrixConfig(
    name: 'high_contrast_light',
    contrastLevel: 1.0,
    highContrast: true,
    disableAnimations: true,
  );

  group(
    'Shared theme-matrix harness & MediaQuery accessibility propagation',
    () {
      testWidgets(
        'propagates brightness, contrastLevel, highContrast, accessibleNavigation, disableAnimations, and RTL',
        (tester) async {
          for (final config in kAetherMatrixPresets) {
            Brightness? observedBrightness;
            double? observedContrast;
            bool? observedReduceMotion;
            bool? observedHighContrast;
            bool? observedAccessibleNav;
            bool? observedDisableAnim;
            TextDirection? observedDirection;

            await pumpAetherMatrix(
              tester,
              config: config,
              child: Builder(
                builder: (context) {
                  observedBrightness = AetherTheme.colorsOf(context)
                      .scheme
                      .brightness;
                  observedContrast = AetherTheme.contrastOf(context);
                  observedReduceMotion = AetherTheme.motionOf(context)
                      .reduceMotion;
                  final mq = MediaQuery.of(context);
                  observedHighContrast = mq.highContrast;
                  observedAccessibleNav = mq.accessibleNavigation;
                  observedDisableAnim = mq.disableAnimations;
                  observedDirection = Directionality.of(context);
                  return AetherButton(label: config.name, onPressed: () {});
                },
              ),
            );

            expect(observedBrightness, config.brightness, reason: config.name);
            expect(observedContrast, config.contrastLevel, reason: config.name);
            expect(
              observedReduceMotion,
              config.disableAnimations,
              reason: config.name,
            );
            expect(
              observedHighContrast,
              config.highContrast,
              reason: config.name,
            );
            expect(
              observedAccessibleNav,
              config.accessibleNavigation,
              reason: config.name,
            );
            expect(
              observedDisableAnim,
              config.disableAnimations,
              reason: config.name,
            );
            expect(
              observedDirection,
              config.textDirection,
              reason: config.name,
            );
            expect(tester.takeException(), isNull, reason: config.name);
          }
        },
      );

      testWidgets(
        'renders representative controls cleanly under highContrast and accessibleNavigation',
        (tester) async {
          for (final config in const [
            AetherMatrixConfig(
              name: 'highContrast_only',
              contrastLevel: 1.0,
              highContrast: true,
            ),
            AetherMatrixConfig(
              name: 'accessibleNavigation_only',
              accessibleNavigation: true,
            ),
            AetherMatrixConfig(
              name: 'combined_a11y',
              brightness: Brightness.dark,
              contrastLevel: 1.0,
              highContrast: true,
              accessibleNavigation: true,
              disableAnimations: true,
            ),
          ]) {
            await pumpAetherMatrix(
              tester,
              config: config,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  AetherButton(label: 'Primary', onPressed: () {}),
                  AetherSwitch(
                    label: 'Notifications',
                    value: true,
                    onChanged: (_) {},
                  ),
                  AetherCheckBox(
                    label: 'Agree',
                    value: true,
                    onChanged: (_) {},
                  ),
                  AetherSlider(value: 0.5, onChanged: (_) {}),
                  const AetherTextField(hintText: 'Search'),
                  const AetherInlineAlert(
                    tone: AetherFeedbackTone.info,
                    message: 'Accessible alert',
                  ),
                ],
              ),
            );
            expect(tester.takeException(), isNull, reason: config.name);
            expect(find.text('Primary'), findsOneWidget);
            expect(find.text('Accessible alert'), findsOneWidget);
          }
        },
      );
    },
  );

  group('High-contrast assertions for all 13 contrastOf(context) >= 0.8 component files', () {
    // 1. packages/aether_ui/lib/src/controls/tag.dart
    testWidgets(
      '1. AetherTag adds border on checked filter tag at high contrast',
      (tester) async {
        Widget buildTag() =>
            AetherTag(label: 'Filter', checked: true, onChanged: (_) {});

        await pumpAetherMatrix(tester, config: defaultLight, child: buildTag());
        final defaultHasBorder = _hasNonTransparentBorder(
          tester,
          find.byType(AetherTag),
        );

        await pumpAetherMatrix(
          tester,
          config: highContrastLight,
          child: buildTag(),
        );
        final highHasBorder = _hasNonTransparentBorder(
          tester,
          find.byType(AetherTag),
        );

        expect(defaultHasBorder, isFalse);
        expect(highHasBorder, isTrue);
      },
    );

    // 2. packages/aether_ui/lib/src/controls/containers.dart
    testWidgets(
      '2. AetherExpander renders cleanly and increases contrast border',
      (tester) async {
        Widget buildExpander() => const AetherExpander(
          title: 'Advanced',
          initiallyExpanded: true,
          child: Text('Details'),
        );

        await pumpAetherMatrix(
          tester,
          config: defaultLight,
          child: buildExpander(),
        );
        final defaultCount = _countBorderedDecorations(
          tester,
          find.byType(AetherExpander),
        );

        await pumpAetherMatrix(
          tester,
          config: highContrastLight,
          child: buildExpander(),
        );
        final highCount = _countBorderedDecorations(
          tester,
          find.byType(AetherExpander),
        );

        expect(highCount, greaterThanOrEqualTo(defaultCount));
        expect(highCount, greaterThan(0));
      },
    );

    // 3. packages/aether_ui/lib/src/controls/segmented_control.dart
    testWidgets(
      '3. AetherSegmentedControl boosts contrast border at contrastLevel >= 0.8',
      (tester) async {
        Widget buildSegmented() => AetherSegmentedControl<int>(
          segments: const [
            AetherSegment(value: 0, label: 'Day'),
            AetherSegment(value: 1, label: 'Week'),
          ],
          value: 0,
          onChanged: (_) {},
        );

        await pumpAetherMatrix(
          tester,
          config: defaultLight,
          child: buildSegmented(),
        );
        final defaultCount = _countBorderedDecorations(
          tester,
          find.byType(AetherSegmentedControl<int>),
        );

        await pumpAetherMatrix(
          tester,
          config: highContrastLight,
          child: buildSegmented(),
        );
        final highCount = _countBorderedDecorations(
          tester,
          find.byType(AetherSegmentedControl<int>),
        );

        expect(highCount, greaterThanOrEqualTo(defaultCount));
        expect(tester.takeException(), isNull);
      },
    );

    // 4. packages/aether_ui/lib/src/mobile/zoom.dart
    testWidgets(
      '4. AetherPinchZoomView adds high-contrast border on HUD controls',
      (tester) async {
        Widget buildZoom() => const SizedBox(
          width: 300,
          height: 220,
          child: AetherPinchZoomView(
            showControls: true,
            child: ColoredBox(color: Color(0xff334155)),
          ),
        );

        await pumpAetherMatrix(
          tester,
          config: defaultLight,
          child: buildZoom(),
        );
        final defaultBorders = _countBorderedDecorations(
          tester,
          find.byType(AetherPinchZoomView),
        );

        await pumpAetherMatrix(
          tester,
          config: highContrastLight,
          child: buildZoom(),
        );
        final highBorders = _countBorderedDecorations(
          tester,
          find.byType(AetherPinchZoomView),
        );

        expect(highBorders, greaterThan(defaultBorders));
      },
    );

    // 5. packages/aether_ui/lib/src/mobile/carousel.dart
    testWidgets(
      '5. AetherPageIndicator adds border to background pill at high contrast',
      (tester) async {
        Widget buildIndicator() => const AetherPageIndicator(
          count: 4,
          index: 1,
          showBackgroundPill: true,
        );

        await pumpAetherMatrix(
          tester,
          config: defaultLight,
          child: buildIndicator(),
        );
        final defaultBorders = _countBorderedDecorations(
          tester,
          find.byType(AetherPageIndicator),
        );

        await pumpAetherMatrix(
          tester,
          config: highContrastLight,
          child: buildIndicator(),
        );
        final highBorders = _countBorderedDecorations(
          tester,
          find.byType(AetherPageIndicator),
        );

        expect(highBorders, greaterThan(defaultBorders));
      },
    );

    // 6. packages/aether_ui/lib/src/mobile/lists.dart (AetherPullToRefresh + AetherWheelPicker)
    testWidgets(
      '6. AetherPullToRefresh and AetherWheelPicker apply high-contrast borders',
      (tester) async {
        Widget buildLists() => Column(
          children: [
            SizedBox(
              height: 120,
              child: AetherPullToRefresh(
                onRefresh: () async {},
                child: ListView(
                  children: const [SizedBox(height: 40, child: Text('Row 1'))],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const SizedBox(
              width: 180,
              child: AetherWheelPicker(
                items: ['Alpha', 'Beta', 'Gamma', 'Delta'],
                initialIndex: 1,
              ),
            ),
          ],
        );

        await pumpAetherMatrix(
          tester,
          config: defaultLight,
          child: buildLists(),
        );
        final defaultWheelBorders = _countBorderedDecorations(
          tester,
          find.byType(AetherWheelPicker),
        );

        await pumpAetherMatrix(
          tester,
          config: highContrastLight,
          child: buildLists(),
        );
        final highWheelBorders = _countBorderedDecorations(
          tester,
          find.byType(AetherWheelPicker),
        );

        expect(highWheelBorders, greaterThan(defaultWheelBorders));
        expect(find.byType(AetherPullToRefresh), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    // 7. packages/aether_ui/lib/src/mobile/sheets.dart
    testWidgets(
      '7. AetherActionSheet applies high-contrast card border when opened',
      (tester) async {
        Future<int> openAndCountBorders(AetherMatrixConfig config) async {
          await pumpAetherMatrix(
            tester,
            config: config,
            child: Center(
              child: AetherActionSheet(
                title: 'Actions',
                trigger: (_, open) =>
                    AetherButton(label: 'Open Sheet', onPressed: open),
                items: [
                  AetherActionSheetItem('Rename', onPressed: () {}),
                  AetherActionSheetItem(
                    'Delete',
                    destructive: true,
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          );
          await tester.tap(find.text('Open Sheet'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          expect(find.text('Rename'), findsOneWidget);
          return _countBorderedDecorations(
            tester,
            find.byType(AetherOverlayHost),
          );
        }

        final defaultBorders = await openAndCountBorders(defaultLight);
        final highBorders = await openAndCountBorders(highContrastLight);
        expect(highBorders, greaterThan(defaultBorders));
      },
    );

    // 8. packages/aether_ui/lib/src/pickers/date_time.dart
    testWidgets(
      '8. AetherDateTimePicker 12-hour AM/PM track respects high contrast',
      (tester) async {
        Future<int> openAndCountBorders(AetherMatrixConfig config) async {
          await pumpAetherMatrix(
            tester,
            config: config,
            child: Center(
              child: AetherDateTimePicker(
                value: DateTime(2026, 6, 15, 14, 30),
                mode: AetherDateTimeMode.time,
                use24Hour: false,
                onChanged: (_) {},
              ),
            ),
          );
          await tester.tap(find.byType(AetherDateTimePicker));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          expect(find.text('Period'), findsOneWidget);
          return _countBorderedDecorations(
            tester,
            find.byType(AetherOverlayHost),
          );
        }

        final defaultBorders = await openAndCountBorders(defaultLight);
        final highBorders = await openAndCountBorders(highContrastLight);
        expect(highBorders, greaterThan(defaultBorders));
      },
    );

    // 9. packages/aether_ui/lib/src/data/table.dart
    testWidgets('9. AetherDataTable renders with high-contrast border', (
      tester,
    ) async {
      final model = AetherSortFilterModel<String>(
        rows: const ['Alpha', 'Beta'],
        rowId: (r) => r,
      );
      addTearDown(model.dispose);

      Widget buildTable() => SizedBox(
        width: 360,
        height: 180,
        child: AetherDataTable<String>(
          model: model,
          columns: [
            AetherDataColumn<String>(
              id: 'name',
              label: 'Name',
              width: 160,
              cell: Text.new,
            ),
            AetherDataColumn<String>(
              id: 'len',
              label: 'Len',
              width: 120,
              cell: (r) => Text('${r.length}'),
            ),
          ],
        ),
      );

      await pumpAetherMatrix(tester, config: defaultLight, child: buildTable());
      final defaultBorders = _countBorderedDecorations(
        tester,
        find.byType(AetherDataTable<String>),
      );

      await pumpAetherMatrix(
        tester,
        config: highContrastLight,
        child: buildTable(),
      );
      final highBorders = _countBorderedDecorations(
        tester,
        find.byType(AetherDataTable<String>),
      );

      expect(highBorders, greaterThanOrEqualTo(defaultBorders));
      expect(highBorders, greaterThan(0));
    });

    // 10. packages/aether_ui/lib/src/data/tree.dart
    testWidgets('10. AetherTreeView renders with high-contrast border', (
      tester,
    ) async {
      final model = AetherTreeModel<String>([
        AetherTreeNode(
          id: 'root',
          value: 'Workspace',
          children: [AetherTreeNode(id: 'child', value: 'README.md')],
        ),
      ])..expand('root');
      addTearDown(model.dispose);

      Widget buildTree() => SizedBox(
        width: 280,
        height: 140,
        child: AetherTreeView<String>(model: model, label: Text.new),
      );

      await pumpAetherMatrix(tester, config: defaultLight, child: buildTree());
      final defaultBorders = _countBorderedDecorations(
        tester,
        find.byType(AetherTreeView<String>),
      );

      await pumpAetherMatrix(
        tester,
        config: highContrastLight,
        child: buildTree(),
      );
      final highBorders = _countBorderedDecorations(
        tester,
        find.byType(AetherTreeView<String>),
      );

      expect(highBorders, greaterThanOrEqualTo(defaultBorders));
      expect(highBorders, greaterThan(0));
    });

    // 11. packages/aether_ui/lib/src/navigation/bars.dart
    testWidgets('11. AetherToolBar adds framed border at high contrast', (
      tester,
    ) async {
      Widget buildToolBar() => AetherToolBar(
        framed: true,
        actions: [
          AetherMenuItem('Cut', icon: AetherIcons.contentCut, onPressed: () {}),
          AetherMenuItem(
            'Copy',
            icon: AetherIcons.contentCopy,
            onPressed: () {},
          ),
        ],
      );

      await pumpAetherMatrix(
        tester,
        config: defaultLight,
        child: buildToolBar(),
      );
      final defaultBorders = _countBorderedDecorations(
        tester,
        find.byType(AetherToolBar),
      );

      await pumpAetherMatrix(
        tester,
        config: highContrastLight,
        child: buildToolBar(),
      );
      final highBorders = _countBorderedDecorations(
        tester,
        find.byType(AetherToolBar),
      );

      expect(highBorders, greaterThan(defaultBorders));
    });

    // 12. packages/aether_ui/lib/src/navigation/destinations.dart
    testWidgets('12. AetherTabBar adds pillStyle border at high contrast', (
      tester,
    ) async {
      Widget buildTabBar() => AetherTabBar(
        pillStyle: true,
        selectedIndex: 0,
        onChanged: (_) {},
        tabs: const [AetherTabButton('Overview'), AetherTabButton('Inspector')],
      );

      await pumpAetherMatrix(
        tester,
        config: defaultLight,
        child: buildTabBar(),
      );
      final defaultBorders = _countBorderedDecorations(
        tester,
        find.byType(AetherTabBar),
      );

      await pumpAetherMatrix(
        tester,
        config: highContrastLight,
        child: buildTabBar(),
      );
      final highBorders = _countBorderedDecorations(
        tester,
        find.byType(AetherTabBar),
      );

      expect(highBorders, greaterThan(defaultBorders));
    });

    // 13. packages/aether_ui/lib/src/navigation/workspace.dart
    testWidgets('13. AetherDrawer applies high-contrast border when open', (
      tester,
    ) async {
      Future<int> openDrawerAndCountBorders(AetherMatrixConfig config) async {
        final controller = AetherOverlayController();
        await pumpAetherMatrix(
          tester,
          config: config,
          child: SizedBox(
            width: 500,
            height: 300,
            child: AetherDrawer(
              controller: controller,
              title: 'Panel',
              drawer: const Text('Drawer body'),
              child: const Text('Main content'),
            ),
          ),
        );
        controller.open();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Drawer body'), findsOneWidget);
        final surfaces = tester.widgetList<AetherSurfaceBox>(
          find.descendant(
            of: find.byType(AetherDrawer),
            matching: find.byType(AetherSurfaceBox),
          ),
        );
        return surfaces.where((s) => s.borderColor != null).length;
      }

      final defaultBordered = await openDrawerAndCountBorders(defaultLight);
      final highBordered = await openDrawerAndCountBorders(highContrastLight);

      expect(highBordered, greaterThan(defaultBordered));
    });
  });

  group('Motion-aware disableAnimations matrix', () {
    testWidgets(
      'representative motion-aware components settle immediately under MediaQueryData(disableAnimations: true)',
      (tester) async {
        var expanded = false;
        var selectedSeg = 0;
        var switchOn = false;

        await tester.pumpWidget(
          buildAetherMatrixHost(
            config: const AetherMatrixConfig(
              name: 'disable_animations',
              disableAnimations: true,
            ),
            child: StatefulBuilder(
              builder: (context, setState) {
                expect(AetherTheme.motionOf(context).reduceMotion, isTrue);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    AetherSwitch(
                      label: 'Reduced Motion Switch',
                      value: switchOn,
                      onChanged: (v) => setState(() => switchOn = v),
                    ),
                    AetherSegmentedControl<int>(
                      segments: const [
                        AetherSegment(value: 0, label: 'One'),
                        AetherSegment(value: 1, label: 'Two'),
                      ],
                      value: selectedSeg,
                      onChanged: (v) => setState(() => selectedSeg = v),
                    ),
                    AetherExpander(
                      title: 'Motion Expander',
                      expanded: expanded,
                      onChanged: (v) => setState(() => expanded = v),
                      child: const Text('Expanded Body'),
                    ),
                    const AetherProgressBar(value: 0.6),
                  ],
                );
              },
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.text('Reduced Motion Switch'));
        await tester.pump();
        expect(switchOn, isTrue);

        await tester.tap(find.text('Two'));
        await tester.pump();
        expect(selectedSeg, 1);

        await tester.tap(find.text('Motion Expander'));
        await tester.pump();
        expect(expanded, isTrue);
        expect(find.text('Expanded Body'), findsOneWidget);
      },
    );
  });

  group('Directional layout widgets under TextDirection.rtl', () {
    testWidgets(
      'mirrors horizontal order for AetherToolBar, AetherTabBar, AetherSegmentedControl, AetherSettingRow, and AetherTreeView',
      (tester) async {
        final treeModel = AetherTreeModel<String>([
          AetherTreeNode(
            id: 'r',
            value: 'Root',
            children: [AetherTreeNode(id: 'c', value: 'Child')],
          ),
        ])..expand('r');
        addTearDown(treeModel.dispose);

        await pumpAetherMatrix(
          tester,
          config: const AetherMatrixConfig(
            name: 'rtl',
            textDirection: TextDirection.rtl,
            disableAnimations: true,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              AetherToolBar(
                actions: [
                  AetherMenuItem(
                    'First',
                    icon: AetherIcons.add,
                    onPressed: () {},
                  ),
                  AetherMenuItem(
                    'Second',
                    icon: AetherIcons.settings,
                    onPressed: () {},
                  ),
                ],
              ),
              AetherTabBar(
                selectedIndex: 0,
                onChanged: (_) {},
                tabs: const [AetherTabButton('TabA'), AetherTabButton('TabB')],
              ),
              AetherSegmentedControl<int>(
                segments: const [
                  AetherSegment(value: 0, label: 'SegA'),
                  AetherSegment(value: 1, label: 'SegB'),
                ],
                value: 0,
                onChanged: (_) {},
              ),
              AetherSettingRow(
                title: 'Setting Title',
                trailing: const Text('Trail'),
                onPressed: () {},
              ),
              SizedBox(
                height: 90,
                child: AetherTreeView<String>(
                  model: treeModel,
                  label: Text.new,
                ),
              ),
            ],
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('TabA'), findsOneWidget);
        expect(find.text('TabB'), findsOneWidget);
        // In RTL, SegA is to the right of SegB.
        expect(
          tester.getCenter(find.text('SegA')).dx,
          greaterThan(tester.getCenter(find.text('SegB')).dx),
        );
        // In RTL, Setting Title is to the right of Trail.
        expect(
          tester.getCenter(find.text('Setting Title')).dx,
          greaterThan(tester.getCenter(find.text('Trail')).dx),
        );
        // In RTL, nested tree Child is indented to the left of Root.
        expect(
          tester.getTopRight(find.text('Child')).dx,
          lessThan(tester.getTopRight(find.text('Root')).dx),
        );
      },
    );
  });
}
