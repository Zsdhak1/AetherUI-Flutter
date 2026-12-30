import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/src/core/motion_effects.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child, {bool tickerEnabled = true}) {
  final theme = AetherThemeData();
  return MaterialApp(
    theme: theme.toThemeData(),
    home: AetherTheme(
      data: theme,
      child: Scaffold(
        body: TickerMode(
          enabled: tickerEnabled,
          child: Center(child: child),
        ),
      ),
    ),
  );
}

void main() {
  group('AetherMotionScheduler coalesced timed and shake channels', () {
    testWidgets(
      'timed scalar, timed color, and shake share one scheduler and tick cleanly',
      (tester) async {
        final scheduler = AetherMotionScheduler();
        final scalar = AetherTimedScalar(0.0, scheduler);
        final color = AetherTimedColor(
          const Color(0xff000000),
          scheduler: scheduler,
        );
        final shake = AetherShakeController(
          style: AetherShakeStyle.standard,
          scheduler: scheduler,
        );

        scalar.animateTo(
          1.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.linear,
        );
        color.animateTo(
          const Color(0xffffffff),
          duration: const Duration(milliseconds: 200),
          curve: Curves.linear,
        );
        shake.trigger();

        expect(scheduler.activeCount, 3);
        expect(scheduler.pausedCount, 0);
        expect(scheduler.isTicking, isTrue);

        await tester.pump(const Duration(milliseconds: 100));
        expect(scalar.value, closeTo(0.5, 0.05));
        expect(color.value.r, closeTo(0.5, 0.05));
        expect(shake.isAnimating, isTrue);

        await tester.pump(const Duration(milliseconds: 300));
        expect(scalar.value, 1.0);
        expect(color.value, const Color(0xffffffff));
        expect(shake.value, 0.0);
        expect(shake.isAnimating, isFalse);
        expect(scheduler.activeCount, 0);
        expect(scheduler.pausedCount, 0);
        expect(scheduler.isTicking, isFalse);

        scalar.dispose();
        color.dispose();
        shake.dispose();
        scheduler.dispose();
      },
    );

    testWidgets(
      'scheduler.reduceMotion snaps active and paused timed/shake channels immediately',
      (tester) async {
        final scheduler = AetherMotionScheduler();
        final scalar = AetherTimedScalar(0.0, scheduler)
          ..animateTo(
            1.0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.linear,
          );
        final color =
            AetherTimedColor(const Color(0xff112233), scheduler: scheduler)
              ..animateTo(
                const Color(0xff445566),
                duration: const Duration(milliseconds: 200),
                curve: Curves.linear,
              );
        final shake = AetherShakeController(scheduler: scheduler)..trigger();

        await tester.pump(const Duration(milliseconds: 50));
        color.tickerEnabled = false;
        expect(scheduler.activeCount, 2);
        expect(scheduler.pausedCount, 1);

        scheduler.reduceMotion = true;
        expect(scalar.value, 1.0);
        expect(color.value, const Color(0xff445566));
        expect(shake.value, 0.0);
        expect(scalar.isAnimating, isFalse);
        expect(color.isAnimating, isFalse);
        expect(shake.isAnimating, isFalse);
        expect(scheduler.activeCount, 0);
        expect(scheduler.pausedCount, 0);
        expect(scheduler.isTicking, isFalse);

        scalar.dispose();
        color.dispose();
        shake.dispose();
        scheduler.dispose();
      },
    );
  });

  group('tickerEnabled pause/resume and reduceMotion precedence', () {
    testWidgets(
      'AetherSpringController pauses and resumes cleanly across tickerEnabled toggles',
      (tester) async {
        final scheduler = AetherMotionScheduler();
        final spring = AetherSpringController(
          scheduler: scheduler,
          spec: AetherSpringSpec.withStiffnessAndDampingRatio(
            stiffness: 120,
            dampingRatio: 0.7,
          ),
        )..animateTo(1.0);

        await tester.pump(const Duration(milliseconds: 40));
        final midValue = spring.value;
        expect(midValue, greaterThan(0.0));
        expect(midValue, lessThan(1.0));
        expect(scheduler.activeCount, 1);
        expect(scheduler.isTicking, isTrue);

        spring.tickerEnabled = false;
        expect(scheduler.activeCount, 0);
        expect(scheduler.pausedCount, 1);
        expect(scheduler.isTicking, isFalse);

        await tester.pump(const Duration(seconds: 2));
        expect(spring.value, midValue);
        expect(spring.target, 1.0);

        // Retargeting while tickerEnabled is false keeps it paused without ticking.
        spring.animateTo(2.0);
        expect(spring.target, 2.0);
        expect(scheduler.activeCount, 0);
        expect(scheduler.pausedCount, 1);
        expect(scheduler.isTicking, isFalse);

        spring.tickerEnabled = true;
        expect(scheduler.activeCount, 1);
        expect(scheduler.pausedCount, 0);
        expect(scheduler.isTicking, isTrue);

        await tester.pump(const Duration(seconds: 5));
        expect(spring.value, 2.0);
        expect(scheduler.activeCount, 0);
        expect(scheduler.isTicking, isFalse);

        // Manual pause is respected even when tickerEnabled flips true.
        spring.animateTo(0.0);
        await tester.pump(const Duration(milliseconds: 30));
        spring.pause();
        spring.tickerEnabled = false;
        spring.tickerEnabled = true;
        expect(scheduler.activeCount, 0);
        expect(scheduler.pausedCount, 1);
        expect(scheduler.isTicking, isFalse);

        // reduceMotion snaps immediately even while tickerEnabled is false.
        spring.tickerEnabled = false;
        spring.reduceMotion = true;
        expect(spring.value, 0.0);
        expect(scheduler.activeCount, 0);
        expect(scheduler.pausedCount, 0);

        spring.dispose();
        scheduler.dispose();
      },
    );

    testWidgets(
      'AetherTimedScalar preserves progress across tickerEnabled pause/resume and snaps on reduceMotion',
      (tester) async {
        final scheduler = AetherMotionScheduler();
        final scalar = AetherTimedScalar(0.0, scheduler)
          ..animateTo(
            1.0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.linear,
          );

        await tester.pump(const Duration(milliseconds: 100));
        final pausedValue = scalar.value;
        expect(pausedValue, closeTo(0.5, 0.05));

        scalar.tickerEnabled = false;
        expect(scheduler.activeCount, 0);
        expect(scheduler.pausedCount, 1);
        expect(scheduler.isTicking, isFalse);

        await tester.pump(const Duration(seconds: 2));
        expect(scalar.value, pausedValue);

        scalar.tickerEnabled = true;
        expect(scheduler.activeCount, 1);
        expect(scheduler.pausedCount, 0);
        expect(scheduler.isTicking, isTrue);

        await tester.pump(const Duration(milliseconds: 50));
        expect(scalar.value, closeTo(0.75, 0.06));
        expect(scalar.isAnimating, isTrue);

        await tester.pump(const Duration(milliseconds: 80));
        expect(scalar.value, 1.0);
        expect(scalar.isAnimating, isFalse);
        expect(scheduler.activeCount, 0);
        expect(scheduler.isTicking, isFalse);

        // reduceMotion snaps immediately even when tickerEnabled is false.
        scalar.tickerEnabled = false;
        scalar.animateTo(0.25, duration: const Duration(milliseconds: 200));
        expect(scheduler.activeCount, 0);
        expect(scheduler.pausedCount, 1);
        scalar.reduceMotion = true;
        expect(scalar.value, 0.25);
        expect(scheduler.pausedCount, 0);

        scalar.dispose();
        scheduler.dispose();
      },
    );

    testWidgets(
      'AetherTimedColor preserves progress across tickerEnabled pause/resume and snaps on reduceMotion',
      (tester) async {
        final scheduler = AetherMotionScheduler();
        final color =
            AetherTimedColor(const Color(0xff000000), scheduler: scheduler)
              ..animateTo(
                const Color(0xffffffff),
                duration: const Duration(milliseconds: 200),
                curve: Curves.linear,
              );

        await tester.pump(const Duration(milliseconds: 100));
        final pausedColor = color.value;
        expect(pausedColor.r, closeTo(0.5, 0.05));

        color.tickerEnabled = false;
        expect(scheduler.activeCount, 0);
        expect(scheduler.pausedCount, 1);
        expect(scheduler.isTicking, isFalse);

        await tester.pump(const Duration(seconds: 2));
        expect(color.value, pausedColor);

        color.tickerEnabled = true;
        expect(scheduler.activeCount, 1);
        expect(scheduler.isTicking, isTrue);

        await tester.pump(const Duration(milliseconds: 120));
        expect(color.value, const Color(0xffffffff));
        expect(scheduler.activeCount, 0);
        expect(scheduler.isTicking, isFalse);

        // reduceMotion snaps immediately even when tickerEnabled is false.
        color.tickerEnabled = false;
        color.animateTo(
          const Color(0xff123456),
          duration: const Duration(milliseconds: 200),
        );
        expect(scheduler.pausedCount, 1);
        color.reduceMotion = true;
        expect(color.value, const Color(0xff123456));
        expect(scheduler.pausedCount, 0);

        color.dispose();
        scheduler.dispose();
      },
    );

    testWidgets(
      'AetherShakeController pauses and resumes cleanly across tickerEnabled toggles',
      (tester) async {
        final scheduler = AetherMotionScheduler();
        final shake = AetherShakeController(
          style: AetherShakeStyle.standard,
          scheduler: scheduler,
        )..trigger();

        await tester.pump(const Duration(milliseconds: 50));
        final midOffset = shake.value;
        expect(midOffset, isNot(0.0));
        expect(scheduler.activeCount, 1);
        expect(scheduler.isTicking, isTrue);

        shake.tickerEnabled = false;
        expect(scheduler.activeCount, 0);
        expect(scheduler.pausedCount, 1);
        expect(scheduler.isTicking, isFalse);

        await tester.pump(const Duration(seconds: 2));
        expect(shake.value, midOffset);

        shake.tickerEnabled = true;
        expect(scheduler.activeCount, 1);
        expect(scheduler.isTicking, isTrue);

        await tester.pump(const Duration(milliseconds: 300));
        expect(shake.value, 0.0);
        expect(shake.isAnimating, isFalse);
        expect(scheduler.activeCount, 0);
        expect(scheduler.isTicking, isFalse);

        // reduceMotion snaps immediately even when tickerEnabled is false.
        shake.tickerEnabled = false;
        shake.trigger();
        expect(scheduler.activeCount, 0);
        expect(scheduler.pausedCount, 1);
        shake.reduceMotion = true;
        expect(shake.value, 0.0);
        expect(scheduler.pausedCount, 0);

        shake.dispose();
        scheduler.dispose();
      },
    );
  });

  group('TickerMode(enabled: false) widget integration', () {
    testWidgets(
      'disabling TickerMode stops shared scheduler for animating controls and resumes cleanly',
      (tester) async {
        var checked = false;
        var switched = false;
        var sliderValue = 0.2;
        var tickerEnabled = true;
        final textController = AetherTextFieldController();
        final dropKey = GlobalKey<AetherDropZoneState>();
        final keySeqKey = GlobalKey<AetherKeySequenceInputState>();
        final dateKey = GlobalKey<AetherDateTimePickerState>();
        addTearDown(textController.dispose);

        Widget buildHarness() => _app(
          tickerEnabled: tickerEnabled,
          SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                AetherCheckBox(
                  value: checked,
                  onChanged: (v) => checked = v ?? false,
                  label: 'Check',
                ),
                AetherSwitch(
                  value: switched,
                  onChanged: (v) => switched = v,
                  label: 'Switch',
                ),
                SizedBox(
                  width: 240,
                  child: AetherSlider(
                    value: sliderValue,
                    onChanged: (v) => sliderValue = v,
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: AetherTextField(controller: textController),
                ),
                SizedBox(
                  width: 240,
                  child: AetherDateTimePicker(
                    key: dateKey,
                    value: DateTime(2026, 6, 15, 10, 30),
                    onChanged: (_) {},
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: AetherKeySequenceInput(key: keySeqKey),
                ),
                SizedBox(
                  width: 240,
                  child: AetherDropZone(key: dropKey, dragOver: checked),
                ),
              ],
            ),
          ),
        );

        await tester.pumpWidget(buildHarness());
        await tester.pumpAndSettle();
        expect(AetherMotionScheduler.shared.activeCount, 0);
        expect(AetherMotionScheduler.shared.isTicking, isFalse);

        // Trigger simultaneous spring, timed, and shake motion across controls.
        checked = true;
        switched = true;
        sliderValue = 0.85;
        await tester.pumpWidget(buildHarness());
        textController.shake();
        dropKey.currentState!.shake();
        keySeqKey.currentState!.shake();
        dateKey.currentState!.shake();
        await tester.pump(const Duration(milliseconds: 24));

        expect(AetherMotionScheduler.shared.activeCount, greaterThan(0));
        expect(AetherMotionScheduler.shared.isTicking, isTrue);

        // Disable TickerMode: every registered spring, timed, and shake channel pauses.
        tickerEnabled = false;
        await tester.pumpWidget(buildHarness());
        expect(AetherMotionScheduler.shared.activeCount, 0);
        expect(AetherMotionScheduler.shared.isTicking, isFalse);

        await tester.pump(const Duration(seconds: 1));
        expect(AetherMotionScheduler.shared.activeCount, 0);
        expect(AetherMotionScheduler.shared.isTicking, isFalse);

        // Re-enable TickerMode: animations resume and settle cleanly.
        tickerEnabled = true;
        await tester.pumpWidget(buildHarness());
        expect(AetherMotionScheduler.shared.activeCount, greaterThan(0));
        expect(AetherMotionScheduler.shared.isTicking, isTrue);

        await tester.pumpAndSettle();
        expect(AetherMotionScheduler.shared.activeCount, 0);
        expect(AetherMotionScheduler.shared.pausedCount, 0);
        expect(AetherMotionScheduler.shared.isTicking, isFalse);
      },
    );
  });

  group('AetherBadge viewport activity and repaint isolation', () {
    testWidgets(
      'pulsing AetherBadge isolates repaints, pauses offscreen, and resumes onscreen',
      (tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        var parentPaints = 0;
        final theme = AetherThemeData();
        await tester.pumpWidget(
          MaterialApp(
            theme: theme.toThemeData(),
            home: AetherTheme(
              data: theme,
              child: Scaffold(
                body: SizedBox(
                  width: 300,
                  height: 200,
                  child: SingleChildScrollView(
                    controller: scrollController,
                    child: Column(
                      children: [
                        CustomPaint(
                          painter: _CountingPainter(() => parentPaints++),
                          child: const SizedBox(
                            width: 200,
                            height: 80,
                            child: Center(
                              child: AetherBadge(
                                dot: true,
                                pulse: true,
                                tone: AetherTone.danger,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 1200),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        // Visible pulsing badge has AetherViewportActivity backed by RenderRepaintBoundary.
        final activityFinder = find.descendant(
          of: find.byType(AetherBadge),
          matching: find.byType(AetherViewportActivity),
        );
        expect(activityFinder, findsOneWidget);
        expect(
          tester.renderObject(activityFinder),
          isA<RenderRepaintBoundary>(),
        );

        await tester.pump(const Duration(milliseconds: 50));
        final paintsAfterSettle = parentPaints;

        // Pumping pulse frames while visible must not repaint ancestor CustomPaint.
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(parentPaints, paintsAfterSettle);
        expect(tester.binding.transientCallbackCount, greaterThan(0));

        // Scroll pulsing badge completely offscreen -> pulse pauses, zero active tickers.
        scrollController.jumpTo(900);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.binding.transientCallbackCount, 0);

        // Scroll badge back onscreen -> pulse resumes.
        scrollController.jumpTo(0);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.binding.transientCallbackCount, greaterThan(0));
      },
    );
  });
}

class _CountingPainter extends CustomPainter {
  _CountingPainter(this.onPaint);
  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) {
    onPaint();
  }

  @override
  bool shouldRepaint(_CountingPainter oldDelegate) => false;
}
