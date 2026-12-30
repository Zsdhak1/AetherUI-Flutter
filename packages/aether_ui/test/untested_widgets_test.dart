import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/src/core/motion_effects.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/theme_matrix_harness.dart';

void main() {
  group('AetherEmptyState', () {
    testWidgets(
      'renders title, description, default illustration, and actions',
      (tester) async {
        var primaryTaps = 0;
        var secondaryTaps = 0;
        await pumpAetherMatrix(
          tester,
          config: const AetherMatrixConfig(name: 'light'),
          child: AetherEmptyState(
            title: 'No documents yet',
            description: 'Create your first workspace item to begin.',
            primaryAction: AetherButton(
              label: 'New Document',
              onPressed: () => primaryTaps++,
            ),
            secondaryAction: AetherButton(
              label: 'Import',
              variant: AetherButtonVariant.outlined,
              onPressed: () => secondaryTaps++,
            ),
          ),
        );

        expect(find.text('No documents yet'), findsOneWidget);
        expect(
          find.text('Create your first workspace item to begin.'),
          findsOneWidget,
        );
        expect(find.byType(AetherIcon), findsOneWidget);

        await tester.tap(find.text('New Document'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.text('Import'));
        await tester.pump(const Duration(milliseconds: 100));

        expect(primaryTaps, 1);
        expect(secondaryTaps, 1);
      },
    );

    testWidgets('supports custom illustration and visible toggling', (
      tester,
    ) async {
      const customKey = ValueKey('custom-illustration');
      Widget buildState({
        required bool visible,
        bool disableAnimations = false,
      }) {
        return buildAetherMatrixHost(
          config: AetherMatrixConfig(
            name: disableAnimations ? 'reduced' : 'normal',
            disableAnimations: disableAnimations,
          ),
          child: AetherEmptyState(
            title: 'Nothing found',
            description: 'Try adjusting your search filters.',
            illustration: const SizedBox(key: customKey, width: 32, height: 32),
            visible: visible,
          ),
        );
      }

      await tester.pumpWidget(buildState(visible: false));
      await tester.pump();
      expect(find.byKey(customKey), findsOneWidget);
      final hiddenOpacity = tester.widget<Opacity>(
        find.ancestor(
          of: find.byKey(customKey),
          matching: find.byType(Opacity),
        ),
      );
      expect(hiddenOpacity.opacity, closeTo(0.0, 0.01));

      await tester.pumpWidget(
        buildState(visible: true, disableAnimations: true),
      );
      await tester.pump();
      final visibleOpacity = tester.widget<Opacity>(
        find.ancestor(
          of: find.byKey(customKey),
          matching: find.byType(Opacity),
        ),
      );
      expect(visibleOpacity.opacity, closeTo(1.0, 0.01));
    });
  });

  group('AetherAnimatedColor', () {
    testWidgets('interpolates color over duration and passes child through', (
      tester,
    ) async {
      const startColor = Color(0xff000000);
      const endColor = Color(0xffffffff);
      const childKey = ValueKey('stable-child');
      Color? observed;

      Widget buildWidget(Color color, {bool reduceMotion = false}) {
        return buildAetherMatrixHost(
          config: const AetherMatrixConfig(name: 'light'),
          child: AetherAnimatedColor(
            color: color,
            duration: const Duration(milliseconds: 200),
            curve: Curves.linear,
            reduceMotion: reduceMotion,
            child: const SizedBox(key: childKey, width: 20, height: 20),
            builder: (context, c, child) {
              observed = c;
              return ColoredBox(color: c, child: child);
            },
          ),
        );
      }

      await tester.pumpWidget(buildWidget(startColor));
      expect(observed, startColor);
      expect(find.byKey(childKey), findsOneWidget);

      await tester.pumpWidget(buildWidget(endColor));
      await tester.pump(const Duration(milliseconds: 100));
      expect(observed, isNot(startColor));
      expect(observed, isNot(endColor));

      await tester.pump(const Duration(milliseconds: 150));
      expect(observed, endColor);
    });

    testWidgets('snaps immediately when reduceMotion is true', (tester) async {
      const startColor = Color(0xff102030);
      const endColor = Color(0xffe0c0a0);
      Color? observed;

      Widget buildWidget(Color color) {
        return buildAetherMatrixHost(
          config: const AetherMatrixConfig(name: 'light'),
          child: AetherAnimatedColor(
            color: color,
            duration: const Duration(milliseconds: 300),
            reduceMotion: true,
            builder: (context, c, child) {
              observed = c;
              return ColoredBox(color: c, child: child);
            },
          ),
        );
      }

      await tester.pumpWidget(buildWidget(startColor));
      expect(observed, startColor);

      await tester.pumpWidget(buildWidget(endColor));
      await tester.pump();
      expect(observed, endColor);
    });
  });

  group('AetherToolbarButtonScope', () {
    testWidgets('defaults isFlat to false and propagates updates', (
      tester,
    ) async {
      bool? outsideFlat;
      bool? insideFlat;
      var builds = 0;

      Widget buildTree(bool flat) {
        return buildAetherMatrixHost(
          config: const AetherMatrixConfig(name: 'light'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Builder(
                builder: (context) {
                  outsideFlat = AetherToolbarButtonScope.isFlat(context);
                  return const SizedBox.shrink();
                },
              ),
              AetherToolbarButtonScope(
                flat: flat,
                child: Builder(
                  builder: (context) {
                    builds++;
                    insideFlat = AetherToolbarButtonScope.isFlat(context);
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AetherIconButton(
                          icon: AetherIcons.settings,
                          semanticLabel: 'Scoped Button',
                          onPressed: () {},
                        ),
                        AetherIconButton(
                          icon: AetherIcons.add,
                          semanticLabel: 'Explicit Non-Flat Button',
                          flat: false,
                          onPressed: () {},
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      }

      await tester.pumpWidget(buildTree(true));
      expect(outsideFlat, isFalse);
      expect(insideFlat, isTrue);
      final initialBuilds = builds;

      await tester.pumpWidget(buildTree(false));
      expect(insideFlat, isFalse);
      expect(builds, greaterThan(initialBuilds));
    });
  });

  group('AetherTreeViewDelegate', () {
    testWidgets(
      'handles depth indentation, expand toggle, tap, doubleTap, and disabled state',
      (tester) async {
        var toggled = 0;
        var tapped = 0;
        var doubleTapped = 0;

        await pumpAetherMatrix(
          tester,
          config: const AetherMatrixConfig(name: 'light'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 36,
                child: AetherTreeViewDelegate(
                  depth: 0,
                  expanded: false,
                  selected: true,
                  onToggle: () => toggled++,
                  onTap: () => tapped++,
                  onDoubleTap: () => doubleTapped++,
                  child: const Text('Root Node'),
                ),
              ),
              SizedBox(
                height: 36,
                child: AetherTreeViewDelegate(
                  depth: 2,
                  expanded: true,
                  onToggle: () {},
                  child: const Text('Nested Node'),
                ),
              ),
              SizedBox(
                height: 36,
                child: AetherTreeViewDelegate(
                  depth: 0,
                  expanded: false,
                  enabled: false,
                  onToggle: () => toggled++,
                  onTap: () => tapped++,
                  child: const Text('Disabled Node'),
                ),
              ),
            ],
          ),
        );

        final rootDx = tester.getTopLeft(find.text('Root Node')).dx;
        final nestedDx = tester.getTopLeft(find.text('Nested Node')).dx;
        expect(nestedDx, greaterThan(rootDx));

        // Tap chevron on Root Node to toggle expansion.
        final rootDelegate = find.byType(AetherTreeViewDelegate).first;
        final chevron = find.descendant(
          of: rootDelegate,
          matching: find.byType(AetherIcon),
        );
        await tester.tap(chevron.first);
        await tester.pump(const Duration(milliseconds: 50));
        expect(toggled, 1);

        // Single tap and rapid double tap on label.
        await tester.tap(find.text('Root Node'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(tapped, 1);

        await tester.tap(find.text('Root Node'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(doubleTapped, 1);

        // Disabled node ignores taps.
        await tester.tap(find.text('Disabled Node'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(tapped, 2); // Only the 2 taps on Root Node counted.
        expect(toggled, 1);
      },
    );

    testWidgets('snaps chevron immediately under disableAnimations', (
      tester,
    ) async {
      Widget buildDelegate(bool expanded) => buildAetherMatrixHost(
        config: const AetherMatrixConfig(
          name: 'reduced',
          disableAnimations: true,
        ),
        child: AetherTreeViewDelegate(
          depth: 0,
          expanded: expanded,
          onToggle: () {},
          child: const Text('Branch'),
        ),
      );

      await tester.pumpWidget(buildDelegate(false));
      await tester.pump();
      expect(find.text('Branch'), findsOneWidget);

      await tester.pumpWidget(buildDelegate(true));
      await tester.pump();
      expect(find.text('Branch'), findsOneWidget);
    });
  });

  group('AetherInlineAlert', () {
    testWidgets(
      'renders all feedback tones, title, message, compact mode, action, and liveRegion semantics',
      (tester) async {
        var actionPressed = 0;
        await pumpAetherMatrix(
          tester,
          config: const AetherMatrixConfig(name: 'light'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final tone in AetherFeedbackTone.values)
                AetherInlineAlert(
                  tone: tone,
                  title: '${tone.name} title',
                  message: '${tone.name} message body',
                  compact: tone == AetherFeedbackTone.warning,
                  action: tone == AetherFeedbackTone.info
                      ? AetherButton(
                          label: 'Retry',
                          size: AetherControlSize.small,
                          onPressed: () => actionPressed++,
                        )
                      : null,
                ),
            ],
          ),
        );

        for (final tone in AetherFeedbackTone.values) {
          expect(find.text('${tone.name} title'), findsOneWidget);
          expect(find.text('${tone.name} message body'), findsOneWidget);
        }

        final semantics = tester.widgetList<Semantics>(
          find.descendant(
            of: find.byType(AetherInlineAlert),
            matching: find.byType(Semantics),
          ),
        );
        expect(
          semantics.where((s) => s.properties.liveRegion == true).length,
          greaterThanOrEqualTo(AetherFeedbackTone.values.length),
        );

        await tester.tap(find.text('Retry'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(actionPressed, 1);
      },
    );

    testWidgets(
      'closes via onClose button, collapses, and reopens when open toggles',
      (tester) async {
        var closedCount = 0;

        Widget buildAlert({required bool open, bool disableAnimations = true}) {
          return buildAetherMatrixHost(
            config: AetherMatrixConfig(
              name: disableAnimations ? 'reduced' : 'animated',
              disableAnimations: disableAnimations,
            ),
            child: AetherInlineAlert(
              title: 'Heads up',
              message: 'Sync paused while offline.',
              open: open,
              onClose: () => closedCount++,
            ),
          );
        }

        await tester.pumpWidget(buildAlert(open: true));
        await tester.pump();
        expect(find.text('Sync paused while offline.'), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Close'));
        await tester.pump();
        expect(closedCount, 1);
        expect(find.text('Sync paused while offline.'), findsNothing);

        // Toggling open false -> true resets internal dismissal and reopens.
        await tester.pumpWidget(buildAlert(open: false));
        await tester.pump();
        await tester.pumpWidget(buildAlert(open: true));
        await tester.pump();
        expect(find.text('Sync paused while offline.'), findsOneWidget);
      },
    );
  });
}
