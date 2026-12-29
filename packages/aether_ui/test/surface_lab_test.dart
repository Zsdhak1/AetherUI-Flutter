import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/surface_lab.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

int _finishPainterCount(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .where((p) => p.painter is AetherSurfaceFinishPainter)
    .length;

void main() {
  testWidgets(
    'all interactive and surface components adopt AetherSurfaceFinishPainter',
    (t) async {
      final pageKey = GlobalKey();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final menuCtrl = AetherOverlayController();
      final comboCtrl = AetherOverlayController();
      final dialogCtrl = AetherOverlayController();
      final drawerCtrl = AetherOverlayController();
      final sheetCtrl = AetherOverlayController();

      Widget harness({required bool withLab}) {
        final menuC = withLab ? menuCtrl : AetherOverlayController();
        final comboC = withLab ? comboCtrl : AetherOverlayController();
        final dialogC = withLab ? dialogCtrl : AetherOverlayController();
        final drawerC = withLab ? drawerCtrl : AetherOverlayController();
        final sheetC = withLab ? sheetCtrl : AetherOverlayController();
        Widget body = SingleChildScrollView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              AetherCard(
                variant: AetherCardVariant.elevated,
                onPressed: () {},
                child: const Text('Card'),
              ),
              AetherSlider(value: 0.4, onChanged: (_) {}),
              AetherRangeSlider(
                values: const RangeValues(0.2, 0.7),
                onChanged: (_) {},
              ),
              AetherCheckBox(value: true, onChanged: (_) {}, label: 'Check'),
              AetherRadioButton<int>(
                value: 1,
                groupValue: 1,
                onChanged: (_) {},
                label: 'Radio',
              ),
              AetherToggleGroup(
                items: [
                  AetherToggleItem(
                    icon: AetherIcons.formatBold,
                    semanticLabel: 'Bold',
                    selected: true,
                    onChanged: (_) {},
                  ),
                  AetherToggleItem(
                    icon: AetherIcons.formatItalic,
                    semanticLabel: 'Italic',
                    selected: false,
                    onChanged: (_) {},
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  AetherFab(icon: AetherIcons.add, onPressed: () {}),
                  AetherSplitButton(
                    label: 'Run',
                    onPressed: () {},
                    items: const [AetherMenuItem('Fast')],
                  ),
                  const AetherTag(label: 'Tag', tone: AetherTone.primary),
                  const AetherBadge(count: 3),
                  const AetherKbd('Ctrl+K'),
                ],
              ),
              const AetherInlineAlert(message: 'Inline'),
              const AetherToastBanner(message: 'Toast'),
              AetherExpandingMenu(
                controller: menuC,
                label: 'Sort',
                icon: AetherIcons.sort,
                items: const [AetherMenuItem('Name')],
              ),
              SizedBox(
                width: 200,
                child: AetherComboBox<String>(
                  controller: comboC,
                  items: const ['A', 'B'],
                  value: 'A',
                  onChanged: (_) {},
                ),
              ),
              AetherColorWell(
                value: const Color(0xff2563eb),
                onChanged: (_) {},
              ),
              AetherDialog(
                controller: dialogC,
                trigger: (_, open) =>
                    AetherButton(label: 'Dialog', onPressed: open),
                body: const Text('Dialog body'),
              ),
              const AetherTooltip(
                message: 'Helpful tip',
                child: Text('Tip target'),
              ),
              SizedBox(
                width: 280,
                child: AetherTabBar(
                  tabs: const [AetherTabButton('One'), AetherTabButton('Two')],
                  selectedIndex: 0,
                  onChanged: (_) {},
                ),
              ),
              SizedBox(
                width: 300,
                child: AetherNavigationBar(
                  variant: AetherNavigationBarVariant.floating,
                  items: const [
                    AetherNavigationItem('Home', AetherIcons.home),
                    AetherNavigationItem('Tune', AetherIcons.tune),
                  ],
                  selectedIndex: 0,
                  onChanged: (_) {},
                ),
              ),
              const AetherKeySequenceInput(initialValue: ['Ctrl+S']),
              const AetherDropZone(acceptedExtensions: ['png']),
              AetherBottomSheet(
                controller: sheetC,
                trigger: (_, open) =>
                    AetherButton(label: 'Sheet', onPressed: open),
                child: const Text('Sheet body'),
              ),
              AetherFloatingBar(
                children: const [AetherIcon(AetherIcons.fitScreen, size: 18)],
              ),
              AetherSidePanel(
                open: true,
                floating: true,
                width: 180,
                child: const Text('Panel'),
              ),
            ],
          ),
        );
        if (withLab) {
          body = AetherSurfaceLab.preset(
            AetherSurfacePreset.subtle,
            pageLight: AetherPageLight(pageKey, scroll),
            child: body,
          );
        }
        return MaterialApp(
          home: AetherTheme(
            data: AetherThemeData(),
            child: AetherOverlayHost(
              child: Scaffold(
                key: pageKey,
                body: AetherDrawer(
                  controller: drawerC,
                  drawer: const Text('Drawer body'),
                  child: body,
                ),
              ),
            ),
          ),
        );
      }

      // Without AetherSurfaceLab, zero shared finish painters are inserted.
      await t.pumpWidget(harness(withLab: false));
      await t.pumpAndSettle();
      expect(_finishPainterCount(t), 0);

      // Inside AetherSurfaceLab.preset(subtle), all components switch cleanly.
      await t.pumpWidget(harness(withLab: true));
      await t.pumpAndSettle();
      final baseCount = _finishPainterCount(t);
      expect(baseCount, greaterThanOrEqualTo(18));

      // Verify overlays & hover tooltip also render cleanly inside SurfaceLab.
      menuCtrl.open();
      await t.pumpAndSettle();
      expect(_finishPainterCount(t), greaterThan(baseCount));
      menuCtrl.close();
      await t.pumpAndSettle();

      dialogCtrl.open();
      await t.pumpAndSettle();
      expect(find.text('Dialog body'), findsOneWidget);
      dialogCtrl.close();
      await t.pumpAndSettle();

      drawerCtrl.open();
      await t.pumpAndSettle();
      expect(find.text('Drawer body'), findsOneWidget);
      drawerCtrl.close();
      await t.pumpAndSettle();

      sheetCtrl.open();
      await t.pumpAndSettle();
      expect(find.text('Sheet body'), findsOneWidget);
      sheetCtrl.close();
      await t.pumpAndSettle();

      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await t.ensureVisible(find.text('Tip target'));
      await t.pumpAndSettle();
      await mouse.moveTo(t.getCenter(find.text('Tip target')));
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
      expect(find.text('Helpful tip'), findsOneWidget);
      await mouse.removePointer();
      await t.pumpAndSettle();

      // Verify scrolling with AetherPageLight repaints cleanly with no errors.
      scroll.jumpTo(120);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Surface box puts backlight between cast and finish without remounting',
    (t) async {
      var mounts = 0;
      const style = AetherBacklightStyle.solid(semanticStatus: 'Ready');
      Future<void> showBox({
        required bool lab,
        AetherBacklightStyle? backlight,
      }) async {
        await t.pumpWidget(
          MaterialApp(
            home: AetherTheme(
              data: AetherThemeData(),
              child: AetherSurfaceLab.preset(
                AetherSurfacePreset.subtle,
                enabled: lab,
                child: Center(
                  child: Builder(
                    builder: (context) => AetherSurfaceBox(
                      lab: AetherSurfaceLab.maybeOf(context),
                      fill: const Color(0xff334455),
                      borderRadius: BorderRadius.circular(12),
                      elevation: 2,
                      backlight: backlight,
                      child: _MountCounter(
                        onMount: () => mounts++,
                        child: const SizedBox(width: 120, height: 40),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(mounts, 1);
      }

      await showBox(lab: false);
      final state = t.state(find.byType(_MountCounter));
      await showBox(lab: true);
      await showBox(lab: true, backlight: style);

      final shadow = t.widget<AetherElevationShadow>(
        find.byType(AetherElevationShadow),
      );
      expect(shadow.elevation, 0);
      final cast = shadow.child! as CustomPaint;
      final light = cast.child! as AetherBacklight;
      expect(light.style, style);
      expect(light.opaqueSurface, isTrue);
      expect(light.includeSemantics, isTrue);
      // Verify the private cast painter by its output before the face is drawn.
      final canvas = TestRecordingCanvas();
      cast.painter!.paint(canvas, t.getSize(find.byType(AetherSurfaceBox)));
      expect(cast.painter!.hitTest(Offset.zero), isFalse);
      final calls = canvas.invocations.map(
        (call) => call.invocation.memberName,
      );
      expect(calls, contains(#drawPath));
      expect(calls, isNot(contains(#drawRRect)));
      final face = light.child! as CustomPaint;
      expect((face.painter! as AetherSurfaceFinishPainter).castShadow, isFalse);
      expect(face.child, isA<DecoratedBox>());

      await showBox(lab: false, backlight: style);
      final standard = t.widget<AetherElevationShadow>(
        find.byType(AetherElevationShadow),
      );
      expect(standard.elevation, 2);
      expect((standard.child! as CustomPaint).painter, isNull);
      expect(_finishPainterCount(t), 0);
      await showBox(lab: false);
      expect(t.state(find.byType(_MountCounter)), same(state));
    },
  );

  testWidgets(
    'toggling AetherSurfaceLab.enabled preserves State and menu controller',
    (t) async {
      bool labOn = false;
      int mounts = 0;
      final menuCtrl = AetherOverlayController();
      late StateSetter update;
      await t.pumpWidget(
        MaterialApp(
          home: AetherTheme(
            data: AetherThemeData(),
            child: AetherOverlayHost(
              child: StatefulBuilder(
                builder: (_, setState) {
                  update = setState;
                  return AetherSurfaceLab.preset(
                    AetherSurfacePreset.subtle,
                    enabled: labOn,
                    child: AetherSidePanel(
                      open: true,
                      floating: true,
                      child: AetherFloatingBar(
                        children: [
                          _MountCounter(
                            onMount: () => mounts++,
                            child: AetherMenu(
                              controller: menuCtrl,
                              items: const [AetherMenuItem('Action')],
                              trigger: (_, open) => AetherIconButton(
                                icon: AetherIcons.moreHoriz,
                                semanticLabel: 'More',
                                onPressed: open,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      expect(mounts, 1);
      expect(_finishPainterCount(t), 0);

      update(() => labOn = true);
      await t.pumpAndSettle();
      expect(mounts, 1);
      expect(_finishPainterCount(t), greaterThanOrEqualTo(2));

      menuCtrl.open();
      await t.pumpAndSettle();
      expect(find.text('Action'), findsOneWidget);
      menuCtrl.close();
      await t.pumpAndSettle();

      update(() => labOn = false);
      await t.pumpAndSettle();
      expect(mounts, 1);
      expect(_finishPainterCount(t), 0);

      menuCtrl.open();
      await t.pumpAndSettle();
      expect(find.text('Action'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('AetherPageLight.at returns fallback when anchor is unmounted', (
    t,
  ) async {
    final pageKey = GlobalKey();
    final scroll = ValueNotifier(0);
    addTearDown(scroll.dispose);
    final light = AetherPageLight(pageKey, scroll);
    BuildContext? captured;
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          key: pageKey,
          width: 400,
          height: 300,
          child: Builder(
            builder: (ctx) {
              captured = ctx;
              return const SizedBox.square(dimension: 40);
            },
          ),
        ),
      ),
    );
    expect(light.at(captured!, Offset.zero).dx, inInclusiveRange(-1, 1));
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(key: pageKey, width: 400, height: 300),
      ),
    );
    expect(light.at(captured!, Offset.zero), const Offset(0, 1));
  });

  testWidgets(
    'AetherSurfaceBox inherits ambient lab by default and supports inheritLab: false without subscribing',
    (t) async {
      late StateSetter update;
      var preset = AetherSurfacePreset.standard;
      var labEnabled = true;
      var mounts = 0;

      await t.pumpWidget(
        MaterialApp(
          home: AetherTheme(
            data: AetherThemeData(),
            child: StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return AetherSurfaceLab.preset(
                  preset,
                  enabled: labEnabled,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AetherSurfaceBox(
                        key: const ValueKey('inherited'),
                        borderRadius: BorderRadius.circular(12),
                        fill: const Color(0xffffffff),
                        child: _MountCounter(
                          onMount: () => mounts++,
                          child: const SizedBox(width: 80, height: 40),
                        ),
                      ),
                      AetherSurfaceBox(
                        key: const ValueKey('optedOut'),
                        inheritLab: false,
                        borderRadius: BorderRadius.circular(12),
                        fill: const Color(0xffffffff),
                        child: const SizedBox(width: 80, height: 40),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );

      int boxPainters(Key key) => t
          .widgetList<CustomPaint>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(CustomPaint),
            ),
          )
          .where((p) => p.painter is AetherSurfaceFinishPainter)
          .length;

      expect(mounts, 1);
      expect(boxPainters(const ValueKey('inherited')), 1);
      expect(boxPainters(const ValueKey('optedOut')), 0);

      // Toggling ambient lab enabled switches painters without remounting child.
      update(() => labEnabled = false);
      await t.pump();
      expect(mounts, 1);
      expect(boxPainters(const ValueKey('inherited')), 0);
      expect(boxPainters(const ValueKey('optedOut')), 0);

      update(() {
        labEnabled = true;
        preset = AetherSurfacePreset.expressive;
      });
      await t.pump();
      expect(mounts, 1);
      expect(boxPainters(const ValueKey('inherited')), 1);
      expect(boxPainters(const ValueKey('optedOut')), 0);
    },
  );

  testWidgets(
    'AetherSurfaceBox does not subscribe to ambient AetherSurfaceLab when explicit lab or inheritLab: false is used',
    (t) async {
      late StateSetter update;
      var preset = AetherSurfacePreset.subtle;
      final explicitLab = AetherSurfaceLab.preset(
        AetherSurfacePreset.standard,
        child: const SizedBox.shrink(),
      );

      var inheritedBuilds = 0;
      var optedOutBuilds = 0;
      var explicitBuilds = 0;

      final inheritedBox = _TrackingSurfaceBox(
        onBuild: () => inheritedBuilds++,
        child: const SizedBox(width: 40, height: 20),
      );
      final optedOutBox = _TrackingSurfaceBox(
        inheritLab: false,
        onBuild: () => optedOutBuilds++,
        child: const SizedBox(width: 40, height: 20),
      );
      final explicitBox = _TrackingSurfaceBox(
        lab: explicitLab,
        onBuild: () => explicitBuilds++,
        child: const SizedBox(width: 40, height: 20),
      );

      await t.pumpWidget(
        MaterialApp(
          home: AetherTheme(
            data: AetherThemeData(),
            child: StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return AetherSurfaceLab.preset(
                  preset,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [inheritedBox, optedOutBox, explicitBox],
                  ),
                );
              },
            ),
          ),
        ),
      );
      expect((inheritedBuilds, optedOutBuilds, explicitBuilds), (1, 1, 1));

      update(() => preset = AetherSurfacePreset.expressive);
      await t.pump();
      expect((inheritedBuilds, optedOutBuilds, explicitBuilds), (2, 1, 1));
    },
  );

  testWidgets(
    'disabled, unselected, dot-mode, plain, outlined, and docked controls stay flat inside AetherSurfaceLab',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: AetherTheme(
            data: AetherThemeData(),
            child: AetherOverlayHost(
              child: AetherSurfaceLab.preset(
                AetherSurfacePreset.standard,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      AetherToggleGroup(
                        key: const ValueKey('toggleGroup'),
                        items: [
                          AetherToggleItem(
                            icon: AetherIcons.formatBold,
                            semanticLabel: 'Unselected',
                            selected: false,
                            onChanged: (_) {},
                          ),
                          AetherToggleItem(
                            icon: AetherIcons.formatItalic,
                            semanticLabel: 'DisabledSelected',
                            selected: true,
                            enabled: false,
                            onChanged: (_) {},
                          ),
                        ],
                      ),
                      const AetherTag(
                        key: ValueKey('disabledTag'),
                        label: 'Disabled',
                        enabled: false,
                      ),
                      const AetherTag(
                        key: ValueKey('outlinedTag'),
                        label: 'Outlined',
                        outlined: true,
                      ),
                      const AetherBadge(key: ValueKey('dotBadge'), dot: true),
                      const AetherSplitButton(
                        key: ValueKey('disabledSplit'),
                        label: 'Disabled',
                        onPressed: null,
                        items: [AetherMenuItem('One')],
                      ),
                      AetherSplitButton(
                        key: ValueKey('outlinedSplit'),
                        label: 'Outlined',
                        variant: AetherButtonVariant.outlined,
                        onPressed: () {},
                        items: const [AetherMenuItem('One')],
                      ),
                      const AetherFab(
                        key: ValueKey('disabledFab'),
                        icon: AetherIcons.add,
                        onPressed: null,
                      ),
                      const AetherRangeSlider(
                        key: ValueKey('disabledRange'),
                        values: RangeValues(0.2, 0.8),
                        onChanged: null,
                      ),
                      AetherNavigationBar(
                        key: const ValueKey('dockedNav'),
                        variant: AetherNavigationBarVariant.docked,
                        selectedIndex: 0,
                        onChanged: (_) {},
                        items: const [
                          AetherNavigationItem('Home', AetherIcons.home),
                          AetherNavigationItem(
                            'Settings',
                            AetherIcons.settings,
                          ),
                        ],
                      ),
                      const SizedBox(
                        key: ValueKey('disabledCombo'),
                        width: 200,
                        child: AetherComboBox<String>(
                          items: ['A', 'B'],
                          value: 'A',
                          enabled: false,
                        ),
                      ),
                      const AetherExpandingMenu(
                        key: ValueKey('disabledMenu'),
                        label: 'Menu',
                        icon: AetherIcons.sort,
                        enabled: false,
                        items: [AetherMenuItem('One')],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      int finishCountIn(Key key) => t
          .widgetList<CustomPaint>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(CustomPaint),
            ),
          )
          .where((p) => p.painter is AetherSurfaceFinishPainter)
          .length;

      // ToggleGroup has 1 finish painter for its inset track, 0 for unselected/disabled cells.
      expect(finishCountIn(const ValueKey('toggleGroup')), 1);
      expect(finishCountIn(const ValueKey('disabledTag')), 0);
      expect(finishCountIn(const ValueKey('outlinedTag')), 0);
      expect(finishCountIn(const ValueKey('dotBadge')), 0);
      expect(finishCountIn(const ValueKey('disabledSplit')), 0);
      expect(finishCountIn(const ValueKey('outlinedSplit')), 0);
      expect(finishCountIn(const ValueKey('disabledFab')), 0);
      expect(finishCountIn(const ValueKey('disabledRange')), 0);
      // Docked nav bar keeps its outer bar flat (only its active pill uses lab).
      expect(
        finishCountIn(const ValueKey('dockedNav')),
        finishCountIn(const ValueKey('aether.activePill')),
      );
      expect(finishCountIn(const ValueKey('disabledCombo')), 0);
      expect(finishCountIn(const ValueKey('disabledMenu')), 0);
    },
  );
}

class _TrackingSurfaceBox extends AetherSurfaceBox {
  const _TrackingSurfaceBox({
    required this.onBuild,
    super.lab,
    super.inheritLab = true,
    super.child,
  }) : super(
         borderRadius: const BorderRadius.all(Radius.circular(8)),
         fill: const Color(0xffffffff),
       );

  final VoidCallback onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild();
    return super.build(context);
  }
}

class _MountCounter extends StatefulWidget {
  const _MountCounter({required this.onMount, required this.child});
  final VoidCallback onMount;
  final Widget child;
  @override
  State<_MountCounter> createState() => _MountCounterState();
}

class _MountCounterState extends State<_MountCounter> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
