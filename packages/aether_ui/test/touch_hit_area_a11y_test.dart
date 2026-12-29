import 'dart:ui' show Tristate;

import 'package:aether_ui/aether_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child, {AetherDensity density = AetherDensity.compact}) {
  final data = AetherThemeData(
    brightness: Brightness.light,
    density: density,
    reduceMotion: true,
  );
  return MaterialApp(
    theme: data.toThemeData(),
    builder: (context, inner) => AetherTheme(
      data: data,
      child: AetherOverlayHost(child: inner!),
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

Rect _globalSemanticRect(SemanticsNode node) {
  var rect = node.rect;
  SemanticsNode? cur = node;
  while (cur != null) {
    final t = cur.transform;
    if (t != null) {
      rect = MatrixUtils.transformRect(t, rect);
    }
    cur = cur.parent;
  }
  return rect;
}

void main() {
  testWidgets(
    'AetherTouchHitArea enforces 24x24 minimum floor across all densities',
    (tester) async {
      for (final density in AetherDensity.values) {
        final handle = tester.ensureSemantics();
        var taps = 0;
        await tester.pumpWidget(
          _host(
            AetherTouchHitArea(
              minHitSize: 12,
              onTap: () => taps++,
              child: Semantics(
                button: true,
                label: 'Compact target',
                child: const SizedBox.square(dimension: 14),
              ),
            ),
            density: density,
          ),
        );
        await tester.pump();

        final area = find.byType(AetherTouchHitArea);
        expect(tester.getSize(area), const Size.square(14));
        final center = tester.getCenter(area);

        // 11px from center in all 4 directions is inside the 24x24 floor.
        for (final delta in const [
          Offset(11, 0),
          Offset(-11, 0),
          Offset(0, 11),
          Offset(0, -11),
        ]) {
          await tester.tapAt(center + delta);
          await tester.pump();
        }
        expect(taps, 4, reason: 'Failed 24x24 floor hit test in $density');

        // Semantic bounds must be >= 24x24.
        final semNode = tester.getSemantics(
          find.bySemanticsLabel('Compact target'),
        );
        expect(semNode.rect.width, greaterThanOrEqualTo(24.0));
        expect(semNode.rect.height, greaterThanOrEqualTo(24.0));

        handle.dispose();
      }
    },
  );

  testWidgets(
    'small AetherTag keeps 20px layout height while expanding body and close button hits to >=24px',
    (tester) async {
      final handle = tester.ensureSemantics();
      var pressed = 0;
      var closed = 0;
      await tester.pumpWidget(
        _host(
          AetherTag(
            label: 'Alpha',
            size: AetherControlSize.small,
            onPressed: () => pressed++,
            onClose: () => closed++,
          ),
        ),
      );
      await tester.pump();

      final tagFinder = find.byType(AetherTag);
      expect(tester.getSize(tagFinder).height, 20.0);

      // Tapping 11px vertically from the tag label center triggers onPressed.
      final labelCenter = tester.getCenter(find.text('Alpha'));
      await tester.tapAt(labelCenter + const Offset(0, -11));
      await tester.pump();
      await tester.tapAt(labelCenter + const Offset(0, 11));
      await tester.pump();
      expect(pressed, 2);
      expect(closed, 0);

      // Tapping 11px from the close button center in all 4 directions triggers onClose.
      final closeFinder = find.bySemanticsLabel('Remove Alpha');
      final closeCenter = tester.getCenter(closeFinder);
      for (final delta in const [
        Offset(11, 0),
        Offset(-11, 0),
        Offset(0, 11),
        Offset(0, -11),
      ]) {
        await tester.tapAt(closeCenter + delta);
        await tester.pump();
      }
      expect(closed, 4);
      expect(pressed, 2);

      final closeSem = tester.getSemantics(closeFinder);
      expect(closeSem.rect.width, greaterThanOrEqualTo(24.0));
      expect(closeSem.rect.height, greaterThanOrEqualTo(24.0));

      final labelSem = tester.getSemantics(find.bySemanticsLabel('Alpha'));
      final closeGlobal = _globalSemanticRect(closeSem);
      final labelGlobal = _globalSemanticRect(labelSem);
      expect(
        labelGlobal.intersect(closeGlobal).isEmpty,
        isTrue,
        reason: 'Tag label and close button semantic bounds must not overlap',
      );
      handle.dispose();
    },
  );

  testWidgets(
    'unlabeled small AetherCheckBox and AetherRadioButton respond 11px from center with >=24px semantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      var checked = false;
      int? radioValue = 0;

      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AetherCheckBox(
                  value: checked,
                  size: AetherControlSize.small,
                  onChanged: (v) => setState(() => checked = v ?? false),
                ),
                const SizedBox(width: 24),
                AetherRadioButton<int>(
                  value: 1,
                  groupValue: radioValue,
                  size: AetherControlSize.small,
                  onChanged: (v) => setState(() => radioValue = v),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final cbFinder = find.byType(AetherCheckBox);
      final cbCenter = tester.getCenter(cbFinder);
      await tester.tapAt(cbCenter + const Offset(11, 0));
      await tester.pump();
      expect(checked, isTrue);

      await tester.tapAt(cbCenter + const Offset(0, -11));
      await tester.pump();
      expect(checked, isFalse);

      final cbSem = tester.getSemantics(cbFinder);
      expect(cbSem.rect.width, greaterThanOrEqualTo(24.0));
      expect(cbSem.rect.height, greaterThanOrEqualTo(24.0));

      final radioFinder = find.byType(AetherRadioButton<int>);
      final radioCenter = tester.getCenter(radioFinder);
      await tester.tapAt(radioCenter + const Offset(-11, 0));
      await tester.pump();
      expect(radioValue, 1);

      final radioSem = tester.getSemantics(radioFinder);
      expect(radioSem.rect.width, greaterThanOrEqualTo(24.0));
      expect(radioSem.rect.height, greaterThanOrEqualTo(24.0));
      handle.dispose();
    },
  );

  testWidgets(
    'AetherText copy button responds 11px from center and exposes >=24px semanticBounds',
    (tester) async {
      final handle = tester.ensureSemantics();
      var copies = 0;
      await tester.pumpWidget(
        _host(
          AetherText('token-123', copyable: true, onCopied: () => copies++),
        ),
      );
      await tester.pump();

      final copyFinder = find.bySemanticsLabel('Copy');
      final copyCenter = tester.getCenter(copyFinder);

      final copySem = tester.getSemantics(copyFinder);
      expect(copySem.rect.width, greaterThanOrEqualTo(24.0));
      expect(copySem.rect.height, greaterThanOrEqualTo(24.0));

      for (final delta in const [
        Offset(11, 0),
        Offset(-11, 0),
        Offset(0, 11),
        Offset(0, -11),
      ]) {
        await tester.tapAt(copyCenter + delta);
        await tester.pump();
      }
      expect(copies, 4);
      await tester.pump(const Duration(seconds: 2));
      handle.dispose();
    },
  );

  testWidgets(
    'AetherSpinBox compact step buttons respond 11px from center with non-overlapping >=24px semantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      var value = 10;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => SizedBox(
              width: 160,
              child: AetherSpinBox(
                value: value,
                from: 0,
                to: 20,
                onChanged: (v) => setState(() => value = v),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final decFinder = find.bySemanticsLabel('Decrease');
      final incFinder = find.bySemanticsLabel('Increase');
      final decCenter = tester.getCenter(decFinder);
      final incCenter = tester.getCenter(incFinder);

      // Center-to-center distance must be >= 24px.
      expect(incCenter.dx - decCenter.dx, greaterThanOrEqualTo(24.0));

      final decSem = tester.getSemantics(decFinder);
      final incSem = tester.getSemantics(incFinder);
      expect(decSem.rect.width, greaterThanOrEqualTo(24.0));
      expect(decSem.rect.height, greaterThanOrEqualTo(24.0));
      expect(incSem.rect.width, greaterThanOrEqualTo(24.0));
      expect(incSem.rect.height, greaterThanOrEqualTo(24.0));

      final decGlobal = _globalSemanticRect(decSem);
      final incGlobal = _globalSemanticRect(incSem);
      expect(
        decGlobal.intersect(incGlobal).isEmpty,
        isTrue,
        reason: 'Decrease and Increase step buttons must not overlap',
      );

      // Tapping 11px from Decrease center decrements.
      await tester.tapAt(decCenter + const Offset(11, 0));
      await tester.pump();
      expect(value, 9);

      await tester.tapAt(decCenter + const Offset(0, -11));
      await tester.pump();
      expect(value, 8);

      // Tapping 11px from Increase center increments.
      await tester.tapAt(incCenter + const Offset(-11, 0));
      await tester.pump();
      expect(value, 9);

      await tester.tapAt(incCenter + const Offset(0, 11));
      await tester.pump();
      expect(value, 10);
      handle.dispose();
    },
  );

  testWidgets(
    'AetherRangeSlider compact thumbs expose >=24px semanticBounds and accept offset hits',
    (tester) async {
      final handle = tester.ensureSemantics();
      var values = const RangeValues(20, 80);
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => SizedBox(
              width: 240,
              child: AetherRangeSlider(
                values: values,
                min: 0,
                max: 100,
                size: AetherControlSize.small,
                onChanged: (v) => setState(() => values = v),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final lowerFinder = find.bySemanticsLabel('Lower');
      final upperFinder = find.bySemanticsLabel('Upper');

      final lowerSem = tester.getSemantics(lowerFinder);
      final upperSem = tester.getSemantics(upperFinder);
      expect(lowerSem.rect.width, greaterThanOrEqualTo(24.0));
      expect(lowerSem.rect.height, greaterThanOrEqualTo(24.0));
      expect(upperSem.rect.width, greaterThanOrEqualTo(24.0));
      expect(upperSem.rect.height, greaterThanOrEqualTo(24.0));

      // Tapping 11px away from the lower thumb center updates the lower value.
      final lowerCenter = tester.getCenter(lowerFinder);
      await tester.tapAt(lowerCenter + const Offset(11, 11));
      await tester.pump();
      expect(values.start, greaterThan(20));

      // Tapping 11px away from the upper thumb center updates the upper value.
      final upperCenter = tester.getCenter(upperFinder);
      await tester.tapAt(upperCenter + const Offset(-11, -11));
      await tester.pump();
      expect(values.end, lessThan(80));
      handle.dispose();
    },
  );

  testWidgets(
    'AetherTouchHitArea optional semantics expose >=24px bounds, actions, disabled state, and excludeSemantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;

      await tester.pumpWidget(
        _host(
          AetherTouchHitArea(
            minHitSize: 12,
            onTap: () => taps++,
            semanticLabel: 'Inspect node',
            semanticHint: 'Opens inspector',
            semanticButton: true,
            excludeSemantics: true,
            child: const SizedBox.square(
              dimension: 14,
              child: Text('Ignored inner text'),
            ),
          ),
        ),
      );
      await tester.pump();

      final semFinder = find.bySemanticsLabel('Inspect node');
      final semNode = tester.getSemantics(semFinder);
      expect(semNode.rect.width, greaterThanOrEqualTo(24.0));
      expect(semNode.rect.height, greaterThanOrEqualTo(24.0));
      final data = semNode.getSemanticsData();
      expect(data.label, 'Inspect node');
      expect(data.hint, 'Opens inspector');
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);

      // Semantic tap action invokes onTap.
      tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
        semNode.id,
        SemanticsAction.tap,
      );
      await tester.pump();
      expect(taps, 1);

      // semanticEnabled: false disables pointer tap and semantic action/state.
      await tester.pumpWidget(
        _host(
          AetherTouchHitArea(
            minHitSize: 12,
            onTap: () => taps++,
            semanticLabel: 'Inspect node',
            semanticButton: true,
            semanticEnabled: false,
            excludeSemantics: true,
            child: const SizedBox.square(dimension: 14),
          ),
        ),
      );
      await tester.pump();

      final disabledNode = tester.getSemantics(semFinder);
      final disabledData = disabledNode.getSemanticsData();
      expect(disabledData.flagsCollection.isEnabled, Tristate.isFalse);
      expect(disabledData.hasAction(SemanticsAction.tap), isFalse);
      await tester.tap(find.byType(AetherTouchHitArea));
      await tester.pump();
      expect(taps, 1);

      handle.dispose();
    },
  );
}
