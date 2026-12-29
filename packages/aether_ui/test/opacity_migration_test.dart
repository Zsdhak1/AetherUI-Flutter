import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/src/motion/opacity_animation.dart';
import 'package:aether_ui/surface_lab.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) {
  final data = AetherThemeData();
  return MaterialApp(
    theme: data.toThemeData(),
    builder: (_, home) => AetherTheme(
      data: data,
      child: AetherOverlayHost(child: home!),
    ),
    home: Scaffold(body: child),
  );
}

class _BuildCounter extends StatelessWidget {
  const _BuildCounter({required this.onBuild, required this.child});
  final VoidCallback onBuild;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    onBuild();
    return child;
  }
}

void main() {
  test(
    'ListenableOpacityAnimation clamps, handles NaN, and forwards listeners',
    () {
      final spring = AetherSpringController(value: -0.5);
      final anim = spring.opacityAnimation((v) => v * 2.0);
      var ticks = 0;
      void onTick() => ticks++;
      anim.addListener(onTick);

      expect(anim.value, 0.0);
      expect(anim.status, AnimationStatus.dismissed);

      spring.snapTo(0.25);
      expect(anim.value, closeTo(0.5, 0.001));
      expect(anim.status, AnimationStatus.forward);
      expect(ticks, 1);

      spring.snapTo(0.9);
      expect(anim.value, 1.0);
      expect(anim.status, AnimationStatus.completed);
      expect(ticks, 2);

      anim.removeListener(onTick);
      spring.snapTo(0.1);
      expect(ticks, 2);

      final nanAnim = ListenableOpacityAnimation(spring, () => double.nan);
      expect(nanAnim.value, 0.0);

      spring.dispose();
    },
  );

  testWidgets(
    'AetherBadge animates via FadeTransition with RepaintBoundary and zero bare Opacity',
    (t) async {
      late StateSetter update;
      var count = 0;
      await t.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return Center(child: AetherBadge(count: count));
            },
          ),
        ),
      );
      expect(find.byType(AetherSurfaceBox), findsNothing);

      update(() => count = 3);
      await t.pump();
      await t.pump(const Duration(milliseconds: 24));

      final fade = find.descendant(
        of: find.byType(AetherBadge),
        matching: find.byType(FadeTransition),
      );
      expect(fade, findsOneWidget);
      final opacityAnim = t.widget<FadeTransition>(fade).opacity;
      expect(opacityAnim.value, inExclusiveRange(0.0, 1.0));
      expect(
        find.descendant(of: fade, matching: find.byType(RepaintBoundary)),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: find.byType(AetherBadge),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );

      // Rebuilding AetherBadge reuses the cached Animation instance (no listener churn).
      update(() => count = 4);
      await t.pump();
      expect(
        identical(t.widget<FadeTransition>(fade).opacity, opacityAnim),
        isTrue,
      );

      await t.pumpAndSettle();
      expect(t.widget<FadeTransition>(fade).opacity.value, closeTo(1.0, 0.001));
    },
  );

  testWidgets(
    'AetherDrawer animates FadeTransition without rebuilding static drawer child on spring ticks',
    (t) async {
      final controller = AetherOverlayController();
      var builds = 0;
      final drawerChild = _BuildCounter(
        onBuild: () => builds++,
        child: const Text('DrawerBody'),
      );
      await t.pumpWidget(
        _wrap(
          AetherDrawer(
            controller: controller,
            drawer: drawerChild,
            child: const SizedBox.expand(),
          ),
        ),
      );

      controller.open();
      await t.pump();
      final buildsAtOpen = builds;
      expect(buildsAtOpen, greaterThan(0));

      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(builds, buildsAtOpen);

      final fade = find.ancestor(
        of: find.text('DrawerBody'),
        matching: find.byType(FadeTransition),
      );
      expect(fade, findsWidgets);
      expect(
        t.widget<FadeTransition>(fade.first).opacity.value,
        greaterThan(0.0),
      );
      expect(
        find.ancestor(
          of: find.text('DrawerBody'),
          matching: find.byType(RepaintBoundary),
        ),
        findsWidgets,
      );

      await t.pumpAndSettle();
      expect(
        t.widget<FadeTransition>(fade.first).opacity.value,
        closeTo(1.0, 0.001),
      );
      expect(builds, buildsAtOpen);
    },
  );

  testWidgets(
    'AetherSidePanel floating transition drives FadeTransition without rebuilding static child',
    (t) async {
      late StateSetter update;
      var open = false;
      var builds = 0;
      final panelChild = _BuildCounter(
        onBuild: () => builds++,
        child: const Center(child: Text('SidePanelBody')),
      );
      await t.pumpWidget(
        _wrap(
          SizedBox(
            width: 800,
            height: 400,
            child: StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return Align(
                  alignment: Alignment.centerRight,
                  child: AetherSidePanel(
                    open: open,
                    floating: true,
                    width: 240,
                    child: panelChild,
                  ),
                );
              },
            ),
          ),
        ),
      );

      update(() => open = true);
      await t.pump();
      final buildsAtOpen = builds;
      expect(buildsAtOpen, 1);

      await t.pump(const Duration(milliseconds: 16));
      final fade = find.descendant(
        of: find.byType(AetherSidePanel),
        matching: find.byType(FadeTransition),
      );
      expect(fade, findsOneWidget);
      expect(
        t.widget<FadeTransition>(fade).opacity.value,
        inExclusiveRange(0.0, 1.0),
      );

      await t.pumpAndSettle();
      expect(t.widget<FadeTransition>(fade).opacity.value, closeTo(1.0, 0.001));
      expect(builds, buildsAtOpen);
    },
  );

  testWidgets(
    'AetherCarousel updates FadeTransition opacity on scroll without rebuilding slide children',
    (t) async {
      final pages = PageController(viewportFraction: 0.8);
      addTearDown(pages.dispose);
      final slideBuilds = [0, 0, 0];
      final slides = [
        for (var i = 0; i < 3; i++)
          _BuildCounter(
            onBuild: () => slideBuilds[i]++,
            child: ColoredBox(
              color: Colors.blue,
              child: Center(child: Text('Slide $i')),
            ),
          ),
      ];
      await t.pumpWidget(
        _wrap(
          SizedBox(
            width: 600,
            height: 260,
            child: AetherCarousel(controller: pages, children: slides),
          ),
        ),
      );
      await t.pumpAndSettle();

      final initialBuilds = List<int>.from(slideBuilds);
      final slide0Fade = find.ancestor(
        of: find.text('Slide 0'),
        matching: find.byType(FadeTransition),
      );
      final slide1Fade = find.ancestor(
        of: find.text('Slide 1'),
        matching: find.byType(FadeTransition),
      );
      final slide0Anim = t.widget<FadeTransition>(slide0Fade.first).opacity;
      expect(slide0Anim.value, closeTo(1.0, 0.01));
      expect(
        t.widget<FadeTransition>(slide1Fade.first).opacity.value,
        closeTo(0.74, 0.01),
      );

      // Jump mid-way between slide 0 and slide 1 (does not trigger onPageChanged).
      pages.jumpTo(pages.position.viewportDimension * 0.4);
      await t.pump();

      expect(
        identical(
          t.widget<FadeTransition>(slide0Fade.first).opacity,
          slide0Anim,
        ),
        isTrue,
      );
      expect(
        t.widget<FadeTransition>(slide0Fade.first).opacity.value,
        inExclusiveRange(0.74, 1.0),
      );
      expect(
        t.widget<FadeTransition>(slide1Fade.first).opacity.value,
        inExclusiveRange(0.74, 1.0),
      );
      expect(slideBuilds[0], initialBuilds[0]);
      expect(slideBuilds[1], initialBuilds[1]);
      expect(
        find.ancestor(of: find.text('Slide 0'), matching: find.byType(Opacity)),
        findsNothing,
      );
      expect(
        find.ancestor(of: find.text('Slide 1'), matching: find.byType(Opacity)),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AetherEmptyState animates via FadeTransition without rebuilding child subtree',
    (t) async {
      late StateSetter update;
      var visible = false;
      var builds = 0;
      final illustration = _BuildCounter(
        onBuild: () => builds++,
        child: const SizedBox.square(dimension: 24),
      );
      await t.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return AetherEmptyState(
                title: 'Empty',
                description: 'Nothing here yet',
                illustration: illustration,
                visible: visible,
              );
            },
          ),
        ),
      );
      final fade = find.descendant(
        of: find.byType(AetherEmptyState),
        matching: find.byType(FadeTransition),
      );
      expect(t.widget<FadeTransition>(fade).opacity.value, closeTo(0.0, 0.001));

      update(() => visible = true);
      await t.pump();
      final buildsAfterToggle = builds;

      await t.pump(const Duration(milliseconds: 32));
      expect(
        t.widget<FadeTransition>(fade).opacity.value,
        inExclusiveRange(0.0, 1.0),
      );
      await t.pumpAndSettle();
      expect(t.widget<FadeTransition>(fade).opacity.value, closeTo(1.0, 0.001));
      expect(builds, buildsAfterToggle);
    },
  );

  testWidgets(
    'AetherKeySequenceInput recording pulse uses direct color alpha with no bare Opacity',
    (t) async {
      await t.pumpWidget(_wrap(const Center(child: AetherKeySequenceInput())));
      await t.tap(find.byType(AetherKeySequenceInput));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));

      expect(find.text('Recording...'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AetherKeySequenceInput),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Disabled AetherNavigationRail preserves Opacity(0.45) dimming on active pill',
    (t) async {
      Widget buildRail({required bool enabled}) => _wrap(
        SizedBox(
          width: 240,
          height: 400,
          child: AetherNavigationRail(
            items: const [
              AetherNavigationItem('Home', AetherIconName.home),
              AetherNavigationItem('Settings', AetherIconName.settings),
            ],
            selectedIndex: 0,
            onChanged: (_) {},
            enabled: enabled,
          ),
        ),
      );

      await t.pumpWidget(buildRail(enabled: true));
      await t.pumpAndSettle();
      final enabledOpacity = t.widget<Opacity>(
        find
            .ancestor(
              of: find.byKey(const ValueKey('aether.activePill')),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(enabledOpacity.opacity, 1.0);

      await t.pumpWidget(buildRail(enabled: false));
      await t.pumpAndSettle();
      final disabledOpacity = t.widget<Opacity>(
        find
            .ancestor(
              of: find.byKey(const ValueKey('aether.activePill')),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(disabledOpacity.opacity, closeTo(0.45, 0.001));
    },
  );
}
